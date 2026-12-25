import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/feed_card.dart';
import 'categories_screen.dart';
import 'my_space_screen.dart';
import 'reader_screen.dart';
import 'search_screen.dart';
import 'video_player_screen.dart';

class MainShell extends StatelessWidget {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;

    final pages = [
      _HomeFeedView(),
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
            constraints: const BoxConstraints(maxHeight: 28, maxWidth: 160),
            child: Image.asset(
              'assets/images/app_wordmark.png',
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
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
                  ? Icons.dark_mode
                  : appState.themeMode == AppThemeMode.sepia
                      ? Icons.menu_book
                      : Icons.light_mode,
            ),
            tooltip: s.theme,
            onPressed: () => appState.cycleTheme(),
          ),
        ],
      ),
      body: IndexedStack(
        index: appState.currentTabIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: appState.currentTabIndex,
        onDestinationSelected: appState.setTabIndex,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: s.home,
          ),
          NavigationDestination(
            icon: const Icon(Icons.grid_view_outlined),
            selectedIcon: const Icon(Icons.grid_view_rounded),
            label: s.categories,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            selectedIcon: const Icon(Icons.person),
            label: s.mySpace,
          ),
        ],
      ),
    );
  }
}

class _HomeFeedView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final feed = appState.recommendedFeed;

    return RefreshIndicator(
      onRefresh: appState.refreshData,
      child: ListView.builder(
        itemCount: feed.length,
        itemBuilder: (context, index) {
          final item = feed[index];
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
    );
  }
}
