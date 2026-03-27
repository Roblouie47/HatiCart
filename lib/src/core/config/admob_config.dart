import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdMobConfig {
  const AdMobConfig._();

  static const testDeviceIds = ['TEST_DEVICE_ID_HERE'];
  static const iosAppIdPlaceholder = 'YOUR_IOS_APP_ID_HERE';
  static const androidAppIdPlaceholder = 'YOUR_ANDROID_APP_ID_HERE';

  static bool get useTestAds =>
      bool.fromEnvironment('USE_TEST_ADS', defaultValue: kDebugMode);

  static const adRequest = AdRequest(nonPersonalizedAds: true);

  static String? get bannerAdUnitId {
    if (useTestAds) {
      return Platform.isAndroid
          ? 'ca-app-pub-3940256099942544/6300978111'
          : 'ca-app-pub-3940256099942544/2934735716';
    }
    return _sanitize(
      Platform.isAndroid
          ? const String.fromEnvironment(
              'ANDROID_BANNER_AD_UNIT_ID',
              defaultValue: 'YOUR_ANDROID_BANNER_AD_UNIT_ID_HERE',
            )
          : const String.fromEnvironment(
              'IOS_BANNER_AD_UNIT_ID',
              defaultValue: 'YOUR_IOS_BANNER_AD_UNIT_ID_HERE',
            ),
    );
  }

  static String? get interstitialAdUnitId {
    if (useTestAds) {
      return Platform.isAndroid
          ? 'ca-app-pub-3940256099942544/1033173712'
          : 'ca-app-pub-3940256099942544/4411468910';
    }
    return _sanitize(
      Platform.isAndroid
          ? const String.fromEnvironment(
              'ANDROID_INTERSTITIAL_AD_UNIT_ID',
              defaultValue: 'YOUR_ANDROID_INTERSTITIAL_AD_UNIT_ID_HERE',
            )
          : const String.fromEnvironment(
              'IOS_INTERSTITIAL_AD_UNIT_ID',
              defaultValue: 'YOUR_IOS_INTERSTITIAL_AD_UNIT_ID_HERE',
            ),
    );
  }

  static String? get rewardedAdUnitId {
    if (useTestAds) {
      return Platform.isAndroid
          ? 'ca-app-pub-3940256099942544/5224354917'
          : 'ca-app-pub-3940256099942544/1712485313';
    }
    return _sanitize(
      Platform.isAndroid
          ? const String.fromEnvironment(
              'ANDROID_REWARDED_AD_UNIT_ID',
              defaultValue: 'YOUR_ANDROID_REWARDED_AD_UNIT_ID_HERE',
            )
          : const String.fromEnvironment(
              'IOS_REWARDED_AD_UNIT_ID',
              defaultValue: 'YOUR_IOS_REWARDED_AD_UNIT_ID_HERE',
            ),
    );
  }

  static String? _sanitize(String value) {
    return value.startsWith('YOUR_') ? null : value;
  }
}
