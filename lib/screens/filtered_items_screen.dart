import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/content_item.dart';
import '../models/diagram_item.dart';
import '../state/app_state.dart';
import '../utils/text_direction_helper.dart';
import '../widgets/feed_card.dart';
import 'diagrams_viewer_screen.dart';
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
    final cs = Theme.of(context).colorScheme;

    final (String title, List<ContentItem> items, List<DiagramItem> diagrams) =
        switch (collectionType) {
      ItemCollectionType.saved => (
          s.savedTitle,
          appState.savedItems,
          appState.savedDiagrams,
        ),
      ItemCollectionType.downloaded => (
          s.downloadsTitle,
          appState.downloadedItems,
          appState.downloadedDiagrams,
        ),
      ItemCollectionType.liked => (
          s.likedTitle,
          appState.likedItems,
          appState.likedDiagrams,
        ),
      ItemCollectionType.viewed => (
          s.viewedTitle,
          appState.viewedItems,
          const <DiagramItem>[],
        ),
    };

    final isEmpty = items.isEmpty && diagrams.isEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: isEmpty
          ? Center(
              child: Text(
                s.noResults,
                style: TextStyle(
                  color: cs.onSurfaceVariant,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                if (diagrams.isNotEmpty) ...[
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
                  for (var i = 0; i < diagrams.length; i++)
                    _SavedDiagramCard(
                      item: diagrams[i],
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => DiagramsViewerScreen(
                              seriesList: [
                                DiagramSeries(
                                  id: 'collection-${collectionType.name}',
                                  topicTitle: title,
                                  publisherName: diagrams[i].sourceName,
                                  publisherAvatarUrl:
                                      diagrams[i].sourceAvatarUrl,
                                  items: diagrams,
                                ),
                              ],
                              initialSeriesIndex: 0,
                              initialItemIndex: i,
                            ),
                          ),
                        );
                      },
                    ),
                  if (items.isNotEmpty) const Divider(height: 20),
                ],
                for (final item in items)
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
              ],
            ),
    );
  }
}

class _SavedDiagramCard extends StatelessWidget {
  final DiagramItem item;
  final VoidCallback onTap;

  const _SavedDiagramCard({
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 108,
              height: 92,
              color: Colors.white,
              child: Image.network(
                item.thumbnailUrl ?? item.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Center(
                  child: Icon(
                    Icons.image_outlined,
                    color: cs.onSurfaceVariant,
                    size: 26,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Directionality(
                      textDirection: detectTextDirection(item.title),
                      child: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.sourceName} · ${item.licenseName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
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
  }
}
