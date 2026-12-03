# EasyDict

The first open-source translator that is completely open, dictionary data included.

EasyDict is an English–Czech and Czech–English dictionary that works offline on Linux, Windows, macOS and Android, and a website at [easydict.jiri.one](https://easydict.jiri.one), where it also runs in the browser as a [web app](https://easydict.jiri.one/app). It contains more than 150,000 translations of the free English–Czech dictionary of the Svobodné slovníky project and also finds Czech words typed in other forms (*psa* → *pes*).

## Download

The builds of every release are on the [releases page](https://github.com/jiri-one/easydict/releases):

- **Linux** – `easydict-…-linux-x86_64.tar.gz` (or `aarch64`): unpack it and run `easydict`. The Flathub package is on its way.
- **Android** – `easydict-…-android.apk`, or the smaller `…-android-arm64-v8a.apk` for most phones. The F-Droid package is on its way.
- **Windows** – `easydict-…-windows-x64.zip`: unpack it and run `easydict.exe`.
- **macOS** – `easydict-…-macos.zip`: the app is not notarized, so the first start has to be allowed in *System Settings → Privacy & Security*.

Tips:

- Tap the speaker next to a word or translation to hear Czech or English pronunciation; installed apps work offline.

- On Android, select a word in any app and choose *Look up in EasyDict* from the menu.
- On the desktop, `easydict WORD` starts with WORD looked up. Bound to a keyboard shortcut, e.g. `sh -c 'easydict "$(wl-paste --primary)"'`, it translates the selected text.

## Repository

- `app/` – the Flutter app for Linux, Windows, macOS and Android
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

From the repository root, run `./scripts/linux_desktop.py --install` to add
**EasyDict** to your app menu and install `~/.local/bin/easydict`. The launcher
checks `origin/main` on each start and builds a release when the Linux app,
dictionary data or Flutter SDK changes. It keeps builds and the build log
under `.ai/desktop/` and opens the last good build if an update fails.
It keeps the three newest builds, the active build and builds still in use.

Use `easydict --status` to check the build, `easydict --build-only` to build
without opening a window, or `easydict WORD` to look up a word. The launcher
needs Git, Python, Clang, CMake, Ninja, pkg-config and GTK 3 development files.
The installer remembers the Flutter executable it finds. Set
`EASYDICT_FLUTTER_BIN` when installing to choose a different executable.

### Web app

The static web app at [app.easydict.jiri.one](https://app.easydict.jiri.one) is built with `./tool/build_pages.sh` and deployed to Cloudflare Workers Static Assets. It searches through the website API on M1S, falling back to a copy of the dictionary in the browser when the website is down. The public hostname, API origin and browser storage stay the same.

The CI workflow deploys tested builds from `main` to the assets-only Worker `easydict-app`. Its GitHub environment `cloudflare` is restricted to `main` and holds `CLOUDFLARE_ACCOUNT_ID` and `CLOUDFLARE_API_TOKEN`; deployments require Workers Scripts Edit for that account. The Custom Domain is attached once outside CI, which leaves DNS unchanged. `wrangler.jsonc` disables public `workers.dev` and preview URLs; `wrangler rollback VERSION_ID` restores an earlier deployment. Django, PostgreSQL and the API remain on M1S with their existing deployment workflow.

## Licences

- the app and the website: GNU GPL 3
- the dictionary (`data/en-cs/`): GNU FDL 1.1 or later
- Czech word forms (`data/cs-forms/`): GNU GPL 2 (Hunspell) and CC BY-SA 4.0 (Wiktionary)
- word frequencies (`data/frequency/`): CC BY-SA 4.0 (wordfreq)
- SQLite in the web app's copy of the dictionary: public domain, with the MIT/NCSA glue code of Emscripten

Speech uses RHVoice (LGPL/GPL), GPL language data and Radek (CC0, speaker Radek Zalud) for Czech, and eSpeak NG (GPL) with Piper's LJSpeech voice (MIT, public-domain recordings by Linda Johnson) for English, modified hts_engine (GPL/BSD), UTF8-CPP and RapidXML (Boost), and miniaudio (public domain/MIT-0). Full notices are in `app/assets/licenses/`.

## History

EasyDict started in 2020 as a desktop app in Python and GTK 3, published on PyPI and Flathub, followed by a GTK 4 and libadwaita rewrite in 2023–2024. Both live on in [easydict-gtk](https://github.com/jiri-one/easydict-gtk). The website went from CherryPy to Django. In 2026 the project moved into this repository, the dictionary data got their new home here after svobodneslovniky.cz went offline, and the app was rewritten in Flutter to run on phones too.

---

**Česky:** EasyDict je anglicko-český a česko-anglický slovník pro Linux, Windows, macOS a Android, který funguje bez internetu, a web [easydict.jiri.one](https://easydict.jiri.one), kde běží i jako [webová aplikace](https://easydict.jiri.one/app). Obsahuje přes 150 000 překladů ze svobodného slovníku projektu Svobodné slovníky, jehož data se nyní spravují tady v adresáři `data/`, a česká slova najde i v jiných tvarech. Začínal v roce 2020 jako aplikace v Pythonu a GTK, jejíž poslední verze s GTK 4 zůstává v repozitáři [easydict-gtk](https://github.com/jiri-one/easydict-gtk).

Výslovnost češtiny a angličtiny přehraje ikona reproduktoru; nainstalovaná aplikace funguje offline. Licence výslovnosti: RHVoice LGPL/GPL, jazyková data GPL, Radek CC0 (Radek Zalud), eSpeak NG GPL, hlas LJSpeech z Piperu MIT (nahrávky Lindy Johnson jsou volné, public domain), hts_engine GPL/BSD, UTF8-CPP a RapidXML Boost, miniaudio public domain/MIT-0. Úplná znění jsou v `app/assets/licenses/`.

[#arch-everywhere](https://github.com/topics/arch-everywhere) [#iusearchbtw](https://github.com/topics/iusearchbtw)
