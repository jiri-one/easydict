# EasyDict app

The Flutter app for Linux, Windows, macOS and Android includes an offline dictionary and a text translator. The [web app](https://easydict.jiri.one/app) offers the dictionary only.

Build the dictionary database first (`./tool/build_dictionary.sh`), then use Flutter as usual (`flutter run`, `flutter test`, `flutter build …`). Build the web app with `./tool/build_pages.sh`. It searches through the website and falls back to a copy of the database in the browser when the website does not answer (`lib/data/failover_dictionary.dart`, [web/README.md](../web/README.md)). See the [main README](../README.md) for the whole project and [packaging/README.md](../packaging/README.md) for releases.

Pronunciation uses RHVoice 1.18.4 with Radek for Czech, and Piper's LJSpeech voice with eSpeak NG for English. The installed apps pronounce words offline. The browser requests WAV audio from `/api/speech`. Native builds need CMake 3.18 or newer and a C/C++17 toolchain (Android uses NDK r28c). macOS also needs CMake on PATH. No build downloads speech sources or voices. Change the two voice names in `native/speech.cpp` together with the corresponding assets when replacing voices.

Speech licences are listed in the [main README](../README.md), the notices are in `assets/licenses/`, and pinned sources and vendoring instructions are in `native/README.md`.

## Text translation

The [translation engine](translator/README.md) is a C++17 library with no third-party dependencies, licensed under GNU GPL 3. It runs Mozilla’s [Firefox Translations models](https://github.com/mozilla/translations) ([MPL 2.0](assets/licenses/MPL-2.0.txt)) on the device.

The app downloads a model from Mozilla’s public Google Cloud Storage bucket only when requested. Each direction takes about 26 MB to download and 36 MB on disk. [translation_models.dart](lib/data/translation_models.dart) lists the files and their SHA-256 checksums. [offline_translation.dart](lib/data/offline_translation.dart) checks each download before unpacking it. Users can delete either model in the app.

Both `translation/en-cs/` and `translation/cs-en/` contain `model.bin`, `shortlist.bin` and `vocabulary.spm`. Their paths are relative to the app’s data directory on each platform.

- Linux – `$XDG_DATA_HOME/one.jiri.easydict` (by default `~/.local/share/one.jiri.easydict`)
- Android – the app’s databases directory
- Windows – `%LOCALAPPDATA%\EasyDict`
- macOS – `~/Library/Application Support/one.jiri.easydict`

## API for other applications

Version 1 uses the same methods on Android and Linux. Send a method name and a JSON object of parameters. The reply contains either a result object or an error object. Ignore unknown fields. You can look up words while a translation is running.

### Android

For [package visibility](https://developer.android.com/training/package-visibility/declaring) on Android 11 and later, add `<package android:name="one.jiri.easydict" />` inside `<queries>` in the client’s manifest.

Call the exported `ContentProvider` on a background thread. It needs no permission. Pass the parameters as a JSON string in `arg`. The returned `Bundle` contains one JSON string, under `result` or `error`.

```kotlin
val reply = contentResolver.call(
    Uri.parse("content://one.jiri.easydict.api"),
    "lookup",
    JSONObject().put("text", "chickpeas").toString(),
    null
)
val result = reply?.getString("result")?.let { JSONObject(it) }
val error = reply?.getString("error")?.let { JSONObject(it) }
```

To open the app, target package `one.jiri.easydict` with either intent.

- For a word, use `Intent.ACTION_PROCESS_TEXT`, MIME type `text/plain` and the word in `Intent.EXTRA_PROCESS_TEXT`.
- For the translator, use action `one.jiri.easydict.action.TRANSLATE` and optionally put the text in `Intent.EXTRA_TEXT`. The screen offers to download a missing model.

### Linux

Start `easydict-api` from `PATH` or beside `easydict` in the bundle. It runs without opening a window or checking for updates. Write one UTF-8 JSON object per line to stdin and flush. Read one per line from stdout. Match replies by `id` because they may arrive out of order. Diagnostics go to stderr. Close stdin to end the process.

For example, send the first line and read the second.

```jsonl
{"id":1,"method":"status","params":{}}
{"id":1,"result":{"api":1,"version":"1.1.0","translation":{"en-cs":true,"cs-en":false}}}
```

To open the app, use `easydict WORD` or `easydict --translate [TEXT]`.

### Methods

**`status`** takes `{}`. The `translation` flags above tell you which models are installed.

**`lookup`** takes `text` (a word or phrase of up to 100 characters), optional `from` (expected language, `en` or `cs`) and optional `locale` (label language, `en` by default or `cs`). For example, `{"text":"chickpeas"}` returns the following result.

```json
{
  "text": "chickpeas", "from": "en", "to": "cs", "baseForms": ["chickpea"],
  "groups": [
    {"headword": "chickpea", "entries": [{"text": "cizrna", "labels": ["noun"]}]}
  ],
  "truncated": false
}
```

EasyDict handles surrounding punctuation, curly apostrophes, possessive ’s, soft hyphens and sentence capitalization. It matches whole words and tries the other language if necessary. The reply gives the actual direction. An exact headword comes before its base forms. Groups are ordered by relevance, with up to 60 entries in total. Each entry has display-ready `labels` and may have a `note`. An empty `groups` array means no match.

**`translate`** takes `text` (up to 10,000 characters), optional `from` and `to` (`en` or `cs`, detected if omitted), and an optional client-chosen string `request` for cancellation. It preserves line breaks as paragraph breaks. For example, `{"text":"Good morning.","from":"en","to":"cs","request":"p1"}` can return `{"text":"Dobré ráno.","from":"en","to":"cs"}`.

**`cancel`** takes `{"request":"p1"}` to stop the same client’s running or queued translation. It returns `{}` even if there is nothing to stop. A stopped translation returns a `cancelled` error. On Linux, send both calls to the same process. Android accepts up to 8 translations at a time and refuses another one with `failed`. The `request` string is independent of the line protocol’s `id`.

### Errors

An error has a `code` and a human-readable `message`. For example, a Linux reply could be `{"id":2,"error":{"code":"model_missing","message":"Download the Czech to English model."}}`.

| Code | Meaning |
|---|---|
| `bad_request` | Unknown method, missing parameter or invalid value |
| `too_long` | Text exceeds the method’s limit |
| `model_missing` | Open the translator to download the model for this direction |
| `cancelled` | The client stopped the translation |
| `failed` | Other failure, described in `message` |
