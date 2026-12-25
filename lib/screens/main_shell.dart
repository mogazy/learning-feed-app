import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/content_item.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/text_direction_helper.dart';
import '../widgets/feed_card.dart';
import 'categories_screen.dart';
import 'my_space_screen.dart';
import 'reader_screen.dart';
import 'search_screen.dart';
import 'video_player_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<AppState>().checkConnectivity();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final pages = [
      const _HomeFeedView(),
      const CategoriesScreen(),
      const MySpaceScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 16,
        title: Align(
          alignment: AlignmentDirectional.centerStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 30, maxWidth: 164),
            child: Image.asset(
              'assets/images/app_wordmark.png',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              color: isDark ? const Color(0xFFEDE9FE) : null,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_outlined),
            tooltip: s.search,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SearchScreen()),
              );
            },
          ),
          IconButton(
            icon: Icon(
              appState.themeMode == AppThemeMode.dark
                  ? Icons.dark_mode_outlined
                  : appState.themeMode == AppThemeMode.sepia
                      ? Icons.menu_book_outlined
                      : Icons.light_mode_outlined,
            ),
            tooltip: s.theme,
            onPressed: () => appState.cycleTheme(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            child: appState.isOffline
                ? Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.92),
                    child: Row(
                      children: [
                        Icon(
                          Icons.wifi_off_rounded,
                          size: 15,
                          color: cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.noInternet,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: cs.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                        InkWell(
                          onTap: () => appState.fetchLiveFeed(refresh: true),
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            child: Text(
                              s.retry,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: cs.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Expanded(
            child: IndexedStack(
              index: appState.currentTabIndex,
              children: pages,
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: appState.currentTabIndex,
        onDestinationSelected: appState.setTabIndex,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: s.home,
          ),
          NavigationDestination(
            icon: const Icon(Icons.explore_outlined),
            selectedIcon: const Icon(Icons.explore_rounded),
            label: s.categories,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline_rounded),
            selectedIcon: const Icon(Icons.person_rounded),
            label: s.mySpace,
          ),
        ],
      ),
    );
  }
}

class _HomeFeedView extends StatefulWidget {
  const _HomeFeedView();

  @override
  State<_HomeFeedView> createState() => _HomeFeedViewState();
}

class _GoldenCardData {
  final String title;
  final String definition;
  final List<String> keywords;

  const _GoldenCardData({
    required this.title,
    required this.definition,
    required this.keywords,
  });
}

class _HomeFeedViewState extends State<_HomeFeedView> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, _GoldenCardData> _goldenCache = {};

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 250) {
      context.read<AppState>().fetchLiveFeed(loadMore: true);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  _GoldenCardData? _getOrBuildGolden(List<ContentItem> wikiItems, int slot) {
    if (wikiItems.isEmpty) return null;
    final wiki = wikiItems[slot % wikiItems.length];
    if (_goldenCache.containsKey(wiki.id)) {
      return _goldenCache[wiki.id];
    }

    final rawLines = (wiki.contentText ?? '')
        .split('\n')
        .map((l) => l.trim())
        .where((l) =>
            l.isNotEmpty &&
            !l.startsWith('#') &&
            !l.startsWith('http') &&
            l != wiki.title.trim())
        .join(' ');
    if (rawLines.isEmpty) return null;

    // Extract first 1-2 sentences
    final sentences = rawLines.split(RegExp(r'(?<=[.!?؟])\s+'));
    final definition = sentences.take(2).join(' ').trim();
    if (definition.isEmpty) return null;

    final chips = <String>{
      ...wiki.keywords.where((k) => k.trim().isNotEmpty),
      ...wiki.title
          .split(RegExp(r'[\s،,:()\-]+'))
          .where((w) => w.trim().length >= 3)
          .take(4),
    }.take(6).toList();

    final data = _GoldenCardData(
      title: 'تعرّف على ${wiki.title}',
      definition: definition,
      keywords: chips,
    );
    _goldenCache[wiki.id] = data;
    return data;
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final feed = appState.recommendedFeed;

    if (appState.feedLoading && feed.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 14),
            Text(
              s.loadingFeed,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      );
    }

    if (feed.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => appState.fetchLiveFeed(refresh: true),
        child: ListView(
          padding: const EdgeInsets.all(32),
          children: [
            const SizedBox(height: 80),
            Icon(
              Icons.auto_stories_outlined,
              size: 56,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              s.emptyFeed,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ),
      );
    }

    final wikiItems = feed
        .where((i) =>
            i.id.startsWith('wiki-') &&
            i.contentText != null &&
            i.contentText!.trim().isNotEmpty)
        .toList();

    final suggestionTerms = <String>{
      ...appState.keywords.where((k) => !k.muted).map((k) => k.term),
      if (appState.isArabic) ...[
        'الذكاء الاصطناعي',
        'الفيزياء الكمومية',
        'علم الأعصاب',
        'تاريخ العلوم',
        'الطب الحديث',
      ] else ...[
        'Artificial Intelligence',
        'Quantum Physics',
        'Neuroscience',
        'History of Science',
        'Modern Medicine',
      ],
    }.take(10).toList();

    return RefreshIndicator(
      onRefresh: () => appState.fetchLiveFeed(refresh: true),
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: feed.length + 1,
        itemBuilder: (context, index) {
          if (index == feed.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              child: appState.loadingMore
                  ? const Center(child: CircularProgressIndicator())
                  : OutlinedButton(
                      onPressed: () => appState.fetchLiveFeed(loadMore: true),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(s.loadMore),
                    ),
            );
          }

          final item = feed[index];
          final showCarousel = index > 0 && index % 4 == 0;
          final showGolden =
              index > 0 && index % 7 == 0 && wikiItems.isNotEmpty;
          final goldenData = showGolden
              ? _getOrBuildGolden(wikiItems, index ~/ 7)
              : null;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
              if (showCarousel && suggestionTerms.isNotEmpty)
                _HorizontalTopicStrip(
                  title: s.exploreMoreTopics,
                  terms: suggestionTerms,
                  offset: index,
                ),
              if (goldenData != null) _GoldenLearnCard(data: goldenData),
            ],
          );
        },
      ),
    );
  }
}

