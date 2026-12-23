import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdsService {
  static final AdsService instance = AdsService._internal();
  AdsService._internal();

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  // Official Google AdMob Test Ad Unit IDs
  static const String testAndroidBannerId =
      'ca-app-pub-3940256099942544/6300978111';

  // Configurable production AdMob Banner ID:
  // Replace this with your actual AdMob Banner Ad Unit ID before Google Play release.
  static const String productionAndroidBannerId = '';

  /// Returns the appropriate banner ad unit ID based on build mode and configuration.
  static String get bannerAdUnitId {
    if (kReleaseMode && productionAndroidBannerId.isNotEmpty) {
      return productionAndroidBannerId;
    }
    // Return Google's official test banner ID
    return testAndroidBannerId;
  }

  /// Initializes the Google Mobile Ads SDK safely.
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      if (Platform.isAndroid || Platform.isIOS) {
        await MobileAds.instance.initialize();
        _isInitialized = true;
      }
    } catch (e) {
      // Gracefully continue without ads if initialization fails
      _isInitialized = false;
    }
  }

  /// Creates a configured BannerAd instance.
  BannerAd? createBannerAd({
    required void Function(Ad) onAdLoaded,
    required void Function(Ad, LoadAdError) onAdFailedToLoad,
    AdSize adSize = AdSize.banner,
  }) {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return null;
    }

    return BannerAd(
      adUnitId: bannerAdUnitId,
      size: adSize,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: onAdLoaded,
        onAdFailedToLoad: onAdFailedToLoad,
        onAdOpened: (ad) {},
        onAdClosed: (ad) {},
      ),
    );
  }
}
