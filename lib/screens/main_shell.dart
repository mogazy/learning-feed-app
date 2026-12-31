import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../ads/lavexa_ads_config.dart';
import '../l10n/app_strings.dart';
import '../models/content_item.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/text_direction_helper.dart';
import '../widgets/diagrams_strip.dart';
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
  final GlobalKey<_HomeFeedViewState> _homeFeedKey =
      GlobalKey<_HomeFeedViewState>();
  late final List<Widget> _pages = [
    _HomeFeedView(key: _homeFeedKey),
    const CategoriesScreen(),
    const MySpaceScreen(),
  ];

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
    final shellState = context.select<
        AppState,
        ({
          bool isArabic,
          AppThemeMode themeMode,
          bool isOffline,
          int currentTabIndex,
        })>(
      (s) => (
        isArabic: s.isArabic,
        themeMode: s.themeMode,
        isOffline: s.isOffline,
        currentTabIndex: s.currentTabIndex,
      ),
    );
    final s = AppStrings(shellState.isArabic);
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
              shellState.themeMode == AppThemeMode.dark
                  ? Icons.dark_mode_outlined
                  : shellState.themeMode == AppThemeMode.sepia
                      ? Icons.menu_book_outlined
                      : Icons.light_mode_outlined,
            ),
            tooltip: s.theme,
            onPressed: () => context.read<AppState>().cycleTheme(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            child: shellState.isOffline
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
                          onTap: () => context
                              .read<AppState>()
                              .fetchLiveFeed(refresh: true),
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
              index: shellState.currentTabIndex,
              children: _pages,
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: cs.outlineVariant.withValues(alpha: 0.5),
              width: 1,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: shellState.currentTabIndex,
          onDestinationSelected: (index) {
            if (index == 0 && shellState.currentTabIndex == 0) {
              _homeFeedKey.currentState?.scrollToTopAndRefresh();
              return;
            }
            context.read<AppState>().setTabIndex(index);
          },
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
      ),
    );
  }
}

