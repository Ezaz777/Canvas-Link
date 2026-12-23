import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../utils/settings.dart';

/// Service managing AdMob ads (Rewarded, Interstitial, and Banners)
/// with respectful pacing, cooldowns, and a 24-Hour Rewarded Ad-Free Pass.
class AdService {
  static final AdService instance = AdService._internal();
  AdService._internal();

  RewardedAd? _rewardedAd;
  bool _isRewardedAdLoading = false;

  InterstitialAd? _interstitialAd;
  bool _isInterstitialAdLoading = false;

  DateTime? _lastInterstitialShownAt;
  int _successfulActionCount = 0;

  static const Duration interstitialCooldown = Duration(seconds: 120);
  static const int actionsPerInterstitial = 2;

  /// Reactive notifier so all ad windows collapse immediately when Ad-Free Pass is active.
  final ValueNotifier<bool> adFreeNotifier = ValueNotifier<bool>(false);

  // Standard Google AdMob test IDs for Android (safe default: shows test ads only).
  // For real ads, create AdMob unit IDs at https://apps.admob.com/ and pass them at build time:
  //   --dart-define=ADMOB_BANNER_ID=... --dart-define=ADMOB_INTERSTITIAL_ID=... --dart-define=ADMOB_REWARDED_ID=...
  // Also replace the AdMob App ID in android/app/src/main/AndroidManifest.xml with your own.
  static const String testBannerId = 'ca-app-pub-3940256099942544/6300978111';
  static const String testInterstitialId = 'ca-app-pub-3940256099942544/1033173712';
  static const String testRewardedId = 'ca-app-pub-3940256099942544/5224354917';

  static const String _envBannerId = String.fromEnvironment('ADMOB_BANNER_ID');
  static const String _envInterstitialId = String.fromEnvironment('ADMOB_INTERSTITIAL_ID');
  static const String _envRewardedId = String.fromEnvironment('ADMOB_REWARDED_ID');

  static String get bannerAdUnitId => _envBannerId.isNotEmpty ? _envBannerId : testBannerId;
  static String get interstitialAdUnitId => _envInterstitialId.isNotEmpty ? _envInterstitialId : testInterstitialId;
  static String get rewardedAdUnitId => _envRewardedId.isNotEmpty ? _envRewardedId : testRewardedId;

  /// Initialize AdMob SDK, check Ad-Free pass status, and preload initial ads.
  Future<void> initialize() async {
    await refreshAdFreeStatus();
    try {
      await MobileAds.instance.initialize();
      if (!adFreeNotifier.value) {
        loadRewardedAd();
        loadInterstitialAd();
      } else {
        loadRewardedAd();
      }
      debugPrint('[AdService] MobileAds initialized successfully');
    } catch (e) {
      debugPrint('[AdService] Failed to initialize MobileAds: $e');
    }
  }

  /// Sync [adFreeNotifier] with stored expiration timestamp.
  Future<bool> refreshAdFreeStatus() async {
    final active = await Settings.isAdFreeActive();
    adFreeNotifier.value = active;
    return active;
  }

  /// Grant a temporary Ad-Free Pass (default 24 hours).
  Future<void> grantAdFreePass({Duration duration = const Duration(hours: 24)}) async {
    final until = DateTime.now().add(duration);
    await Settings.setAdFreeUntil(until);
    adFreeNotifier.value = true;
  }

