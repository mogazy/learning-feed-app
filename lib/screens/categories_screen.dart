import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../ads/lavexa_ads_config.dart';
import '../models/content_item.dart';
import '../models/diagram_item.dart';
import '../services/diagram_service.dart';
import '../services/live_feed_service.dart';
import '../state/app_state.dart';
import '../utils/text_direction_helper.dart';
import '../widgets/feed_card.dart';
import 'diagrams_viewer_screen.dart';
import 'reader_screen.dart';
import 'video_player_screen.dart';

class _CategoryEntry {
  final String query;
  final String titleAr;
  final String titleEn;
  final String subtitleAr;
  final String subtitleEn;
  final IconData icon;
  final ContentType? filterType;
  final bool isDiagrams;

  const _CategoryEntry({
    required this.query,
    required this.titleAr,
    required this.titleEn,
    required this.subtitleAr,
    required this.subtitleEn,
    required this.icon,
    this.filterType,
    this.isDiagrams = false,
  });
}

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  static const List<_CategoryEntry> _contentTypes = [
    _CategoryEntry(
      query: 'Science Technology',
      titleAr: 'مقالات',
      titleEn: 'Articles',
      subtitleAr: 'مقالات معرفية وموسوعية مصورة',
      subtitleEn: 'Illustrated encyclopedic & educational articles',
      icon: Icons.article_outlined,
      filterType: ContentType.article,
    ),
    _CategoryEntry(
      query: 'Research Science',
      titleAr: 'أبحاث علمية',
      titleEn: 'Research Papers',
      subtitleAr: 'أوراق بحثية محكمة من OpenAlex و CrossRef',
      subtitleEn: 'Peer-reviewed papers from OpenAlex & CrossRef',
      icon: Icons.science_outlined,
      filterType: ContentType.research,
    ),
    _CategoryEntry(
      query: 'Documentary Lecture Science',
      titleAr: 'مقاطع يوتيوب',
      titleEn: 'YouTube Videos',
      subtitleAr: 'محاضرات ووثائقيات طويلة (بدون Shorts)',
      subtitleEn: 'Long-form lectures & documentaries (no Shorts)',
      icon: Icons.play_circle_outline_rounded,
      filterType: ContentType.video,
    ),
    _CategoryEntry(
      query: 'Science Philosophy History',
      titleAr: 'كتب و PDF',
      titleEn: 'Books & PDFs',
      subtitleAr: 'كتب مفتوحة المصدر ومستندات PDF',
      subtitleEn: 'Open books & downloadable PDFs',
      icon: Icons.menu_book_outlined,
      filterType: ContentType.book,
    ),
    _CategoryEntry(
      query: 'Science Diagrams',
      titleAr: 'الصور',
      titleEn: 'Images',
      subtitleAr: 'مخططات وصور علمية وتعليمية مرخصة',
      subtitleEn: 'Licensed educational & scientific diagrams',
      icon: Icons.collections_outlined,
      isDiagrams: true,
    ),
  ];

  static const List<_CategoryEntry> _topics = [
    _CategoryEntry(
      query: 'Science',
      titleAr: 'العلوم',
      titleEn: 'Science',
      subtitleAr: 'الفيزياء، الكيمياء، الأحياء، والفضاء',
      subtitleEn: 'Physics, chemistry, biology & space',
      icon: Icons.biotech_outlined,
    ),
    _CategoryEntry(
      query: 'History',
      titleAr: 'التاريخ',
      titleEn: 'History',
      subtitleAr: 'الحضارات، التاريخ الحديث، والآثار',
      subtitleEn: 'Civilizations, modern history & archaeology',
      icon: Icons.account_balance_outlined,
    ),
    _CategoryEntry(
      query: 'Medicine',
      titleAr: 'الطب والتحليلات',
      titleEn: 'Medicine & Diagnostics',
      subtitleAr: 'الأبحاث الطبية، الصحة، والتحاليل السريرية',
      subtitleEn: 'Medical research, health & clinical diagnostics',
      icon: Icons.medical_services_outlined,
    ),
    _CategoryEntry(
      query: 'Technology Programming',
      titleAr: 'التقنية والبرمجة',
      titleEn: 'Technology & Programming',
      subtitleAr: 'الذكاء الاصطناعي، هندسة البرمجيات، والأنظمة',
      subtitleEn: 'AI, software engineering & systems',
      icon: Icons.code_outlined,
    ),
    _CategoryEntry(
      query: 'Philosophy Literature',
      titleAr: 'الفلسفة والأدب',
      titleEn: 'Philosophy & Literature',
      subtitleAr: 'الفكر الفلسفي، المنطق، والأدب العالمي',
      subtitleEn: 'Philosophy, logic & world literature',
      icon: Icons.auto_stories_outlined,
    ),
    _CategoryEntry(
      query: 'Psychology',
      titleAr: 'علم النفس',
      titleEn: 'Psychology',
      subtitleAr: 'السلوك البشري، الإدراك، والصحة النفسية',
      subtitleEn: 'Human behavior, cognition & mental health',
      icon: Icons.psychology_outlined,
    ),
    _CategoryEntry(
      query: 'Geography',
      titleAr: 'الجغرافيا',
      titleEn: 'Geography',
      subtitleAr: 'علوم الأرض، المناخ، والجغرافيا البشرية',
      subtitleEn: 'Earth sciences, climate & human geography',
      icon: Icons.public_outlined,
    ),
    _CategoryEntry(
      query: 'Art Architecture',
      titleAr: 'الفنون',
      titleEn: 'Arts & Architecture',
      subtitleAr: 'الفنون البصرية، التصميم، والعمارة',
      subtitleEn: 'Visual arts, design & architecture',
      icon: Icons.palette_outlined,
    ),
    _CategoryEntry(
      query: 'Economics',
      titleAr: 'الاقتصاد',
      titleEn: 'Economics',
      subtitleAr: 'الاقتصاد الكلي، الأسواق، والسياسات العامة',
      subtitleEn: 'Macroeconomics, markets & public policy',
      icon: Icons.analytics_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            s.contentTypesSection,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: cs.primary,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
        ..._contentTypes.map(
          (entry) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CategoryTile(entry: entry),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            s.topicsSection,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: cs.primary,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
        ..._topics.map(
          (entry) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CategoryTile(entry: entry),
          ),
        ),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final _CategoryEntry entry;

  const _CategoryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final title = appState.isArabic ? entry.titleAr : entry.titleEn;
    final subtitle = appState.isArabic ? entry.subtitleAr : entry.subtitleEn;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          if (entry.isDiagrams) {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => _CategoryDiagramsScreen(title: title),
              ),
            );
            return;
          }
          // Use user's first active interest if available for content-type browsing
          final activeTerms = appState.keywords
              .where((k) => !k.muted)
              .map((k) => k.term)
              .toList();
          final query = (entry.filterType != null && activeTerms.isNotEmpty)
              ? activeTerms.first
              : entry.query;
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => _CategoryFeedScreen(
                title: title,
                query: query,
                filterType: entry.filterType,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(entry.icon, color: cs.primary, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: cs.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryFeedScreen extends StatefulWidget {
  final String title;
  final String query;
  final ContentType? filterType;

  const _CategoryFeedScreen({
    required this.title,
    required this.query,
    this.filterType,
  });

  @override
  State<_CategoryFeedScreen> createState() => _CategoryFeedScreenState();
}

class _CategoryFeedScreenState extends State<_CategoryFeedScreen> {
  final LiveFeedService _liveFeed = LiveFeedService();
  List<ContentItem> _items = [];
  bool _loading = true;
  bool _loadingMore = false;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _load(refresh: true);
  }

  Future<void> _load({bool refresh = false}) async {
    final appState = context.read<AppState>();
    if (refresh) {
      setState(() {
        _loading = true;
        _page = 1;
      });
    } else {
      setState(() {
        _loadingMore = true;
        _page += 1;
      });
    }
    final res = await _liveFeed.searchLive(
      query: widget.query,
      isArabic: appState.isArabic,
      filterType: widget.filterType,
      page: _page,
    );
    if (!mounted) return;
    if (res.isNotEmpty) {
      appState.reportOffline(false);
    } else if (_liveFeed.lastFetchHadNetworkError) {
      appState.reportOffline(true);
    }
    setState(() {
      if (refresh) {
        _items = res;
      } else {
        _items = [..._items, ...res];
      }
      _loading = false;
      _loadingMore = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>().strings;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(s.noResults, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => _load(refresh: true),
                          child: Text(s.retry),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _load(refresh: true),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _items.length + 1,
                    itemBuilder: (context, index) {
                      if (index == _items.length) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: _loadingMore
                              ? const Center(child: CircularProgressIndicator())
                              : OutlinedButton(
                                  onPressed: () => _load(refresh: false),
                                  child: Text(s.loadMore),
                                ),
                        );
                      }
                      final item = _items[index];
                      final showAd = index == 2 || (index > 2 && (index - 2) % 7 == 0);
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FeedCard(
                            item: item,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => item.type.isYouTube
                                      ? VideoPlayerScreen(item: item)
                                      : ReaderScreen(item: item),
                                ),
                              );
                            },
                          ),
                          if (showAd)
                            const LavexaAdSlot(
                              placement: LavexaAdPlacement.categoriesInline,
                            ),
                        ],
                      );
                    },
                  ),
                ),
    );
  }
}

