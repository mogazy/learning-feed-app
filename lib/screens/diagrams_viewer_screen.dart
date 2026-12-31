import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_strings.dart';
import '../models/diagram_item.dart';
import '../services/diagram_service.dart';
import '../state/app_state.dart';
import '../utils/text_direction_helper.dart';
import 'search_screen.dart';

class DiagramsViewerScreen extends StatefulWidget {
  final List<DiagramSeries> seriesList;
  final int initialSeriesIndex;
  final int initialItemIndex;

  const DiagramsViewerScreen({
    super.key,
    required this.seriesList,
    this.initialSeriesIndex = 0,
    this.initialItemIndex = 0,
  });

  @override
  State<DiagramsViewerScreen> createState() => _DiagramsViewerScreenState();
}

class _DiagramsViewerScreenState extends State<DiagramsViewerScreen> {
  late final PageController _verticalController;
  final Map<int, PageController> _horizontalControllers = {};
  final Map<int, int> _seriesItemIndices = {};
  final TransformationController _zoomController = TransformationController();

  late int _currentSeriesIndex;
  bool _showOverlay = true;
  bool _isZoomed = false;
  int _pointerCount = 0;
  bool _downloading = false;
  Timer? _autoHideTimer;

  Set<String> _likedIds = {};
  Set<String> _savedIds = {};

  @override
  void initState() {
    super.initState();
    _currentSeriesIndex = widget.initialSeriesIndex
        .clamp(0, (widget.seriesList.length - 1).clamp(0, 9999));
    _verticalController = PageController(initialPage: _currentSeriesIndex);

    if (widget.seriesList.isNotEmpty) {
      final firstSeries = widget.seriesList[_currentSeriesIndex];
      final clampedItem = widget.initialItemIndex
          .clamp(0, (firstSeries.items.length - 1).clamp(0, 9999));
      _seriesItemIndices[_currentSeriesIndex] = clampedItem;
    }

    _zoomController.addListener(_onZoomChanged);
    _loadMarks();
    _resetAutoHide();
  }

  Future<void> _loadMarks() async {
    final marks = await DiagramService.instance.loadUserMarks();
    if (!mounted) return;
    setState(() {
      _likedIds = marks.liked;
      _savedIds = marks.saved;
    });
  }

  void _onZoomChanged() {
    final scale = _zoomController.value.getMaxScaleOnAxis();
    final zoomed = scale > 1.03;
    if (zoomed != _isZoomed && mounted) {
      setState(() => _isZoomed = zoomed);
    }
  }

  void _resetZoom() {
    if (_zoomController.value != Matrix4.identity()) {
      _zoomController.value = Matrix4.identity();
    }
  }

  void _resetAutoHide() {
    _autoHideTimer?.cancel();
    if (!_showOverlay) return;
    _autoHideTimer = Timer(const Duration(seconds: 6), () {
      if (mounted && _showOverlay && !_isZoomed) {
        setState(() => _showOverlay = false);
      }
    });
  }

  void _toggleOverlay() {
    setState(() => _showOverlay = !_showOverlay);
    if (_showOverlay) {
      _resetAutoHide();
    } else {
      _autoHideTimer?.cancel();
    }
  }

  PageController _horizontalControllerFor(int seriesIndex) {
    return _horizontalControllers.putIfAbsent(
      seriesIndex,
      () => PageController(
        initialPage: _seriesItemIndices[seriesIndex] ?? 0,
      ),
    );
  }

  DiagramSeries get _currentSeries => widget.seriesList[_currentSeriesIndex];

  int get _currentItemIndex {
    final idx = _seriesItemIndices[_currentSeriesIndex] ?? 0;
    return idx.clamp(0, (_currentSeries.items.length - 1).clamp(0, 9999));
  }

  DiagramItem get _currentItem => _currentSeries.items[_currentItemIndex];

  Future<void> _handleLike(DiagramItem item) async {
    _resetAutoHide();
    final liked = await DiagramService.instance.toggleLike(item.id);
    if (!mounted) return;
    setState(() {
      if (liked) {
        _likedIds.add(item.id);
      } else {
        _likedIds.remove(item.id);
      }
    });
  }

