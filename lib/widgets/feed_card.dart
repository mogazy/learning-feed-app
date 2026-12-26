import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/app_strings.dart';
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
    final isArabic = context.select<AppState, bool>((s) => s.isArabic);
    final s = AppStrings(isArabic);
    final cs = Theme.of(context).colorScheme;
    final titleDir = detectTextDirection(item.title);
    final (typeLabel, badgeColor) = _typeMeta(item.type, s, cs);

    final hasImage =
        item.thumbnailUrl != null && item.thumbnailUrl!.isNotEmpty;
    final hasPdf = item.pdfUrl != null && item.pdfUrl!.isNotEmpty;
    final snippet = _extractSnippet(item.contentText);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(hasImage ? 12 : 14),
        side: BorderSide(
          color: cs.outline.withValues(alpha: hasImage ? 0.85 : 0.42),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasImage)
              Stack(
                children: [
                  SizedBox(
                    height: 165,
                    width: double.infinity,
                    child: Image.network(
                      item.thumbnailUrl!,
                      fit: BoxFit.cover,
                      cacheHeight: 495,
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
                  if (item.type.isYouTube)
                    Positioned(
                      bottom: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 20,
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
              )
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.07),
                  border: Border(
                    bottom: BorderSide(
                      color: badgeColor.withValues(alpha: 0.12),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(_typeIcon(item.type), size: 14, color: badgeColor),
                    const SizedBox(width: 6),
                    Text(
                      typeLabel,
                      style: TextStyle(
                        color: badgeColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    if (item.isViewed)
                      Icon(
                        Icons.visibility_outlined,
                        size: 14,
                        color: cs.onSurfaceVariant,
                      ),
                  ],
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                hasImage ? 14 : 13,
                16,
                12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Editorial metadata line: type label · PDF badge · source · date · reading time
                  Row(
                    children: [
                      if (hasImage) ...[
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
                        const SizedBox(width: 6),
                      ],
                      if (hasPdf) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: cs.primary.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Text(
                            'PDF',
                            style: TextStyle(
                              color: cs.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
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
                  if (snippet.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Directionality(
                      textDirection: detectTextDirection(snippet),
                      child: Text(
                        snippet,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                              height: 1.45,
                            ),
                      ),
                    ),
                  ],
                  if (item.authors != null && item.authors!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      item.authors!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                            fontSize: 11.5,
                          ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Divider(height: 1, color: cs.outline.withValues(alpha: 0.5)),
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
                      if (!item.type.isYouTube && item.type != ContentType.book)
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
                            await context.read<AppState>().toggleDownload(item);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).clearSnackBars();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  item.isDownloaded
                                      ? (isArabic
                                          ? 'تمت الإزالة من التنزيلات'
                                          : 'Removed from downloads')
                                      : (isArabic
                                          ? 'تم التنزيل للقراءة دون اتصال'
                                          : 'Downloaded for offline reading'),
                                ),
                              ),
                            );
                          },
                        )
                      else
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.open_in_new_rounded,
                            color: cs.onSurfaceVariant,
                            size: 19,
                          ),
                          tooltip: s.openInYouTube,
                          onPressed: () async {
                            final uri = Uri.tryParse(item.url);
                            if (uri != null) {
                              await launchUrl(
                                uri,
                                mode: LaunchMode.externalApplication,
                              );
                            }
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
                          final state = context.read<AppState>();
                          await state.toggleLike(item);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).clearSnackBars();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                item.isLiked
                                    ? (isArabic
                                        ? 'تم إلغاء الإعجاب'
                                        : 'Like removed')
                                    : (isArabic
                                        ? 'تم الإعجاب وتعزيز الاهتمامات'
                                        : 'Liked & boosted interests'),
                              ),
                              action: SnackBarAction(
                                label: s.undo,
                                onPressed: () => state.toggleLike(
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
                          final state = context.read<AppState>();
                          await state.toggleSave(item);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).clearSnackBars();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                item.isSaved
                                    ? (isArabic
                                        ? 'تمت الإزالة من المحفوظات'
                                        : 'Removed from saved')
                                    : (isArabic
                                        ? 'تم الحفظ في المحفوظات'
                                        : 'Saved'),
                              ),
                              action: SnackBarAction(
                                label: s.undo,
                                onPressed: () => state.toggleSave(
                                  item.copyWith(isSaved: !item.isSaved),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.share_outlined,
                          color: cs.onSurfaceVariant,
                          size: 18,
                        ),
                        tooltip: s.share,
                        onPressed: () {
                          SharePlus.instance.share(
                            ShareParams(text: '${item.title}\n${item.url}'),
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
      case ContentType.book:
        return (
          s.badgeBook,
          isDark ? const Color(0xFFFFB74D) : const Color(0xFFB26A00),
        );
      case ContentType.video:
      case ContentType.short:
        return (
          s.badgeClips,
          isDark ? const Color(0xFFE57373) : const Color(0xFFB33A42),
        );
    }
  }

  IconData _typeIcon(ContentType type) {
    switch (type) {
      case ContentType.research:
        return Icons.science_outlined;
      case ContentType.article:
        return Icons.article_outlined;
      case ContentType.book:
        return Icons.menu_book_outlined;
      case ContentType.video:
      case ContentType.short:
        return Icons.play_circle_outline_rounded;
    }
  }

  String _extractSnippet(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final lines = raw
        .split('\n')
        .map((l) => l.trim())
        .where((l) =>
            l.isNotEmpty &&
            !l.startsWith('#') &&
            !l.startsWith('http') &&
            !l.startsWith('DOI:') &&
            !l.startsWith('**Authors:**') &&
            !l.startsWith('**Published:**') &&
            !l.startsWith('**Duration:**') &&
            !l.startsWith('**Channel:**') &&
            !l.startsWith('**PDF / Archive:**'))
        .toList();
    if (lines.isEmpty) return '';
    return lines
        .join(' ')
        .replaceAll('**', '')
        .replaceAll('`', '')
        .trim();
  }
}