  /// Preload a Rewarded Ad so it's ready when user requests it.
  void loadRewardedAd() {
    if (_isRewardedAdLoading || _rewardedAd != null) return;
    _isRewardedAdLoading = true;

    RewardedAd.load(
      adUnitId: rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (RewardedAd ad) {
          _rewardedAd = ad;
          _isRewardedAdLoading = false;
          debugPrint('[AdService] Rewarded ad loaded');
          _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (RewardedAd ad) {
              ad.dispose();
              _rewardedAd = null;
              loadRewardedAd();
            },
            onAdFailedToShowFullScreenContent: (RewardedAd ad, AdError error) {
              debugPrint('[AdService] Rewarded ad failed to show: $error');
              ad.dispose();
              _rewardedAd = null;
              loadRewardedAd();
            },
          );
        },
        onAdFailedToLoad: (LoadAdError error) {
          debugPrint('[AdService] Rewarded ad failed to load: $error');
          _rewardedAd = null;
          _isRewardedAdLoading = false;
        },
      ),
    );
  }

  /// Preload an Interstitial Ad.
  void loadInterstitialAd() {
    if (_isInterstitialAdLoading || _interstitialAd != null) return;
    _isInterstitialAdLoading = true;

    InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (InterstitialAd ad) {
          _interstitialAd = ad;
          _isInterstitialAdLoading = false;
          debugPrint('[AdService] Interstitial ad loaded');
        },
        onAdFailedToLoad: (LoadAdError error) {
          debugPrint('[AdService] Interstitial ad failed to load: $error');
          _interstitialAd = null;
          _isInterstitialAdLoading = false;
        },
      ),
    );
  }

  /// Show a rewarded ad to unlock the 24-Hour Ad-Free Pass.
  Future<void> showRewardedAdForPass({
    required VoidCallback onGranted,
    VoidCallback? onNotReady,
  }) async {
    if (_rewardedAd != null) {
      bool rewardEarned = false;
      final prevCallback = _rewardedAd!.fullScreenContentCallback;
      _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (RewardedAd ad) async {
          ad.dispose();
          _rewardedAd = null;
          loadRewardedAd();
          if (rewardEarned) {
            await grantAdFreePass();
            onGranted();
          }
        },
        onAdFailedToShowFullScreenContent: (RewardedAd ad, AdError error) {
          prevCallback?.onAdFailedToShowFullScreenContent?.call(ad, error);
          ad.dispose();
          _rewardedAd = null;
          loadRewardedAd();
          onNotReady?.call();
        },
      );
      _rewardedAd!.show(
        onUserEarnedReward: (AdWithoutView ad, RewardItem reward) {
          debugPrint('[AdService] User earned reward: ${reward.amount} ${reward.type}');
          rewardEarned = true;
        },
      );
    } else {
      loadRewardedAd();
      onNotReady?.call();
    }
  }

  /// Show a rewarded ad. If not ready, calls [onRewardEarned] gracefully so user is never blocked.
  Future<void> showRewardedAd({required VoidCallback onRewardEarned}) async {
    if (_rewardedAd != null) {
      _rewardedAd!.show(
        onUserEarnedReward: (AdWithoutView ad, RewardItem reward) {
          debugPrint('[AdService] User earned reward: ${reward.amount} ${reward.type}');
          onRewardEarned();
        },
      );
    } else {
      onRewardEarned();
      loadRewardedAd();
    }
  }

  /// Pace interstitials cleanly: never on error, capped at once every 120s and every 2nd success.
  Future<void> maybeShowInterstitialAfterSuccess({VoidCallback? onComplete}) async {
    final isAdFree = await refreshAdFreeStatus();
    if (isAdFree) {
      onComplete?.call();
      return;
    }

    _successfulActionCount += 1;
    final now = DateTime.now();
    final cooldownElapsed = _lastInterstitialShownAt == null ||
        now.difference(_lastInterstitialShownAt!) >= interstitialCooldown;

    if (!cooldownElapsed || _successfulActionCount % actionsPerInterstitial != 0) {
      onComplete?.call();
      return;
    }

    if (_interstitialAd != null) {
      _lastInterstitialShownAt = now;
      await showInterstitialAd(onComplete: onComplete);
    } else {
      loadInterstitialAd();
      onComplete?.call();
    }
  }

  /// Show an interstitial ad if ready. Always invokes [onComplete].
  Future<void> showInterstitialAd({VoidCallback? onComplete}) async {
    if (adFreeNotifier.value) {
      onComplete?.call();
      return;
    }
    if (_interstitialAd != null) {
      _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (InterstitialAd ad) {
          ad.dispose();
          _interstitialAd = null;
          loadInterstitialAd();
          onComplete?.call();
        },
        onAdFailedToShowFullScreenContent: (InterstitialAd ad, AdError error) {
          debugPrint('[AdService] Interstitial ad failed to show: $error');
          ad.dispose();
          _interstitialAd = null;
          loadInterstitialAd();
          onComplete?.call();
        },
      );
      _interstitialAd!.show();
    } else {
      onComplete?.call();
      loadInterstitialAd();
    }
  }
}
