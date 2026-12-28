import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';

import '../config/ad_ids.dart';
import '../firebase_options.dart';

/// Firebase Remote Config: every ad switch, every ad unit id, and the
/// Terms / Privacy links live here so they can be changed without a new
/// release. If Firebase is not set up yet (no google-services.json) or the
/// phone is offline, the defaults below are used and the app still opens.
class RemoteConfigService {
  static FirebaseRemoteConfig? _rc;
  static bool get firebaseReady => _rc != null;

  /// Defaults, also published as firebase/remote_config_template.json.
  static final Map<String, Object> defaults = {
    'ads_enabled': true,
    'admob_app_open_id': AdIds.appOpen,
    'admob_interstitial_id': AdIds.interstitial,
    'admob_banner_id': AdIds.banner,
    'ads_interstitial_gap_seconds': 30,
    'ads_splash_wait_seconds': 4,
    'terms_url': '',
    'privacy_url': '',
  };

  /// Adds one boolean default per ad placement (`ad_<placement>` = true).
  static void addSlotKeys(Iterable<String> keys) {
    for (final k in keys) {
      defaults.putIfAbsent(k, () => true);
    }
  }

  /// Never throws and never waits longer than [timeout].
  static Future<void> init({Duration timeout = const Duration(seconds: 4)}) async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform).timeout(timeout);
      }
      final rc = FirebaseRemoteConfig.instance;
      await rc.setConfigSettings(
        RemoteConfigSettings(fetchTimeout: timeout, minimumFetchInterval: const Duration(minutes: 30)),
      );
      await rc.setDefaults(defaults);
      _rc = rc;
      try {
        await rc.fetchAndActivate().timeout(timeout);
      } catch (_) {
        // offline: last activated or default values are used
      }
      // Pick up changes published while the app is open.
      rc.onConfigUpdated.listen((_) => rc.activate(), onError: (_) {});
    } catch (_) {
      _rc = null; // Firebase not configured: defaults only
    }
  }

  static bool getBool(String key) {
    try {
      final rc = _rc;
      if (rc != null) return rc.getBool(key);
    } catch (_) {}
    final v = defaults[key];
    return v is bool ? v : true;
  }

  static int getInt(String key) {
    try {
      final rc = _rc;
      if (rc != null) return rc.getInt(key);
    } catch (_) {}
    final v = defaults[key];
    return v is int ? v : 0;
  }

  static String getString(String key) {
    try {
      final rc = _rc;
      if (rc != null) {
        final s = rc.getString(key).trim();
        if (s.isNotEmpty) return s;
      }
    } catch (_) {}
    return '${defaults[key] ?? ''}';
  }

  static String get termsUrl => getString('terms_url');
  static String get privacyUrl => getString('privacy_url');
}
