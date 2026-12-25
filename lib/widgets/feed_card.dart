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

    final (badgeLabel, badgeBg, badgeFg) = _sourceBadgeStyle(item.type, s, cs);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                    height: 175,
                    width: double.infinity,
                    child: Image.network(
                      item.thumbnailUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: cs.surfaceContainerHighest,
                        child: Icon(
                          item.type.isYouTube
                              ? Icons.play_circle_outline
                              : Icons.article_outlined,
                          size: 48,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  // 15% bottom fade gradient into the card surface
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 175 * 0.15,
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
                  // Small "Viewed / مُشاهد" badge in top corner only when viewed
                  if (item.isViewed)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.68),
                          borderRadius: BorderRadius.circular(8),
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
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Directionality(
                    textDirection: titleDir,
                    child: Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1.35,
                          ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          badgeLabel,
                          style: TextStyle(
                            color: badgeFg,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          item.isLiked
                              ? Icons.favorite
                              : Icons.favorite_border,
                          color: item.isLiked ? cs.primary : cs.onSurfaceVariant,
                          size: 20,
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
                              : Icons.bookmark_border,
                          color: item.isSaved ? cs.primary : cs.onSurfaceVariant,
                          size: 20,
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
                                        ? 'تم الحفظ محلياً'
                                        : 'Saved offline'),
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

  (String, Color, Color) _sourceBadgeStyle(
    ContentType type,
    dynamic s,
    ColorScheme cs,
  ) {
    final isDark = cs.brightness == Brightness.dark;
    switch (type) {
      case ContentType.research:
        return (
          s.badgeResearch,
          isDark ? const Color(0xFF1B3A26) : const Color(0xFFE3F2E8),
          isDark ? const Color(0xFF81C784) : const Color(0xFF2E6B40),
        );
      case ContentType.article:
        return (
          s.badgeArticle,
          isDark ? const Color(0xFF2E2B33) : const Color(0xFFECEAEF),
          isDark ? const Color(0xFFBDB8C4) : const Color(0xFF55505C),
        );
      case ContentType.video:
      case ContentType.short:
        return (
          s.badgeClips,
          isDark ? const Color(0xFF3E1F23) : const Color(0xFFFBE7E9),
          isDark ? const Color(0xFFE57373) : const Color(0xFFB33A42),
        );
    }
  }
}
