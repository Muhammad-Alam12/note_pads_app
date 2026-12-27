import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../config/ad_ids.dart';
import '../models.dart';
import '../store.dart';

/// Every place an ad can appear. Each can be switched off in Settings.
enum AdSlot {
  splash('App open on launch', AdKind.appOpen),
  resume('App open when you come back', AdKind.appOpen),
  onboarding('After onboarding', AdKind.interstitial),
  bottomNav('Bottom navigation tabs', AdKind.interstitial),
  quickCreate('Home quick create & Create menu', AdKind.interstitial),
  desk('Your desk tiles', AdKind.interstitial),
  newDocument('New document templates', AdKind.interstitial),
  expense('Expenses', AdKind.interstitial),
  khata('Khata', AdKind.interstitial),
  bannerHome('Banner: Home', AdKind.banner),
  bannerNotes('Banner: Notes & lists', AdKind.banner),
  bannerDocs('Banner: Documents & sheets', AdKind.banner),
  bannerMoney('Banner: Expenses & khata', AdKind.banner),
  bannerHabits('Banner: Habits & Today', AdKind.banner),
  bannerSettings('Banner: Settings', AdKind.banner);

  const AdSlot(this.label, this.kind);
  final String label;
  final AdKind kind;
}

enum AdKind { appOpen, interstitial, banner }

/// Google AdMob: app-open, interstitial and banner ads, with a master
/// switch and a per-placement switch read from [AppSettings].
class AdService {
  static bool get supported => !kIsWeb && Platform.isAndroid;
  static AppSettings? _settings;
  static bool _ready = false;

  static InterstitialAd? _inter;
  static bool _interLoading = false;
  static AppOpenAd? _open;
  static DateTime? _openLoadedAt;
  static bool _openLoading = false;
  static bool _showing = false;
  static DateTime _lastFullScreen = DateTime.fromMillisecondsSinceEpoch(0);
  static DateTime _skipResumeUntil = DateTime.fromMillisecondsSinceEpoch(0);

  /// Minimum gap between two full-screen ads (keeps AdMob policy-safe).
  static const gap = Duration(seconds: 30);

  static Future<void> init(AppSettings settings) async {
    _settings = settings;
    if (!supported) return;
    try {
      await MobileAds.instance.initialize();
      _ready = true;
      _loadInterstitial();
      _loadAppOpen();
    } catch (_) {}
  }

  static bool enabled(AdSlot slot) {
    final s = _settings;
    if (!supported || !_ready || s == null) return false;
    return s.adsEnabled && !s.adsOff.contains(slot.name);
  }

  /// Call before leaving the app on purpose (camera, file picker, share
  /// sheet, scanner) so coming back doesn't trigger a resume ad.
  static void skipNextResume() => _skipResumeUntil = DateTime.now().add(const Duration(minutes: 5));

  static void _loadInterstitial() {
    if (!_ready || _inter != null || _interLoading) return;
    _interLoading = true;
    InterstitialAd.load(
      adUnitId: AdIds.interstitial,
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
  }

  static void _loadAppOpen() {
    if (!_ready || _openLoading) return;
    if (_open != null && DateTime.now().difference(_openLoadedAt!) < const Duration(hours: 4)) return;
    _open?.dispose();
    _open = null;
    _openLoading = true;
    AppOpenAd.load(
      adUnitId: AdIds.appOpen,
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
  static Future<void> appOpen(AdSlot slot, {Duration wait = Duration.zero}) async {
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
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(w);
    if (!mounted || size == null) return;
    final ad = BannerAd(
      adUnitId: AdIds.banner,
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
    await ad.load();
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
