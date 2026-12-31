import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../ads/lavexa_ads_config.dart';
import '../models/content_item.dart';
import '../models/diagram_item.dart';
import '../services/database_service.dart';
import '../services/diagram_service.dart';
import '../services/live_feed_service.dart';
import '../state/app_state.dart';
import '../utils/text_direction_helper.dart';
import '../widgets/feed_card.dart';
import 'diagrams_viewer_screen.dart';
import 'reader_screen.dart';
import 'video_player_screen.dart';

class SearchScreen extends StatefulWidget {
  final String? initialQuery;

  const SearchScreen({super.key, this.initialQuery});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final LiveFeedService _liveFeed = LiveFeedService();

  int _filterIndex = 0; // 0: All, 1: Research, 2: Articles, 3: Books, 4: Videos, 5: الصور
  List<ContentItem> _localResults = [];
  List<ContentItem> _liveResults = [];
  List<DiagramItem> _diagramResults = [];
  bool _loadingLive = false;
  bool _loadingDiagrams = false;
  bool _loadingMoreDiagrams = false;
  int _diagramPage = 1;
  bool _hasMoreDiagrams = true;
  String? _errorMsg;
  static const String _historyPrefsKey = 'lavexa_search_history';
  static const int _maxHistoryItems = 25;
  List<String> _searchHistory = [];
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadSearchHistory();
    final initial = widget.initialQuery?.trim() ?? '';
    if (initial.isNotEmpty) {
      _controller.text = initial;
      _saveSearchQuery(initial);
      _runLocalSearch(initial);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _runLiveSearch(initial);
          _runDiagramSearch(initial);
        }
      });
    } else {
      _runLocalSearch('');
    }
  }

  Future<void> _loadSearchHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_historyPrefsKey) ?? [];
    if (mounted) {
      setState(() => _searchHistory = list);
    }
  }

  Future<void> _saveSearchQuery(String raw) async {
    final q = raw.trim();
    if (q.length < 2) return;
    final lower = q.toLowerCase();
    final updated = [
      q,
      ..._searchHistory.where((e) => e.trim().toLowerCase() != lower),
    ].take(_maxHistoryItems).toList();
    if (mounted) {
      setState(() => _searchHistory = updated);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_historyPrefsKey, updated);
  }

  Future<void> _removeHistoryItem(String query) async {
    final lower = query.trim().toLowerCase();
    final updated = _searchHistory
        .where((e) => e.trim().toLowerCase() != lower)
        .toList();
    if (mounted) {
      setState(() => _searchHistory = updated);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_historyPrefsKey, updated);
  }

  Future<void> _clearSearchHistory() async {
    if (mounted) {
      setState(() => _searchHistory = []);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyPrefsKey);
  }

  void _onScroll() {
    if (!_isImagesOnly ||
        !_scrollController.hasClients ||
        _loadingDiagrams ||
        _loadingMoreDiagrams ||
        !_hasMoreDiagrams) {
      return;
    }
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 280) {
      _loadMoreDiagrams();
    }
  }

  ContentType? get _selectedType {
    switch (_filterIndex) {
      case 1:
        return ContentType.research;
      case 2:
        return ContentType.article;
      case 3:
        return ContentType.book;
      case 4:
        return ContentType.video;
      default:
        return null;
    }
  }

  bool get _isImagesOnly => _filterIndex == 5;

  Future<void> _runLocalSearch(String query) async {
    if (_isImagesOnly) {
      if (mounted && _localResults.isNotEmpty) {
        setState(() => _localResults = []);
      }
      return;
    }
    final local = await DatabaseService.instance.searchLocalItems(
      query,
      filterType: _selectedType,
    );
    if (!mounted) return;
    setState(() => _localResults = local);
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    _runLocalSearch(query);
    if (query.trim().length < 2) {
      setState(() {
        _liveResults = [];
        _loadingLive = false;
        _errorMsg = null;
      });
      if (_isImagesOnly) {
        _runDiagramSearch(query);
      } else {
        setState(() {
          _diagramResults = [];
          _loadingDiagrams = false;
        });
      }
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (!_isImagesOnly) {
        _runLiveSearch(query);
      }
      if (_filterIndex == 0 || _isImagesOnly) {
        _runDiagramSearch(query);
      } else {
        setState(() {
          _diagramResults = [];
          _loadingDiagrams = false;
        });
      }
    });
  }

  Future<void> _runDiagramSearch(String query) async {
    final isArabic = context.read<AppState>().isArabic;
    final clean = query.trim();
    if (mounted) {
      setState(() {
        _loadingDiagrams = true;
        _diagramPage = 1;
        _hasMoreDiagrams = true;
      });
    }
    try {
      List<DiagramItem> results;
      if (clean.isEmpty && _isImagesOnly) {
        final series = await DiagramService.instance.fetchDiagramSeries(
          isArabic: isArabic,
        );
        results = series.expand((s) => s.items).toList();
      } else {
        results = await DiagramService.instance.searchDiagrams(
          clean,
          isArabic: isArabic,
          page: 1,
        );
      }
      if (!mounted) return;
      setState(() {
        _diagramResults = DiagramService.instance.filterValidItems(results);
        _loadingDiagrams = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingDiagrams = false);
    }
  }

  Future<void> _loadMoreDiagrams() async {
    if (_loadingMoreDiagrams || !_hasMoreDiagrams) return;
    final isArabic = context.read<AppState>().isArabic;
    final clean = _controller.text.trim();
    setState(() => _loadingMoreDiagrams = true);
    final nextPage = _diagramPage + 1;
    try {
      List<DiagramItem> more;
      if (clean.isEmpty) {
        final series = await DiagramService.instance.fetchMoreSeries(
          isArabic: isArabic,
          page: nextPage,
        );
        more = series.expand((s) => s.items).toList();
      } else {
        more = await DiagramService.instance.searchDiagrams(
          clean,
          isArabic: isArabic,
          page: nextPage,
        );
      }
      if (!mounted) return;
      final existingIds = _diagramResults.map((e) => e.id).toSet();
      final fresh = DiagramService.instance
          .filterValidItems(more)
          .where((e) => !existingIds.contains(e.id))
          .toList();
      setState(() {
        _diagramPage = nextPage;
        _diagramResults = [..._diagramResults, ...fresh];
        _hasMoreDiagrams = fresh.isNotEmpty;
        _loadingMoreDiagrams = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMoreDiagrams = false);
    }
  }

  Future<void> _runLiveSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isNotEmpty) {
      _saveSearchQuery(trimmed);
    }
    if (_isImagesOnly) {
      await _runDiagramSearch(query);
      return;
    }
    final appState = context.read<AppState>();
    setState(() {
      _loadingLive = true;
      _errorMsg = null;
    });
    try {
      final live = await _liveFeed.searchLive(
        query: query,
        isArabic: appState.isArabic,
        filterType: _selectedType,
      );
      if (!mounted) return;
      if (live.isNotEmpty) {
        appState.reportOffline(false);
      } else if (_liveFeed.lastFetchHadNetworkError) {
        appState.reportOffline(true);
      }
      final seenIds = <String>{};
      final seenUrls = <String>{};
      final deduped = <ContentItem>[];
      for (final item in live) {
        final normUrl = item.url.trim().toLowerCase();
        if (seenIds.contains(item.id) ||
            (normUrl.isNotEmpty && seenUrls.contains(normUrl))) {
          continue;
        }
        seenIds.add(item.id);
        if (normUrl.isNotEmpty) seenUrls.add(normUrl);
        deduped.add(item);
      }
      setState(() {
        _liveResults = deduped;
        _loadingLive = false;
      });
    } catch (e) {
      if (!mounted) return;
      appState.reportOffline(true);
      setState(() {
        _loadingLive = false;
        _errorMsg = e.toString();
      });
    }
  }

  void _openDiagramAt(int index) {
    final valid = DiagramService.instance.filterValidItems(_diagramResults);
    if (valid.isEmpty) return;
    final clamped = index.clamp(0, valid.length - 1);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DiagramsViewerScreen(
          seriesList: [
            DiagramSeries(
              id: 'search-diagrams',
              topicTitle: valid[clamped].topicTitle,
              publisherName: valid[clamped].sourceName,
              publisherAvatarUrl: valid[clamped].sourceAvatarUrl,
              items: valid,
            ),
          ],
          initialSeriesIndex: 0,
          initialItemIndex: clamped,
        ),
      ),
    );
  }

  void _openItem(ContentItem item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => item.type.isYouTube
            ? VideoPlayerScreen(item: item)
            : ReaderScreen(item: item),
      ),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;
    final filters = [
      s.all,
      s.research,
      s.articles,
      s.books,
      s.videos,
      s.imagesTitle,
    ];
    final validDiagrams = DiagramService.instance.filterValidItems(_diagramResults);
    final totalResults = _localResults.length + _liveResults.length;
    final midResultIndex = totalResults >= 2 ? totalResults ~/ 2 : -1;

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: s.searchHint,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
          onChanged: _onQueryChanged,
          onSubmitted: _runLiveSearch,
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _controller.clear();
                _onQueryChanged('');
              },
            ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: List.generate(filters.length, (i) {
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(filters[i]),
                    selected: _filterIndex == i,
                    onSelected: (_) {
                      setState(() => _filterIndex = i);
                      if (_isImagesOnly) {
                        _runDiagramSearch(_controller.text);
                      } else {
                        _runLocalSearch(_controller.text);
                        if (_controller.text.trim().length >= 2) {
                          _runLiveSearch(_controller.text);
                          if (i == 0) {
                            _runDiagramSearch(_controller.text);
                          } else {
                            setState(() => _diagramResults = []);
                          }
                        }
                      }
                    },
                  ),
                );
              }),
            ),
          ),
          if (_controller.text.trim().isEmpty && _searchHistory.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.history_rounded,
                          size: 16, color: cs.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Text(
                        appState.isArabic ? 'سجل البحث' : 'Search History',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: cs.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: _clearSearchHistory,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: Text(
                          appState.isArabic
                              ? 'مسح سجل البحث'
                              : 'Clear history',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: _searchHistory.map((q) {
                      return InputChip(
                        label: Text(q, style: const TextStyle(fontSize: 12.5)),
                        onPressed: () {
                          _controller.text = q;
                          _controller.selection = TextSelection.fromPosition(
                            TextPosition(offset: q.length),
                          );
                          _runLocalSearch(q);
                          _runLiveSearch(q);
                          if (_filterIndex == 0 || _isImagesOnly) {
                            _runDiagramSearch(q);
                          }
                        },
                        onDeleted: () => _removeHistoryItem(q),
                        visualDensity: VisualDensity.compact,
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              controller: _scrollController,
              children: [
                if (_filterIndex == 0 && validDiagrams.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Row(
                      children: [
                        Icon(
                          Icons.collections_outlined,
                          size: 16,
                          color: cs.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          s.imagesTitle,
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: cs.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 132,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      itemCount: validDiagrams.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, i) {
                        final item = validDiagrams[i];
                        return InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _openDiagramAt(i),
                          child: Container(
                            width: 152,
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest
                                  .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: cs.outline.withValues(alpha: 0.35),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: Container(
                                    color: Colors.white,
                                    child: Image.network(
                                      item.thumbnailUrl ?? item.imageUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) {
                                        DiagramService.instance
                                            .markDiagramFailed(item);
                                        WidgetsBinding.instance
                                            .addPostFrameCallback((_) {
                                          if (mounted) setState(() {});
                                        });
                                        return const SizedBox.shrink();
                                      },
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  child: Directionality(
                                    textDirection:
                                        detectTextDirection(item.title),
                                    child: Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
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
                if (_isImagesOnly) ...[
                  if (_loadingDiagrams)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  for (var i = 0; i < validDiagrams.length; i++)
                    Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _openDiagramAt(i),
                        child: Row(
                          children: [
                            Container(
                              width: 108,
                              height: 92,
                              color: Colors.white,
                              child: Image.network(
                                validDiagrams[i].thumbnailUrl ??
                                    validDiagrams[i].imageUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) {
                                  DiagramService.instance
                                      .markDiagramFailed(validDiagrams[i]);
                                  WidgetsBinding.instance
                                      .addPostFrameCallback((_) {
                                    if (mounted) setState(() {});
                                  });
                                  return const SizedBox.shrink();
                                },
                              ),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Directionality(
                                      textDirection: detectTextDirection(
                                        validDiagrams[i].title,
                                      ),
                                      child: Text(
                                        validDiagrams[i].title,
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
                                    const SizedBox(height: 4),
                                    Text(
                                      '${validDiagrams[i].sourceName} · ${validDiagrams[i].licenseName}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: cs.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_loadingMoreDiagrams)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (!_loadingDiagrams && validDiagrams.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        s.noResults,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ),
                ] else ...[
                  if (_localResults.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        s.localResults,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                      ),
                    ),
                    for (var i = 0; i < _localResults.length; i++) ...[
                      if (i == midResultIndex)
                        LavexaAdSlot(
                          key: const ValueKey('search-ad-mid'),
                          placement: LavexaAdPlacement.searchInline,
                          isArabic: appState.isArabic,
                        ),
                      FeedCard(
                        item: _localResults[i],
                        onTap: () => _openItem(_localResults[i]),
                      ),
                    ],
                  ],
                  if (_loadingLive)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (_errorMsg != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        _errorMsg!,
                        style: TextStyle(color: cs.error),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (_liveResults.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text(
                        s.liveResults,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                      ),
                    ),
                    for (var i = 0; i < _liveResults.length; i++) ...[
                      if (_localResults.length + i == midResultIndex)
                        LavexaAdSlot(
                          key: const ValueKey('search-ad-mid'),
                          placement: LavexaAdPlacement.searchInline,
                          isArabic: appState.isArabic,
                        ),
                      FeedCard(
                        item: _liveResults[i],
                        onTap: () => _openItem(_liveResults[i]),
                      ),
                    ],
                  ],
                  if (totalResults >= 1)
                    LavexaAdSlot(
                      key: const ValueKey('search-ad-end'),
                      placement: LavexaAdPlacement.searchInline,
                      isArabic: appState.isArabic,
                    ),
                  if (!_loadingLive &&
                      _localResults.isEmpty &&
                      _liveResults.isEmpty &&
                      validDiagrams.isEmpty &&
                      _controller.text.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        s.noResults,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: cs.onSurfaceVariant),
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
