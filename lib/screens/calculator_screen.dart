import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../core/gold_math.dart';
import '../core/theme.dart';
import '../data/countries.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';
import '../state/prices.dart';
import '../widgets/common.dart';

class CalculatorScreen extends StatelessWidget {
  const CalculatorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.t('calc_title')),
          bottom: TabBar(
            labelStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w800, fontSize: 15),
            tabs: [Tab(text: context.t('tab_jewelry')), Tab(text: context.t('tab_zakat'))],
          ),
        ),
        body: const TabBarView(children: [_JewelryCalc(), _ZakatCalc()]),
      ),
    );
  }
}

class _NumField extends StatelessWidget {
  const _NumField({required this.label, required this.controller, this.suffix, this.onChanged, this.fieldKey});
  final String label;
  final TextEditingController controller;
  final String? suffix;
  final ValueChanged<String>? onChanged;
  final Key? fieldKey;
  @override
  Widget build(BuildContext context) => TextField(
        key: fieldKey,
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: onChanged,
        decoration: InputDecoration(labelText: label, suffixText: suffix),
      );
}

class _ResultLine extends StatelessWidget {
  const _ResultLine(this.label, this.value, {this.bold = false});
  final String label;
  final String value;
  final bool bold;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
          Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: bold ? 18 : 15)),
        ]),
      );
}

class _JewelryCalc extends StatefulWidget {
  const _JewelryCalc();
  @override
  State<_JewelryCalc> createState() => _JewelryCalcState();
}

class _JewelryCalcState extends State<_JewelryCalc> with AutomaticKeepAliveClientMixin {
  final weight = TextEditingController();
  final work = TextEditingController();
  final vat = TextEditingController(text: '0');
  int karat = 21;
  bool perGram = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    weight.dispose();
    work.dispose();
    vat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.watch<PriceController>();
    final Country c = p.country;
    final price = p.gram(karat);
    final g = parseNum(weight.text) ?? 0;
    final w = parseNum(work.text) ?? 0;
    final v = parseNum(vat.text) ?? 0;
    final r = price == null
        ? null
        : purchase(
            grams: g,
            pricePerGram: price,
            workmanshipPerGram: perGram ? w : 0,
            workmanshipTotal: perGram ? 0 : w,
            vatPercent: v,
          );
    final scheme = Theme.of(context).colorScheme;
    void upd(String _) => setState(() {});

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const Align(alignment: AlignmentDirectional.centerStart, child: CountryButton()),
        const SizedBox(height: 12),
        KaratPicker(value: karat, onChanged: (k) => setState(() => karat = k)),
        const SizedBox(height: 4),
        if (price != null)
          Text(context.t('gram_now', {'k': '$karat', 'v': moneyIn(price, c)}),
              style: TextStyle(fontSize: 13, color: scheme.onSurface.withValues(alpha: .7))),
        const SizedBox(height: 12),
        _NumField(
            label: context.t('weight'), suffix: context.t('gram_unit'), controller: weight, onChanged: upd, fieldKey: const Key('calc-grams')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: _NumField(
              label: perGram ? context.t('work_per_gram') : context.t('work_total'),
              suffix: c.unitText,
              controller: work,
              onChanged: upd,
            ),
          ),
          const SizedBox(width: 8),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(context.t('per_gram_short'))),
              ButtonSegment(value: false, label: Text(context.t('total_short'))),
            ],
            selected: {perGram},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => perGram = s.first),
          ),
        ]),
        const SizedBox(height: 12),
        _NumField(label: context.t('vat'), suffix: '%', controller: vat, onChanged: upd),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          for (final x in const ['0', '5', '10', '14', '15'])
            ActionChip(
              label: Text('$x%'),
              onPressed: () => setState(() => vat.text = x),
            ),
        ]),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: r == null
                ? Text(context.t('waiting'))
                : Column(children: [
                    _ResultLine(context.t('gold_value', {'g': grams(g)}), moneyIn(r.gold, c)),
                    _ResultLine(context.t('workmanship'), moneyIn(r.workmanship, c)),
                    _ResultLine(context.t('vat_short'), moneyIn(r.vat, c)),
                    const Divider(height: 18),
                    _ResultLine(context.t('approx_total'), moneyIn(r.total, c), bold: true),
                  ]),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          context.t('jewelry_note'),
          style: TextStyle(fontSize: 12, height: 1.6, color: scheme.onSurface.withValues(alpha: .6)),
        ),
      ],
    );
  }
}

