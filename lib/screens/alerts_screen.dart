import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/gold_math.dart';
import '../core/theme.dart';
import '../l10n/strings.dart';
import '../services/alert_service.dart';
import '../services/store_prompts.dart';
import '../state/alerts.dart';
import '../state/prices.dart';
import '../widgets/common.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AlertController>();
    final p = context.watch<PriceController>();
    final scheme = Theme.of(context).colorScheme;
    final list = a.alerts.reversed.toList();
    return Scaffold(
      appBar: AppBar(title: Text(context.t('alerts_title'))),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-alert'),
        onPressed: () => showAddAlert(context),
        icon: const Icon(Icons.add_alert),
        label: Text(context.t('new_alert'), style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: list.length + 3,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, j) {
                if (j == 0) return const _DailyCard();
                if (j == 1) {
                  if (list.isNotEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.notifications_active_outlined, size: 56, color: GoldColors.gold.withValues(alpha: .7)),
                      const SizedBox(height: 10),
                      Text(context.t('no_alerts'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text(
                        context.t('no_alerts_body'),
                        textAlign: TextAlign.center,
                        style: TextStyle(height: 1.6, color: scheme.onSurface.withValues(alpha: .65)),
                      ),
                    ]),
                  );
                }
                final i = j - 2;
                if (i == list.length) {
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (list.isNotEmpty)
                      Text(
                        context.t('alerts_note'),
                        style: TextStyle(fontSize: 12, height: 1.6, color: scheme.onSurface.withValues(alpha: .6)),
                      ),
                    const SizedBox(height: 10),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.widgets_outlined, size: 18, color: GoldColors.goldDeep),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(context.t('widget_tip'),
                            style: TextStyle(fontSize: 12, height: 1.6, color: scheme.onSurface.withValues(alpha: .7))),
                      ),
                    ]),
                  ]);
                }
                final x = list[i];
                final c = x.c;
                final q = p.quote;
                final r = q?.rate(c.currency);
                final now = q == null || r == null ? null : gramPrice(usdPerOunce: q.xau, usdToLocal: r, karat: x.karat);
                return Dismissible(
                  key: ValueKey(x.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: AlignmentDirectional.centerEnd,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(color: GoldColors.down, borderRadius: BorderRadius.circular(18)),
                    child: const Icon(Icons.delete_outline, color: Colors.white),
                  ),
                  onDismissed: (_) async {
                    await a.remove(x.id);
                    await syncAlertWork(a.anyEnabled);
                  },
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
                      child: Row(children: [
                        Icon(x.above ? Icons.trending_up : Icons.trending_down,
                            color: x.above ? GoldColors.up : GoldColors.down),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(
                              context.t('alert_row', {
                                'f': c.flag,
                                'k': '${x.karat}',
                                'dir': context.t(x.above ? 'above_short' : 'below_short'),
                                'v': moneyIn(x.target, c),
                              }),
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            if (x.firedAt != null)
                              Text(
                                context.t('fired_at', {'d': DateFormat('d MMM h:mm a', Lang.code).format(x.firedAt!)}) +
                                    (x.firedPrice == null
                                        ? ''
                                        : context.t('fired_price', {'v': money(x.firedPrice!, c.decimals)})),
                                style: const TextStyle(fontSize: 12, color: GoldColors.up, fontWeight: FontWeight.w700),
                              )
                            else if (now != null)
                              Text(context.t('price_now', {'v': moneyIn(now, c)}),
                                  style: TextStyle(fontSize: 12, color: scheme.onSurface.withValues(alpha: .6))),
                          ]),
                        ),
                        Switch(
                          value: x.enabled,
                          onChanged: (on) async {
                            await a.toggle(x.id, on);
                            await syncAlertWork(a.anyEnabled);
                          },
                        ),
                        IconButton(
                          tooltip: context.t('delete'),
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            await a.remove(x.id);
                            await syncAlertWork(a.anyEnabled);
                          },
                        ),
                      ]),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

