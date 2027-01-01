# EasyDict

EasyDict is an English–Czech dictionary and text translator for Linux, Windows, macOS and Android.

The **dictionary** is completely open, data included. It contains more than 150,000 translations from the Svobodné slovníky project. In the installed app you can look up words in either direction and hear them pronounced offline. It also finds base forms in both languages (*went* → *go*, *children* → *child*, *psa* → *pes*).

To **translate whole texts**, download Mozilla’s open Firefox Translations model for the direction you need (about 26 MB to download, 36 MB on disk). EasyDict then translates offline on your device. You can delete either model at any time.

The [website](https://easydict.jiri.one) and [web app](https://easydict.jiri.one/app) offer the dictionary only. The website does not yet look up English base forms.

On Linux and Android, other applications can look up words and translate texts through the [local API](app/README.md#api-for-other-applications).

## Download

The builds of every release are on the [releases page](https://github.com/jiri-one/easydict/releases):

- **Linux** – `easydict-…-linux-x86_64.tar.gz` (or `aarch64`): unpack it and run `easydict`. The Flathub package is on its way.
- **Android** – `easydict-…-android.apk`, or the smaller `…-android-arm64-v8a.apk` for most phones. The F-Droid package is on its way.
- **Windows** – `easydict-…-windows-x64.zip`: unpack it and run `easydict.exe`.
- **macOS** – `easydict-…-macos.zip`: the app is not notarized, so the first start has to be allowed in *System Settings → Privacy & Security*.

## Tips

- Tap the speaker next to a word or translation to hear it pronounced.
- On Android, select a word in any app and choose *Look up in EasyDict* from the menu.
- On the desktop, `easydict WORD` looks up a word. Open the translator with `easydict --translate` or pass it text with `easydict --translate "Where is the station?"`.
- On Wayland, bind `sh -c 'easydict --translate "$(wl-paste --primary)"'` to a keyboard shortcut to translate the selection.

## Keyboard

On Linux, the menu and tooltips show keyboard shortcuts. Press Ctrl+? to see the full list and type to filter it. Letters without Ctrl or Alt work when you are not typing in a text field.

| Keys | Action |
| --- | --- |
| **General** | |
| Alt+T / Ctrl+Page Up / Ctrl+Page Down | Switch between the dictionary and text translation |
| F10 | Open the menu |
| Ctrl+, | Open settings |
| F1 | Open help |
| Ctrl+? | Show keyboard shortcuts |
| Tab / Shift+Tab | Go to the next or previous control |
| Enter | Use the focused control |
| Alt+← / Ctrl+W | Go back or close the window |
| Ctrl+Q | Close window |
| **Dictionary** | |
| Ctrl+F / Ctrl+L | Go to the search field |
| Esc | Clear the search |
| Alt+1 / Alt+2 / Alt+3 | Change the search mode |
| Alt+L | Switch the search language |
| ↓ / Enter | Go to the results |
| ↑ / ↓ / Page Up / Page Down / Home / End | Choose a translation |
| Enter | Show or hide its details |
| P / Alt+P | Pronounce the word |
| Shift+P | Pronounce the translation |
| L | Look up the translation in the other language |
| Ctrl+C | Copy the translation |
| **Text translation** | |
| Ctrl+Enter | Translate the text |
| Alt+1 / Alt+2 / Alt+3 | Change the source language |
| ← / → / ↑ / ↓ / Page Up / Page Down / Home / End | Choose a word in the text or its translation |
| Enter | Look up the word in the dictionary |
| Esc / Alt+← | Return from the word to the translation |
| Ctrl+C | Copy the translation |
| E | Edit the text |
| Ctrl+N | Start a new text |
| Esc | Cancel the translation, go back to the text or clear it |

## Repository

- `app/` – the Flutter app for Linux, Windows, macOS and Android
- `wear/` – the dictionary for Wear OS watches, in Kotlin
- `data/` – the dictionary data, a continuation of [Svobodné slovníky](https://github.com/lehrbuch/svobodneslovniky), and the tools that build the app database
- `web/` – the website (Django), which also searches for the web app
- `branding/` – the logo and the script that renders all icons from it
- `packaging/` – Linux metadata, the Flatpak and F-Droid recipes and how to make a release

## Building the app

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50 and Python 3.9 or newer.

    cd app
    ./tool/build_dictionary.sh   # builds assets/dictionary/easydict.sqlite from data/
    flutter run

### Linux desktop launcher

From the repository root, run `./scripts/linux_desktop.py --install` to add **EasyDict** and its **Translate Text** action to your app menu. This installs two commands in `~/.local/bin/`. They do not update themselves: run the installer again from an updated checkout. The launcher of EasyDict 1.0 cannot build newer versions without it.

- `easydict` checks `origin/main` on each start and rebuilds when the Linux app, translation engine, dictionary data or Flutter SDK changes. If an update fails, it opens the last good build. Use `easydict --status` to check the build or `easydict --build-only` to update without opening a window.
- `easydict-api` runs the last completed build immediately, without checking for updates or starting Python.

The launcher keeps the build log and the three newest builds under `.ai/desktop/`, along with the active build and any builds still in use. It needs Git, Python, Clang, CMake, Ninja, pkg-config, GTK 3 development files and `flock` from util-linux. The installer remembers the Flutter executable it finds. Set `EASYDICT_FLUTTER_BIN` when installing to choose a different one.

### Watch app

On a watch with Wear OS 6 or newer you say or type a word and read all its translations, even without the phone. Typing works offline; dictation needs the internet unless the watch can recognise the language itself. The app shares the dictionary and the search code with the Android app and has no release package yet. Build it with the Android SDK and JDK 21:

    (cd app && ./tool/build_dictionary.sh)
    cd wear
    ./gradlew assembleRelease

### Web app

The static web app at [app.easydict.jiri.one](https://app.easydict.jiri.one) is built with `./tool/build_pages.sh` and deployed to Cloudflare Workers Static Assets. It searches through the website API on M1S, falling back to a copy of the dictionary in the browser when the website is down. The public hostname, API origin and browser storage stay the same.

The CI workflow deploys tested builds from `main` to the assets-only Worker `easydict-app`. Its GitHub environment `cloudflare` is restricted to `main` and holds `CLOUDFLARE_ACCOUNT_ID` and `CLOUDFLARE_API_TOKEN`; deployments require Workers Scripts Edit for that account. The Custom Domain is attached once outside CI, which leaves DNS unchanged. `wrangler.jsonc` disables public `workers.dev` and preview URLs; `wrangler rollback VERSION_ID` restores an earlier deployment. Django, PostgreSQL and the API remain on M1S with their existing deployment workflow.

## Licences

- the app, its [translation engine](app/translator/) and the website – GNU GPL 3
- Mozilla’s Firefox Translations models, downloaded separately – [MPL 2.0](app/assets/licenses/MPL-2.0.txt)
- the dictionary (`data/en-cs/`) – GNU FDL 1.1 or later
- Czech word forms (`data/cs-forms/`) – GNU GPL 2 (Hunspell) and CC BY-SA 4.0 (Wiktionary)
- English word forms (`data/en-forms/`) – CC BY-SA 4.0 (Wiktionary)
- word frequencies (`data/frequency/`) – CC BY-SA 4.0 (wordfreq)
- SQLite in the web app's copy of the dictionary – public domain, with the MIT/NCSA glue code of Emscripten

Speech uses RHVoice (LGPL/GPL), GPL language data and Radek (CC0, speaker Radek Zalud) for Czech, and eSpeak NG (GPL) with Piper's LJSpeech voice (MIT, public-domain recordings by Linda Johnson) for English, modified hts_engine (GPL/BSD), UTF8-CPP and RapidXML (Boost), and miniaudio (public domain/MIT-0). Full notices are in `app/assets/licenses/`.

## History

EasyDict started in 2020 as a desktop app in Python and GTK 3, published on PyPI and Flathub, followed by a GTK 4 and libadwaita rewrite in 2023–2024. Both live on in [easydict-gtk](https://github.com/jiri-one/easydict-gtk). The website went from CherryPy to Django. In 2026 the project moved into this repository, the dictionary data got their new home here after svobodneslovniky.cz went offline, and the app was rewritten in Flutter to run on phones too.

---

## Česky

EasyDict je anglicko-český a česko-anglický slovník a překladač textů pro Linux, Windows, macOS a Android. Slovník je otevřený včetně dat. Obsahuje přes 150 000 překladů z projektu Svobodné slovníky, které nyní spravujeme v adresáři `data/`.

V nainstalované aplikaci si bez internetu vyhledáte slova a klepnutím na reproduktor si poslechnete jejich výslovnost. Slovník najde i základní tvary anglických a českých slov (*went* → *go*, *children* → *child*, *psa* → *pes*).

Chcete-li překládat celé texty, stáhněte si pro zvolený směr otevřený model Firefox Translations od Mozilly (asi 26 MB ke stažení, 36 MB na disku). EasyDict pak překládá přímo ve vašem zařízení bez připojení k internetu. Každý model můžete kdykoli smazat.

Na [webu](https://easydict.jiri.one) a ve [webové aplikaci](https://easydict.jiri.one/app) je k dispozici jen slovník. Web zatím nehledá základní tvary anglických slov.

Na Androidu označte slovo v jiné aplikaci a zvolte *Vyhledat v EasyDictu*. Na počítači vyhledáte slovo příkazem `easydict SLOVO`. Příkaz `easydict --translate "Kde je nádraží?"` otevře překladač se zadaným textem. V Linuxu můžete v nabídce aplikací zvolit také *Přeložit text*.

V Linuxu přepnete mezi slovníkem a překladem textu pomocí Alt+T, Ctrl+Page Up nebo Ctrl+Page Down. Ve slovníku přejdete pomocí Ctrl+F do vyhledávacího pole a šipkou ↓ na výsledky. V překladači spustíte překlad pomocí Ctrl+Enter. F10 otevře nabídku a Ctrl+? zobrazí všechny klávesové zkratky. V seznamu můžete rovnou psát a tím ho filtrovat.

V Linuxu a na Androidu mohou slovník i překladač využívat další aplikace přes [API](app/README.md#api-for-other-applications).

Aplikace, překladový modul a web jsou pod licencí GNU GPL 3, samostatně stahované modely pod [MPL 2.0](app/assets/licenses/MPL-2.0.txt). Pro slovník platí GNU FDL 1.1 nebo novější, pro české tvary z Hunspellu GNU GPL 2 a pro české i anglické tvary z Wikislovníku a údaje o četnosti slov z wordfreq CC BY-SA 4.0.

Pro výslovnost používáme RHVoice (LGPL/GPL), jazyková data (GPL), hlas Radek (CC0, Radek Zalud), eSpeak NG (GPL), hlas LJSpeech z Piperu (MIT, volné nahrávky Lindy Johnson), hts_engine (GPL/BSD), UTF8-CPP a RapidXML (Boost) a miniaudio (public domain/MIT-0). Úplná znění licencí jsou v `app/assets/licenses/`.

EasyDict začínal v roce 2020 jako aplikace v Pythonu a GTK. Poslední verze s GTK 4 zůstává v repozitáři [easydict-gtk](https://github.com/jiri-one/easydict-gtk).

[#arch-everywhere](https://github.com/topics/arch-everywhere) [#iusearchbtw](https://github.com/topics/iusearchbtw)
