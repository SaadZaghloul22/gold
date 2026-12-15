import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../widgets/common.dart';
import '../ads/ads.dart';

const appVersion = '1.2.0';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: .7);
    TextStyle body() => TextStyle(height: 1.7, color: muted);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('about'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(context.t('app'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          Text(context.t('version_line', {'v': appVersion}), style: body()),
          SectionTitle(context.t('how_title')),
          Text(context.t('how_body'), style: body()),
          SectionTitle(context.t('sources_title')),
          Text(context.t('sources_body'), style: body()),
          SectionTitle(context.t('note_title')),
          Text(disclaimerText, style: body()),
          const AdsPrivacyTile(),
          SectionTitle(context.t('privacy_title')),
          Text(context.t('privacy_body'), style: body()),
          SectionTitle(context.t('zakat_title')),
          Text(context.t('zakat_about'), style: body()),
        ],
      ),
    );
  }
}
