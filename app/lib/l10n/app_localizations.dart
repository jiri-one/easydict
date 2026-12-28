import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_cs.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('cs'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'EasyDict'**
  String get appTitle;

  /// No description provided for @appSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Completely open translator'**
  String get appSubtitle;

  /// No description provided for @minimizeWindow.
  ///
  /// In en, this message translates to:
  /// **'Minimize window'**
  String get minimizeWindow;

  /// No description provided for @maximizeWindow.
  ///
  /// In en, this message translates to:
  /// **'Maximize window'**
  String get maximizeWindow;

  /// No description provided for @restoreWindow.
  ///
  /// In en, this message translates to:
  /// **'Restore window'**
  String get restoreWindow;

  /// No description provided for @closeWindow.
  ///
  /// In en, this message translates to:
  /// **'Close window'**
  String get closeWindow;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Type a word…'**
  String get searchHint;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @czech.
  ///
  /// In en, this message translates to:
  /// **'Czech'**
  String get czech;

  /// No description provided for @translateText.
  ///
  /// In en, this message translates to:
  /// **'Text translation'**
  String get translateText;

  /// No description provided for @dictionary.
  ///
  /// In en, this message translates to:
  /// **'Dictionary'**
  String get dictionary;

  /// No description provided for @sourceLanguage.
  ///
  /// In en, this message translates to:
  /// **'Source language'**
  String get sourceLanguage;

  /// No description provided for @detectLanguage.
  ///
  /// In en, this message translates to:
  /// **'Detect language'**
  String get detectLanguage;

  /// No description provided for @fromEnglish.
  ///
  /// In en, this message translates to:
  /// **'From English'**
  String get fromEnglish;

  /// No description provided for @fromCzech.
  ///
  /// In en, this message translates to:
  /// **'From Czech'**
  String get fromCzech;

  /// No description provided for @detected.
  ///
  /// In en, this message translates to:
  /// **'Detected: {language}'**
  String detected(String language);

  /// No description provided for @translationHint.
  ///
  /// In en, this message translates to:
  /// **'Type or paste text…'**
  String get translationHint;

  /// No description provided for @paste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get paste;

  /// No description provided for @translate.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get translate;

  /// No description provided for @translating.
  ///
  /// In en, this message translates to:
  /// **'Translating…'**
  String get translating;

  /// No description provided for @translationError.
  ///
  /// In en, this message translates to:
  /// **'Could not translate the text.'**
  String get translationError;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @newText.
  ///
  /// In en, this message translates to:
  /// **'New text'**
  String get newText;

  /// No description provided for @showFullText.
  ///
  /// In en, this message translates to:
  /// **'Show full text'**
  String get showFullText;

  /// No description provided for @machineTranslation.
  ///
  /// In en, this message translates to:
  /// **'This machine translation uses Mozilla’s models and may contain mistakes.'**
  String get machineTranslation;

  /// No description provided for @modelInfo.
  ///
  /// In en, this message translates to:
  /// **'Download Mozilla’s open translation model once. You can then translate offline.'**
  String get modelInfo;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {progress}%'**
  String downloading(int progress);

  /// No description provided for @downloadError.
  ///
  /// In en, this message translates to:
  /// **'Download failed. Try again to continue where it stopped.'**
  String get downloadError;

  /// No description provided for @onDisk.
  ///
  /// In en, this message translates to:
  /// **'{size} MB on disk'**
  String onDisk(int size);

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @helpTranslation.
  ///
  /// In en, this message translates to:
  /// **'Type or paste your text and choose Translate. EasyDict detects the language, or you can choose it yourself. Tap a word in either text to look it up. To return to the translation, use Back or choose Text translation again.'**
  String get helpTranslation;

  /// No description provided for @helpTranslationDesktop.
  ///
  /// In en, this message translates to:
  /// **'Run “easydict --translate TEXT” to translate TEXT right away.'**
  String get helpTranslationDesktop;

  /// No description provided for @helpTranslationOffline.
  ///
  /// In en, this message translates to:
  /// **'EasyDict works offline. You only need the internet to download each translation model once.'**
  String get helpTranslationOffline;

  /// No description provided for @modelCredits.
  ///
  /// In en, this message translates to:
  /// **'Firefox Translations models by Mozilla (MPL 2.0)'**
  String get modelCredits;

  /// No description provided for @searchingEnglish.
  ///
  /// In en, this message translates to:
  /// **'Searching English words, tap to switch to Czech'**
  String get searchingEnglish;

  /// No description provided for @searchingCzech.
  ///
  /// In en, this message translates to:
  /// **'Searching Czech words, tap to switch to English'**
  String get searchingCzech;

  /// No description provided for @modeStartsWith.
  ///
  /// In en, this message translates to:
  /// **'Starts with'**
  String get modeStartsWith;

  /// No description provided for @modeWholeWord.
  ///
  /// In en, this message translates to:
  /// **'Whole word'**
  String get modeWholeWord;

  /// No description provided for @modeFulltext.
  ///
  /// In en, this message translates to:
  /// **'Anywhere'**
  String get modeFulltext;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to EasyDict'**
  String get welcomeTitle;

  /// No description provided for @welcomeHint.
  ///
  /// In en, this message translates to:
  /// **'Just start typing to see results.'**
  String get welcomeHint;

  /// No description provided for @slogan.
  ///
  /// In en, this message translates to:
  /// **'The first open-source translator that is completely open, dictionary data included.'**
  String get slogan;

  /// No description provided for @entryCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 translation} other{{count} translations}} in the dictionary'**
  String entryCount(int count);

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'Nothing found for “{query}”.'**
  String noResults(String query);

  /// No description provided for @searchAnywhere.
  ///
  /// In en, this message translates to:
  /// **'Search anywhere in the text'**
  String get searchAnywhere;

  /// No description provided for @searchInEnglish.
  ///
  /// In en, this message translates to:
  /// **'Search in English'**
  String get searchInEnglish;

  /// No description provided for @searchInCzech.
  ///
  /// In en, this message translates to:
  /// **'Search in Czech'**
  String get searchInCzech;

  /// No description provided for @baseForms.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Base form: {forms}} other{Base forms: {forms}}}'**
  String baseForms(int count, String forms);

  /// No description provided for @truncated.
  ///
  /// In en, this message translates to:
  /// **'Only the best matches are shown. Type more to narrow the search.'**
  String get truncated;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @help.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get help;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @author.
  ///
  /// In en, this message translates to:
  /// **'Translated by'**
  String get author;

  /// No description provided for @lookUp.
  ///
  /// In en, this message translates to:
  /// **'Look up “{word}”'**
  String lookUp(String word);

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied to the clipboard'**
  String get copied;

  /// No description provided for @settingsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get settingsSearch;

  /// No description provided for @defaultLanguage.
  ///
  /// In en, this message translates to:
  /// **'Search in'**
  String get defaultLanguage;

  /// No description provided for @defaultMode.
  ///
  /// In en, this message translates to:
  /// **'Search mode'**
  String get defaultMode;

  /// No description provided for @settingsAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @appLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get appLanguage;

  /// No description provided for @systemLanguage.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get systemLanguage;

  /// No description provided for @clipboardLookup.
  ///
  /// In en, this message translates to:
  /// **'Look up clipboard text'**
  String get clipboardLookup;

  /// No description provided for @clipboardLookupHint.
  ///
  /// In en, this message translates to:
  /// **'When the window is activated, look up new single-line text copied to the clipboard (up to 60 characters).'**
  String get clipboardLookupHint;

  /// No description provided for @helpModesTitle.
  ///
  /// In en, this message translates to:
  /// **'Search modes'**
  String get helpModesTitle;

  /// No description provided for @helpModes.
  ///
  /// In en, this message translates to:
  /// **'Starts with – headwords beginning with the typed text.\nWhole word – headwords containing the typed word.\nAnywhere – the typed text anywhere in the headword.'**
  String get helpModes;

  /// No description provided for @helpFormsTitle.
  ///
  /// In en, this message translates to:
  /// **'Word forms'**
  String get helpFormsTitle;

  /// No description provided for @helpForms.
  ///
  /// In en, this message translates to:
  /// **'You can also type Czech words in other forms: “psa” finds “pes”, “očima” finds “oko”. You can leave out diacritics and capital letters.'**
  String get helpForms;

  /// No description provided for @helpFormsEnglish.
  ///
  /// In en, this message translates to:
  /// **'English words work the same way: “went” finds “go” and “children” finds “child”.'**
  String get helpFormsEnglish;

  /// No description provided for @helpTipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tips'**
  String get helpTipsTitle;

  /// No description provided for @helpTips.
  ///
  /// In en, this message translates to:
  /// **'Tap a translation to look it up in the other language or to copy it. The flag switches the search language.'**
  String get helpTips;

  /// No description provided for @shortcuts.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get shortcuts;

  /// No description provided for @helpShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Ctrl+F or Ctrl+L · Focus the search field\n↓ from the search field · Go to the results\nTab or Shift+Tab · Move between controls\nEnter · Activate the focused control\nAlt+1, 2 or 3 · Change the search mode\nAlt+L · Switch the search language\nAlt+T · Switch between dictionary and translator\nCtrl+Enter · Translate the text\nF10 · Open the menu\nCtrl+, · Open settings\nF1 or Ctrl+? · Open help\nEsc · Clear the search or go back\nEsc in the translator · Cancel the translation or clear the text\nAlt+← · Go back or close the window\nCtrl+W · Go back or close the window\nCtrl+Q · Close the window'**
  String get helpShortcuts;

  /// No description provided for @menu.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get menu;

  /// No description provided for @filterShortcuts.
  ///
  /// In en, this message translates to:
  /// **'Search shortcuts'**
  String get filterShortcuts;

  /// No description provided for @noShortcutFound.
  ///
  /// In en, this message translates to:
  /// **'No shortcut matches.'**
  String get noShortcutFound;

  /// No description provided for @keysLettersNote.
  ///
  /// In en, this message translates to:
  /// **'Letters without Ctrl or Alt work when you are not typing in a text field.'**
  String get keysLettersNote;

  /// No description provided for @keysEverywhere.
  ///
  /// In en, this message translates to:
  /// **'Everywhere'**
  String get keysEverywhere;

  /// No description provided for @keysSwitchMode.
  ///
  /// In en, this message translates to:
  /// **'Switch between the dictionary and text translation'**
  String get keysSwitchMode;

  /// No description provided for @keysMenu.
  ///
  /// In en, this message translates to:
  /// **'Open the menu'**
  String get keysMenu;

  /// No description provided for @keysSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get keysSettings;

  /// No description provided for @keysHelp.
  ///
  /// In en, this message translates to:
  /// **'Open help'**
  String get keysHelp;

  /// No description provided for @keysList.
  ///
  /// In en, this message translates to:
  /// **'Show keyboard shortcuts'**
  String get keysList;

  /// No description provided for @keysNextControl.
  ///
  /// In en, this message translates to:
  /// **'Go to the next or previous control'**
  String get keysNextControl;

  /// No description provided for @keysActivate.
  ///
  /// In en, this message translates to:
  /// **'Use the focused control'**
  String get keysActivate;

  /// No description provided for @keysBack.
  ///
  /// In en, this message translates to:
  /// **'Go back or close the window'**
  String get keysBack;

  /// No description provided for @keysSearchField.
  ///
  /// In en, this message translates to:
  /// **'Go to the search field'**
  String get keysSearchField;

  /// No description provided for @keysClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear the search'**
  String get keysClearSearch;

  /// No description provided for @keysSearchMode.
  ///
  /// In en, this message translates to:
  /// **'Change the search mode'**
  String get keysSearchMode;

  /// No description provided for @keysSearchLanguage.
  ///
  /// In en, this message translates to:
  /// **'Switch the search language'**
  String get keysSearchLanguage;

  /// No description provided for @keysResults.
  ///
  /// In en, this message translates to:
  /// **'Go to the results'**
  String get keysResults;

  /// No description provided for @keysChooseTranslation.
  ///
  /// In en, this message translates to:
  /// **'Choose a translation'**
  String get keysChooseTranslation;

  /// No description provided for @keysDetails.
  ///
  /// In en, this message translates to:
  /// **'Show or hide its details'**
  String get keysDetails;

  /// No description provided for @keysSpeakWord.
  ///
  /// In en, this message translates to:
  /// **'Pronounce the word'**
  String get keysSpeakWord;

  /// No description provided for @keysSpeakTranslation.
  ///
  /// In en, this message translates to:
  /// **'Pronounce the translation'**
  String get keysSpeakTranslation;

  /// No description provided for @keysLookUpTranslation.
  ///
  /// In en, this message translates to:
  /// **'Look up the translation in the other language'**
  String get keysLookUpTranslation;

  /// No description provided for @keysCopyTranslation.
  ///
  /// In en, this message translates to:
  /// **'Copy the translation'**
  String get keysCopyTranslation;

  /// No description provided for @keysTranslate.
  ///
  /// In en, this message translates to:
  /// **'Translate the text'**
  String get keysTranslate;

  /// No description provided for @keysSourceLanguage.
  ///
  /// In en, this message translates to:
  /// **'Change the source language'**
  String get keysSourceLanguage;

  /// No description provided for @keysChooseWord.
  ///
  /// In en, this message translates to:
  /// **'Choose a word in the text or its translation'**
  String get keysChooseWord;

  /// No description provided for @keysLookUpWord.
  ///
  /// In en, this message translates to:
  /// **'Look up the word in the dictionary'**
  String get keysLookUpWord;

  /// No description provided for @keysReturnToTranslation.
  ///
  /// In en, this message translates to:
  /// **'Return from the word to the translation'**
  String get keysReturnToTranslation;

  /// No description provided for @keysEditText.
  ///
  /// In en, this message translates to:
  /// **'Edit the text'**
  String get keysEditText;

  /// No description provided for @keysNewText.
  ///
  /// In en, this message translates to:
  /// **'Start a new text'**
  String get keysNewText;

  /// No description provided for @keysEscapeTranslation.
  ///
  /// In en, this message translates to:
  /// **'Cancel the translation, go back to the text or clear it'**
  String get keysEscapeTranslation;

  /// No description provided for @helpTipsAndroid.
  ///
  /// In en, this message translates to:
  /// **'Select text in any app and choose “Look up in EasyDict”. Selections of more than five words open in the translator.'**
  String get helpTipsAndroid;

  /// No description provided for @helpTipsWeb.
  ///
  /// In en, this message translates to:
  /// **'The address easydict.jiri.one/app?q=WORD looks WORD up right away. EasyDict is also an app for Linux, Windows, macOS and Android, which works offline.'**
  String get helpTipsWeb;

  /// No description provided for @helpTipsDesktop.
  ///
  /// In en, this message translates to:
  /// **'Start EasyDict as “easydict WORD” to look WORD up right away, e.g. from a keyboard shortcut. In the settings, EasyDict can also look up new single-line text (up to 60 characters) copied to the clipboard when its window is activated.'**
  String get helpTipsDesktop;

  /// No description provided for @helpLabelsTitle.
  ///
  /// In en, this message translates to:
  /// **'Labels'**
  String get helpLabelsTitle;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String version(String version);

  /// No description provided for @website.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get website;

  /// No description provided for @sourceCode.
  ///
  /// In en, this message translates to:
  /// **'Source code'**
  String get sourceCode;

  /// No description provided for @dictionaryData.
  ///
  /// In en, this message translates to:
  /// **'Dictionary data'**
  String get dictionaryData;

  /// No description provided for @dataCredits.
  ///
  /// In en, this message translates to:
  /// **'The English–Czech dictionary is the free dictionary of the Svobodné slovníky project (GNU FDL 1.1 or later), formerly the GNU/FDL English-Czech Dictionary. Czech and English word forms come from Wiktionary (CC BY-SA 4.0), with additional Czech forms from the Czech Hunspell dictionary (GNU GPL 2). Word frequencies, which put the common translations first, come from wordfreq by Robyn Speer (CC BY-SA 4.0).'**
  String get dataCredits;

  /// No description provided for @translators.
  ///
  /// In en, this message translates to:
  /// **'Translators'**
  String get translators;

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Licenses'**
  String get licenses;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Preparing the dictionary…'**
  String get loading;

  /// No description provided for @openError.
  ///
  /// In en, this message translates to:
  /// **'The dictionary could not be opened.'**
  String get openError;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @searchError.
  ///
  /// In en, this message translates to:
  /// **'Searching failed.'**
  String get searchError;

  /// No description provided for @copyDownloading.
  ///
  /// In en, this message translates to:
  /// **'The EasyDict server is not answering. Downloading a copy of the dictionary…'**
  String get copyDownloading;

  /// No description provided for @copyInUse.
  ///
  /// In en, this message translates to:
  /// **'The EasyDict server is not answering. Searching a copy of the dictionary from {date}.'**
  String copyInUse(DateTime date);

  /// No description provided for @copyFailed.
  ///
  /// In en, this message translates to:
  /// **'The EasyDict server is not answering, and the copy of the dictionary could not be downloaded.'**
  String get copyFailed;

  /// No description provided for @copyError.
  ///
  /// In en, this message translates to:
  /// **'Copying failed. You can select the translation and copy it manually.'**
  String get copyError;

  /// No description provided for @speak.
  ///
  /// In en, this message translates to:
  /// **'Speak pronunciation'**
  String get speak;

  /// No description provided for @speechError.
  ///
  /// In en, this message translates to:
  /// **'Could not play pronunciation.'**
  String get speechError;

  /// No description provided for @helpSpeech.
  ///
  /// In en, this message translates to:
  /// **'Tap the speaker to hear a word. Pronunciation works offline in the installed app; the web app uses the server.'**
  String get helpSpeech;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['cs', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'cs':
      return AppLocalizationsCs();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
