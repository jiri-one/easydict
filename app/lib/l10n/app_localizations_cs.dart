// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Czech (`cs`).
class AppLocalizationsCs extends AppLocalizations {
  AppLocalizationsCs([String locale = 'cs']) : super(locale);

  @override
  String get appTitle => 'EasyDict';

  @override
  String get appSubtitle => 'Zcela otevřený překladač';

  @override
  String get minimizeWindow => 'Minimalizovat okno';

  @override
  String get maximizeWindow => 'Maximalizovat okno';

  @override
  String get restoreWindow => 'Obnovit velikost okna';

  @override
  String get closeWindow => 'Zavřít okno';

  @override
  String get searchHint => 'Napište slovo…';

  @override
  String get clear => 'Smazat';

  @override
  String get english => 'Angličtina';

  @override
  String get czech => 'Čeština';

  @override
  String get translateText => 'Překlad textu';

  @override
  String get dictionary => 'Slovník';

  @override
  String get sourceLanguage => 'Jazyk textu';

  @override
  String get detectLanguage => 'Rozpoznat jazyk';

  @override
  String get fromEnglish => 'Z angličtiny';

  @override
  String get fromCzech => 'Z češtiny';

  @override
  String detected(String language) {
    return '$language (rozpoznáno)';
  }

  @override
  String get translationHint => 'Napište nebo vložte text…';

  @override
  String get paste => 'Vložit';

  @override
  String get translate => 'Přeložit';

  @override
  String get translating => 'Překládám…';

  @override
  String get translationError => 'Text se nepodařilo přeložit.';

  @override
  String get cancel => 'Zrušit';

  @override
  String get edit => 'Upravit';

  @override
  String get newText => 'Nový text';

  @override
  String get showFullText => 'Zobrazit celý text';

  @override
  String get machineTranslation =>
      'Strojový překlad pomocí modelů od Mozilly může obsahovat chyby.';

  @override
  String get modelInfo =>
      'Stačí si jednou stáhnout otevřený překladový model od Mozilly. Pak můžete překládat i bez internetu.';

  @override
  String get download => 'Stáhnout';

  @override
  String downloading(int progress) {
    return 'Stahuji… $progress %';
  }

  @override
  String get downloadError =>
      'Stahování se nezdařilo. Při dalším pokusu bude pokračovat od místa přerušení.';

  @override
  String onDisk(int size) {
    return '$size MB na disku';
  }

  @override
  String get delete => 'Odstranit';

  @override
  String get helpTranslation =>
      'Napište nebo vložte text a zvolte Přeložit. EasyDict jazyk rozpozná, nebo ho můžete vybrat sami. Klepnutím na slovo v původním textu i v překladu ho vyhledáte ve slovníku. K překladu se vrátíte tlačítkem Zpět nebo znovu přes Překlad textu.';

  @override
  String get helpTranslationDesktop =>
      'Příkazem „easydict --translate TEXT“ rovnou přeložíte TEXT.';

  @override
  String get helpTranslationOffline =>
      'EasyDict funguje bez internetu. Připojení potřebujete jen k jednorázovému stažení překladových modelů.';

  @override
  String get modelCredits => 'Modely Firefox Translations od Mozilly (MPL 2.0)';

  @override
  String get searchingEnglish =>
      'Hledáte anglická slova, klepnutím přepnete na češtinu';

  @override
  String get searchingCzech =>
      'Hledáte česká slova, klepnutím přepnete na angličtinu';

  @override
  String get modeStartsWith => 'Začátek';

  @override
  String get modeWholeWord => 'Celé slovo';

  @override
  String get modeFulltext => 'Kdekoli';

  @override
  String get welcomeTitle => 'Vítejte v EasyDictu';

  @override
  String get welcomeHint => 'Stačí začít psát.';

  @override
  String get slogan =>
      'První překladač, který je otevřený včetně slovníkových dat.';

