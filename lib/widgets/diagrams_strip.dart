import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/diagram_item.dart';
import '../screens/diagrams_viewer_screen.dart';
import '../state/app_state.dart';
import '../utils/text_direction_helper.dart';

class DiagramsStrip extends StatelessWidget {
  final List<DiagramSeries> seriesList;
  final int offset;

  const DiagramsStrip({
    super.key,
    required this.seriesList,
    this.offset = 0,
  });

  @override
  Widget build(BuildContext context) {
    if (seriesList.isEmpty) return const SizedBox.shrink();

    final s = context.watch<AppState>().strings;
    final cs = Theme.of(context).colorScheme;

    // Flatten a compact preview list rotating by offset so intermittent feed
    // placements highlight fresh topics/diagrams without repeating the exact same order.
    final entries = <({int seriesIdx, int itemIdx, DiagramItem item})>[];
    for (int si = 0; si < seriesList.length; si++) {
      final rotatedSi = (si + offset) % seriesList.length;
      final series = seriesList[rotatedSi];
      for (int ii = 0; ii < series.items.length && ii < 2; ii++) {
        entries.add((
          seriesIdx: rotatedSi,
          itemIdx: ii,
          item: series.items[ii],
        ));
      }
    }

    if (entries.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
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
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: cs.onSurface,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const Spacer(),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => DiagramsViewerScreen(
                          seriesList: seriesList,
                          initialSeriesIndex: offset % seriesList.length,
                        ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Text(
                      s.viewAllImages,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: cs.primary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 146,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final entry = entries[i];
                final item = entry.item;
                final previewUrl = item.thumbnailUrl ?? item.imageUrl;

                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => DiagramsViewerScreen(
                          seriesList: seriesList,
                          initialSeriesIndex: entry.seriesIdx,
                          initialItemIndex: entry.itemIdx,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    width: 164,
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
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
                              previewUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) {
                                WidgetsBinding.instance
                                    .addPostFrameCallback((_) {
                                  if (context.mounted) {
                                    context
                                        .read<AppState>()
                                        .notifyDiagramUrlFailed(item);
                                  }
                                });
                                return Center(
                                  child: Icon(
                                    Icons.image_outlined,
                                    color: cs.onSurfaceVariant,
                                    size: 26,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(9, 6, 9, 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.topicTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      fontSize: 10,
                                      color: cs.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 1),
                              Directionality(
                                textDirection: detectTextDirection(item.title),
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
                            ],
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
