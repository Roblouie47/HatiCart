import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../config/admob_config.dart';

final adServiceProvider = Provider<AdService>((ref) => AdService());

class AdService {
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(
        maxAdContentRating: MaxAdContentRating.pg,
        testDeviceIds: AdMobConfig.testDeviceIds,
      ),
    );
    await MobileAds.instance.initialize();
    _initialized = true;
  }

  Future<void> showRewardedAd({
    required BuildContext context,
    VoidCallback? onEarned,
  }) async {
    await initialize();
    final unitId = AdMobConfig.rewardedAdUnitId;
    if (unitId == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Rewarded ads are disabled until real AdMob IDs are configured for release.',
            ),
          ),
        );
      }
      return;
    }

    final completer = Completer<void>();

    await RewardedAd.load(
      adUnitId: unitId,
      request: AdMobConfig.adRequest,
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) {
              ad.dispose();
              if (!completer.isCompleted) {
                completer.complete();
              }
            },
            onAdFailedToShowFullScreenContent: (ad, error) {
              ad.dispose();
              if (!completer.isCompleted) {
                completer.complete();
              }
            },
          );

          ad.show(onUserEarnedReward: (_, reward) => onEarned?.call());
        },
        onAdFailedToLoad: (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Rewarded ad is unavailable right now.'),
              ),
            );
          }
          if (!completer.isCompleted) {
            completer.complete();
          }
        },
      ),
    );

    await completer.future;
  }
}
