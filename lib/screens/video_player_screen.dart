import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../models/content_item.dart';
import '../state/app_state.dart';
import '../utils/text_direction_helper.dart';

class VideoPlayerScreen extends StatefulWidget {
  final ContentItem item;

  const VideoPlayerScreen({super.key, required this.item});

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  YoutubePlayerController? _controller;

  String? _extractVideoId(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    if (uri.queryParameters.containsKey('v')) {
      return uri.queryParameters['v'];
    }
    if (uri.pathSegments.isNotEmpty) {
      return uri.pathSegments.last;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final videoId = _extractVideoId(widget.item.url);
    if (videoId != null && videoId.isNotEmpty) {
      _controller = YoutubePlayerController.fromVideoId(
        videoId: videoId,
        autoPlay: false,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().markViewed(widget.item);
    });
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  String? _extractDuration(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final match = RegExp(r'\*\*Duration:\*\*\s*([^\n]+)').firstMatch(raw);
    return match?.group(1)?.trim();
  }

  String _cleanDescription(String? raw, String title) {
    if (raw == null || raw.trim().isEmpty) return '';
    final lines = raw
        .split('\n')
        .map((l) => l.trim())
        .where((l) =>
            l.isNotEmpty &&
            !l.startsWith('#') &&
            l != title.trim() &&
            !l.startsWith('**Channel:**') &&
            !l.startsWith('**Duration:**'))
        .map((l) => l.replaceAll('**', ''))
        .toList();
    return lines.join('\n').trim();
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
    final duration = _extractDuration(currentItem.contentText);
    final description =
        _cleanDescription(currentItem.contentText, currentItem.title);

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
            tooltip: s.save,
            onPressed: () => appState.toggleSave(currentItem),
          ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: s.share,
            onPressed: () {
              SharePlus.instance.share(
                ShareParams(text: '${currentItem.title}\n${currentItem.url}'),
              );
            },
          ),
        ],
      ),
      body: ListView(
        children: [
          if (_controller != null)
            YoutubePlayer(
              controller: _controller!,
              aspectRatio: 16 / 9,
            )
          else
            Container(
              height: 220,
              color: cs.surfaceContainerHighest,
              alignment: Alignment.center,
              child: const Icon(Icons.play_disabled, size: 48),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Directionality(
                  textDirection: detectTextDirection(currentItem.title),
                  child: Text(
                    currentItem.title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.ondemand_video_rounded,
                      size: 16,
                      color: cs.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        [
                          currentItem.sourceName,
                          if (currentItem.publishedDate != null &&
                              currentItem.publishedDate!.isNotEmpty)
                            currentItem.publishedDate!,
                          if (duration != null &&
                              duration.isNotEmpty &&
                              duration != currentItem.publishedDate)
                            duration,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: cs.outline.withValues(alpha: 0.7)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _VideoActionButton(
                        icon: currentItem.isSaved
                            ? Icons.bookmark
                            : Icons.bookmark_border_outlined,
                        label: s.save,
                        active: currentItem.isSaved,
                        onTap: () => appState.toggleSave(currentItem),
                      ),
                      _VideoActionButton(
                        icon: Icons.open_in_new_rounded,
                        label: s.openInYouTube,
                        active: false,
                        onTap: () async {
                          final uri = Uri.tryParse(currentItem.url);
                          if (uri != null) {
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          }
                        },
                      ),
                      _VideoActionButton(
                        icon: Icons.share_outlined,
                        label: s.share,
                        active: false,
                        onTap: () {
                          SharePlus.instance.share(
                            ShareParams(
                              text: '${currentItem.title}\n${currentItem.url}',
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Directionality(
                      textDirection: detectTextDirection(description),
                      child: Text(
                        description,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              height: 1.55,
                              color: cs.onSurface,
                            ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _VideoActionButton({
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
