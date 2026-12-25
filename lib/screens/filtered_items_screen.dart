import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/content_item.dart';
import '../state/app_state.dart';
import '../widgets/feed_card.dart';
import 'reader_screen.dart';
import 'video_player_screen.dart';

enum ItemCollectionType { saved, downloaded, liked, viewed }

class FilteredItemsScreen extends StatelessWidget {
  final ItemCollectionType collectionType;

  const FilteredItemsScreen({
    super.key,
    required this.collectionType,
  });

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;

    final (String title, List<ContentItem> items) = switch (collectionType) {
      ItemCollectionType.saved => (s.savedTitle, appState.savedItems),
      ItemCollectionType.downloaded =>
        (s.downloadsTitle, appState.downloadedItems),
      ItemCollectionType.liked => (s.likedTitle, appState.likedItems),
      ItemCollectionType.viewed => (s.viewedTitle, appState.viewedItems),
    };

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: items.isEmpty
          ? Center(
              child: Text(
                s.noResults,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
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
