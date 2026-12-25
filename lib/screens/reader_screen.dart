import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:provider/provider.dart';
import '../models/ai_models.dart';
import '../models/content_item.dart';
import '../services/external_search_service.dart';
import '../state/app_state.dart';
import '../utils/text_direction_helper.dart';

class ReaderScreen extends StatefulWidget {
  final ContentItem item;

  const ReaderScreen({super.key, required this.item});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final ScrollController _scrollController = ScrollController();
  late final TextEditingController _notesController;
  final ExternalSearchService _externalSearch = ExternalSearchService();

  double _progress = 0.0;
  bool _aiLoading = false;
  String? _aiOutput;
  AiError? _aiError;

  bool _doiLoading = false;
  DoiMetadata? _doiMeta;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController(text: widget.item.notes ?? '');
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
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _lookupDoi(String doi) async {
    setState(() => _doiLoading = true);
    final meta = await _externalSearch.fetchByDoi(doi);
    if (!mounted) return;
    setState(() {
      _doiMeta = meta;
      _doiLoading = false;
    });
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
        ),
        actions: [
          IconButton(
            icon: Icon(
              currentItem.isSaved ? Icons.bookmark : Icons.bookmark_border,
              color: currentItem.isSaved ? cs.primary : null,
            ),
            onPressed: () => appState.toggleSave(currentItem),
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
      body: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        children: [
          if (currentItem.thumbnailUrl != null &&
              currentItem.thumbnailUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                currentItem.thumbnailUrl!,
                height: 190,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          const SizedBox(height: 16),
          Directionality(
            textDirection: titleDir,
            child: Text(
              currentItem.title,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
            ),
          ),
          if (currentItem.doi != null && currentItem.doi!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cs.outline),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.science_outlined, size: 18, color: cs.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'DOI: ${currentItem.doi}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: currentItem.doi!));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(s.doiCopied)),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 16),
                        label: Text(s.copyDoi),
                      ),
                    ],
                  ),
                  if (_doiMeta == null && !_doiLoading)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () => _lookupDoi(currentItem.doi!),
                        icon: const Icon(Icons.manage_search, size: 18),
                        label: Text(s.lookupDoi),
                      ),
                    ),
                  if (_doiLoading)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: LinearProgressIndicator(minHeight: 2),
                    ),
                  if (_doiMeta != null) ...[
                    const Divider(height: 16),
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
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed:
                      _aiLoading ? null : () => _runAi(AiAction.summarize),
                  icon: const Icon(Icons.summarize_outlined, size: 18),
                  label: Text(s.summarize),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed:
                      _aiLoading ? null : () => _runAi(AiAction.explainSimply),
                  icon: const Icon(Icons.lightbulb_outline, size: 18),
                  label: Text(s.explainSimply),
                ),
              ),
            ],
          ),
          if (_aiLoading) ...[
            const SizedBox(height: 16),
            const Center(child: CircularProgressIndicator()),
          ],
          if (_aiError != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.error.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cs.error.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _aiErrorMessage(_aiError!, s),
                    style: TextStyle(color: cs.error, fontWeight: FontWeight.w600),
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
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: cs.primary.withValues(alpha: 0.25)),
              ),
              child: Directionality(
                textDirection: detectTextDirection(_aiOutput!),
                child: MarkdownBody(
                  data: _aiOutput!,
                  selectable: true,
                ),
              ),
            ),
          ],
          const Divider(height: 32),
          Directionality(
            textDirection: bodyDir,
            child: MarkdownBody(
              data: bodyText,
              selectable: true,
            ),
          ),
          const Divider(height: 32),
          // Personal Notes stored locally in SQLite
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.edit_note, color: cs.primary),
                      const SizedBox(width: 8),
                      Text(
                        s.personalNotes,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _notesController,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: s.notesHint,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FilledButton.tonal(
                      onPressed: () async {
                        await appState.saveNotes(
                          currentItem,
                          _notesController.text.trim(),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s.notesSaved)),
                        );
                      },
                      child: Text(s.saveNotes),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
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
