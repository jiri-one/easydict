import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/dictionary.dart';
import '../desktop_font.dart';
import '../l10n/app_localizations.dart';
import '../version.dart';
import 'linux_window_frame.dart';
import 'logo.dart';

const websiteUrl = 'https://easydict.jiri.one';
const sourceUrl = 'https://github.com/jiri-one/easydict';

/// The notices the GNU FDL licence of the dictionary asks to keep.
const dictionaryNotices = '''
Založeno na svobodném anglicko-českém slovníku, https://www.svobodneslovniky.cz/
Copyright © 2016–2021 xHire
Založeno na projektu GNU/FDL Anglicko-Český slovník, http://slovnik.zcu.cz
Copyright © 2001–2003 Milan Svoboda''';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.dictionary});

  final Dictionary dictionary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final authors =
        (jsonDecode(dictionary.meta['authors'] ?? '[]') as List<Object?>)
            .map((item) => (item! as List<Object?>).first! as String)
            .toList();
    return Scaffold(
      appBar: pageHeader(context, l10n.about),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            const Center(child: Logo(size: 96)),
            const SizedBox(height: 16),
            Text(
              l10n.appTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            Text(
              l10n.version(appVersion),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.slogan, textAlign: TextAlign.center),
            ),
            ListTile(
              leading: const Icon(Icons.public),
              title: Text(l10n.website),
              subtitle: const Text(websiteUrl),
              onTap: () => launchUrl(Uri.parse(websiteUrl)),
            ),
            ListTile(
              leading: const Icon(Icons.code),
              title: Text(l10n.sourceCode),
              subtitle: const Text(sourceUrl),
              onTap: () => launchUrl(Uri.parse(sourceUrl)),
            ),
            ListTile(
              leading: const Icon(Icons.gavel),
              title: Text(l10n.licenses),
              subtitle: const Text(
                'GNU GPL 3, GNU FDL 1.1, GNU GPL 2, CC BY-SA 4.0, MPL 2.0, LGPL 2.1, CC0, Boost, BSD, MIT, MIT-0, Apache 2.0',
              ),
              onTap: () => _showLicenses(context, l10n.appTitle),
            ),
            ListTile(
              leading: const Icon(Icons.volume_up_outlined),
              title: Text(l10n.speak),
              subtitle: const Text(
                'RHVoice • Radek (Radek Zalud, CC0)\n'
                'Piper • LJSpeech (Linda Johnson, public domain) • eSpeak NG\n'
                'hts_engine • miniaudio • UTF8-CPP • RapidXML',
              ),
            ),
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.translate),
                title: Text(l10n.translateText),
                subtitle: Text(l10n.modelCredits),
              ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                l10n.dictionaryData,
                style: theme.textTheme.titleMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(l10n.dataCredits),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SelectableText(
                dictionaryNotices,
                style: theme.textTheme.bodySmall,
              ),
            ),
            ExpansionTile(
              title: Text('${l10n.translators} (${authors.length})'),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [SelectableText(authors.join(', '))],
            ),
          ],
        ),
      ),
    );
  }

  void _showLicenses(BuildContext context, String name) {
    final navigator = Navigator.of(context);
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final page = LicensePage(
      applicationName: name,
      applicationVersion: appVersion,
      applicationIcon: const Padding(
        padding: EdgeInsets.all(8),
        child: Logo(size: 48),
      ),
      applicationLegalese: '© 2020–2026 Jiří Němec\nGNU GPL 3',
    );
    navigator.push(
      MaterialPageRoute<void>(
        builder: (context) => themes.wrap(
          isLinuxDesktop
              ? Scaffold(appBar: pageHeader(context), body: page)
              : page,
        ),
      ),
    );
  }
}
