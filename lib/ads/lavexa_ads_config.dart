import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Available non-intrusive ad placement slots in LAVEXA.
enum LavexaAdPlacement {
  feedInline,
  searchInline,
  readerFooter,
  videoFooter,
  categoriesInline,
  mySpaceInline,
}

/// SINGLE CENTRAL ADS CONFIGURATION FILE FOR LAVEXA.
///
/// Edit only this file to:
/// - Turn ads on/off globally ([adsEnabled]) or per placement
/// - Switch between Google test IDs ([useTestIds]) and live AdMob IDs
/// - Paste your live AdMob App IDs / Ad Unit IDs
class LavexaAdsConfig {
  LavexaAdsConfig._();

  /// Master switch for all ads across the app.
  static const bool adsEnabled = true;

  /// Keep `true` while testing; switch to `false` after pasting live unit IDs.
  static const bool useTestIds = true;

  // --- Per-placement toggles ---
  static const bool showFeedBanner = true;
  static const bool showSearchBanner = true;
  static const bool showReaderFooterBanner = true;
  static const bool showVideoFooterBanner = true;
  static const bool showCategoriesBanner = true;
  static const bool showMySpaceBanner = true;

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
  static const String searchBannerUnitId = '';
  static const String readerFooterUnitId = '';
  static const String videoFooterUnitId = '';
  static const String categoriesBannerUnitId = '';
  static const String mySpaceBannerUnitId = '';

  /// Returns the active AdMob unit ID for a given placement, or empty string.
  static String unitIdFor(LavexaAdPlacement placement) {
    if (useTestIds) return testBannerUnitId;
    switch (placement) {
      case LavexaAdPlacement.feedInline:
        return feedBannerUnitId.trim();
      case LavexaAdPlacement.searchInline:
        return searchBannerUnitId.trim();
      case LavexaAdPlacement.readerFooter:
        return readerFooterUnitId.trim();
      case LavexaAdPlacement.videoFooter:
        return videoFooterUnitId.trim();
      case LavexaAdPlacement.categoriesInline:
        return categoriesBannerUnitId.trim();
      case LavexaAdPlacement.mySpaceInline:
        return mySpaceBannerUnitId.trim();
    }
  }

  /// Returns whether a placement should currently load and render an ad.
  static bool isPlacementActive(LavexaAdPlacement placement) {
    if (!adsEnabled) return false;
    final toggleOn = switch (placement) {
      LavexaAdPlacement.feedInline => showFeedBanner,
      LavexaAdPlacement.searchInline => showSearchBanner,
      LavexaAdPlacement.readerFooter => showReaderFooterBanner,
      LavexaAdPlacement.videoFooter => showVideoFooterBanner,
      LavexaAdPlacement.categoriesInline => showCategoriesBanner,
      LavexaAdPlacement.mySpaceInline => showMySpaceBanner,
    };
    if (!toggleOn) return false;
    return unitIdFor(placement).isNotEmpty;
  }

  /// Returns the AdMob banner size for a given placement.
  /// In-content placements use [AdSize.mediumRectangle] for clear visibility;
  /// footer/menu placements use [AdSize.largeBanner].
  static AdSize adSizeFor(LavexaAdPlacement placement) {
    return switch (placement) {
      LavexaAdPlacement.feedInline ||
      LavexaAdPlacement.searchInline ||
      LavexaAdPlacement.readerFooter ||
      LavexaAdPlacement.categoriesInline =>
        AdSize.mediumRectangle,
      LavexaAdPlacement.videoFooter ||
      LavexaAdPlacement.mySpaceInline =>
        AdSize.largeBanner,
    };
  }
}

/// Non-intrusive inline AdMob banner slot controlled solely by [LavexaAdsConfig].
/// Collapses cleanly to [SizedBox.shrink] when disabled, unsupported, or not loaded.
class LavexaAdSlot extends StatefulWidget {
  final LavexaAdPlacement placement;
  final bool isArabic;

  const LavexaAdSlot({
    super.key,
    required this.placement,
    this.isArabic = true,
  });

  @override
  State<LavexaAdSlot> createState() => _LavexaAdSlotState();
}

class _LavexaAdSlotState extends State<LavexaAdSlot> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadBanner();
  }

  void _loadBanner() {
    if (!LavexaAdsConfig.isPlacementActive(widget.placement)) return;
    if (!(Platform.isAndroid || Platform.isIOS)) return;
    final unitId = LavexaAdsConfig.unitIdFor(widget.placement);
    if (unitId.isEmpty) return;

    try {
      final banner = BannerAd(
        adUnitId: unitId,
        size: LavexaAdsConfig.adSizeFor(widget.placement),
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (!mounted) {
              ad.dispose();
              return;
            }
            setState(() {
              _bannerAd = ad as BannerAd;
              _isLoaded = true;
            });
          },
          onAdFailedToLoad: (ad, error) {
            ad.dispose();
            _bannerAd = null;
            if (mounted && _isLoaded) {
              setState(() {
                _isLoaded = false;
              });
            }
          },
        ),
      );
      _bannerAd = banner;
      banner.load();
    } catch (_) {
      _bannerAd?.dispose();
      _bannerAd = null;
    }
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!LavexaAdsConfig.isPlacementActive(widget.placement) ||
        !_isLoaded ||
        _bannerAd == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      child: Center(
        child: SizedBox(
          width: _bannerAd!.size.width.toDouble(),
          height: _bannerAd!.size.height.toDouble(),
          child: AdWidget(ad: _bannerAd!),
        ),
      ),
    );
  }
}
