import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The fleet standard, checked at build time.
///
/// Ads are non-personalised, App Tracking Transparency is never requested, the
/// privacy manifest declares no tracking, and Google's test ad units appear in
/// exactly one place: the proof path, which a release build cannot compile in.
/// Comments are prose. ad_config documents the rule with the words
/// "AdRequest() is a personalised request", and a scan over raw text reads that
/// sentence as an offending call. Strip comments before scanning.
String _code(String s) {
  final noBlock = s.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
  return noBlock
      .split('\n')
      .map((line) {
        final i = line.indexOf('//');
        return i >= 0 ? line.substring(0, i) : line;
      })
      .join('\n');
}

void main() {
  test('ads and tracking standard', () {
    final offenders = <String>[];

    final lib = Directory('lib');
    if (lib.existsSync()) {
      for (final f in lib.listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final t = _code(f.readAsStringSync());
        if (t.contains('requestTrackingAuthorization') ||
            t.contains('AppTrackingTransparency') ||
            t.contains('app_tracking_transparency')) {
          offenders.add('${f.path}: App Tracking Transparency');
        }
        for (final m in RegExp(r'AdRequest\(([^()]*)\)').allMatches(t)) {
          if (!m.group(1)!.contains('nonPersonalizedAds: true')) {
            offenders.add('${f.path}: AdRequest without nonPersonalizedAds: true');
          }
        }
        if (RegExp(r'ca-app-pub-3940256099942544/\d+').hasMatch(t)) {
          // Allowed in one place only: an ad config whose proof path is gated
          // on a compile-time flag that a release build cannot satisfy.
          final isProofHome = f.path.endsWith('ad_config.dart') &&
              t.contains("bool.fromEnvironment('ADMOB_PROOF')") &&
              t.contains('!kReleaseMode');
          if (!isProofHome) {
            offenders.add('${f.path}: Google test ad unit outside the proof path');
          }
        }
        if (t.contains('ADMOB_PROOF') && !t.contains('!kReleaseMode')) {
          offenders.add('${f.path}: ADMOB_PROOF without a release guard');
        }
      }
    }

    final androidManifest = File('android/app/src/main/AndroidManifest.xml');
    if (androidManifest.existsSync()) {
      final m = androidManifest.readAsStringSync();
      if (m.contains('ca-app-pub-3940256099942544')) {
        offenders.add('android/app/src/main/AndroidManifest.xml: Google test app id '
            'as APPLICATION_ID');
      }
      if (!m.contains('com.google.android.gms.ads.APPLICATION_ID')) {
        offenders.add('android/app/src/main/AndroidManifest.xml: no AdMob APPLICATION_ID, '
            'so a build cannot carry a real one');
      }
    }

    final gradle = File('android/app/build.gradle.kts');
    if (gradle.existsSync()) {
      final raw = gradle.readAsStringSync();
      if (_code(raw).contains('ca-app-pub-3940256099942544~')) {
        final releaseGuarded = raw.contains('gradle.startParameter.taskNames') &&
            raw.contains('contains("Release"');
        if (!releaseGuarded) {
          offenders.add('android/app/build.gradle.kts: Google test app id with no '
              'release guard');
        }
      }
      if (!raw.contains('manifestPlaceholders["admobAppId"]')) {
        offenders.add('android/app/build.gradle.kts: the manifest placeholder for the '
            'AdMob app id is not supplied');
      }
    }

    final plist = File('ios/Runner/Info.plist');
    if (plist.existsSync() && plist.readAsStringSync().contains('NSUserTrackingUsageDescription')) {
      offenders.add('ios/Runner/Info.plist: NSUserTrackingUsageDescription');
    }

    final manifest = File('ios/Runner/PrivacyInfo.xcprivacy');
    if (manifest.existsSync()) {
      final m = manifest.readAsStringSync();
      if (RegExp(r'<key>NSPrivacyTracking</key>\s*<true\s*/>').hasMatch(m)) {
        offenders.add('PrivacyInfo.xcprivacy: NSPrivacyTracking true');
      }
      if (m.contains('NSPrivacyAccessedAPICategoryFileTimestamp')) {
        offenders.add('PrivacyInfo.xcprivacy: FileTimestamp declared, no app reads timestamps');
      }
    }

    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });
}
