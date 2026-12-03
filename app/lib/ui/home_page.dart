import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/dictionary.dart';
import '../data/failover_dictionary.dart';
import '../data/speech.dart';
import '../l10n/app_localizations.dart';
import '../search_controller.dart';
import '../settings.dart';
import 'about_page.dart';
import 'help_page.dart';
import 'linux_window_frame.dart';
import 'logo.dart';
import 'results_view.dart';
import 'settings_page.dart';

bool get _isDesktop =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS);

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.dictionary,
    required this.settings,
    this.initialQuery = '',
  });

  final Dictionary dictionary;
  final Settings settings;
  final String initialQuery;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  /// Android: text selected in other apps (see MainActivity.kt).
  static const _selectedText = MethodChannel('one.jiri.easydict/text');

  final _text = TextEditingController();
  final _focus = FocusNode();
  late final DictionarySearch _search;
  late final Listenable _changes;
  late final AppLifecycleListener _lifecycle;
  String? _lastClipboard;

  @override
  void initState() {
    super.initState();
    _search = DictionarySearch(
      widget.dictionary,
      language: widget.settings.language,
      mode: widget.settings.mode,
    );
    final dictionary = widget.dictionary;
    _changes = Listenable.merge([
      _search,
      if (dictionary is FailoverDictionary) dictionary,
    ]);
    if (dictionary is FailoverDictionary) {
      dictionary.onServerBack = _search.retry;
    }
    _lifecycle = AppLifecycleListener(
      onResume: _lookUpClipboard,
      onHide: stopSpeech,
    );
    if (widget.initialQuery.isNotEmpty) _lookUpText(widget.initialQuery);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _selectedText.setMethodCallHandler((call) async {
        if (call.method != 'text' || !mounted) return;
        // Text selected in the About page would be looked up behind it.
        Navigator.of(context).popUntil((route) => route.isFirst);
        _lookUpText(call.arguments as String);
      });
      _selectedText.invokeMethod<String>('initialText').then((text) {
        if (text != null && mounted) _lookUpText(text);
      });
    }
  }

  void _lookUpText(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _text.value = TextEditingValue(
      text: trimmed,
      selection: TextSelection.collapsed(offset: trimmed.length),
    );
    _search.lookUpText(trimmed);
  }

  @override
  void dispose() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _selectedText.setMethodCallHandler(null);
    }
    final dictionary = widget.dictionary;
    if (dictionary is FailoverDictionary) dictionary.onServerBack = null;
    _lifecycle.dispose();
    _search.dispose();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _lookUpClipboard() async {
    if (!_isDesktop || !widget.settings.clipboardLookup) return;
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (text == null ||
        text.isEmpty ||
        text.length > 60 ||
        text.contains('\n') ||
        text == _lastClipboard) {
      return;
    }
    _lastClipboard = text;
    _lookUpText(text);
  }

  void _setQuery(String text) {
    _text.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _search.query = text;
  }

  void _lookUp(String text, Language language) {
    _text.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _search.lookUp(text, language);
  }

  void _clear() {
    _setQuery('');
    _focus.requestFocus();
  }

  void _open(Widget page) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (context) => page));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final menu = PopupMenuButton<VoidCallback>(
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: () => _open(SettingsPage(settings: widget.settings)),
          child: Text(l10n.settings),
        ),
        PopupMenuItem(
          value: () => _open(const HelpPage()),
          child: Text(l10n.help),
        ),
        PopupMenuItem(
          value: () => _open(AboutPage(dictionary: widget.dictionary)),
          child: Text(l10n.about),
        ),
      ],
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _clear,
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _focus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.keyL, control: true):
            _focus.requestFocus,
      },
      child: Scaffold(
        appBar: isLinuxDesktop
            ? null
            : AppBar(
                // The bar does not grow with the text, and two lines of large text
                // would be cut off.
                title: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: kToolbarHeight),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.appTitle),
                        Text(
                          l10n.appSubtitle,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [menu],
              ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListenableBuilder(
                listenable: _changes,
                builder: (context, _) => Column(
                  children: [
                    if (widget.dictionary
                        case final FailoverDictionary dictionary)
                      _CopyBanner(
                        dictionary: dictionary,
                        onRetry: () {
                          dictionary.retryCopy();
                          _search.retry();
                        },
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                      child: Row(
                        children: [
                          Expanded(child: _searchField(l10n)),
                          const SizedBox(width: 8),
                          _LanguageButton(
                            language: _search.language,
                            onPressed: () =>
                                _search.language = _search.language.other,
                          ),
                          if (isLinuxDesktop) menu,
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<SearchMode>(
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: SearchMode.startsWith,
                              label: Text(l10n.modeStartsWith),
                            ),
                            ButtonSegment(
                              value: SearchMode.wholeWord,
                              label: Text(l10n.modeWholeWord),
                            ),
                            ButtonSegment(
                              value: SearchMode.fulltext,
                              label: Text(l10n.modeFulltext),
                            ),
                          ],
                          selected: {_search.mode},
                          onSelectionChanged: (modes) =>
                              _search.mode = modes.single,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 2,
                      width: double.infinity,
                      child: _search.searching
                          ? ColoredBox(color: theme.colorScheme.onSurface)
                          : null,
                    ),
                    Expanded(child: _body(l10n)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _searchField(AppLocalizations l10n) => TextField(
    controller: _text,
    focusNode: _focus,
    autofocus: _isDesktop,
    textInputAction: TextInputAction.search,
    onChanged: (text) => _search.query = text,
    decoration: InputDecoration(
      hintText: l10n.searchHint,
      prefixIcon: const Icon(Icons.search),
      suffixIcon: ListenableBuilder(
        listenable: _text,
        builder: (context, _) => _text.text.isEmpty
            ? const SizedBox.shrink()
            : IconButton(
                tooltip: l10n.clear,
                icon: const Icon(Icons.clear),
                onPressed: _clear,
              ),
      ),
      border: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(28)),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    ),
  );

  Widget _body(AppLocalizations l10n) {
    if (_search.error != null) {
      return Center(child: Text(l10n.searchError));
    }
    if (_search.query.trim().isEmpty) {
      return _FrontPage(entryCount: widget.dictionary.entryCount);
    }
    // No result yet: with the copy of the dictionary still on its way, "nothing
    // found" would stay there for seconds.
    if (identical(_search.result, SearchResult.empty)) {
      return const SizedBox.shrink();
    }
    return ResultsView(
      result: _search.result,
      onLookUp: _lookUp,
      onModeChange: (mode) => _search.mode = mode,
      onLanguageChange: (language) => _search.language = language,
    );
  }
}

class _CopyBanner extends StatelessWidget {
  const _CopyBanner({required this.dictionary, required this.onRetry});

  final FailoverDictionary dictionary;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final status = dictionary.status;
    if (status == CopyStatus.unused) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Text(switch (status) {
                    CopyStatus.ready => l10n.copyInUse(dictionary.copyDate),
                    CopyStatus.failed => l10n.copyFailed,
                    _ => l10n.copyDownloading,
                  }, style: Theme.of(context).textTheme.bodySmall),
                ),
              ),
              if (status == CopyStatus.failed)
                TextButton(onPressed: onRetry, child: Text(l10n.retry)),
            ],
          ),
          if (status == CopyStatus.downloading)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: LinearProgressIndicator(value: dictionary.progress),
            ),
        ],
      ),
    );
  }
}