class _HomeFeedView extends StatefulWidget {
  const _HomeFeedView({super.key});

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = context.read<AppState>();
      if (state.diagramSeries.isEmpty && !state.diagramsLoading) {
        state.loadDiagrams();
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 250) {
      final state = context.read<AppState>();
      if (!state.loadingMore && !state.feedLoading) {
        state.fetchLiveFeed(loadMore: true);
      }
    }
  }

  Future<void> scrollToTopAndRefresh() async {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
    final state = context.read<AppState>();
    if (!state.feedLoading && !state.loadingMore) {
      await state.fetchLiveFeed(refresh: true);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  String _extractEnglishTopic(ContentItem wiki, String rawLines) {
    if (wiki.id.startsWith('wiki-en-')) return wiki.title.trim();
    for (final kw in wiki.keywords) {
      final clean = kw.trim();
      if (clean.isNotEmpty && RegExp(r'[A-Za-z]').hasMatch(clean)) {
        return clean;
      }
    }
    final match = RegExp(
      r'\((?:بالإنجليزية:\s*)?([A-Za-z][A-Za-z0-9\s\-]+)\)',
    ).firstMatch(rawLines);
    if (match != null) {
      final extracted = match.group(1)?.trim();
      if (extracted != null && extracted.isNotEmpty) return extracted;
    }
    return wiki.title.trim();
  }

  _GoldenCardData? _getOrBuildGolden(
    List<ContentItem> wikiItems,
    int slot, {
    required bool isArabic,
  }) {
    if (wikiItems.isEmpty) return null;
    final wiki = wikiItems[slot % wikiItems.length];
    final cacheKey = '${wiki.id}::${isArabic ? 'ar' : 'en'}';
    if (_goldenCache.containsKey(cacheKey)) {
      return _goldenCache[cacheKey];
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

    // Extract 1-2 complete sentences (never cut off mid-sentence)
    final sentences = rawLines
        .split(RegExp(r'(?<=[.!?؟])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (sentences.isEmpty) return null;
    final firstSentence = sentences.first;
    final definition = (firstSentence.length > 180 || sentences.length == 1)
        ? firstSentence
        : '$firstSentence ${sentences[1]}';

    final englishTopic = _extractEnglishTopic(wiki, rawLines);
    final seenLower = <String>{englishTopic.toLowerCase()};
    final chips = <String>[englishTopic];
    for (final candidate in [
      ...wiki.keywords,
      ...wiki.title
          .split(RegExp(r'[\s،,:()\-]+'))
          .where((w) => w.trim().length >= 3)
          .take(4),
    ]) {
      final clean = candidate.trim();
      if (clean.isEmpty) continue;
      if (seenLower.add(clean.toLowerCase())) {
        chips.add(clean);
      }
      if (chips.length >= 6) break;
    }

    final data = _GoldenCardData(
      title: isArabic ? 'تعرّف على ${wiki.title}' : 'Learn about ${wiki.title}',
      definition: definition,
      keywords: chips,
    );
    if (_goldenCache.length >= 60) {
      _goldenCache.clear();
    }
    _goldenCache[cacheKey] = data;
    return data;
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final feed = appState.recommendedFeed;
    final diagramSeries = appState.diagramSeries;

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
        onRefresh: () async {
          await Future.wait([
            appState.fetchLiveFeed(refresh: true),
            appState.loadDiagrams(forceRefresh: true),
          ]);
        },
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            if (diagramSeries.isNotEmpty)
              DiagramsStrip(
                seriesList: diagramSeries,
                offset: 0,
              ),
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  const SizedBox(height: 48),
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
            ),
          ],
        ),
      );
    }

    final allWikiItems = feed
        .where((i) =>
            i.id.startsWith('wiki-') &&
            i.contentText != null &&
            i.contentText!.trim().isNotEmpty)
        .toList();
    final langPrefix = appState.isArabic ? 'wiki-ar-' : 'wiki-en-';
    final langWikiItems =
        allWikiItems.where((i) => i.id.startsWith(langPrefix)).toList();
    final wikiItems = langWikiItems.isNotEmpty ? langWikiItems : allWikiItems;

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
      onRefresh: () async {
        await Future.wait([
          appState.fetchLiveFeed(refresh: true),
          appState.loadDiagrams(forceRefresh: true),
        ]);
      },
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
              ? _getOrBuildGolden(
                  wikiItems,
                  index ~/ 7,
                  isArabic: appState.isArabic,
                )
              : null;
          final showDiagramsStrip =
              index > 0 && index % 10 == 0 && diagramSeries.isNotEmpty;
          final showAd =
              index > 0 && index % LavexaAdsConfig.feedAdInterval == 0;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (index == 0 && diagramSeries.isNotEmpty)
                DiagramsStrip(
                  seriesList: diagramSeries,
                  offset: 0,
                ),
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
              if (showDiagramsStrip)
                DiagramsStrip(
                  seriesList: diagramSeries,
                  offset: index ~/ 10,
                ),
              if (showAd)
                LavexaAdSlot(
                  key: ValueKey('feed-ad-$index'),
                  placement: LavexaAdPlacement.feedInline,
                  isArabic: appState.isArabic,
                ),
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
    final gradientColors = isDark
        ? const [Color(0xFF3A2F13), Color(0xFF2B220E)]
        : const [Color(0xFFFDF3CE), Color(0xFFF5E19E)];
    final borderColor =
        (isDark ? const Color(0xFFE0B84C) : const Color(0xFFC59624))
            .withValues(alpha: isDark ? 0.62 : 0.72);
    final accentColor =
        isDark ? const Color(0xFFF3CF62) : const Color(0xFF7A5608);
    final titleDir = detectTextDirection(data.title);
    final bodyDir = detectTextDirection(data.definition);

    // Static card body — only keyword chips are tappable
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: 1.3),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFC59624).withValues(alpha: isDark ? 0.14 : 0.16),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_rounded, size: 22, color: accentColor),
              const SizedBox(width: 10),
              Expanded(
                child: Directionality(
                  textDirection: titleDir,
                  child: Text(
                    data.title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                          height: 1.3,
                        ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Directionality(
            textDirection: bodyDir,
            child: Text(
              data.definition,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontSize: 15.5,
                    height: 1.62,
                    color: isDark
                        ? const Color(0xFFF6EFE0)
                        : const Color(0xFF3E3114),
                  ),
            ),
          ),
          if (data.keywords.isNotEmpty) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: data.keywords.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final kw = data.keywords[idx];
                  final isFirstTopic = idx == 0;
                  return ActionChip(
                    label: Text(
                      kw,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            isFirstTopic ? FontWeight.w800 : FontWeight.w600,
                        color: isFirstTopic
                            ? (isDark ? const Color(0xFF2B220E) : Colors.white)
                            : accentColor,
                      ),
                    ),
                    backgroundColor: isFirstTopic
                        ? accentColor
                        : accentColor.withValues(alpha: 0.12),
                    side: BorderSide(
                      color: accentColor.withValues(
                        alpha: isFirstTopic ? 0.9 : 0.34,
                      ),
                    ),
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
