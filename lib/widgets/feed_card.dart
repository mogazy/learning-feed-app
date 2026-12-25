import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/content_item.dart';
import '../state/app_state.dart';
import '../utils/text_direction_helper.dart';

class FeedCard extends StatelessWidget {
  final ContentItem item;
  final VoidCallback onTap;

  const FeedCard({
    super.key,
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;
    final titleDir = detectTextDirection(item.title);
    final (typeLabel, badgeColor) = _typeMeta(item.type, s, cs);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (item.thumbnailUrl != null && item.thumbnailUrl!.isNotEmpty)
              Stack(
                children: [
                  SizedBox(
                    height: 165,
                    width: double.infinity,
                    child: Image.network(
                      item.thumbnailUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 165 * 0.18,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            cs.surface.withValues(alpha: 0.0),
                            cs.surface,
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (item.isViewed)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          s.viewed,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Editorial metadata line: type label · source · date · reading time
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: badgeColor.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Text(
                          typeLabel,
                          style: TextStyle(
                            color: badgeColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          [
                            item.sourceName,
                            if (item.publishedDate != null &&
                                item.publishedDate!.isNotEmpty)
                              item.publishedDate!,
                            '${item.estimatedReadingMinutes} ${s.minRead}',
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                        ),
                      ),
                      if (item.isViewed &&
                          (item.thumbnailUrl == null ||
                              item.thumbnailUrl!.isEmpty))
                        Icon(
                          Icons.visibility_outlined,
                          size: 15,
                          color: cs.onSurfaceVariant,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Directionality(
                    textDirection: titleDir,
                    child: Text(
                      item.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                          ),
                    ),
                  ),
                  if (item.authors != null && item.authors!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      item.authors!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Divider(height: 1, color: cs.outline.withValues(alpha: 0.6)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (item.doi != null && item.doi!.isNotEmpty)
                        Expanded(
                          child: Text(
                            'DOI: ${item.doi}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                    ),
                          ),
                        )
                      else
                        const Spacer(),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          item.isDownloaded
                              ? Icons.download_done_rounded
                              : Icons.download_outlined,
                          color: item.isDownloaded
                              ? cs.primary
                              : cs.onSurfaceVariant,
                          size: 19,
                        ),
                        tooltip: s.download,
                        onPressed: () async {
                          await appState.toggleDownload(item);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).clearSnackBars();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                item.isDownloaded
                                    ? (appState.isArabic
                                        ? 'تمت الإزالة من التنزيلات'
                                        : 'Removed from downloads')
                                    : (appState.isArabic
                                        ? 'تم التنزيل للقراءة دون اتصال'
                                        : 'Downloaded for offline reading'),
                              ),
                            ),
                          );
                        },
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          item.isLiked
                              ? Icons.favorite
                              : Icons.favorite_border_outlined,
                          color: item.isLiked ? cs.primary : cs.onSurfaceVariant,
                          size: 19,
                        ),
                        tooltip: s.like,
                        onPressed: () async {
                          await appState.toggleLike(item);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).clearSnackBars();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                item.isLiked
                                    ? (appState.isArabic
                                        ? 'تم إلغاء الإعجاب'
                                        : 'Like removed')
                                    : (appState.isArabic
                                        ? 'تم الإعجاب وتعزيز الاهتمامات'
                                        : 'Liked & boosted interests'),
                              ),
                              action: SnackBarAction(
                                label: s.undo,
                                onPressed: () => appState.toggleLike(
                                  item.copyWith(isLiked: !item.isLiked),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          item.isSaved
                              ? Icons.bookmark
                              : Icons.bookmark_border_outlined,
                          color: item.isSaved ? cs.primary : cs.onSurfaceVariant,
                          size: 19,
                        ),
                        tooltip: s.save,
                        onPressed: () async {
                          await appState.toggleSave(item);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).clearSnackBars();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                item.isSaved
                                    ? (appState.isArabic
                                        ? 'تمت الإزالة من المحفوظات'
                                        : 'Removed from saved')
                                    : (appState.isArabic
                                        ? 'تم الحفظ في المحفوظات'
                                        : 'Saved'),
                              ),
                              action: SnackBarAction(
                                label: s.undo,
                                onPressed: () => appState.toggleSave(
                                  item.copyWith(isSaved: !item.isSaved),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  (String, Color) _typeMeta(ContentType type, dynamic s, ColorScheme cs) {
    final isDark = cs.brightness == Brightness.dark;
    switch (type) {
      case ContentType.research:
        return (
          s.badgeResearch,
          isDark ? const Color(0xFF81C784) : const Color(0xFF2E6B40),
        );
      case ContentType.article:
        return (
          s.badgeArticle,
          cs.primary,
        );
      case ContentType.video:
      case ContentType.short:
        return (
          s.badgeClips,
          isDark ? const Color(0xFFE57373) : const Color(0xFFB33A42),
        );
    }
  }
}
