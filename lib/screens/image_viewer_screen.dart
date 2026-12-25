import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../state/app_state.dart';

class ViewerImage {
  final String url;
  final String? caption;
  final String? source;

  const ViewerImage({
    required this.url,
    this.caption,
    this.source,
  });
}

class ImageViewerScreen extends StatefulWidget {
  final List<ViewerImage> images;
  final int initialIndex;
  final VoidCallback? onSave;
  final bool isSaved;

  const ImageViewerScreen({
    super.key,
    required this.images,
    this.initialIndex = 0,
    this.onSave,
    this.isSaved = false,
  });

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> {
  late final PageController _pageController;
  late int _currentIndex;
  late bool _saved;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.images.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
    _saved = widget.isSaved;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>().strings;
    final current = widget.images[_currentIndex];

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.7),
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: s.close,
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: widget.images.length > 1
            ? Text(
                '${_currentIndex + 1} / ${widget.images.length}',
                style: const TextStyle(fontSize: 15, color: Colors.white70),
              )
            : null,
        actions: [
          if (widget.onSave != null)
            IconButton(
              icon: Icon(
                _saved ? Icons.bookmark : Icons.bookmark_border_rounded,
                color: _saved ? Colors.amberAccent : Colors.white,
              ),
              tooltip: s.save,
              onPressed: () {
                widget.onSave?.call();
                setState(() => _saved = !_saved);
              },
            ),
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: s.share,
            onPressed: () {
              final text = [
                if (current.caption != null && current.caption!.isNotEmpty)
                  current.caption!,
                current.url,
              ].join('\n');
              SharePlus.instance.share(ShareParams(text: text));
            },
          ),
          IconButton(
            icon: const Icon(Icons.open_in_new_rounded),
            tooltip: s.openInBrowser,
            onPressed: () async {
              final uri = Uri.tryParse(current.url);
              if (uri != null) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: widget.images.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) {
                final img = widget.images[index];
                return InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4.5,
                  child: Center(
                    child: Image.network(
                      img.url,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        );
                      },
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white54,
                        size: 56,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if ((current.caption != null && current.caption!.isNotEmpty) ||
              (current.source != null && current.source!.isNotEmpty))
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              color: Colors.black.withValues(alpha: 0.82),
              child: SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (current.caption != null && current.caption!.isNotEmpty)
                      Text(
                        current.caption!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          height: 1.4,
                        ),
                      ),
                    if (current.source != null && current.source!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        current.source!,
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
