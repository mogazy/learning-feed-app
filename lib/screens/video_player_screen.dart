import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final currentItem = appState.items.firstWhere(
      (e) => e.id == widget.item.id,
      orElse: () => widget.item,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(currentItem.sourceName),
        actions: [
          IconButton(
            icon: Icon(
              currentItem.isSaved ? Icons.bookmark : Icons.bookmark_border,
              color: currentItem.isSaved ? cs.primary : null,
            ),
            onPressed: () => appState.toggleSave(currentItem),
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
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Directionality(
                  textDirection: detectTextDirection(currentItem.title),
                  child: Text(
                    currentItem.title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                if (currentItem.publishedDate != null &&
                    currentItem.publishedDate!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    currentItem.publishedDate!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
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
