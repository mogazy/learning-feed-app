import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/content_item.dart';
import '../services/live_feed_service.dart';
import '../state/app_state.dart';
import '../widgets/feed_card.dart';
import 'reader_screen.dart';
import 'video_player_screen.dart';

class _CategoryTopic {
  final String query;
  final String titleAr;
  final String titleEn;
  final String subtitleAr;
  final String subtitleEn;
  final IconData icon;

  const _CategoryTopic({
    required this.query,
    required this.titleAr,
    required this.titleEn,
    required this.subtitleAr,
    required this.subtitleEn,
    required this.icon,
  });
}

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  static const List<_CategoryTopic> _topics = [
    _CategoryTopic(
      query: 'Artificial Intelligence',
      titleAr: 'الذكاء الاصطناعي وتعلم الآلة',
      titleEn: 'Artificial Intelligence & ML',
      subtitleAr: 'نماذج اللغة، الشبكات العصبية، والأنظمة الذكية',
      subtitleEn: 'Language models, neural architectures & agents',
      icon: Icons.psychology_outlined,
    ),
    _CategoryTopic(
      query: 'Neuroscience',
      titleAr: 'علم الأعصاب والإدراك',
      titleEn: 'Neuroscience & Cognition',
      subtitleAr: 'الذاكرة، المرونة العصبية، وعمل الدماغ',
      subtitleEn: 'Memory consolidation, plasticity & brain science',
      icon: Icons.biotech_outlined,
    ),
    _CategoryTopic(
      query: 'Quantum Physics',
      titleAr: 'الفيزياء والعلوم الأساسية',
      titleEn: 'Physics & Fundamental Science',
      subtitleAr: 'الحوسبة الكمومية، الفيزياء الفلكية، والطاقة',
      subtitleEn: 'Quantum computing, astrophysics & matter',
      icon: Icons.science_outlined,
    ),
    _CategoryTopic(
      query: 'Software Architecture',
      titleAr: 'هندسة البرمجيات والأنظمة',
      titleEn: 'Software & Systems Engineering',
      subtitleAr: 'تصميم الأنظمة الموزعة وهندسة التطبيقات',
      subtitleEn: 'Distributed systems, compilers & architecture',
      icon: Icons.code_outlined,
    ),
    _CategoryTopic(
      query: 'Philosophy of Science',
      titleAr: 'الفلسفة وتاريخ العلوم',
      titleEn: 'Philosophy & History of Science',
      subtitleAr: 'المنهج العلمي، المنطق، وتطور المعرفة',
      subtitleEn: 'Epistemology, logic & intellectual history',
      icon: Icons.menu_book_outlined,
    ),
    _CategoryTopic(
      query: 'Economics',
      titleAr: 'الاقتصاد والسياسات العامة',
      titleEn: 'Economics & Public Policy',
      subtitleAr: 'الاقتصاد الكلي، الأسواق، والتنمية المستدامة',
      subtitleEn: 'Macroeconomics, markets & global development',
      icon: Icons.analytics_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _topics.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final topic = _topics[index];
        final title = appState.isArabic ? topic.titleAr : topic.titleEn;
        final subtitle = appState.isArabic ? topic.subtitleAr : topic.subtitleEn;

        return Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => _CategoryFeedScreen(
                    title: title,
                    query: topic.query,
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
                    child: Icon(topic.icon, color: cs.primary, size: 22),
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
      },
    );
  }
}

class _CategoryFeedScreen extends StatefulWidget {
  final String title;
  final String query;

  const _CategoryFeedScreen({
    required this.title,
    required this.query,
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
    final isArabic = context.read<AppState>().isArabic;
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
      isArabic: isArabic,
      page: _page,
    );
    if (!mounted) return;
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
                  return FeedCard(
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
                  );
                },
              ),
            ),
    );
  }
}