class _LanguageButton extends StatelessWidget {
  const _LanguageButton({required this.language, required this.onPressed});

  final Language language;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final english = language == Language.eng;
    return Tooltip(
      message: english ? l10n.searchingEnglish : l10n.searchingCzech,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              english
                  ? 'assets/images/flag_en.png'
                  : 'assets/images/flag_cs.png',
              height: 16,
              semanticLabel: english ? l10n.english : l10n.czech,
            ),
            const SizedBox(width: 8),
            Text(english ? 'EN' : 'CS'),
            const SizedBox(width: 4),
            const Icon(Icons.swap_horiz, size: 18),
          ],
        ),
      ),
    );
  }
}

class _FrontPage extends StatelessWidget {
  const _FrontPage({required this.entryCount});

  final int entryCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    const padding = 16.0;
    const gap = 24.0;
    return LayoutBuilder(
      builder: (context, box) {
        // a page taller than a phone's has room for larger texts too
        final text = theme.textTheme.apply(
          fontSizeFactor: (box.maxHeight / 600).clamp(1.0, 1.5),
        );
        final width = max(0.0, box.maxWidth - 2 * padding);
        return Padding(
          padding: const EdgeInsets.all(padding),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Smaller than 64, as with the keyboard up, the logo would only
              // crowd the texts.
              Flexible(
                child: LayoutBuilder(
                  builder: (context, room) {
                    final size = min(room.maxHeight - gap, width * 0.8);
                    return size < 64
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(bottom: gap),
                            child: Logo(size: size),
                          );
                  },
                ),
              ),
              // Shrunk only where even the texts alone do not fit: they keep
              // the system text size.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: max(0, box.maxHeight - 2 * padding),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: width,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.welcomeTitle,
                          textAlign: TextAlign.center,
                          style: text.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.welcomeHint,
                          textAlign: TextAlign.center,
                          style: text.titleMedium,
                        ),
                        const SizedBox(height: 20),
                        Text(
                          l10n.slogan,
                          textAlign: TextAlign.center,
                          style: text.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        // unknown until the copy of the dictionary is here
                        if (entryCount > 0) ...[
                          const SizedBox(height: 8),
                          Text(
                            l10n.entryCount(entryCount),
                            textAlign: TextAlign.center,
                            style: text.bodyMedium,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
