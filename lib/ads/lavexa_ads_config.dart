import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Available non-intrusive ad placement slots in LAVEXA.
enum LavexaAdPlacement {
  feedInline,
  readerFooter,
  videoFooter,
}

/// SINGLE CENTRAL ADS CONFIGURATION FILE FOR LAVEXA.
///
/// Edit only this file to:
/// - Turn ads on/off globally ([adsEnabled]) or per placement
/// - Paste your live AdMob App IDs / Ad Unit IDs
/// - Paste optional direct Google Ad / promotional links
///
/// By default, Google's official safe test AdMob IDs are configured and
/// [adsEnabled] is `false`, so all ad slots collapse cleanly (`SizedBox.shrink`)
/// with zero layout jump until you choose to enable them.
class LavexaAdsConfig {
  LavexaAdsConfig._();

  /// Master switch for all ads across the app.
  static const bool adsEnabled = false;

  /// Keep `true` while testing; switch to `false` after pasting live unit IDs.
  static const bool useTestIds = true;

  // --- Per-placement toggles ---
  static const bool showFeedBanner = true;
  static const bool showReaderFooterBanner = true;
  static const bool showVideoFooterBanner = true;

  /// Insert an inline feed ad slot every N vertical feed items (when enabled).
  static const int feedAdInterval = 10;

  // --- Google AdMob App IDs (official safe test IDs by default) ---
  static const String testAppIdAndroid =
      'ca-app-pub-3940256099942544~3347511713';
  static const String testAppIdIos =
      'ca-app-pub-3940256099942544~1458002511';
  static const String liveAppIdAndroid = '';
  static const String liveAppIdIos = '';

  // --- Google AdMob Banner Unit IDs (official safe test ID by default) ---
  static const String testBannerUnitId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String feedBannerUnitId = '';
  static const String readerFooterUnitId = '';
  static const String videoFooterUnitId = '';

  // --- Optional direct Google Ads / sponsored link URLs ---
  static const String feedPromoUrl = '';
  static const String readerPromoUrl = '';
  static const String videoPromoUrl = '';
  static const String promoLabelAr = 'إعلان';
  static const String promoLabelEn = 'Ad';

  /// Returns the active AdMob unit ID for a given placement, or empty string.
  static String unitIdFor(LavexaAdPlacement placement) {
    if (useTestIds) return testBannerUnitId;
    switch (placement) {
      case LavexaAdPlacement.feedInline:
        return feedBannerUnitId.trim();
      case LavexaAdPlacement.readerFooter:
        return readerFooterUnitId.trim();
      case LavexaAdPlacement.videoFooter:
        return videoFooterUnitId.trim();
    }
  }

  /// Returns the optional direct promo link for a given placement.
  static String promoUrlFor(LavexaAdPlacement placement) {
    switch (placement) {
      case LavexaAdPlacement.feedInline:
        return feedPromoUrl.trim();
      case LavexaAdPlacement.readerFooter:
        return readerPromoUrl.trim();
      case LavexaAdPlacement.videoFooter:
        return videoPromoUrl.trim();
    }
  }

  /// Returns whether a placement should currently reserve and render UI.
  static bool isPlacementActive(LavexaAdPlacement placement) {
    if (!adsEnabled) return false;
    final toggleOn = switch (placement) {
      LavexaAdPlacement.feedInline => showFeedBanner,
      LavexaAdPlacement.readerFooter => showReaderFooterBanner,
      LavexaAdPlacement.videoFooter => showVideoFooterBanner,
    };
    if (!toggleOn) return false;
    return unitIdFor(placement).isNotEmpty || promoUrlFor(placement).isNotEmpty;
  }
}

/// Non-intrusive ad slot widget controlled solely by [LavexaAdsConfig].
/// Collapses cleanly to [SizedBox.shrink] when disabled or unconfigured.
class LavexaAdSlot extends StatelessWidget {
  final LavexaAdPlacement placement;
  final bool isArabic;

  const LavexaAdSlot({
    super.key,
    required this.placement,
    this.isArabic = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!LavexaAdsConfig.isPlacementActive(placement)) {
      return const SizedBox.shrink();
    }

    final cs = Theme.of(context).colorScheme;
    final unitId = LavexaAdsConfig.unitIdFor(placement);
    final promoUrl = LavexaAdsConfig.promoUrlFor(placement);
    final label =
        isArabic ? LavexaAdsConfig.promoLabelAr : LavexaAdsConfig.promoLabelEn;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: promoUrl.isEmpty
            ? null
            : () async {
                final uri = Uri.tryParse(promoUrl);
                if (uri != null) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: cs.outline.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: cs.onSurfaceVariant.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurfaceVariant,
                      ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  LavexaAdsConfig.useTestIds
                      ? 'Test Ad Slot ($unitId)'
                      : (promoUrl.isNotEmpty ? promoUrl : unitId),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                ),
              ),
              if (promoUrl.isNotEmpty)
                Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: cs.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
