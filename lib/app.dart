import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/theme.dart';
import 'l10n/strings.dart';
import 'screens/alerts_screen.dart';
import 'screens/calculator_screen.dart';
import 'screens/chart_screen.dart';
import 'screens/prices_screen.dart';
import 'services/alert_service.dart';
import 'services/store_prompts.dart';
import 'services/widget_sync.dart';
import 'state/alerts.dart';
import 'state/prices.dart';
import 'ads/ads.dart';

final navigatorKey = GlobalKey<NavigatorState>();
final messengerKey = GlobalKey<ScaffoldMessengerState>();

class GoldApp extends StatelessWidget {
  const GoldApp({super.key});

  @override
  Widget build(BuildContext context) {
    final mode = context.select<PriceController, int>((p) => p.themeMode);
    final lang = context.select<PriceController, String>((p) => p.lang);
    return MaterialApp(
      navigatorObservers: [Ads.observer],
      builder: (context, child) => AdsFrame(child: child!),
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: messengerKey,
      title: Lang.t('app'),
      debugShowCheckedModeBanner: false,
      theme: GoldTheme.light(),
      darkTheme: GoldTheme.dark(),
      themeMode: const [ThemeMode.system, ThemeMode.light, ThemeMode.dark][mode.clamp(0, 2)],
      locale: Locale(lang),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int tab = 0;
  late final PriceController _prices;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _prices = context.read<PriceController>();
    _prices.addListener(_checkAlerts);
    // start after the first frame: refreshing notifies listeners, which must not happen during build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _prices.start();
      if (_prices.autoRefresh) {
        StorePrompts.checkUpdate(messengerKey, readyText: Lang.t('update_ready'), restartText: Lang.t('restart'));
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _prices.removeListener(_checkAlerts);
    _prices.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final prices = _prices;
    if (state == AppLifecycleState.resumed) {
      prices.start();
      final alerts = context.read<AlertController>();
      alerts.reload().then((_) => syncAlertWork(alerts.anyEnabled));
    } else if (state == AppLifecycleState.paused) {
      prices.stop();
    }
  }

  DateTime? _checkedFor;
  String? _widgetFor;

  /// While the app is open, alerts are checked on every fresh quote, and the
  /// home-screen widget gets the latest price, country and language.
  Future<void> _checkAlerts() async {
    final q = _prices.quote;
    if (q == null) return;
    final g24 = _prices.gram(24);
    final key = '${q.fetchedAt}|${_prices.country.code}|${_prices.lang}|${_prices.history.length}';
    if (g24 != null && key != _widgetFor && _prices.autoRefresh) {
      _widgetFor = key;
      WidgetSync.push(Snapshot(
        country: _prices.country,
        g21: _prices.gram(21)!,
        g24: g24,
        change: _prices.change,
        at: q.sourceAt,
      ));
    }
    if (q.fromHistory || q.fetchedAt == _checkedFor) return;
    _checkedFor = q.fetchedAt;
    if (!mounted) return;
    final alerts = context.read<AlertController>();
    final fired = await alerts.check(q);
    for (final a in fired) {
      await Notifier.instance.showFired(a);
    }
    if (fired.isNotEmpty) await syncAlertWork(alerts.anyEnabled);
  }

  void go(int i) => setState(() => tab = i);

  @override
  Widget build(BuildContext context) {
    const pages = [PricesScreen(), ChartScreen(), CalculatorScreen(), AlertsScreen()];
    context.select<PriceController, String>((p) => p.lang);
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: [
          NavigationDestination(
              icon: const Icon(Icons.payments_outlined), selectedIcon: const Icon(Icons.payments), label: Lang.t('nav_prices')),
          NavigationDestination(icon: const Icon(Icons.show_chart), label: Lang.t('nav_chart')),
          NavigationDestination(
              icon: const Icon(Icons.calculate_outlined), selectedIcon: const Icon(Icons.calculate), label: Lang.t('nav_calc')),
          NavigationDestination(
              icon: const Icon(Icons.notifications_outlined),
              selectedIcon: const Icon(Icons.notifications),
              label: Lang.t('nav_alerts')),
        ],
      ),
    );
  }
}
