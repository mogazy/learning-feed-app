import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../ads/lavexa_ads_config.dart';
import '../models/content_item.dart';
import '../services/database_service.dart';
import '../services/live_feed_service.dart';
import '../state/app_state.dart';
import '../widgets/feed_card.dart';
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
  final LiveFeedService _liveFeed = LiveFeedService();

  int _filterIndex = 0; // 0: All, 1: Research, 2: Articles, 3: Books, 4: Videos
  List<ContentItem> _localResults = [];
  List<ContentItem> _liveResults = [];
  bool _loadingLive = false;
  String? _errorMsg;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialQuery?.trim() ?? '';
    if (initial.isNotEmpty) {
      _controller.text = initial;
      _runLocalSearch(initial);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runLiveSearch(initial);
      });
    } else {
      _runLocalSearch('');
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

  Future<void> _runLocalSearch(String query) async {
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
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () {
      _runLiveSearch(query);
    });
  }

  Future<void> _runLiveSearch(String query) async {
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
      setState(() {
        _liveResults = live;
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
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;
    final filters = [s.all, s.research, s.articles, s.books, s.videos];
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
                      _runLocalSearch(_controller.text);
                      if (_controller.text.trim().length >= 2) {
                        _runLiveSearch(_controller.text);
                      }
                    },
                  ),
                );
              }),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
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
            ),
          ),
        ],
      ),
    );
  }
}
