import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/ai_models.dart';
import '../models/content_item.dart';
import '../services/live_feed_service.dart';
import '../state/app_state.dart';
import '../utils/text_direction_helper.dart';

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

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().markViewed(widget.item);
    });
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
      final result = await appState.runAiOnItem(widget.item, action);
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
      final answer = await appState.askAiAboutItem(currentItem, question);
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

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;
    final currentItem = appState.items.firstWhere(
      (e) => e.id == widget.item.id,
      orElse: () => widget.item,
    );
    final bodyText = currentItem.contentText ?? currentItem.title;
    final titleDir = detectTextDirection(currentItem.title);
    final bodyDir = detectTextDirection(bodyText);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          currentItem.sourceName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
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
      body: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        children: [
          if (currentItem.thumbnailUrl != null &&
              currentItem.thumbnailUrl!.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                currentItem.thumbnailUrl!,
                height: 190,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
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
              currentItem.title,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                  ),
            ),
          ),
          if (currentItem.authors != null && currentItem.authors!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              currentItem.authors!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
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
                      Navigator.of(context).popUntil((r) => r.isFirst);
                      appState.setTabIndex(2);
                    },
                    child: Text(s.goToSettings),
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

          const SizedBox(height: 22),
          const Divider(),
          const SizedBox(height: 20),

          Directionality(
            textDirection: bodyDir,
            child: MarkdownBody(
              data: bodyText,
              selectable: true,
              styleSheet:
                  MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
                p: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      height: 1.62,
                    ),
                h2: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                    ),
              ),
            ),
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
                    onPressed: () => _openOriginal(currentItem.pdfUrl!),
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
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: cs.surface,
            border: Border(
              top: BorderSide(color: cs.outline.withValues(alpha: 0.6)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _chatController,
                      textInputAction: TextInputAction.send,
                      minLines: 1,
                      maxLines: 3,
                      onSubmitted: (_) => _sendChatQuestion(currentItem),
                      decoration: InputDecoration(
                        hintText: s.askAiHint,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide(
                            color: cs.outline.withValues(alpha: 0.6),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(22),
                          borderSide: BorderSide(
                            color: cs.outline.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _chatLoading
                        ? null
                        : () => _sendChatQuestion(currentItem),
                    icon: _chatLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded, size: 19),
                    tooltip: s.askAiTitle,
                  ),
                ],
              ),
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
