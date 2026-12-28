import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../data/notes.dart';
import '../desktop_font.dart';
import '../l10n/app_localizations.dart';
import 'linux_window_frame.dart';

class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final czech = Localizations.localeOf(context).languageCode == 'cs';
    final android = defaultTargetPlatform == TargetPlatform.android;
    Widget section(String title, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(text, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
    return Scaffold(
      appBar: pageHeader(context, l10n.help),
      body: SafeArea(
        child: ListView(
          primary: isLinuxDesktop ? true : null,
          padding: const EdgeInsets.all(16),
          children: [
            section(l10n.speak, l10n.helpSpeech),
            section(l10n.helpModesTitle, l10n.helpModes),
            section(
              l10n.helpFormsTitle,
              // The website does not know the English forms yet.
              kIsWeb
                  ? l10n.helpForms
                  : '${l10n.helpForms} ${l10n.helpFormsEnglish}',
            ),
            if (!kIsWeb)
              section(
                l10n.translateText,
                android
                    ? l10n.helpTranslation
                    : '${l10n.helpTranslation}\n\n${l10n.helpTranslationDesktop}',
              ),
            if (isLinuxDesktop) section(l10n.shortcuts, l10n.helpShortcuts),
            section(
              l10n.helpTipsTitle,
              [
                if (kIsWeb)
                  l10n.helpTips
                else
                  '${l10n.helpTips} ${l10n.helpTranslationOffline}',
                if (kIsWeb)
                  l10n.helpTipsWeb
                else if (android)
                  l10n.helpTipsAndroid
                else
                  l10n.helpTipsDesktop,
              ].join('\n\n'),
            ),
            Text(l10n.helpLabelsTitle, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final (label, (cs, en)) in noteExplanations)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 104,
                      child: Text(
                        label,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.tertiary,
                        ),
                      ),
                    ),
                    Expanded(child: Text(czech ? cs : en)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
