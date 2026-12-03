import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../core/format.dart';
import '../l10n/strings.dart';
import '../state/alerts.dart';
import 'price_service.dart';
import 'widget_sync.dart';

/// The one background job: price alerts, the daily summary and the home-screen widget.
/// (Name kept from 1.0 so existing schedules carry over.)
const alertTask = 'gold.price_alerts';

/// Set by GoldWidgetProvider.kt when a widget is on the home screen.
const widgetOnKey = 'widget_on';

/// Shows price-alert and daily-summary notifications.
class Notifier {
  Notifier._();
  static final instance = Notifier._();
  final plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static AndroidNotificationDetails get _alerts => AndroidNotificationDetails(
        'price_alerts',
        Lang.t('ch_alerts'),
        channelDescription: Lang.t('ch_alerts_desc'),
        importance: Importance.high,
        priority: Priority.high,
        color: const Color(0xFFD4A537),
      );

  static AndroidNotificationDetails get _daily => AndroidNotificationDetails(
        'daily_summary',
        Lang.t('ch_daily'),
        channelDescription: Lang.t('ch_daily_desc'),
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        color: const Color(0xFFD4A537),
      );

  Future<void> init() async {
    if (_ready) return;
    await plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_stat_gold')),
    );
    _ready = true;
  }

  Future<bool> requestPermission() async {
    await init();
    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }

  Future<void> showFired(PriceAlert a) async {
    await init();
    final c = a.c;
    final now = a.firedPrice == null ? '' : Lang.t('n_now', {'v': moneyIn(a.firedPrice!, c)});
    await plugin.show(
      id: 1000 + a.id,
      title: Lang.t(a.above ? 'n_up' : 'n_down', {'f': c.flag}),
      body: Lang.t('n_body', {'k': '${a.karat}', 'v': '${money(a.target, c.decimals)} ${c.unitText}', 'now': now}),
      notificationDetails: NotificationDetails(android: _alerts),
    );
  }

  Future<void> showDaily(Snapshot s) async {
    await init();
    final c = s.country;
    final ch = s.change;
    final change = ch == null ? '' : ' (${ch >= 0 ? '▲' : '▼'} ${percent(ch)})';
    await plugin.show(
      id: 900,
      title: Lang.t('d_title', {'f': c.flag, 'c': c.label}),
      body: Lang.t('d_body', {'v21': moneyIn(s.g21, c), 'v24': moneyIn(s.g24, c), 'ch': change}),
      notificationDetails: NotificationDetails(android: _daily),
    );
  }
}

/// Background run (WorkManager, about every 30 minutes while any feature needs it).
@pragma('vm:entry-point')
void alertDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      Lang.code = prefs.getString('lang') ?? 'ar';
      await initializeDateFormatting(Lang.code);
      final store = AlertStore(prefs);
      final alerts = store.load();
      final daily = DailySettings(prefs);
      final now = DateTime.now();
      final needAlerts = alerts.any((a) => a.enabled);
      final needDaily = daily.due(now);
      final widget = prefs.getBool(widgetOnKey) ?? false;
      if (!needAlerts && !needDaily && !widget) return true;

      final quote = await PriceService(prefs).fetch();
      final snap = Snapshot.from(prefs, quote);
      if (widget && snap != null) await WidgetSync.push(snap);
      if (needAlerts) {
        final r = evaluateAlerts(alerts, quote);
        if (r.fired.isNotEmpty) {
          await store.save(r.updated);
          for (final a in r.fired) {
            await Notifier.instance.showFired(a);
          }
        }
      }
      if (needDaily && snap != null) {
        await Notifier.instance.showDaily(snap);
        await daily.markSent(now);
      }
      return true;
    } catch (e) {
      debugPrint('gold worker: $e');
      return true; // try again on the next period, not with backoff
    }
  });
}

/// Keeps the periodic job registered only while alerts, the daily summary or a
/// home-screen widget need it.
Future<void> syncAlertWork(bool anyAlertEnabled) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final need = anyAlertEnabled || DailySettings(prefs).on || (prefs.getBool(widgetOnKey) ?? false);
    await Workmanager().initialize(alertDispatcher);
    if (need) {
      await Workmanager().registerPeriodicTask(
        alertTask,
        alertTask,
        frequency: const Duration(minutes: 30),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } else {
      await Workmanager().cancelByUniqueName(alertTask);
    }
  } catch (e) {
    debugPrint('syncAlertWork: $e');
  }
}
