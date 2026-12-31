import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../ads/lavexa_ads_config.dart';
import '../models/ai_models.dart';
import '../models/content_item.dart';
import '../services/live_feed_service.dart';
import '../state/app_state.dart';
import '../utils/text_direction_helper.dart';
import 'ai_settings_screen.dart';
import 'image_viewer_screen.dart';
import 'search_screen.dart';

class ReaderScreen extends StatefulWidget {
  final ContentItem item;

  const ReaderScreen({super.key, required this.item});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ChatMessage {
  final String question;
  final String? answer;
  final String? error;

  const _ChatMessage({
    required this.question,
    this.answer,
    this.error,
  });
}

class _ReaderScreenState extends State<ReaderScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _chatController = TextEditingController();
  final LiveFeedService _liveFeed = LiveFeedService();

  double _progress = 0.0;
  bool _aiLoading = false;
  String? _aiOutput;
  AiError? _aiError;

  bool _chatLoading = false;
  final List<_ChatMessage> _chatMessages = [];

  bool _doiLoading = false;
  DoiMetadata? _doiMeta;

  // Full Wikipedia & References state
  bool _fullArticleLoading = false;
  String? _fullMarkdown;
  List<String> _inlineImages = [];
  List<ArticleReference> _references = [];

  // Non-AI translation state
  bool _translating = false;
  bool _showTranslated = false;
  bool _parallelMode = false;
  String? _translatedTitle;
  String? _translatedBody;
  final Map<int, GlobalKey> _sectionKeys = {};

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().markViewed(widget.item);
      _loadRichContent();
    });
  }

  Future<void> _loadRichContent() async {
    if (widget.item.id.startsWith('wiki-')) {
      setState(() => _fullArticleLoading = true);
      final full = await _liveFeed.fetchWikipediaFullArticle(widget.item);
      if (!mounted) return;
      setState(() {
        _fullArticleLoading = false;
        if (full != null) {
          if (full.formattedMarkdown.isNotEmpty) {
            _fullMarkdown = full.formattedMarkdown;
          }
          _inlineImages = full.images;
          _references = full.references;
        }
      });
    } else {
      final refs = await _liveFeed.fetchReferencesForItem(widget.item);
      if (!mounted) return;
      if (refs.isNotEmpty) {
        setState(() => _references = refs);
      }
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    if (max <= 0) {
      setState(() => _progress = 1.0);
      return;
    }
    setState(() {
      _progress = (_scrollController.offset / max).clamp(0.0, 1.0);
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _chatController.dispose();
    super.dispose();
  }

  Future<void> _toggleNonAiTranslation(
    ContentItem currentItem,
    String originalBody,
  ) async {
    if (_translating) return;
    final savedOffset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;

    if (_showTranslated) {
      setState(() => _showTranslated = false);
      _restoreScroll(savedOffset);
      return;
    }

    if (_translatedBody != null) {
      setState(() => _showTranslated = true);
      _restoreScroll(savedOffset);
      return;
    }

    setState(() => _translating = true);
    try {
      final isOriginalRtl = detectTextDirection(originalBody) == TextDirection.rtl;
      final targetLang = isOriginalRtl ? 'en' : 'ar';

      final results = await Future.wait([
        _liveFeed.translateTextNonAi(
          '${currentItem.id}-title',
          currentItem.title,
          targetLang: targetLang,
        ),
        _liveFeed.translateTextNonAi(
          '${currentItem.id}-body-${originalBody.length}',
          originalBody,
          targetLang: targetLang,
        ),
      ]);

      if (!mounted) return;
      setState(() {
        _translatedTitle = results[0];
        _translatedBody = results[1];
        _showTranslated = true;
        _translating = false;
      });
      _restoreScroll(savedOffset);
    } catch (_) {
      if (!mounted) return;
      setState(() => _translating = false);
      final s = context.read<AppState>().strings;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.networkQuotaError)),
      );
    }
  }

  void _restoreScroll(double offset) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        final max = _scrollController.position.maxScrollExtent;
        _scrollController.jumpTo(offset.clamp(0.0, max));
      }
    });
  }

  Future<void> _toggleParallelTranslation(
    ContentItem currentItem,
    String originalBody,
  ) async {
    if (_translating) return;
    final savedOffset =
        _scrollController.hasClients ? _scrollController.offset : 0.0;

    if (_parallelMode) {
      setState(() => _parallelMode = false);
      _restoreScroll(savedOffset);
      return;
    }

    if (_translatedBody != null) {
      setState(() {
        _parallelMode = true;
        _showTranslated = false;
      });
      _restoreScroll(savedOffset);
      return;
    }

    await _toggleNonAiTranslation(currentItem, originalBody);
    if (!mounted || _translatedBody == null) return;
    setState(() {
      _parallelMode = true;
      _showTranslated = false;
    });
    _restoreScroll(savedOffset);
  }

  String _cleanMarkdownText(String raw) {
    return raw
        .replaceAll(RegExp(r'[\u200B-\u200D\uFEFF]'), '')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  String? _cachedTocSource;
  List<(int index, String title, bool isSub)> _cachedTocEntries = [];

  List<(int index, String title, bool isSub)> _extractTocEntries(String markdown) {
    if (_cachedTocSource == markdown) return _cachedTocEntries;
    final sections = markdown.split(RegExp(r'\n(?=#{2,3} )'));
    final entries = <(int, String, bool)>[];
    for (int i = 0; i < sections.length; i++) {
      final trimmed = sections[i].trim();
      if (trimmed.isEmpty) continue;
      final firstLine = trimmed.split('\n').first.trim();
      if (firstLine.startsWith('### ')) {
        entries.add((i, firstLine.substring(4).trim(), true));
      } else if (firstLine.startsWith('## ')) {
        entries.add((i, firstLine.substring(3).trim(), false));
      }
    }
    _cachedTocSource = markdown;
    _cachedTocEntries = entries;
    return entries;
  }

  GlobalKey _keyForSection(int index) {
    return _sectionKeys.putIfAbsent(index, () => GlobalKey());
  }

  void _scrollToSection(int index) {
    final key = _sectionKeys[index];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.06,
      );
    }
  }

  Future<void> _lookupDoi(ContentItem currentItem) async {
    final doi = currentItem.doi;
    if (doi == null || doi.trim().isEmpty) return;
    final appState = context.read<AppState>();
    final s = appState.strings;

    setState(() => _doiLoading = true);
    try {
      final meta = await _liveFeed.fetchByDoi(doi);
      if (!mounted) return;
      if (meta == null) {
        setState(() => _doiLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.doiFailed)),
        );
        return;
      }

      final updatedBody = (meta.abstractText != null &&
              meta.abstractText!.isNotEmpty)
          ? '## Abstract\n${meta.abstractText}\n\n---\n**Journal:** ${meta.journal}\n\n**Authors:** ${meta.authors}'
          : currentItem.contentText;

      final updated = currentItem.copyWith(
        authors: meta.authors,
        sourceName: meta.journal,
        publishedDate: meta.publishedDate ?? currentItem.publishedDate,
        contentText: updatedBody,
      );
      await appState.updateItemMetadata(updated);

      if (!mounted) return;
      setState(() {
        _doiMeta = meta;
        _doiLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.doiFetched)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _doiLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.doiFailed)),
      );
    }
  }

  Future<void> _runAi(AiAction action) async {
    final appState = context.read<AppState>();
    setState(() {
      _aiLoading = true;
      _aiError = null;
    });
    try {
      final itemWithFullText = _fullMarkdown != null
          ? widget.item.copyWith(contentText: _fullMarkdown)
          : widget.item;
      final result = await appState.runAiOnItem(itemWithFullText, action);
      if (!mounted) return;
      setState(() {
        _aiOutput = result;
        _aiLoading = false;
      });
    } on AiError catch (e) {
      if (!mounted) return;
      setState(() {
        _aiError = e;
        _aiLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _aiError = AiError(AiErrorType.unknown, e.toString());
        _aiLoading = false;
      });
    }
  }

  Future<void> _openOriginal(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _openSearchFor(String query) {
    final clean = query.trim();
    if (clean.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => SearchScreen(initialQuery: clean)),
    );
  }

  void _openImageViewer(
    ContentItem currentItem,
    List<ViewerImage> gallery,
    int index,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ImageViewerScreen(
          images: gallery,
          initialIndex: index,
          isSaved: currentItem.isSaved,
          onSave: () => context.read<AppState>().toggleSave(currentItem),
        ),
      ),
    );
  }

  Future<void> _sendChatQuestion(ContentItem currentItem) async {
    final question = _chatController.text.trim();
    if (question.isEmpty || _chatLoading) return;

    final appState = context.read<AppState>();
    final s = appState.strings;
    _chatController.clear();
    FocusScope.of(context).unfocus();

    setState(() {
      _chatLoading = true;
      _chatMessages.add(_ChatMessage(question: question));
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });

    try {
      final contextItem = _fullMarkdown != null
          ? currentItem.copyWith(contentText: _fullMarkdown)
          : currentItem;
      final answer = await appState.askAiAboutItem(contextItem, question);
      if (!mounted) return;
      setState(() {
        _chatMessages[_chatMessages.length - 1] = _ChatMessage(
          question: question,
          answer: answer,
        );
        _chatLoading = false;
      });
    } on AiError catch (e) {
      if (!mounted) return;
      setState(() {
        _chatMessages[_chatMessages.length - 1] = _ChatMessage(
          question: question,
          error: _aiErrorMessage(e, s),
        );
        _chatLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _chatMessages[_chatMessages.length - 1] = _ChatMessage(
          question: question,
          error: e.toString(),
        );
        _chatLoading = false;
      });
    }
  }

  List<Widget> _buildInterleavedBody(
    BuildContext context,
    String markdownText,
    TextDirection dir,
    ContentItem currentItem,
    List<ViewerImage> gallery,
    int inlineStartIndex, {
    String? parallelTranslatedMarkdown,
  }) {
    final cs = Theme.of(context).colorScheme;
    final mdStyle = MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      p: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.65),
      h2: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            height: 1.45,
          ),
      h3: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            height: 1.4,
          ),
      blockquoteDecoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(8),
        border: BorderDirectional(
          start: BorderSide(
            color: cs.primary,
            width: 3,
          ),
        ),
      ),
    );

    final cleanedText = _cleanMarkdownText(markdownText);
    final rawSections = cleanedText.split(RegExp(r'\n(?=#{2,3} )'));
    final translatedSections = parallelTranslatedMarkdown != null
        ? parallelTranslatedMarkdown.split(RegExp(r'\n(?=#{2,3} )'))
        : const <String>[];
    final isParallel = parallelTranslatedMarkdown != null;
    final isWide = MediaQuery.of(context).size.width >= 600;

    final widgets = <Widget>[];
    int imgCursor = 0;

    Widget renderSection(int i, String section) {
      final originalWidget = Directionality(
        textDirection: dir,
        child: MarkdownBody(
          data: section,
          selectable: true,
          styleSheet: mdStyle,
          sizedImageBuilder: (config) {
            final url = config.uri.toString();
            if (url.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            );
          },
        ),
      );

      if (!isParallel || i >= translatedSections.length) {
        return RepaintBoundary(
          key: _keyForSection(i),
          child: originalWidget,
        );
      }

      final transSection = translatedSections[i].trim();
      if (transSection.isEmpty) {
        return Container(
          key: _keyForSection(i),
          child: originalWidget,
        );
      }

      final transDir = detectTextDirection(transSection);
      final transBox = Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.045),
          borderRadius: BorderRadius.circular(8),
          border: BorderDirectional(
            start: BorderSide(
              color: cs.primary.withValues(alpha: 0.45),
              width: 3,
            ),
          ),
        ),
        child: Directionality(
          textDirection: transDir,
          child: MarkdownBody(
            data: transSection,
            selectable: true,
            styleSheet: mdStyle,
          ),
        ),
      );

      return Container(
        key: _keyForSection(i),
        child: isWide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: originalWidget),
                  const SizedBox(width: 14),
                  Expanded(child: transBox),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  originalWidget,
                  const SizedBox(height: 10),
                  transBox,
                ],
              ),
      );
    }

    for (int i = 0; i < rawSections.length; i++) {
      final section = rawSections[i].trim();
      if (section.isEmpty) continue;
      widgets.add(renderSection(i, section));
      if (imgCursor < _inlineImages.length &&
          (i % 2 == 0 || i == rawSections.length - 1)) {
        final imgUrl = _inlineImages[imgCursor];
        final galleryIdx = inlineStartIndex + imgCursor;
        imgCursor++;
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: GestureDetector(
              onTap: () => _openImageViewer(currentItem, gallery, galleryIdx),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  imgUrl,
                  height: 195,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );
      } else {
        widgets.add(const SizedBox(height: 12));
      }
    }

    while (imgCursor < _inlineImages.length) {
      final imgUrl = _inlineImages[imgCursor];
      final galleryIdx = inlineStartIndex + imgCursor;
      imgCursor++;
      widgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: GestureDetector(
            onTap: () => _openImageViewer(currentItem, gallery, galleryIdx),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                imgUrl,
                height: 195,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
    }

    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;
    final currentItem = appState.items.firstWhere(
      (e) => e.id == widget.item.id,
      orElse: () => widget.item,
    );

    final originalBody =
        _fullMarkdown ?? currentItem.contentText ?? currentItem.title;
    final displayTitle = (_showTranslated && _translatedTitle != null)
        ? _translatedTitle!
        : currentItem.title;
    final displayBody = (_showTranslated && _translatedBody != null)
        ? _translatedBody!
        : originalBody;

    final titleDir = detectTextDirection(displayTitle);
    final bodyDir = detectTextDirection(displayBody);

    final hasThumb = currentItem.thumbnailUrl != null &&
        currentItem.thumbnailUrl!.isNotEmpty;
    final gallery = <ViewerImage>[
      if (hasThumb)
        ViewerImage(
          url: currentItem.thumbnailUrl!,
          caption: currentItem.title,
          source: currentItem.sourceName,
        ),
      ..._inlineImages.map(
        (u) => ViewerImage(
          url: u,
          caption: currentItem.title,
          source: currentItem.sourceName,
        ),
      ),
    ];

    final authorChips = (currentItem.authors ?? '')
        .split(',')
        .map((a) => a.trim())
        .where((a) => a.isNotEmpty)
        .toList();
    final keywordChips = currentItem.keywords
        .map((k) => k.trim())
        .where((k) => k.isNotEmpty)
        .toSet()
        .toList();

    return Scaffold(
      key: _scaffoldKey,
      endDrawer: Drawer(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  appState.isArabic ? 'جدول المحتويات' : 'Table of Contents',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: Builder(
                  builder: (context) {
                    final entries = _extractTocEntries(
                      _parallelMode ? originalBody : displayBody,
                    );
                    if (entries.isEmpty) {
                      return Center(
                        child: Text(
                          appState.isArabic
                              ? 'لا توجد عناوين فرعية'
                              : 'No sections available',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      );
                    }
                    return ListView.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsetsDirectional.only(
                            start: entry.$3 ? 28.0 : 16.0,
                            end: 16,
                          ),
                          title: Text(
                            entry.$2,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () {
                            Navigator.of(context).pop();
                            if (_scrollController.hasClients) {
                              final max =
                                  _scrollController.position.maxScrollExtent;
                              final target =
                                  (max * (index / entries.length)).clamp(0.0, max);
                              _scrollController.animateTo(
                                target,
                                duration: const Duration(milliseconds: 350),
                                curve: Curves.easeOutCubic,
                              );
                            }
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        title: Text(
          currentItem.sourceName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        actions: [
          _translating
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : IconButton(
                  icon: Icon(
                    Icons.translate_rounded,
                    color: _showTranslated ? cs.primary : null,
                  ),
                  tooltip: _showTranslated ? s.showOriginal : s.translate,
                  onPressed: () =>
                      _toggleNonAiTranslation(currentItem, originalBody),
                ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: s.share,
            onPressed: () {
              final shareUrl = currentItem.doi != null &&
                      currentItem.doi!.isNotEmpty
                  ? 'https://doi.org/${currentItem.doi}'
                  : currentItem.url;
              SharePlus.instance.share(
                ShareParams(text: '$displayTitle\n$shareUrl'),
              );
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: LinearProgressIndicator(
            value: _progress,
            minHeight: 3,
            backgroundColor: cs.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
          ),
        ),
      ),
      body: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          if (hasThumb) ...[
            GestureDetector(
              onTap: () => _openImageViewer(currentItem, gallery, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  currentItem.thumbnailUrl!,
                  height: 190,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
            const SizedBox(height: 18),
          ],
          // Editorial metadata line
          Text(
            [
              currentItem.type == ContentType.research
                  ? s.badgeResearch
                  : currentItem.type == ContentType.book
                      ? s.badgeBook
                      : s.badgeArticle,
              if (currentItem.publishedDate != null) currentItem.publishedDate!,
              '${currentItem.estimatedReadingMinutes} ${s.minRead}',
            ].join(' · '),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 10),
          Directionality(
            textDirection: titleDir,
            child: Text(
              displayTitle,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                  ),
            ),
          ),
          if (authorChips.isNotEmpty || keywordChips.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...authorChips.map(
                  (author) => ActionChip(
                    avatar: Icon(
                      Icons.person_outline_rounded,
                      size: 14,
                      color: cs.primary,
                    ),
                    label: Text(
                      author,
                      style: const TextStyle(fontSize: 12),
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _openSearchFor(author),
                  ),
                ),
                ...keywordChips.map(
                  (kw) => ActionChip(
                    avatar: Icon(
                      Icons.tag_rounded,
                      size: 14,
                      color: cs.onSurfaceVariant,
                    ),
                    label: Text(
                      kw,
                      style: const TextStyle(fontSize: 12),
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _openSearchFor(kw),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),

          // Clean 4-button horizontal action bar directly beneath the title
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: cs.outline),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _ActionBarButton(
                  icon: currentItem.isSaved
                      ? Icons.bookmark
                      : Icons.bookmark_border_outlined,
                  label: s.save,
                  active: currentItem.isSaved,
                  onTap: () => appState.toggleSave(currentItem),
                ),
                if (currentItem.type != ContentType.book)
                  _ActionBarButton(
                    icon: currentItem.isDownloaded
                        ? Icons.download_done_rounded
                        : Icons.download_outlined,
                    label: s.download,
                    active: currentItem.isDownloaded,
                    onTap: () async {
                      await appState.toggleDownload(currentItem);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            currentItem.isDownloaded
                                ? (appState.isArabic
                                    ? 'تمت الإزالة من التنزيلات'
                                    : 'Removed from downloads')
                                : (appState.isArabic
                                    ? 'تم التنزيل للقراءة دون اتصال'
                                    : 'Downloaded for offline reading'),
                          ),
                        ),
                      );
                    },
                  ),
                _ActionBarButton(
                  icon: currentItem.isLiked
                      ? Icons.favorite
                      : Icons.favorite_border_outlined,
                  label: s.like,
                  active: currentItem.isLiked,
                  onTap: () => appState.toggleLike(currentItem),
                ),
                _ActionBarButton(
                  icon: Icons.auto_awesome_outlined,
                  label: s.summarize,
                  active: _aiOutput != null,
                  onTap: _aiLoading ? null : () => _runAi(AiAction.summarize),
                ),
              ],
            ),
          ),

          // DOI Card with working CrossRef metadata lookup
          if (currentItem.doi != null && currentItem.doi!.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cs.outline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.science_outlined, size: 17, color: cs.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'DOI: ${currentItem.doi}',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: s.copyDoi,
                        icon: const Icon(Icons.copy_outlined, size: 18),
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: currentItem.doi!),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(s.doiCopied)),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (_doiLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: LinearProgressIndicator(minHeight: 2),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: () => _lookupDoi(currentItem),
                      icon: const Icon(Icons.manage_search_outlined, size: 18),
                      label: Text(s.lookupDoi),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  if (_doiMeta != null) ...[
                    const Divider(height: 18),
                    Text(
                      '${_doiMeta!.journal}${_doiMeta!.year != null ? ' (${_doiMeta!.year})' : ''}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: cs.primary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _doiMeta!.authors,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          if (_aiLoading) ...[
            const SizedBox(height: 18),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_aiError != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cs.error.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _aiErrorMessage(_aiError!, s),
                    style:
                        TextStyle(color: cs.error, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AiSettingsScreen(),
                        ),
                      );
                    },
                    child: Text(s.goToAiAssistant),
                  ),
                ],
              ),
            ),
          ],
          if (_aiOutput != null) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cs.primary.withValues(alpha: 0.25)),
              ),
              child: Directionality(
                textDirection: detectTextDirection(_aiOutput!),
                child: MarkdownBody(
                  data: _aiOutput!,
                  selectable: true,
                  styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context))
                      .copyWith(
                    p: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(height: 1.6),
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 18),
          const Divider(),
          if (_fullArticleLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          const SizedBox(height: 8),

          // Compact parallel translation toggle + collapsible TOC (keeps AppBar clean)
          Builder(
            builder: (context) {
              final tocEntries = _extractTocEntries(
                _parallelMode ? originalBody : displayBody,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      FilterChip(
                        avatar: Icon(
                          Icons.view_column_outlined,
                          size: 16,
                          color: _parallelMode ? cs.primary : cs.onSurfaceVariant,
                        ),
                        label: Text(
                          s.parallelTranslation,
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: _parallelMode,
                        visualDensity: VisualDensity.compact,
                        onSelected: _translating
                            ? null
                            : (_) => _toggleParallelTranslation(
                                  currentItem,
                                  originalBody,
                                ),
                      ),
                    ],
                  ),
                  LavexaAdSlot(
                    placement: LavexaAdPlacement.readerFooter,
                    isArabic: appState.isArabic,
                  ),
                  if (tocEntries.length >= 2) ...[
                    const SizedBox(height: 10),
                    Container(
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: cs.outline.withValues(alpha: 0.45),
                        ),
                      ),
                      child: ExpansionTile(
                        initiallyExpanded: false,
                        tilePadding:
                            const EdgeInsets.symmetric(horizontal: 14),
                        shape: const Border(),
                        collapsedShape: const Border(),
                        leading: Icon(
                          Icons.format_list_bulleted_rounded,
                          size: 18,
                          color: cs.primary,
                        ),
                        title: Text(
                          s.tableOfContents,
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        children: tocEntries.map((entry) {
                          return InkWell(
                            onTap: () => _scrollToSection(entry.$1),
                            child: Padding(
                              padding: EdgeInsetsDirectional.fromSTEB(
                                entry.$3 ? 32 : 16,
                                8,
                                16,
                                8,
                              ),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  entry.$2,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: entry.$3
                                            ? cs.onSurfaceVariant
                                            : cs.onSurface,
                                        fontWeight: entry.$3
                                            ? FontWeight.w500
                                            : FontWeight.w600,
                                      ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          ..._buildInterleavedBody(
            context,
            _parallelMode ? originalBody : displayBody,
            _parallelMode ? detectTextDirection(originalBody) : bodyDir,
            currentItem,
            gallery,
            hasThumb ? 1 : 0,
            parallelTranslatedMarkdown:
                (_parallelMode && _translatedBody != null)
                    ? _translatedBody
                    : null,
          ),

          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _openOriginal(currentItem.url),
                  icon: const Icon(Icons.open_in_new_outlined, size: 18),
                  label: Text(s.visitOriginal),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              if (currentItem.pdfUrl != null &&
                  currentItem.pdfUrl!.isNotEmpty) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () async {
                      final pdf = currentItem.pdfUrl!;
                      final target = pdf.contains('archive.org')
                          ? currentItem.url
                          : pdf;
                      final uri = Uri.tryParse(target);
                      if (uri != null) {
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    },
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: Text(s.openPdf),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),

          // Collapsible References Section (collapsed by default)
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.38),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cs.outline.withValues(alpha: 0.5)),
            ),
            child: ExpansionTile(
              initiallyExpanded: false,
              shape: const Border(),
              collapsedShape: const Border(),
              leading: Icon(Icons.library_books_outlined,
                  size: 19, color: cs.primary),
              title: Text(
                s.referencesTitle(_references.length),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              children: _references.isEmpty
                  ? [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        child: Text(
                          s.noResults,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ),
                    ]
                  : _references.map((ref) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Directionality(
                              textDirection: detectTextDirection(ref.title),
                              child: Text(
                                ref.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              children: [
                                if (ref.url != null && ref.url!.isNotEmpty)
                                  OutlinedButton.icon(
                                    onPressed: () => _openOriginal(ref.url!),
                                    icon: const Icon(
                                      Icons.travel_explore_rounded,
                                      size: 14,
                                    ),
                                    label: Text(
                                      s.openInLavexa,
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                    ),
                                  ),
                                if (ref.url != null && ref.url!.isNotEmpty)
                                  TextButton.icon(
                                    onPressed: () => _openOriginal(ref.url!),
                                    icon: const Icon(
                                      Icons.open_in_new_rounded,
                                      size: 14,
                                    ),
                                    label: Text(
                                      s.openInBrowser,
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const Divider(height: 12),
                          ],
                        ),
                      );
                    }).toList(),
            ),
          ),

          if (_chatMessages.isNotEmpty) ...[
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.forum_outlined, size: 18, color: cs.primary),
                const SizedBox(width: 8),
                Text(
                  s.askAiTitle,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ..._chatMessages.map((msg) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest
                              .withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Directionality(
                          textDirection: detectTextDirection(msg.question),
                          child: Text(
                            msg.question,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (msg.answer != null)
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: cs.primary.withValues(alpha: 0.22),
                            ),
                          ),
                          child: Directionality(
                            textDirection: detectTextDirection(msg.answer!),
                            child: MarkdownBody(
                              data: msg.answer!,
                              selectable: true,
                              styleSheet: MarkdownStyleSheet.fromTheme(
                                      Theme.of(context))
                                  .copyWith(
                                p: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(height: 1.55),
                              ),
                            ),
                          ),
                        )
                      else if (msg.error != null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: cs.error.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: cs.error.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            msg.error!,
                            style: TextStyle(color: cs.error, fontSize: 13),
                          ),
                        )
                      else
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        ),
                    ],
                  ),
                )),
          ],
          const SizedBox(height: 24),
        ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: cs.surface,
          border: Border(
            top: BorderSide(color: cs.outline.withValues(alpha: 0.6)),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (ctx) => Padding(
                        padding: EdgeInsets.only(
                          left: 16,
                          right: 16,
                          top: 16,
                          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _chatController,
                                autofocus: true,
                                textInputAction: TextInputAction.send,
                                minLines: 1,
                                maxLines: 3,
                                onSubmitted: (_) {
                                  Navigator.of(ctx).pop();
                                  _sendChatQuestion(currentItem);
                                },
                                decoration: InputDecoration(
                                  hintText: s.askAiHint,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              onPressed: _chatLoading
                                  ? null
                                  : () {
                                      Navigator.of(ctx).pop();
                                      _sendChatQuestion(currentItem);
                                    },
                              icon: const Icon(Icons.send_rounded, size: 19),
                              tooltip: s.askAiTitle,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                  label: const Text(
                    'AI',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
                  child: Text(
                    appState.isArabic ? 'جدول المحتويات' : 'Table of Contents',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    if (_scrollController.hasClients) {
                      _scrollController.animateTo(
                        0,
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  },
                  icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 26),
                  tooltip: appState.isArabic ? 'العودة للأعلى' : 'Scroll to Top',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _aiErrorMessage(AiError err, dynamic s) {
    switch (err.type) {
      case AiErrorType.missingKey:
        return s.missingKeyError;
      case AiErrorType.invalidKey:
        return s.invalidKeyError;
      case AiErrorType.quotaOrNetwork:
        return s.networkQuotaError;
      default:
        return err.message;
    }
  }
}

class _ActionBarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  const _ActionBarButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = active ? cs.primary : cs.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 3),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