Future<void> showAddAlert(BuildContext context) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _AddAlertSheet(),
  );
  if (ok == true && context.mounted) {
    final granted = await Notifier.instance.requestPermission();
    if (!granted && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Lang.t('enable_notif'))),
      );
    } else {
      await StorePrompts.maybeAskReview();
    }
  }
}

class _AddAlertSheet extends StatefulWidget {
  const _AddAlertSheet();
  @override
  State<_AddAlertSheet> createState() => _AddAlertSheetState();
}

class _AddAlertSheetState extends State<_AddAlertSheet> {
  int karat = 21;
  bool above = true;
  final target = TextEditingController();

  @override
  void initState() {
    super.initState();
    final p = context.read<PriceController>();
    final now = p.gram(karat);
    if (now != null) target.text = (now * 1.01).toStringAsFixed(p.country.decimals);
  }

  @override
  void dispose() {
    target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PriceController>();
    final c = p.country;
    final now = p.gram(karat);
    final t = parseNum(target.text);
    String? hint;
    if (t != null && now != null) {
      if (above && t <= now) hint = context.t('hint_above');
      if (!above && t >= now) hint = context.t('hint_below');
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(context.t('alert_for', {'f': c.flag, 'c': c.label}), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        KaratPicker(
          value: karat,
          onChanged: (k) => setState(() {
            karat = k;
            final n = p.gram(k);
            if (n != null) target.text = (n * (above ? 1.01 : .99)).toStringAsFixed(c.decimals);
          }),
        ),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment(value: true, label: Text(context.t('when_up')), icon: const Icon(Icons.trending_up)),
            ButtonSegment(value: false, label: Text(context.t('when_down')), icon: const Icon(Icons.trending_down)),
          ],
          selected: {above},
          onSelectionChanged: (s) => setState(() {
            above = s.first;
            final n = p.gram(karat);
            if (n != null) target.text = (n * (above ? 1.01 : .99)).toStringAsFixed(c.decimals);
          }),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('alert-target'),
          controller: target,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: context.t('target_price'), suffixText: c.unitText),
        ),
        if (now != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(context.t('current_price', {'v': moneyIn(now, c)}), style: const TextStyle(fontSize: 13)),
          ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(hint, style: const TextStyle(fontSize: 12, color: GoldColors.goldDeep)),
          ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('save-alert'),
          onPressed: t == null || t <= 0
              ? null
              : () async {
                  final a = context.read<AlertController>();
                  await a.add(country: c.code, karat: karat, above: above, target: t);
                  await syncAlertWork(true);
                  if (context.mounted) Navigator.pop(context, true);
                },
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          child: Text(context.t('save_alert'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        ),
      ]),
    );
  }
}

/// Opt-in daily summary notification, with the hour it arrives.
class _DailyCard extends StatelessWidget {
  const _DailyCard();

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AlertController>();
    final c = context.select<PriceController, String>((p) => p.country.label);
    final d = a.daily;
    final scheme = Theme.of(context).colorScheme;
    final time = MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour: d.hour, minute: 0));
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.wb_sunny_outlined, color: GoldColors.goldDeep),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('daily_title'), style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(context.t('daily_sub', {'c': c}),
                    style: TextStyle(fontSize: 12, height: 1.5, color: scheme.onSurface.withValues(alpha: .65))),
              ]),
            ),
            Switch(
              key: const Key('daily-switch'),
              value: d.on,
              onChanged: (on) async {
                await a.setDaily(on: on);
                await syncAlertWork(a.anyEnabled);
                if (on) {
                  final granted = await Notifier.instance.requestPermission();
                  if (!granted && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(Lang.t('enable_notif'))));
                  }
                }
              },
            ),
          ]),
          if (d.on)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 34),
              child: Row(children: [
                Text(context.t('daily_time', {'t': time}), style: const TextStyle(fontSize: 13)),
                const Spacer(),
                TextButton(
                  onPressed: () async {
                    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: d.hour, minute: 0));
                    if (t != null) await a.setDaily(hour: t.hour);
                  },
                  child: Text(context.t('daily_change_time')),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
