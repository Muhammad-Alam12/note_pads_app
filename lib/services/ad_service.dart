import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import 'remote_config_service.dart';

/// Every place an ad can appear. Each can be switched off in Settings.
enum AdSlot {
  splash('App open on launch', AdKind.appOpen),
  resume('App open when you come back', AdKind.appOpen),
  onboarding('After onboarding', AdKind.interstitial),
  navigation('Opening any screen', AdKind.interstitial),
  action('Export, share & print', AdKind.interstitial),
  newNote('Creating a new note', AdKind.interstitial),
  save('Saving (notes, expenses, khata)', AdKind.interstitial),
  bottomNav('Bottom navigation tabs', AdKind.interstitial),
  quickCreate('Home quick create & Create menu', AdKind.interstitial),
  desk('Your desk tiles', AdKind.interstitial),
  newDocument('New document templates', AdKind.interstitial),
  expense('Expenses', AdKind.interstitial),
  khata('Khata', AdKind.interstitial),
  bannerOnboarding('Banner: Onboarding', AdKind.banner),
  bannerHome('Banner: Home', AdKind.banner),
  bannerNotes('Banner: Notes & lists', AdKind.banner),
  bannerDocs('Banner: Documents & sheets', AdKind.banner),
  bannerMoney('Banner: Expenses & khata', AdKind.banner),
  bannerHabits('Banner: Habits & Today', AdKind.banner),
  bannerSettings('Banner: Settings', AdKind.banner);

  const AdSlot(this.label, this.kind);
  final String label;
  final AdKind kind;

  /// Firebase Remote Config key, e.g. bottomNav -> ad_bottom_nav.
  String get remoteKey => 'ad_${name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}')}';
}

enum AdKind { appOpen, interstitial, banner }

/// Google AdMob: app-open, interstitial and banner ads. An ad shows only
/// when Firebase Remote Config allows it (ads_enabled + `ad_<placement>`) and
/// the user's own switches in Settings allow it. Ad unit ids also come from
/// Remote Config. Everything is wrapped so ads can never crash the app.
class AdService {
  static bool get supported => !kIsWeb && Platform.isAndroid;
  static AppSettings? _settings;
  static bool _ready = false;
  static final Completer<void> _started = Completer<void>();

  static InterstitialAd? _inter;
  static bool _interLoading = false;
  static AppOpenAd? _open;
  static DateTime? _openLoadedAt;
  static bool _openLoading = false;
  static bool _showing = false;
  static DateTime _lastFullScreen = DateTime.fromMillisecondsSinceEpoch(0);
  static DateTime _skipResumeUntil = DateTime.fromMillisecondsSinceEpoch(0);

  /// Minimum gap between two full-screen ads (Remote Config, default 30 s).
  static Duration get gap {
    final g = RemoteConfigService.getInt('ads_interstitial_gap_seconds');
    return Duration(seconds: g < 0 ? 0 : g);
  }

  static String get _appOpenId => RemoteConfigService.getString('admob_app_open_id');
  static String get _interstitialId => RemoteConfigService.getString('admob_interstitial_id');
  static String get _bannerId => RemoteConfigService.getString('admob_banner_id');

  /// Starts Firebase + AdMob in the background. Call after runApp; it
  /// never blocks the first frame and never throws.
  static Future<void> init(AppSettings settings) async {
    _settings = settings;
    RemoteConfigService.addSlotKeys(AdSlot.values.map((e) => e.remoteKey));
    try {
      await RemoteConfigService.init();
      if (!supported || !RemoteConfigService.getBool('ads_enabled')) return;
      await MobileAds.instance.initialize().timeout(const Duration(seconds: 8));
      _ready = true;
      if (_anyOn(AdKind.interstitial)) _loadInterstitial();
      if (_anyOn(AdKind.appOpen)) _loadAppOpen();
    } catch (_) {
      _ready = false;
    } finally {
      if (!_started.isCompleted) _started.complete();
    }
  }

  static bool _anyOn(AdKind k) => AdSlot.values.where((s) => s.kind == k).any(enabled);

  static bool enabled(AdSlot slot) {
    final s = _settings;
    if (!supported || !_ready || s == null) return false;
    // Controlled only from Firebase Remote Config.
    return RemoteConfigService.getBool('ads_enabled') && RemoteConfigService.getBool(slot.remoteKey);
  }

  /// Call before leaving the app on purpose (camera, file picker, share
  /// sheet, scanner) so coming back doesn't trigger a resume ad.
  static void skipNextResume() => _skipResumeUntil = DateTime.now().add(const Duration(minutes: 5));