  Future<void> _handleSave(DiagramItem item) async {
    _resetAutoHide();
    final saved = await DiagramService.instance.toggleSave(item.id);
    if (!mounted) return;
    setState(() {
      if (saved) {
        _savedIds.add(item.id);
      } else {
        _savedIds.remove(item.id);
      }
    });
  }

  Future<void> _handleDownload(DiagramItem item, AppStrings s) async {
    if (!item.allowsDownload || _downloading) return;
    _resetAutoHide();
    setState(() => _downloading = true);
    try {
      final path = await DiagramService.instance.downloadDiagram(item);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            path != null ? s.diagramSavedToDevice(path) : s.diagramDownloadFailed,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.diagramDownloadFailed)),
      );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    _zoomController.removeListener(_onZoomChanged);
    _zoomController.dispose();
    _verticalController.dispose();
    for (final c in _horizontalControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>().strings;
    final cs = Theme.of(context).colorScheme;

    if (widget.seriesList.isEmpty) {
      return Scaffold(
        backgroundColor: cs.surface,
        appBar: AppBar(title: Text(s.imagesTitle)),
        body: Center(child: Text(s.noResults)),
      );
    }

    final current = _currentItem;
    final isLiked = _likedIds.contains(current.id);
    final isSaved = _savedIds.contains(current.id);
    final lockSwipes = _isZoomed || _pointerCount >= 2;
    final keywords = current.orderedKeywords;

    return Scaffold(
      backgroundColor: cs.surface,
      body: Listener(
        onPointerDown: (_) {
          _pointerCount++;
          if (_pointerCount >= 2 && mounted) {
            setState(() {});
          }
        },
        onPointerUp: (_) {
          _pointerCount = (_pointerCount - 1).clamp(0, 10);
          if (_pointerCount < 2 && mounted) {
            setState(() {});
          }
        },
        onPointerCancel: (_) {
          _pointerCount = (_pointerCount - 1).clamp(0, 10);
          if (_pointerCount < 2 && mounted) {
            setState(() {});
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Center-focused diagram canvas: vertical swipe changes topic/publisher,
            // horizontal swipe browses related diagrams in the same series.
            PageView.builder(
              controller: _verticalController,
              scrollDirection: Axis.vertical,
              physics: lockSwipes
                  ? const NeverScrollableScrollPhysics()
                  : const PageScrollPhysics(),
              itemCount: widget.seriesList.length,
              onPageChanged: (seriesIdx) {
                _resetZoom();
                setState(() => _currentSeriesIndex = seriesIdx);
                _resetAutoHide();
              },
              itemBuilder: (context, seriesIdx) {
                final series = widget.seriesList[seriesIdx];
                return PageView.builder(
                  controller: _horizontalControllerFor(seriesIdx),
                  scrollDirection: Axis.horizontal,
                  physics: lockSwipes
                      ? const NeverScrollableScrollPhysics()
                      : const PageScrollPhysics(),
                  itemCount: series.items.length,
                  onPageChanged: (itemIdx) {
                    _resetZoom();
                    setState(() => _seriesItemIndices[seriesIdx] = itemIdx);
                    _resetAutoHide();
                  },
                  itemBuilder: (context, itemIdx) {
                    final item = series.items[itemIdx];
                    final isActive = seriesIdx == _currentSeriesIndex &&
                        itemIdx == _currentItemIndex;

                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggleOverlay,
                      onDoubleTap: () {
                        if (!isActive) return;
                        if (_isZoomed) {
                          _resetZoom();
                        } else {
                          _zoomController.value = Matrix4.diagonal3Values(
                            2.2,
                            2.2,
                            1.0,
                          );
                        }
                      },
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 84,
                          ),
                          child: InteractiveViewer(
                            transformationController:
                                isActive ? _zoomController : null,
                            minScale: 1.0,
                            maxScale: 4.5,
                            panEnabled: isActive && _isZoomed,
                            scaleEnabled: true,
                            child: Container(
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerLowest,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: cs.outline.withValues(alpha: 0.18),
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Image.network(
                                item.imageUrl,
                                fit: BoxFit.contain,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return SizedBox(
                                    height: 220,
                                    width: 220,
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: cs.primary,
                                      ),
                                    ),
                                  );
                                },
                                errorBuilder: (_, _, _) => SizedBox(
                                  height: 220,
                                  width: 220,
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: cs.onSurfaceVariant,
                                    size: 48,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),

            // Top overlay: close, top action buttons (like, save, conditional download),
            // publisher avatar + name + rights notice.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !_showOverlay,
                child: AnimatedOpacity(
                  opacity: _showOverlay ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 220),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          cs.surface.withValues(alpha: 0.96),
                          cs.surface.withValues(alpha: 0.86),
                          cs.surface.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.close_rounded),
                                  tooltip: s.close,
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                                Text(
                                  s.imagesTitle,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const Spacer(),
                                // Top action buttons: Like, Save in-app, Download (only when allowed)
                                IconButton(
                                  icon: Icon(
                                    isLiked
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    color: isLiked
                                        ? cs.error
                                        : cs.onSurface,
                                  ),
                                  tooltip: s.like,
                                  onPressed: () => _handleLike(current),
                                ),
                                IconButton(
                                  icon: Icon(
                                    isSaved
                                        ? Icons.bookmark_rounded
                                        : Icons.bookmark_border_rounded,
                                    color: isSaved
                                        ? cs.primary
                                        : cs.onSurface,
                                  ),
                                  tooltip: s.save,
                                  onPressed: () => _handleSave(current),
                                ),
                                if (current.allowsDownload)
                                  IconButton(
                                    icon: _downloading
                                        ? SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: cs.primary,
                                            ),
                                          )
                                        : const Icon(Icons.download_outlined),
                                    tooltip: s.download,
                                    onPressed: _downloading
                                        ? null
                                        : () => _handleDownload(current, s),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            // Publisher / Source row with circular avatar + rights notice
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor:
                                        cs.surfaceContainerHighest,
                                    backgroundImage:
                                        current.sourceAvatarUrl != null
                                            ? NetworkImage(
                                                current.sourceAvatarUrl!,
                                              )
                                            : null,
                                    child: current.sourceAvatarUrl == null
                                        ? Text(
                                            current.sourceName.isNotEmpty
                                                ? current.sourceName[0]
                                                    .toUpperCase()
                                                : 'L',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: cs.primary,
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                current.sourceName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelLarge
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: cs
                                                    .surfaceContainerHighest,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                current.licenseName,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelSmall
                                                    ?.copyWith(
                                                      fontSize: 10,
                                                      color:
                                                          cs.onSurfaceVariant,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          s.diagramRightsNotice,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                fontSize: 11,
                                                height: 1.35,
                                                color: cs.onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Bottom overlay: diagram title, understated counter (e.g. 1/5), and keywords bar
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !_showOverlay,
                child: AnimatedOpacity(
                  opacity: _showOverlay ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 220),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          cs.surface.withValues(alpha: 0.96),
                          cs.surface.withValues(alpha: 0.88),
                          cs.surface.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Directionality(
                                    textDirection:
                                        detectTextDirection(current.title),
                                    child: Text(
                                      current.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                // Small, understated counter (e.g. 1/5)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest
                                        .withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${_currentItemIndex + 1}/${_currentSeries.items.length}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          fontSize: 11,
                                          color: cs.onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            if (keywords.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 34,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: keywords.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, idx) {
                                    final kw = keywords[idx];
                                    final isTopicLead = idx == 0;
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(18),
                                      onTap: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => SearchScreen(
                                              initialQuery: kw,
                                            ),
                                          ),
                                        );
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isTopicLead
                                              ? cs.primaryContainer
                                              : cs.surfaceContainerHighest
                                                  .withValues(alpha: 0.75),
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          border: Border.all(
                                            color: isTopicLead
                                                ? cs.primary.withValues(
                                                    alpha: 0.45,
                                                  )
                                                : cs.outline.withValues(
                                                    alpha: 0.3,
                                                  ),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (isTopicLead) ...[
                                              Icon(
                                                Icons.auto_awesome_rounded,
                                                size: 13,
                                                color: cs.onPrimaryContainer,
                                              ),
                                              const SizedBox(width: 5),
                                            ],
                                            Text(
                                              kw,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelMedium
                                                  ?.copyWith(
                                                    fontWeight: isTopicLead
                                                        ? FontWeight.w800
                                                        : FontWeight.w500,
                                                    color: isTopicLead
                                                        ? cs.onPrimaryContainer
                                                        : cs.onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