class _ZakatCalc extends StatefulWidget {
  const _ZakatCalc();
  @override
  State<_ZakatCalc> createState() => _ZakatCalcState();
}

/// Dar al-Ifta (Egypt) fatwa explaining the 21K nisab and the pure-gold view.
const nisabFatwaUrl = 'https://www.dar-alifta.org/ar/fatwa/details/21692/';

class _ZakatCalcState extends State<_ZakatCalc> with AutomaticKeepAliveClientMixin {
  final fields = {for (final k in const [24, 22, 21, 18]) k: TextEditingController()};
  bool? _basis21;
  bool _asked = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    for (final f in fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.watch<PriceController>();
    final c = p.country;
    // Egypt follows Dar al-Ifta (85 g of 21K) by default; elsewhere 85 g of pure gold.
    final basis21 = _basis21 ?? c.code == 'EG';
    final p24 = p.gram(24);
    final held = {for (final e in fields.entries) e.key: parseNum(e.value.text) ?? 0.0};
    final z = p24 == null ? null : zakat(gramsByKarat: held, price24PerGram: p24, basis21: basis21);
    final scheme = Theme.of(context).colorScheme;
    if (z != null && z.due > 0 && !_asked) {
      _asked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => StorePrompts.maybeAskReview());
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const Align(alignment: AlignmentDirectional.centerStart, child: CountryButton()),
        const SizedBox(height: 12),
        Text(context.t('zakat_intro'), style: TextStyle(color: scheme.onSurface.withValues(alpha: .75))),
        const SizedBox(height: 10),
        for (final e in fields.entries) ...[
          _NumField(
            label: context.t('gold_karat', {'k': '${e.key}'}),
            suffix: context.t('gram_unit'),
            controller: e.value,
            onChanged: (_) => setState(() {}),
            fieldKey: Key('zakat-${e.key}'),
          ),
          const SizedBox(height: 10),
        ],
        Text(context.t('nisab_basis'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        SegmentedButton<bool>(
          key: const Key('nisab-basis'),
          segments: [
            ButtonSegment(value: false, label: Text(context.t('basis_pure'))),
            ButtonSegment(value: true, label: Text(context.t('basis_21'))),
          ],
          selected: {basis21},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _basis21 = s.first),
        ),
        const SizedBox(height: 6),
        Text(context.t(basis21 ? 'basis_21_desc' : 'basis_pure_desc'),
            style: TextStyle(fontSize: 12, height: 1.6, color: scheme.onSurface.withValues(alpha: .7))),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const Key('nisab-source'),
            onPressed: () => launchUrl(Uri.parse(nisabFatwaUrl), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.open_in_new, size: 16),
            label: Text(context.t('basis_source'), style: const TextStyle(fontSize: 12)),
          ),
        ),
        const SizedBox(height: 4),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: z == null
                ? Text(context.t('waiting'))
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _ResultLine(context.t('pure_gold'), grams(z.pureGrams)),
                    _ResultLine(context.t('value_now'), moneyIn(z.value, c)),
                    _ResultLine(context.t('nisab_line', {'n': context.t(basis21 ? 'nisab_21_n' : 'nisab_pure_n')}),
                        moneyIn(z.nisabPure * p24!, c)),
                    const Divider(height: 18),
                    if (z.reachesNisab)
                      _ResultLine(context.t('zakat_due'), moneyIn(z.due, c), bold: true)
                    else
                      Row(children: [
                        const Icon(Icons.info_outline, size: 18, color: GoldColors.goldDeep),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            z.pureGrams == 0 ? context.t('enter_weights') : context.t('below_nisab', {'g': grams(z.missingGrams)}),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ]),
                  ]),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          context.t('zakat_note'),
          style: TextStyle(fontSize: 12, height: 1.6, color: scheme.onSurface.withValues(alpha: .6)),
        ),
      ],
    );
  }
}
