import '../l10n/app_localizations.dart';

Map<String, Map<String, String>> shortcutSections(AppLocalizations l10n) => {
  l10n.keysEverywhere: {
    l10n.keysSwitchMode: 'Alt+T / Ctrl+Page Up / Ctrl+Page Down',
    l10n.keysMenu: 'F10',
    l10n.keysSettings: 'Ctrl+,',
    l10n.keysHelp: 'F1',
    l10n.keysList: 'Ctrl+?',
    l10n.keysNextControl: 'Tab / Shift+Tab',
    l10n.keysActivate: 'Enter',
    l10n.keysBack: 'Alt+← / Ctrl+W',
    l10n.closeWindow: 'Ctrl+Q',
  },
  l10n.dictionary: {
    l10n.keysSearchField: 'Ctrl+F / Ctrl+L',
    l10n.keysClearSearch: 'Esc',
    l10n.keysSearchMode: 'Alt+1 / Alt+2 / Alt+3',
    l10n.keysSearchLanguage: 'Alt+L',
    l10n.keysResults: '↓ / Enter',
    l10n.keysChooseTranslation: '↑ / ↓ / Page Up / Page Down / Home / End',
    l10n.keysDetails: 'Enter',
    l10n.keysSpeakWord: 'P / Alt+P',
    l10n.keysSpeakTranslation: 'Shift+P',
    l10n.keysLookUpTranslation: 'L',
    l10n.keysCopyTranslation: 'Ctrl+C',
  },
  l10n.translateText: {
    l10n.keysTranslate: 'Ctrl+Enter',
    l10n.keysSourceLanguage: 'Alt+1 / Alt+2 / Alt+3',
    l10n.keysChooseWord: '← / → / ↑ / ↓ / Page Up / Page Down / Home / End',
    l10n.keysLookUpWord: 'Enter',
    l10n.keysReturnToTranslation: 'Esc / Alt+←',
    l10n.keysCopyTranslation: 'Ctrl+C',
    l10n.keysEditText: 'E',
    l10n.keysNewText: 'Ctrl+N',
    l10n.keysEscapeTranslation: 'Esc',
  },
};