  @override
  String entryCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ve slovníku je $countString překladů',
      few: 'Ve slovníku jsou $countString překlady',
      one: 'Ve slovníku je 1 překlad',
    );
    return '$_temp0';
  }

  @override
  String noResults(String query) {
    return 'Pro „$query“ jsme nic nenašli.';
  }

  @override
  String get searchAnywhere => 'Hledat kdekoli v textu';

  @override
  String get searchInEnglish => 'Hledat v angličtině';

  @override
  String get searchInCzech => 'Hledat v češtině';

  @override
  String baseForms(int count, String forms) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Základní tvary: $forms',
      one: 'Základní tvar: $forms',
    );
    return '$_temp0';
  }

  @override
  String get truncated =>
      'Zobrazeny jsou jen nejlepší shody. Upřesněte hledání.';

  @override
  String get settings => 'Nastavení';

  @override
  String get help => 'Nápověda';

  @override
  String get about => 'O aplikaci';

  @override
  String get author => 'Autor překladu';

  @override
  String lookUp(String word) {
    return 'Vyhledat „$word“';
  }

  @override
  String get copy => 'Kopírovat';

  @override
  String get copied => 'Zkopírováno do schránky';

  @override
  String get settingsSearch => 'Hledání';

  @override
  String get defaultLanguage => 'Hledat v jazyce';

  @override
  String get defaultMode => 'Režim hledání';

  @override
  String get settingsAppearance => 'Vzhled';

  @override
  String get theme => 'Motiv';

  @override
  String get themeSystem => 'Podle systému';

  @override
  String get themeLight => 'Světlý';

  @override
  String get themeDark => 'Tmavý';

  @override
  String get appLanguage => 'Jazyk aplikace';

  @override
  String get systemLanguage => 'Podle systému';

  @override
  String get clipboardLookup => 'Vyhledávat ze schránky';

  @override
  String get clipboardLookupHint =>
      'Po aktivaci okna vyhledá nový jednořádkový text zkopírovaný do schránky (nejvýše 60 znaků).';

  @override
  String get helpModesTitle => 'Režimy hledání';

  @override
  String get helpModes =>
      'Začátek – hesla začínající napsaným textem.\nCelé slovo – hesla obsahující napsané slovo.\nKdekoli – napsaný text kdekoli v hesle.';

  @override
  String get helpFormsTitle => 'Tvary slov';

  @override
  String get helpForms =>
      'Česká slova můžete psát i v jiných tvarech: „psa“ najde „pes“, „očima“ najde „oko“. Diakritiku ani velká písmena psát nemusíte.';

  @override
  String get helpFormsEnglish =>
      'Stejně to funguje u anglických slov: „went“ najde „go“ a „children“ najde „child“.';

  @override
  String get helpTipsTitle => 'Tipy';

  @override
  String get helpTips =>
      'Klepnutím na překlad ho vyhledáte v druhém jazyce nebo zkopírujete. Vlajka přepíná jazyk hledání.';

  @override
  String get shortcuts => 'Klávesové zkratky';

  @override
  String get helpShortcuts =>
      'Ctrl+F nebo Ctrl+L · Přejít do vyhledávacího pole\n↓ z vyhledávacího pole · Přejít na výsledky\nTab nebo Shift+Tab · Přejít na další nebo předchozí prvek\nEnter · Použít vybraný prvek\nAlt+1, 2 nebo 3 · Změnit režim hledání\nAlt+L · Přepnout jazyk hledání\nAlt+T · Přepnout mezi slovníkem a překladem textu\nCtrl+Enter · Přeložit text\nF10 · Otevřít nabídku\nCtrl+, · Otevřít nastavení\nF1 nebo Ctrl+? · Otevřít nápovědu\nEsc · Smazat hledání nebo se vrátit\nEsc v překladači · Zrušit překlad nebo smazat text\nAlt+← · Vrátit se nebo zavřít okno\nCtrl+W · Vrátit se nebo zavřít okno\nCtrl+Q · Zavřít okno';

  @override
  String get menu => 'Nabídka';

  @override
  String get filterShortcuts => 'Hledat zkratku';

  @override
  String get noShortcutFound => 'Žádná zkratka neodpovídá.';

  @override
  String get keysLettersNote =>
      'Písmena bez Ctrl a Alt fungují, když zrovna nepíšete do textového pole.';

  @override
  String get keysEverywhere => 'Všude';

  @override
  String get keysSwitchMode => 'Přepnout mezi slovníkem a překladem textu';

  @override
  String get keysMenu => 'Otevřít nabídku';

  @override
  String get keysSettings => 'Otevřít nastavení';

  @override
  String get keysHelp => 'Otevřít nápovědu';

  @override
  String get keysList => 'Zobrazit klávesové zkratky';

  @override
  String get keysNextControl => 'Přejít na další nebo předchozí prvek';

  @override
  String get keysActivate => 'Použít vybraný prvek';

  @override
  String get keysBack => 'Vrátit se nebo zavřít okno';

  @override
  String get keysSearchField => 'Přejít do vyhledávacího pole';

  @override
  String get keysClearSearch => 'Smazat hledání';

  @override
  String get keysSearchMode => 'Změnit režim hledání';

  @override
  String get keysSearchLanguage => 'Přepnout jazyk hledání';

  @override
  String get keysResults => 'Přejít na výsledky';

  @override
  String get keysChooseTranslation => 'Vybrat překlad';

  @override
  String get keysDetails => 'Zobrazit nebo skrýt podrobnosti';

  @override
  String get keysSpeakWord => 'Přehrát výslovnost slova';

  @override
  String get keysSpeakTranslation => 'Přehrát výslovnost překladu';

  @override
  String get keysLookUpTranslation => 'Vyhledat překlad v druhém jazyce';

  @override
  String get keysCopyTranslation => 'Zkopírovat překlad';

  @override
  String get keysTranslate => 'Přeložit text';

  @override
  String get keysSourceLanguage => 'Změnit jazyk textu';

  @override
  String get keysChooseWord => 'Vybrat slovo v textu nebo v překladu';

  @override
  String get keysLookUpWord => 'Vyhledat vybrané slovo ve slovníku';

  @override
  String get keysReturnToTranslation =>
      'Vrátit se od vyhledaného slova k překladu';

  @override
  String get keysEditText => 'Upravit text';

  @override
  String get keysNewText => 'Začít nový text';

  @override
  String get keysEscapeTranslation =>
      'Zrušit překládání, vrátit se k textu nebo ho smazat';

  @override
  String get helpTipsAndroid =>
      'Označte text v libovolné aplikaci a zvolte „Vyhledat v EasyDictu“. Pokud vyberete víc než pět slov, otevře se překladač.';

  @override
  String get helpTipsWeb =>
      'Odkaz easydict.jiri.one/app?q=SLOVO rovnou vyhledá SLOVO. EasyDict je i aplikace pro Linux, Windows, macOS a Android, která funguje bez internetu.';

  @override
  String get helpTipsDesktop =>
      'Spuštěním „easydict SLOVO“ rovnou vyhledáte SLOVO, třeba z klávesové zkratky. V nastavení můžete zapnout i vyhledávání nového jednořádkového textu ze schránky (nejvýše 60 znaků), když se okno EasyDictu aktivuje.';

  @override
  String get helpLabelsTitle => 'Značky';

  @override
  String version(String version) {
    return 'Verze $version';
  }

  @override
  String get website => 'Web';

  @override
  String get sourceCode => 'Zdrojový kód';

  @override
  String get dictionaryData => 'Slovníková data';

  @override
  String get dataCredits =>
      'Anglicko-český slovník je svobodný slovník projektu Svobodné slovníky (GNU FDL 1.1 nebo pozdější), dříve GNU/FDL Anglicko-Český slovník. Tvary českých a anglických slov pocházejí z Wikislovníku (CC BY-SA 4.0), další české tvary z českého slovníku Hunspell (GNU GPL 2). Četnosti slov, podle kterých jsou běžné překlady první, pocházejí z wordfreq od Robyn Speer (CC BY-SA 4.0).';

  @override
  String get translators => 'Autoři překladů';

  @override
  String get licenses => 'Licence';

  @override
  String get loading => 'Připravuji slovník…';

  @override
  String get openError => 'Slovník se nepodařilo otevřít.';

  @override
  String get retry => 'Zkusit znovu';

  @override
  String get searchError => 'Hledání selhalo.';

  @override
  String get copyDownloading =>
      'Server EasyDictu neodpovídá. Stahuji kopii slovníku…';

  @override
  String copyInUse(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'Server EasyDictu neodpovídá. Hledám v kopii slovníku z $dateString.';
  }

  @override
  String get copyFailed =>
      'Server EasyDictu neodpovídá a kopii slovníku se nepodařilo stáhnout.';

  @override
  String get copyError =>
      'Kopírování se nezdařilo. Překlad můžete označit a zkopírovat ručně.';

  @override
  String get speak => 'Přehrát výslovnost';

  @override
  String get speechError => 'Výslovnost se nepodařilo přehrát.';

  @override
  String get helpSpeech =>
      'Klepnutím na reproduktor si poslechnete slovo. V nainstalované aplikaci výslovnost funguje offline, webová aplikace používá server.';
}