class _CategoryDiagramsScreen extends StatefulWidget {
  final String title;

  const _CategoryDiagramsScreen({required this.title});

  @override
  State<_CategoryDiagramsScreen> createState() =>
      _CategoryDiagramsScreenState();
}

class _CategoryDiagramsScreenState extends State<_CategoryDiagramsScreen> {
  final ScrollController _scrollController = ScrollController();
  List<DiagramSeries> _series = [];
  bool _loading = true;
  bool _loadingMore = false;
  int _page = 1;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load(refresh: true);
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _loading || _loadingMore) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      _load(refresh: false);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load({required bool refresh}) async {
    final isArabic = context.read<AppState>().isArabic;
    if (refresh) {
      setState(() {
        _loading = true;
        _page = 1;
      });
      final data = await DiagramService.instance.fetchDiagramSeries(
        isArabic: isArabic,
        forceRefresh: true,
      );
      if (!mounted) return;
      setState(() {
        _series = data;
        _loading = false;
      });
    } else {
      if (_loadingMore) return;
      setState(() => _loadingMore = true);
      final more = await DiagramService.instance.fetchMoreSeries(
        isArabic: isArabic,
        page: _page++,
      );
      if (!mounted) return;
      final existingIds = _series.map((s) => s.id).toSet();
      setState(() {
        _series = [..._series, ...more.where((s) => !existingIds.contains(s.id))];
        _loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>().strings;
    final cs = Theme.of(context).colorScheme;
    final entries = <({int seriesIdx, int itemIdx, DiagramItem item})>[];
    for (var si = 0; si < _series.length; si++) {
      final valid = DiagramService.instance.filterValidItems(_series[si].items);
      for (var ii = 0; ii < valid.length; ii++) {
        entries.add((seriesIdx: si, itemIdx: ii, item: valid[ii]));
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : entries.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(s.noResults),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => _load(refresh: true),
                        child: Text(s.retry),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _load(refresh: true),
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: entries.length + 1,
                    itemBuilder: (context, index) {
                      if (index == entries.length) {
                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: _loadingMore
                              ? const Center(child: CircularProgressIndicator())
                              : OutlinedButton(
                                  onPressed: () => _load(refresh: false),
                                  child: Text(s.loadMore),
                                ),
                        );
                      }
                      final entry = entries[index];
                      final item = entry.item;
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => DiagramsViewerScreen(
                                  seriesList: _series,
                                  initialSeriesIndex: entry.seriesIdx,
                                  initialItemIndex: entry.itemIdx,
                                ),
                              ),
                            );
                          },
                          child: Row(
                            children: [
                              Container(
                                width: 108,
                                height: 92,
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
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Directionality(
                                        textDirection:
                                            detectTextDirection(item.title),
                                        child: Text(
                                          item.title,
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
                                        '${item.sourceName} · ${item.licenseName}',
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
                      );
                    },
                  ),
                ),
    );
  }
}
