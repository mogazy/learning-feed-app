import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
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

  late List<DiagramSeries> _seriesList;
  late int _currentSeriesIndex;
  bool _showOverlay = true;
  bool _isZoomed = false;
  int _pointerCount = 0;
  bool _downloading = false;
  bool _fetchingMore = false;
  int _nextPage = 1;
  Timer? _autoHideTimer;

  @override
  void initState() {
    super.initState();
    _seriesList = List<DiagramSeries>.from(widget.seriesList);
    _currentSeriesIndex = _seriesList.isEmpty
        ? 0
        : widget.initialSeriesIndex.clamp(0, _seriesList.length - 1);
    _verticalController = PageController(initialPage: _currentSeriesIndex);

    if (_seriesList.isNotEmpty) {
      final firstSeries = _seriesList[_currentSeriesIndex];
      final clampedItem = firstSeries.items.isEmpty
          ? 0
          : widget.initialItemIndex.clamp(0, firstSeries.items.length - 1);
      _seriesItemIndices[_currentSeriesIndex] = clampedItem;
    }

    _zoomController.addListener(_onZoomChanged);
    _resetAutoHide();
    if (_seriesList.length <= 2 ||
        _currentSeriesIndex >= _seriesList.length - 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _prefetchMoreSeries();
      });
    }
  }

  Future<void> _prefetchMoreSeries() async {
    if (_fetchingMore) return;
    _fetchingMore = true;
    try {
      final isArabic = context.read<AppState>().isArabic;
      final more = await DiagramService.instance.fetchMoreSeries(
        isArabic: isArabic,
        page: _nextPage++,
      );
      if (!mounted || more.isEmpty) return;
      final existingIds = _seriesList.map((e) => e.id).toSet();
      final fresh = more.where((s) => !existingIds.contains(s.id)).toList();
      if (fresh.isNotEmpty) {
        setState(() {
          _seriesList.addAll(fresh);
        });
      }
    } finally {
      _fetchingMore = false;
    }
  }

  void _onZoomChanged() {
    final scale = _zoomController.value.getMaxScaleOnAxis();
    final zoomed = scale > 1.02;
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
    _autoHideTimer = Timer(const Duration(seconds: 7), () {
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

  DiagramSeries get _currentSeries => _seriesList[_currentSeriesIndex];

  int get _currentItemIndex {
    final idx = _seriesItemIndices[_currentSeriesIndex] ?? 0;
    return idx.clamp(0, (_currentSeries.items.length - 1).clamp(0, 9999));
  }

  DiagramItem get _currentItem => _currentSeries.items[_currentItemIndex];

  Future<void> _handleLike(DiagramItem item) async {
    _resetAutoHide();
    await context.read<AppState>().toggleDiagramLike(item);
  }

  Future<void> _handleSave(DiagramItem item) async {
    _resetAutoHide();
    await context.read<AppState>().toggleDiagramSave(item);
  }

  Future<void> _handleShare(DiagramItem item) async {
    _resetAutoHide();
    final link = (item.sourceUrl != null && item.sourceUrl!.trim().isNotEmpty)
        ? item.sourceUrl!.trim()
        : item.imageUrl;
    final parts = <String>[
      item.title,
      '${item.sourceName} (${item.licenseName})',
      if (link.isNotEmpty) link,
    ];
    await SharePlus.instance.share(
      ShareParams(
        text: parts.join('\n'),
        subject: item.title,
      ),
    );
  }

  Future<void> _handleDownload(DiagramItem item, AppStrings s) async {
    if (!item.allowsDownload || _downloading) return;
    _resetAutoHide();
    setState(() => _downloading = true);
    try {
      final path = await DiagramService.instance.downloadDiagram(item);
      if (!mounted) return;
      if (path != null) {
        await context.read<AppState>().markDiagramDownloaded(item);
      }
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
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;

    if (_seriesList.isEmpty) {
      return Scaffold(
        backgroundColor: cs.surface,
        appBar: AppBar(title: Text(s.imagesTitle)),
        body: Center(child: Text(s.noResults)),
      );
    }

    final current = _currentItem;
    final isLiked = appState.isDiagramLiked(current.id);
    final isSaved = appState.isDiagramSaved(current.id);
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
            // Full-area diagram viewer: vertical swipe switches topic/publisher,
            // horizontal swipe browses related diagrams in the same series.
            PageView.builder(
              controller: _verticalController,
              scrollDirection: Axis.vertical,
              physics: lockSwipes
                  ? const NeverScrollableScrollPhysics()
                  : const PageScrollPhysics(),
              itemCount: _seriesList.length,
              onPageChanged: (seriesIdx) {
                _resetZoom();
                setState(() => _currentSeriesIndex = seriesIdx);
                _resetAutoHide();
                if (seriesIdx >= _seriesList.length - 2) {
                  _prefetchMoreSeries();
                }
              },
              itemBuilder: (context, seriesIdx) {
                final series = _seriesList[seriesIdx];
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
                      child: SizedBox.expand(
                        child: InteractiveViewer(
                          transformationController:
                              isActive ? _zoomController : null,
                          minScale: 1.0,
                          maxScale: 5.0,
                          boundaryMargin: const EdgeInsets.all(double.infinity),
                          panEnabled: isActive && _isZoomed,
                          scaleEnabled: true,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              // Clean light/white backing card so transparent or
                              // dark-line scientific diagrams stay readable in dark mode.
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: cs.outline.withValues(alpha: 0.2),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.08),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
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
                                  errorBuilder: (_, _, _) {
                                    DiagramService.instance
                                        .markDiagramFailed(item);
                                    return SizedBox(
                                      height: 220,
                                      width: 220,
                                      child: Icon(
                                        Icons.broken_image_outlined,
                                        color: cs.onSurfaceVariant,
                                        size: 48,
                                      ),
                                    );
                                  },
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

            // Subtle Reset Zoom (1x) button when zoomed in
            if (_isZoomed)
              Positioned(
                top: MediaQuery.of(context).padding.top + 60,
                left: 0,
                right: 0,
                child: Center(
                  child: Material(
                    color: cs.surface.withValues(alpha: 0.92),
                    elevation: 2,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: _resetZoom,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.zoom_out_map_rounded,
                              size: 15,
                              color: cs.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              s.resetZoom,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: cs.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Top overlay: close, action buttons (like, save, conditional download),
            // publisher avatar + name + license badge + concise rights notice.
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
                                IconButton(
                                  icon: Icon(
                                    isLiked
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    color: isLiked ? cs.error : cs.onSurface,
                                  ),
                                  tooltip: s.like,
                                  onPressed: () => _handleLike(current),
                                ),
                                IconButton(
                                  icon: Icon(
                                    isSaved
                                        ? Icons.bookmark_rounded
                                        : Icons.bookmark_border_rounded,
                                    color: isSaved ? cs.primary : cs.onSurface,
                                  ),
                                  tooltip: s.save,
                                  onPressed: () => _handleSave(current),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.share_outlined),
                                  tooltip: s.share,
                                  onPressed: () => _handleShare(current),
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
                            const SizedBox(height: 4),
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
                                                      fontSize: 10.5,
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
                                                fontSize: 11.5,
                                                height: 1.3,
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

            // Bottom overlay: smooth deep dark purple/black gradient fading upward,
            // title, description (2-3 lines), readable 1/N counter, and rounded-rect keywords bar.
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
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        stops: [0.0, 0.45, 0.78, 1.0],
                        colors: [
                          Color(0xF5120A1E),
                          Color(0xCC120A1E),
                          Color(0x66120A1E),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 36, 16, 14),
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
                                          .titleMedium
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            height: 1.3,
                                          ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.24),
                                    ),
                                  ),
                                  child: Text(
                                    '${_currentItemIndex + 1}/${_currentSeries.items.length}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (current.description != null &&
                                current.description!.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Directionality(
                                textDirection: detectTextDirection(
                                  current.description!,
                                ),
                                child: Text(
                                  current.description!,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color:
                                            Colors.white.withValues(alpha: 0.86),
                                        fontSize: 12.5,
                                        height: 1.4,
                                      ),
                                ),
                              ),
                            ],
                            if (keywords.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 34,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: keywords.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, idx) {
                                    final kw = keywords[idx];
                                    final isExactSubject = idx == 0;
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(8),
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
                                          color: isExactSubject
                                              ? cs.primary
                                              : Colors.white
                                                  .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(
                                            color: isExactSubject
                                                ? cs.primary
                                                : Colors.white
                                                    .withValues(alpha: 0.24),
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          kw,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium
                                              ?.copyWith(
                                                fontWeight: isExactSubject
                                                    ? FontWeight.w800
                                                    : FontWeight.w500,
                                                color: isExactSubject
                                                    ? cs.onPrimary
                                                    : Colors.white
                                                        .withValues(alpha: 0.9),
                                              ),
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
