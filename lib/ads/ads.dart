// Shared AdMob integration (copied into each app as lib/ads/ads.dart).
//
// - Consent first (Google UMP: shows the GDPR/US-states message only where required),
//   then the SDK starts and ads load.
// - One adaptive banner pinned under every screen (AdsFrame), hidden while the
//   keyboard is open or before an ad has loaded, so layouts never jump to an empty box.
// - Interstitials only at natural breaks (coming back from a screen, finishing a task),
//   capped: never in the first minute, at least two minutes apart, every third break.
// - Everything is a no-op off Android and in tests (Ads.init is only called from main).
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// The AdMob ad unit ids of one app.
class AdIds {
  final String banner;
  final String interstitial;
  const AdIds(this.banner, this.interstitial);
}

class Ads {
  Ads._();

  /// Google's public test units, used in debug builds so real ads are never clicked in development.
  static const _testIds = AdIds('ca-app-pub-3940256099942544/9214589741', 'ca-app-pub-3940256099942544/1033173712');

  static bool _enabled = false;
  static AdIds _ids = _testIds;

  /// True once consent allows ads and the SDK has started.
  static final ready = ValueNotifier<bool>(false);

  static InterstitialAd? _interstitial;
  static bool _loading = false;
  static int _breaks = 0;
  static DateTime _startedAt = DateTime.now();
  static DateTime _lastShown = DateTime.fromMillisecondsSinceEpoch(0);

  static const _quietStart = Duration(seconds: 60);
  static const _minGap = Duration(minutes: 2);
  static const _everyBreaks = 3;

  /// Starts consent and the SDK in the background; call once from main().
  static Future<void> init(AdIds ids) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android || _enabled) return;
    _enabled = true;
    _ids = kReleaseMode ? ids : _testIds;
    _startedAt = DateTime.now();
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () => ConsentForm.loadAndShowConsentFormIfRequired((_) => _start()),
        (_) => _start(),
      );
    } catch (_) {
      _start();
    }
  }

  static Future<void> _start() async {
    if (ready.value) return;
    try {
      if (!await ConsentInformation.instance.canRequestAds()) return;
      await MobileAds.instance.initialize();
      ready.value = true;
      _loadInterstitial();
    } catch (_) {
      // Ads are optional: the app keeps working without them.
    }
  }

  static String get bannerId => _ids.banner;

  static void _loadInterstitial() {
    if (!ready.value || _loading || _interstitial != null) return;
    _loading = true;
    InterstitialAd.load(
      adUnitId: _ids.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loading = false;
          _interstitial = ad;
        },
        onAdFailedToLoad: (_) => _loading = false,
      ),
    );
  }

  /// A natural pause (task finished, came back from a screen). Shows an interstitial
  /// only when the caps allow it.
  static void onBreak() {
    if (!ready.value) return;
    _breaks++;
    final now = DateTime.now();
    final ad = _interstitial;
    if (_breaks % _everyBreaks != 0 ||
        now.difference(_startedAt) < _quietStart ||
        now.difference(_lastShown) < _minGap ||
        ad == null) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    _lastShown = now;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        _loadInterstitial();
      },
    );
    ad.show();
  }

  /// Counts every return from a pushed screen as a break.
  static final NavigatorObserver observer = _BreakObserver();

  /// Whether the user must be offered a way to change their ad consent (EEA, UK…).
  static Future<bool> privacyOptionsRequired() async {
    if (!_enabled) return false;
    try {
      return await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  static void showPrivacyOptions() {
    try {
      ConsentForm.showPrivacyOptionsForm((_) => _start());
    } catch (_) {}
  }
}

class _BreakObserver extends NavigatorObserver {
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) Ads.onBreak();
  }
}

/// Puts the app above a bottom banner. Use as MaterialApp.builder.
class AdsFrame extends StatelessWidget {
  final Widget child;
  const AdsFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) => _Framed(child: child);
}

class _Framed extends StatefulWidget {
  final Widget child;
  const _Framed({required this.child});

  @override
  State<_Framed> createState() => _FramedState();
}

class _FramedState extends State<_Framed> {
  BannerAd? _ad;
  bool _loaded = false;
  int _width = 0;

  @override
  void initState() {
    super.initState();
    Ads.ready.addListener(_maybeLoad);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeLoad();
  }

  void _maybeLoad() {
    if (!mounted || !Ads.ready.value) return;
    final w = MediaQuery.sizeOf(context).width.truncate();
    if (w > 0 && w != _width) {
      _width = w;
      _load();
    }
  }

  Future<void> _load() async {
    final orientation = MediaQuery.orientationOf(context);
    final size = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(orientation, _width);
    if (!mounted || size == null) return;
    await _ad?.dispose();
    _loaded = false;
    final ad = BannerAd(
      adUnitId: Ads.bannerId,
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
    setState(() => _ad = ad);
    await ad.load();
  }

  @override
  void dispose() {
    Ads.ready.removeListener(_maybeLoad);
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    final show = ad != null && _loaded && MediaQuery.viewInsetsOf(context).bottom == 0;
    // The tree shape never changes, so the app's navigator keeps its state when the banner appears.
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Column(children: [
        Expanded(child: MediaQuery.removePadding(context: context, removeBottom: show, child: widget.child)),
        if (show)
          SafeArea(
            top: false,
            child: SizedBox(
              width: ad.size.width.toDouble(),
              height: ad.size.height.toDouble(),
              child: AdWidget(ad: ad),
            ),
          ),
      ]),
    );
  }
}

/// "Ad privacy options" row for the settings screen; shown only where consent rules apply.
class AdsPrivacyTile extends StatelessWidget {
  const AdsPrivacyTile({super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: Ads.privacyOptionsRequired(),
        builder: (context, snap) {
          if (snap.data != true) return const SizedBox.shrink();
          final ar = Localizations.localeOf(context).languageCode == 'ar';
          return ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(ar ? 'خيارات الخصوصية للإعلانات' : 'Ad privacy options'),
            onTap: Ads.showPrivacyOptions,
          );
        },
      );
}
