import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// The AdMob identifiers this app is wired to.
///
/// Real ids are injected at build time from CI secrets
/// (--dart-define=ADMOB_*), never committed. Empty or malformed ids turn
/// that format off rather than shipping a build that looks wired and earns
/// nothing. Google test ids are accepted only in proof builds
/// (ADMOB_PROOF=true), so a store build can never serve test ads.
class AdConfig {
  AdConfig._();

  static const String testPublisher = 'ca-app-pub-3940256099942544';

  static const bool proofMode =
      bool.fromEnvironment('ADMOB_PROOF') && !kReleaseMode;

  /// Every banner in this engine asks for non-personalised ads, because the
  /// store listing declares no tracking and no ATT prompt. A default
  /// AdRequest() is a personalised request, so the one request object lives
  /// here and the banner builds from it: no call site can pass the flag and no
  /// rebuild can quietly drop it.
  static const AdRequest nonPersonalized =
      AdRequest(nonPersonalizedAds: true);

  /// Capture builds run with ads off: a store screenshot may not carry an ad.
  static const bool captureMode = bool.fromEnvironment('CAPTURE_MODE');

  static const String _androidAppId =
      String.fromEnvironment('ADMOB_APP_ID_ANDROID');
  static const String _iosAppId = String.fromEnvironment('ADMOB_APP_ID_IOS');
  static const String _androidBanner =
      String.fromEnvironment('ADMOB_BANNER_ANDROID');
  static const String _iosBanner = String.fromEnvironment('ADMOB_BANNER_IOS');
  static const String _androidInterstitial =
      String.fromEnvironment('ADMOB_INTERSTITIAL_ANDROID');
  static const String _iosInterstitial =
      String.fromEnvironment('ADMOB_INTERSTITIAL_IOS');
  static const String _androidAppOpen =
      String.fromEnvironment('ADMOB_APP_OPEN_ANDROID');
  static const String _iosAppOpen =
      String.fromEnvironment('ADMOB_APP_OPEN_IOS');
  static const String _androidNative =
      String.fromEnvironment('ADMOB_NATIVE_ANDROID');
  static const String _iosNative = String.fromEnvironment('ADMOB_NATIVE_IOS');
  static const String _androidRewarded =
      String.fromEnvironment('ADMOB_REWARDED_ANDROID');
  static const String _iosRewarded =
      String.fromEnvironment('ADMOB_REWARDED_IOS');

  static bool get isIos => defaultTargetPlatform == TargetPlatform.iOS;

  static String get appId => isIos ? _iosAppId : _androidAppId;
  static String get bannerUnitId => isIos ? _iosBanner : _androidBanner;
  static String get interstitialUnitId =>
      isIos ? _iosInterstitial : _androidInterstitial;
  static String get appOpenUnitId => isIos ? _iosAppOpen : _androidAppOpen;
  static String get nativeUnitId => isIos ? _iosNative : _androidNative;
  static String get rewardedUnitId => isIos ? _iosRewarded : _androidRewarded;

  static final RegExp _shape = RegExp(r'^ca-app-pub-\d{16}[~/]\d+$');

  /// A usable id: right shape, and not Google's test publisher unless this
  /// is an explicit proof build.
  static bool isUsable(String id) =>
      _shape.hasMatch(id) && (proofMode || !id.startsWith(testPublisher));

  static bool get isConfigured =>
      !captureMode && isUsable(appId) && isUsable(bannerUnitId);
}

