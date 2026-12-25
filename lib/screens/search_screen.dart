import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/content_item.dart';
import '../services/database_service.dart';
import '../services/external_search_service.dart';
import '../state/app_state.dart';
import '../widgets/feed_card.dart';
import 'reader_screen.dart';
import 'video_player_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final ExternalSearchService _external = ExternalSearchService();

  int _filterIndex = 0; // 0: All, 1: Clips, 2: Research, 3: Articles
  List<ContentItem> _localResults = [];
  List<ContentItem> _externalResults = [];
  bool _loadingExternal = false;

  @override
  void initState() {
    super.initState();
    _runSearch('');
  }

  ContentType? get _selectedType {
    switch (_filterIndex) {
      case 1:
        return ContentType.video;
      case 2:
        return ContentType.research;
      case 3:
        return ContentType.article;
      default:
        return null;
    }
  }

  Future<void> _runSearch(String query) async {
    final local = await DatabaseService.instance.searchLocalItems(
      query,
      filterType: _selectedType,
    );
    if (!mounted) return;
    setState(() => _localResults = local);

    if (query.trim().length >= 3 &&
        (_filterIndex == 0 || _filterIndex == 2)) {
      setState(() => _loadingExternal = true);
      final ext = await _external.searchCrossRef(query);
      if (!mounted) return;
      setState(() {
        _externalResults = ext;
        _loadingExternal = false;
      });
    } else {
      setState(() => _externalResults = []);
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
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>().strings;
    final filters = [s.all, s.clips, s.research, s.articles];

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: s.searchHint,
            border: InputBorder.none,
          ),
          onChanged: _runSearch,
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _controller.clear();
                _runSearch('');
              },
            ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: List.generate(filters.length, (i) {
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: ChoiceChip(
                    label: Text(filters[i]),
                    selected: _filterIndex == i,
                    onSelected: (_) {
                      setState(() => _filterIndex = i);
                      _runSearch(_controller.text);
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
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  ..._localResults.map(
                    (item) => FeedCard(
                      item: item,
                      onTap: () => _openItem(item),
                    ),
                  ),
                ],
                if (_loadingExternal)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (_externalResults.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(
                      s.externalResults,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  ..._externalResults.map(
                    (item) => FeedCard(
                      item: item,
                      onTap: () => _openItem(item),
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