  static void _loadInterstitial() {
    if (!_ready || _inter != null || _interLoading) return;
    _interLoading = true;
    try {
      InterstitialAd.load(
        adUnitId: _interstitialId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _inter = ad;
            _interLoading = false;
          },
          onAdFailedToLoad: (_) {
            _interLoading = false;
            Future.delayed(const Duration(seconds: 45), _loadInterstitial);
          },
        ),
      );
    } catch (_) {
      _interLoading = false;
    }
  }

  static void _loadAppOpen() {
    if (!_ready || _openLoading) return;
    if (_open != null && DateTime.now().difference(_openLoadedAt!) < const Duration(hours: 4)) return;
    _open?.dispose();
    _open = null;
    _openLoading = true;
    try {
      AppOpenAd.load(
        adUnitId: _appOpenId,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            _open = ad;
            _openLoadedAt = DateTime.now();
            _openLoading = false;
          },
          onAdFailedToLoad: (_) {
            _openLoading = false;
            Future.delayed(const Duration(seconds: 60), _loadAppOpen);
          },
        ),
      );
    } catch (_) {
      _openLoading = false;
    }
  }

  static bool get _cooledDown => DateTime.now().difference(_lastFullScreen) >= gap;

  /// Shows an interstitial for [slot] if one is ready; completes when the
  /// ad is closed (or straight away when no ad is shown).
  static Future<void> interstitial(AdSlot slot) async {
    if (!enabled(slot) || _showing || !_cooledDown) return;
    final ad = _inter;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _inter = null;
    final done = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _showing = true,
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _finishFullScreen();
        if (!done.isCompleted) done.complete();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        _showing = false;
        _loadInterstitial();
        if (!done.isCompleted) done.complete();
      },
    );
    try {
      await ad.show();
    } catch (_) {
      if (!done.isCompleted) done.complete();
    }
    return done.future.timeout(const Duration(minutes: 2), onTimeout: () {});
  }

  /// Shows an app-open ad. On launch it waits up to [wait] for one to load.
  static Future<void> appOpen(AdSlot slot, {Duration? wait}) async {
    if (!supported || _settings == null) return;
    if (slot == AdSlot.splash) {
      // On launch, give Firebase + AdMob a moment to start.
      try {
        await _started.future.timeout(const Duration(seconds: 5));
      } catch (_) {}
      wait ??= Duration(seconds: RemoteConfigService.getInt('ads_splash_wait_seconds').clamp(0, 8));
    }
    wait ??= Duration.zero;
    if (!enabled(slot) || _showing) return;
    if (slot == AdSlot.resume && (DateTime.now().isBefore(_skipResumeUntil) || !_cooledDown)) return;
    final until = DateTime.now().add(wait);
    while (_open == null && DateTime.now().isBefore(until)) {
      _loadAppOpen();
      await Future.delayed(const Duration(milliseconds: 150));
    }
    final ad = _open;
    if (ad == null) {
      _loadAppOpen();
      return;
    }
    _open = null;
    final done = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _showing = true,
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _finishFullScreen();
        _loadAppOpen();
        if (!done.isCompleted) done.complete();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        _showing = false;
        _loadAppOpen();
        if (!done.isCompleted) done.complete();
      },
    );
    try {
      await ad.show();
    } catch (_) {
      if (!done.isCompleted) done.complete();
    }
    return done.future.timeout(const Duration(minutes: 2), onTimeout: () {});
  }

  static void _finishFullScreen() {
    _showing = false;
    _lastFullScreen = DateTime.now();
    // Closing a full-screen ad resumes the activity; don't chain a resume ad.
    _skipResumeUntil = DateTime.now().add(const Duration(seconds: 3));
    _loadInterstitial();
  }

  /// Runs [action] after an interstitial for [slot] (if any is shown).
  static Future<void> then(AdSlot slot, FutureOr<void> Function() action) async {
    await interstitial(slot);
    await action();
  }
}

/// An adaptive banner for [slot]; takes no space when ads are off.
class AdBanner extends StatefulWidget {
  const AdBanner(this.slot, {super.key});
  final AdSlot slot;

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _ad;
  bool _loaded = false;
  int? _width;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeLoad();
  }

  Future<void> _maybeLoad() async {
    if (!AdService.enabled(widget.slot)) return;
    final w = MediaQuery.of(context).size.width.truncate();
    if (_ad != null && _width == w) return;
    _width = w;
    _ad?.dispose();
    _ad = null;
    _loaded = false;
    AdSize? size;
    try {
      size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(w);
    } catch (_) {
      size = AdSize.banner;
    }
    if (!mounted || size == null) return;
    final ad = BannerAd(
      adUnitId: AdService._bannerId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (a, _) {
          a.dispose();
          if (mounted) setState(() => _ad = null);
        },
      ),
    );
    _ad = ad;
    try {
      await ad.load();
    } catch (_) {
      ad.dispose();
      if (mounted) setState(() => _ad = null);
    }
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild when settings change so switching off hides it at once.
    context.select<AppStore, String>((s) => '${s.settings.adsEnabled}${s.settings.adsOff.join()}');
    if (!AdService.enabled(widget.slot)) return const SizedBox.shrink();
    if (_ad == null) WidgetsBinding.instance.addPostFrameCallback((_) => _maybeLoad());
    final ad = _ad;
    if (ad == null || !_loaded) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
