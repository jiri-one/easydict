// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'EasyDict';

  @override
  String get appSubtitle => 'Completely open translator';

  @override
  String get minimizeWindow => 'Minimize window';

  @override
  String get maximizeWindow => 'Maximize window';

  @override
  String get restoreWindow => 'Restore window';

  @override
  String get closeWindow => 'Close window';

  @override
  String get searchHint => 'Type a word…';

  @override
  String get clear => 'Clear';

  @override
  String get english => 'English';

  @override
  String get czech => 'Czech';

  @override
  String get translateText => 'Text translation';

  @override
  String get dictionary => 'Dictionary';

  @override
  String get sourceLanguage => 'Source language';

  @override
  String get detectLanguage => 'Detect language';

  @override
  String get fromEnglish => 'From English';

  @override
  String get fromCzech => 'From Czech';

  @override
  String detected(String language) {
    return 'Detected: $language';
  }

  @override
  String get translationHint => 'Type or paste text…';

  @override
  String get paste => 'Paste';

  @override
  String get translate => 'Translate';

  @override
  String get translating => 'Translating…';

  @override
  String get translationError => 'Could not translate the text.';

  @override
  String get cancel => 'Cancel';

  @override
  String get edit => 'Edit';

  @override
  String get newText => 'New text';

  @override
  String get showFullText => 'Show full text';

  @override
  String get machineTranslation =>
      'This machine translation uses Mozilla’s models and may contain mistakes.';

  @override
  String get modelInfo =>
      'Download Mozilla’s open translation model once. You can then translate offline.';

  @override
  String get download => 'Download';

  @override
  String downloading(int progress) {
    return 'Downloading… $progress%';
  }

  @override
  String get downloadError =>
      'Download failed. Try again to continue where it stopped.';

  @override
  String onDisk(int size) {
    return '$size MB on disk';
  }

  @override
  String get delete => 'Delete';

  @override
  String get helpTranslation =>
      'Type or paste your text and choose Translate. EasyDict detects the language, or you can choose it yourself. Tap a word in either text to look it up. To return to the translation, use Back or choose Text translation again.';

  @override
  String get helpTranslationDesktop =>
      'Run “easydict --translate TEXT” to translate TEXT right away.';

  @override
  String get helpTranslationOffline =>
      'EasyDict works offline. You only need the internet to download each translation model once.';

  @override
  String get modelCredits => 'Firefox Translations models by Mozilla (MPL 2.0)';

  @override
  String get searchingEnglish =>
      'Searching English words, tap to switch to Czech';

  @override
  String get searchingCzech =>
      'Searching Czech words, tap to switch to English';

  @override
  String get modeStartsWith => 'Starts with';

  @override
  String get modeWholeWord => 'Whole word';

  @override
  String get modeFulltext => 'Anywhere';

  @override
  String get welcomeTitle => 'Welcome to EasyDict';

  @override
  String get welcomeHint => 'Just start typing to see results.';

  @override
  String get slogan =>
      'The first open-source translator that is completely open, dictionary data included.';

  @override
  String entryCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString translations',
      one: '1 translation',
    );
    return '$_temp0 in the dictionary';
  }

  @override
  String noResults(String query) {
    return 'Nothing found for “$query”.';
  }

  @override
  String get searchAnywhere => 'Search anywhere in the text';

  @override
  String get searchInEnglish => 'Search in English';

  @override
  String get searchInCzech => 'Search in Czech';

  @override
  String baseForms(int count, String forms) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Base forms: $forms',
      one: 'Base form: $forms',
    );
    return '$_temp0';
  }

  @override
  String get truncated =>
      'Only the best matches are shown. Type more to narrow the search.';

  @override
  String get settings => 'Settings';

  @override
  String get help => 'Help';

  @override
  String get about => 'About';

  @override
  String get author => 'Translated by';

  @override
  String lookUp(String word) {
    return 'Look up “$word”';
  }

  @override
  String get copy => 'Copy';

  @override
  String get copied => 'Copied to the clipboard';

  @override
  String get settingsSearch => 'Search';

  @override
  String get defaultLanguage => 'Search in';

  @override
  String get defaultMode => 'Search mode';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get theme => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get appLanguage => 'App language';

  @override
  String get systemLanguage => 'System';

  @override
  String get clipboardLookup => 'Look up clipboard text';

  @override
  String get clipboardLookupHint =>
      'When the window is activated, look up new single-line text copied to the clipboard (up to 60 characters).';

  @override
  String get helpModesTitle => 'Search modes';

  @override
  String get helpModes =>
      'Starts with – headwords beginning with the typed text.\nWhole word – headwords containing the typed word.\nAnywhere – the typed text anywhere in the headword.';

  @override
  String get helpFormsTitle => 'Word forms';

  @override
  String get helpForms =>
      'You can also type Czech words in other forms: “psa” finds “pes”, “očima” finds “oko”. You can leave out diacritics and capital letters.';

  @override
  String get helpFormsEnglish =>
      'English words work the same way: “went” finds “go” and “children” finds “child”.';

  @override
  String get helpTipsTitle => 'Tips';

  @override
  String get helpTips =>
      'Tap a translation to look it up in the other language or to copy it. The flag switches the search language.';

  @override
  String get shortcuts => 'Keyboard shortcuts';

  @override
  String get helpShortcuts =>
      'Ctrl+F or Ctrl+L · Focus the search field\n↓ from the search field · Go to the results\nTab or Shift+Tab · Move between controls\nEnter · Activate the focused control\nAlt+1, 2 or 3 · Change the search mode\nAlt+L · Switch the search language\nAlt+T · Switch between dictionary and translator\nCtrl+Enter · Translate the text\nF10 · Open the menu\nCtrl+, · Open settings\nF1 or Ctrl+? · Open help\nEsc · Clear the search or go back\nEsc in the translator · Cancel the translation or clear the text\nAlt+← · Go back or close the window\nCtrl+W · Go back or close the window\nCtrl+Q · Close the window';

  @override
  String get menu => 'Menu';

  @override
  String get filterShortcuts => 'Search shortcuts';

  @override
  String get noShortcutFound => 'No shortcut matches.';

  @override
  String get keysLettersNote =>
      'Letters without Ctrl or Alt work when you are not typing in a text field.';

  @override
  String get keysEverywhere => 'Everywhere';

  @override
  String get keysSwitchMode =>
      'Switch between the dictionary and text translation';

  @override
  String get keysMenu => 'Open the menu';

  @override
  String get keysSettings => 'Open settings';

  @override
  String get keysHelp => 'Open help';

  @override
  String get keysList => 'Show keyboard shortcuts';

  @override
  String get keysNextControl => 'Go to the next or previous control';

  @override
  String get keysActivate => 'Use the focused control';

  @override
  String get keysBack => 'Go back or close the window';

  @override
  String get keysSearchField => 'Go to the search field';

  @override
  String get keysClearSearch => 'Clear the search';

  @override
  String get keysSearchMode => 'Change the search mode';

  @override
  String get keysSearchLanguage => 'Switch the search language';

  @override
  String get keysResults => 'Go to the results';

  @override
  String get keysChooseTranslation => 'Choose a translation';

  @override
  String get keysDetails => 'Show or hide its details';

  @override
  String get keysSpeakWord => 'Pronounce the word';

  @override
  String get keysSpeakTranslation => 'Pronounce the translation';

  @override
  String get keysLookUpTranslation =>
      'Look up the translation in the other language';

  @override
  String get keysCopyTranslation => 'Copy the translation';

  @override
  String get keysTranslate => 'Translate the text';

  @override
  String get keysSourceLanguage => 'Change the source language';

  @override
  String get keysChooseWord => 'Choose a word in the text or its translation';

  @override
  String get keysLookUpWord => 'Look up the word in the dictionary';

  @override
  String get keysReturnToTranslation =>
      'Return from the word to the translation';

  @override
  String get keysEditText => 'Edit the text';

  @override
  String get keysNewText => 'Start a new text';

  @override
  String get keysEscapeTranslation =>
      'Cancel the translation, go back to the text or clear it';

  @override
  String get helpTipsAndroid =>
      'Select text in any app and choose “Look up in EasyDict”. Selections of more than five words open in the translator.';

  @override
  String get helpTipsWeb =>
      'The address easydict.jiri.one/app?q=WORD looks WORD up right away. EasyDict is also an app for Linux, Windows, macOS and Android, which works offline.';

  @override
  String get helpTipsDesktop =>
      'Start EasyDict as “easydict WORD” to look WORD up right away, e.g. from a keyboard shortcut. In the settings, EasyDict can also look up new single-line text (up to 60 characters) copied to the clipboard when its window is activated.';

  @override
  String get helpLabelsTitle => 'Labels';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get website => 'Website';

  @override
  String get sourceCode => 'Source code';

  @override
  String get dictionaryData => 'Dictionary data';

  @override
  String get dataCredits =>
      'The English–Czech dictionary is the free dictionary of the Svobodné slovníky project (GNU FDL 1.1 or later), formerly the GNU/FDL English-Czech Dictionary. Czech and English word forms come from Wiktionary (CC BY-SA 4.0), with additional Czech forms from the Czech Hunspell dictionary (GNU GPL 2). Word frequencies, which put the common translations first, come from wordfreq by Robyn Speer (CC BY-SA 4.0).';

  @override
  String get translators => 'Translators';

  @override
  String get licenses => 'Licenses';

  @override
  String get loading => 'Preparing the dictionary…';

  @override
  String get openError => 'The dictionary could not be opened.';

  @override
  String get retry => 'Try again';

  @override
  String get searchError => 'Searching failed.';

  @override
  String get copyDownloading =>
      'The EasyDict server is not answering. Downloading a copy of the dictionary…';

  @override
  String copyInUse(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'The EasyDict server is not answering. Searching a copy of the dictionary from $dateString.';
  }

  @override
  String get copyFailed =>
      'The EasyDict server is not answering, and the copy of the dictionary could not be downloaded.';

  @override
  String get copyError =>
      'Copying failed. You can select the translation and copy it manually.';

  @override
  String get speak => 'Speak pronunciation';

  @override
  String get speechError => 'Could not play pronunciation.';

  @override
  String get helpSpeech =>
      'Tap the speaker to hear a word. Pronunciation works offline in the installed app; the web app uses the server.';
}
