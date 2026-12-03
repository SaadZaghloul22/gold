import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/format.dart';
import '../core/gold_math.dart';
import '../data/countries.dart';
import '../l10n/strings.dart';
import 'price_service.dart';

/// What the home-screen widget and the daily summary show: the saved country's
/// 21K and 24K gram prices and the change since the previous daily close.
@immutable
class Snapshot {
  const Snapshot({required this.country, required this.g21, required this.g24, required this.at, this.change});
  final Country country;
  final double g21;
  final double g24;
  final double? change;
  final DateTime at;

  /// Built from a quote and the daily history cached in [prefs] (no network).
  static Snapshot? from(SharedPreferences prefs, Quote q) {
    final c = countryByCode(prefs.getString('country'));
    final r = q.rate(c.currency);
    if (r == null) return null;
    final g24 = gramPrice(usdPerOunce: q.xau, usdToLocal: r);
    double? change;
    try {
      final raw = prefs.getString('history_v1');
      if (raw != null) {
        final h = PriceService.parseHistory(jsonDecode(raw) as Map<String, dynamic>);
        final ref = q.fromHistory ? q.sourceAt : DateTime.now();
        final today = DateTime(ref.year, ref.month, ref.day);
        for (var i = h.length - 1; i >= 0; i--) {
          if (h[i].day.isBefore(today)) {
            final prev = h[i].local(c.currency);
            if (prev != null) change = percentChange(prev, g24);
            break;
          }
        }
      }
    } catch (e) {
      debugPrint('snapshot history: $e');
    }
    return Snapshot(country: c, g21: g24 * purity(21), g24: g24, change: change, at: q.sourceAt);
  }
}

/// Writes the widget data to shared preferences (read by GoldWidgetProvider.kt from
/// the same "FlutterSharedPreferences" file) and asks Android to redraw the widget.
/// From the background worker the redraw request is not available; the widget then
/// picks the new data up on its own 30-minute update.
class WidgetSync {
  WidgetSync._();
  static const _channel = MethodChannel('gold/widget');

  /// Keys read by GoldWidgetProvider.kt.
  static Map<String, String> data(Snapshot s) {
    final c = s.country;
    final ch = s.change;
    return {
      'w_country': '${c.flag} ${c.label}',
      'w_time': DateFormat('h:mm a', Lang.code).format(s.at),
      'w_l1': Lang.t('w_21'),
      'w_v1': moneyIn(s.g21, c),
      'w_l2': Lang.t('w_24'),
      'w_v2': moneyIn(s.g24, c),
      'w_change': ch == null ? '' : percent(ch),
      'w_dir': ch == null || ch.abs() < 0.005 ? 'flat' : (ch > 0 ? 'up' : 'down'),
      'w_rtl': Lang.ar ? '1' : '0',
    };
  }

  static Future<void> push(Snapshot s) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final e in data(s).entries) {
        await prefs.setString(e.key, e.value);
      }
    } catch (e) {
      debugPrint('widget data: $e');
      return;
    }
    try {
      await _channel.invokeMethod<void>('update');
    } catch (_) {
      // background isolate or tests: no channel; the widget refreshes on its own
    }
  }
}