class _HorizontalTopicStrip extends StatelessWidget {
  final String title;
  final List<String> terms;
  final int offset;

  const _HorizontalTopicStrip({
    required this.title,
    required this.terms,
    required this.offset,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rotated = [
      ...terms.skip(offset % terms.length),
      ...terms.take(offset % terms.length),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_outlined, size: 15, color: cs.primary),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: cs.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              itemCount: rotated.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final term = rotated[i];
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => SearchScreen(initialQuery: term),
                      ),
                    );
                  },
                  child: Container(
                    width: 168,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: cs.outline.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Icon(
                          Icons.travel_explore_rounded,
                          size: 18,
                          color: cs.primary,
                        ),
                        Directionality(
                          textDirection: detectTextDirection(term),
                          child: Text(
                            term,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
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
      ),
    );
  }
}

class _GoldenLearnCard extends StatelessWidget {
  final _GoldenCardData data;

  const _GoldenLearnCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor =
        isDark ? const Color(0xFF2B2412) : const Color(0xFFFBF6E6);
    final borderColor =
        const Color(0xFFC5A03F).withValues(alpha: isDark ? 0.45 : 0.50);
    final accentColor =
        isDark ? const Color(0xFFE5C158) : const Color(0xFF8C6B14);
    final titleDir = detectTextDirection(data.title);
    final bodyDir = detectTextDirection(data.definition);

    // Static card body — only keyword chips are tappable
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline_rounded, size: 18, color: accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Directionality(
                  textDirection: titleDir,
                  child: Text(
                    data.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                        ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: bodyDir,
            child: Text(
              data.definition,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    height: 1.55,
                  ),
            ),
          ),
          if (data.keywords.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: data.keywords.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final kw = data.keywords[idx];
                  return ActionChip(
                    label: Text(
                      kw,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: accentColor,
                      ),
                    ),
                    backgroundColor: accentColor.withValues(alpha: 0.10),
                    side: BorderSide(color: accentColor.withValues(alpha: 0.28)),
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SearchScreen(initialQuery: kw),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
