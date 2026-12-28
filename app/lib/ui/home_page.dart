import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/dictionary.dart';
import '../data/failover_dictionary.dart';
import '../data/lookup.dart';
import '../data/speech.dart';
import '../desktop_font.dart';
import '../l10n/app_localizations.dart';
import '../search_controller.dart';
import '../settings.dart';
import '../translation_controller.dart';
import 'about_page.dart';
import 'desktop_menu.dart';
import 'help_page.dart';
import 'keyboard.dart';
import 'linux_window_frame.dart';
import 'logo.dart';
import 'mode_picker.dart';
import 'page_list.dart';
import 'results_view.dart';
import 'settings_page.dart';
import 'shortcut_list.dart';
import 'translation_view.dart';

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
    this.initialTranslate = false,
    this.translation,
  });

  final Dictionary dictionary;
  final Settings settings;
  final String initialQuery;
  final bool initialTranslate;
  final TranslationController? translation;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _selectedText = MethodChannel('one.jiri.easydict/text');

  final _text = TextEditingController();
  final _focus = FocusNode();
  final _resultsFocus = FocusNode(skipTraversal: true, canRequestFocus: false);
  final _results = GlobalKey<ResultsViewState>();
  bool _enterResults = false;
  bool _returnOnEscape = false;
  final _menu = GlobalKey<PopupMenuButtonState<void>>();
  late final DictionarySearch _search;
  late final Listenable _changes;
  late final AppLifecycleListener _lifecycle;
  String? _lastClipboard;
  final _translationFocus = FocusNode();
  bool _showTranslator = false;
  TranslationView? _translationView;
  bool _canReturn = false;

  @override
  void initState() {
    super.initState();
    _search = DictionarySearch(
      widget.dictionary,
      language: widget.settings.language,
      mode: widget.settings.mode,
    );
    if (isLinuxDesktop) _search.addListener(_searchChanged);
    final dictionary = widget.dictionary;
    _changes = Listenable.merge([
      _search,
      if (dictionary is FailoverDictionary) dictionary,
    ]);
    if (dictionary is FailoverDictionary) {
      dictionary.onServerBack = _search.retry;
    }
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _lookUpClipboard();
        if (isLinuxDesktop) Future(_restoreFocus);
      },
      onHide: stopSpeech,
    );
    if (widget.initialTranslate && widget.translation != null) {
      _showTranslator = true;
      widget.translation!.openText(widget.initialQuery);
    } else if (widget.initialQuery.isNotEmpty) {
      _lookUpText(widget.initialQuery);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      _selectedText.setMethodCallHandler((call) async {
        if (call.method == 'text') _onSentText(call.arguments);
      });
      _selectedText.invokeMethod<Object?>('initialText').then(_onSentText);
    }
  }

  /// Flutter returns focus only to the same control, if it still exists.
  void _restoreFocus() {
    final root = FocusManager.instance.rootScope;
    if (root.hasPrimaryFocus) root.requestFocus();
  }

  void _onSentText(Object? sent) {
    if (!mounted || sent is! Map) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    final text = sent['text'] as String;
    final translator = widget.translation;
    if (translator != null &&
        (sent['translate'] == true ||
            RegExp(r'\S+').allMatches(text).skip(5).isNotEmpty)) {
      translator.openText(text);
      _showMode(true);
    } else {
      _showMode(false);
      _lookUpText(text);
    }
  }

  void _showMode(bool translator, {bool canReturn = false}) {
    setState(() {
      _showTranslator = translator;
      _canReturn = canReturn;
      _returnOnEscape = !translator && canReturn;
    });
    if (!_isDesktop) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ModalRoute.of(context)?.isCurrent != false) _focusField();
    });
  }

  void _focusField() {
    if (!_showTranslator) {
      _focusSearch();
    } else if (widget.translation!.editing) {
      _translationFocus.requestFocus();
    }
  }

  void _switchMode() =>
      _showMode(!_showTranslator, canReturn: !_showTranslator);

  void _back() => _showMode(!_showTranslator);

  void _lookUpText(String text) {
    _returnOnEscape = false;
    _search.lookUpText(text);
    _displayQuery(_search.query);
  }

  TextSelection _all(String text) =>
      TextSelection(baseOffset: 0, extentOffset: text.length);

  void _displayQuery(String text) {
    _enterResults = false;
    _text.value = TextEditingValue(
      text: text,
      selection: isLinuxDesktop
          ? _all(text)
          : TextSelection.collapsed(offset: text.length),
    );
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
    _translationFocus.dispose();
    _text.dispose();
    _focus.dispose();
    _resultsFocus.dispose();
    super.dispose();
  }

  Future<void> _lookUpClipboard() async {
    if (!_isDesktop || _showTranslator || !widget.settings.clipboardLookup) {
      return;
    }
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (!mounted ||
        _showTranslator ||
        text == null ||
        Lookup.clean(text).isEmpty ||
        text.length > 60 ||
        text.contains('\n') ||
        text == _lastClipboard) {
      return;
    }
    _lastClipboard = text;
    _lookUpText(text);
  }

  void _lookUp(String text, Language language) {
    _displayQuery(text);
    _search.lookUp(text, language);
    if (isLinuxDesktop) _focus.requestFocus();
  }

  void _focusSearch() {
    _enterResults = false;
    _focus.requestFocus();
    if (isLinuxDesktop) _text.selection = _all(_text.text);
  }

  void _queryChanged(String text) {
    _returnOnEscape = false;
    _enterResults = false;
    _search.query = text;
  }

  void _clear() {
    _text.clear();
    _queryChanged('');
    _focus.requestFocus();
  }

  void _escape() {
    if (!_showTranslator) {
      return isLinuxDesktop && _returnOnEscape ? _back() : _clear();
    }
    final controller = widget.translation!;
    final select =
        isLinuxDesktop && !controller.editing && !controller.translating;
    controller.edit(clear: !controller.translating && !select);
    if (select) controller.input.selection = _all(controller.input.text);
    _translationFocus.requestFocus();
  }

  void _focusChanged(bool focused) {
    // After a click beside a field, or when the focused result has disappeared.
    if (focused && primaryFocus is FocusScopeNode) _focusField();
  }

  void _searchChanged() {
    if (_resultsFocus.hasFocus) _focusSearch();
    if (_enterResults && !_search.pending) _focusResults();
  }

  Future<void> _focusResults() async {
    _enterResults = _search.pending;
    if (_enterResults) return;
    // The answer can arrive before the list rebuilds.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_focus.hasPrimaryFocus || _search.pending) return;
    if (!_search.result.isEmpty) {
      _results.currentState?.focusFirst();
      return;
    }
    final first = _resultsFocus.traversalDescendants.firstOrNull;
    if (first != null) {
      FocusTraversalPolicy.defaultTraversalRequestFocusCallback(first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final translator = widget.translation;
    final label = _showTranslator ? l10n.dictionary : l10n.translateText;
    final icon = _showTranslator ? Icons.menu_book_outlined : Icons.translate;
    void openSettings() => openPage(
      context,
      SettingsPage(settings: widget.settings, translation: translator),
    );
    void openHelp() => openPage(context, const HelpPage());
    void openShortcuts() => openPage(context, const ShortcutList());
    void openAbout() =>
        openPage(context, AboutPage(dictionary: widget.dictionary));
    final menu = isLinuxDesktop
        ? desktopMenu(
            key: _menu,
            tooltip: l10n.menu,
            keys: 'F10',
            items: [
              DesktopMenuItem(
                onPressed: openSettings,
                label: l10n.settings,
                keys: 'Ctrl+,',
                autofocus: true,
              ),
              DesktopMenuItem(
                onPressed: openShortcuts,
                label: l10n.shortcuts,
                keys: 'Ctrl+?',
              ),
              DesktopMenuItem(
                onPressed: openHelp,
                label: l10n.help,
                keys: 'F1',
              ),
              DesktopMenuItem(onPressed: openAbout, label: l10n.about),
            ],
            child: Icon(Icons.menu, size: headerIconSize(context, 24)),
          )
        : PopupMenuButton<VoidCallback>(
            popUpAnimationStyle: AnimationStyle.noAnimation,
            onSelected: (action) => action(),
            itemBuilder: (context) => [
              PopupMenuItem(value: openSettings, child: Text(l10n.settings)),
              PopupMenuItem(value: openHelp, child: Text(l10n.help)),
              PopupMenuItem(value: openAbout, child: Text(l10n.about)),
            ],
          );
    if (_showTranslator) {
      _translationView ??= TranslationView(
        controller: translator!,
        focus: _translationFocus,
        autofocus: _isDesktop,
        onLookUp: (word, language) {
          _showMode(false, canReturn: true);
          _lookUp(word, language);
        },
      );
    }
    final content = SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: IndexedStack(
            index: _showTranslator ? 1 : 0,
            sizing: StackFit.expand,
            children: [_content(l10n), ?_translationView],
          ),
        ),
      ),
    );
    final page = isLinuxDesktop
        ? Scaffold(
            body: Actions(
              // An open text menu takes the first Escape.
              actions: {
                DismissIntent: CallbackAction<DismissIntent>(
                  onInvoke: (_) {
                    _escape();
                    return null;
                  },
                ),
              },
              child: FocusScope(
                autofocus: true,
                onFocusChange: _focusChanged,
                child: tabGroup(
                  Column(
                    children: [
                      _header(l10n, menu),
                      Expanded(child: content),
                    ],
                  ),
                ),
              ),
            ),
          )
        : FocusScope(
            autofocus: true,
            child: Scaffold(
              appBar: _appBar(l10n, label, icon, menu),
              body: content,
            ),
          );
    return PopScope(
      canPop: !_canReturn,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _canReturn) _back();
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): isLinuxDesktop
              ? () => Actions.invoke(
                  primaryFocus!.context!,
                  const DismissIntent(),
                )
              : _escape,
          if (_showTranslator && _isDesktop)
            for (final key in const [
              LogicalKeyboardKey.enter,
              LogicalKeyboardKey.numpadEnter,
            ])
              SingleActivator(key, control: true): translator!.translate,
          if (!_showTranslator) ...{
            const SingleActivator(LogicalKeyboardKey.keyF, control: true):
                _focusSearch,
            const SingleActivator(LogicalKeyboardKey.keyL, control: true):
                _focusSearch,
          },
          if (isLinuxDesktop) ...{
            if (translator != null) ...{
              const PressOnce(LogicalKeyboardKey.keyT, alt: true): _switchMode,
              for (final key in [
                LogicalKeyboardKey.pageUp,
                LogicalKeyboardKey.pageDown,
              ])
                PressOnce(key, control: true): _switchMode,
              if (_showTranslator)
                const PressOnce(LogicalKeyboardKey.keyN, control: true): () {
                  translator.edit(clear: true);
                  _translationFocus.requestFocus();
                },
            },
            const PressOnce(LogicalKeyboardKey.f10): () =>
                _menu.currentState?.showButtonMenu(),
            const PressOnce(LogicalKeyboardKey.comma, control: true):
                openSettings,
            const PressOnce(LogicalKeyboardKey.f1): openHelp,
            ...shortcutListKeys(openShortcuts),
            for (final (index, key) in const [
              LogicalKeyboardKey.digit1,
              LogicalKeyboardKey.digit2,
              LogicalKeyboardKey.digit3,
            ].indexed)
              PressOnce(key, alt: true): () => _picker(l10n).select(index),
            if (!_showTranslator) ...{
              const PressOnce(LogicalKeyboardKey.keyL, alt: true): () =>
                  _search.language = _search.language.other,
              const PressOnce(LogicalKeyboardKey.keyP, alt: true): () =>
                  _results.currentState?.speakHeadword(),
            },
          },
        },
        child: page,
      ),
    );
  }

  Widget _header(AppLocalizations l10n, Widget menu) => ListenableBuilder(
    listenable: _showTranslator ? widget.translation! : _search,
    builder: (context, _) => TextFieldTapRegion(
      child: LinuxHeaderBar(
        translator: _showTranslator,
        onSwitch: widget.translation == null ? null : _switchMode,
        picker: _picker(l10n),
        language: _showTranslator ? null : _languageButton(l10n),
        menu: menu,
      ),
    ),
  );

  AppBar _appBar(
    AppLocalizations l10n,
    String label,
    IconData icon,
    Widget menu,
  ) {
    final width = MediaQuery.sizeOf(context).width;
    return AppBar(
      toolbarHeight: max(
        kToolbarHeight,
        MediaQuery.textScalerOf(context).scale(kToolbarHeight),
      ),
      title: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(_showTranslator ? l10n.translateText : l10n.appTitle),
          ),
          if (!_showTranslator && (widget.translation == null || width >= 480))
            Text(
              l10n.appSubtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
        ],
      ),
      actions: [
        if (widget.translation != null)
          OutlinedButton.icon(
            onPressed: _switchMode,
            icon: Icon(icon),
            label: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 48),
              maximumSize: Size(width * 0.55, double.infinity),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
        menu,
      ],
    );
  }

  Widget _content(AppLocalizations l10n) => ListenableBuilder(
    listenable: _changes,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.dictionary case final FailoverDictionary dictionary)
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
              if (!isLinuxDesktop) ...[
                const SizedBox(width: 8),
                _languageButton(l10n),
              ],
            ],
          ),
        ),
        if (!isLinuxDesktop)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: _modePicker(l10n),
          ),
        SizedBox(
          height: 2,
          child: _search.searching
              ? ColoredBox(color: Theme.of(context).colorScheme.onSurface)
              : null,
        ),
        Expanded(
          child: tabGroup(Focus(focusNode: _resultsFocus, child: _body(l10n))),
        ),
      ],
    ),
  );

  Widget _languageButton(AppLocalizations l10n) {
    void switchLanguage() => _search.language = _search.language.other;
    final english = _search.language == Language.eng;
    final tooltip = english ? l10n.searchingEnglish : l10n.searchingCzech;
    final flag = Image.asset(
      english ? 'assets/images/flag_en.png' : 'assets/images/flag_cs.png',
      height: isLinuxDesktop ? headerIconSize(context, 16) : 16,
      fit: isLinuxDesktop ? BoxFit.contain : null,
      semanticLabel: english ? l10n.english : l10n.czech,
    );
    if (isLinuxDesktop) {
      return desktopTooltip(
        tooltip,
        keys: 'Alt+L',
        child: IconButton(
          style: linuxHeaderButtonStyle(context),
          onPressed: switchLanguage,
          icon: flag,
        ),
      );
    }
    return Tooltip(
      message: tooltip,
      child: OutlinedButton(
        onPressed: switchLanguage,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            flag,
            const SizedBox(width: 8),
            Text(english ? 'EN' : 'CS'),
            const SizedBox(width: 4),
            const Icon(Icons.swap_horiz, size: 18),
          ],
        ),
      ),
    );
  }

  ModePicker<Object?> _picker(AppLocalizations l10n) => _showTranslator
      ? directionPicker(l10n, widget.translation!)
      : _modePicker(l10n);

  ModePicker<SearchMode> _modePicker(AppLocalizations l10n) => ModePicker(
    mode: _search.mode,
    labels: searchModeLabels(l10n),
    title: l10n.defaultMode,
    onChanged: (mode) => _search.mode = mode,
  );

  Widget _searchField(AppLocalizations l10n) {
    final field = TextField(
      controller: _text,
      focusNode: _focus,
      autofocus: _isDesktop && !_showTranslator,
      textInputAction: TextInputAction.search,
      onChanged: _queryChanged,
      decoration: InputDecoration(
        hintText: l10n.searchHint,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: ListenableBuilder(
          listenable: _text,
          builder: (context, _) => _text.text.isEmpty
              ? const SizedBox.shrink()
              : ExcludeFocus(
                  excluding: isLinuxDesktop,
                  child: desktopTooltip(
                    l10n.clear,
                    keys: 'Esc',
                    child: IconButton(
                      tooltip: isLinuxDesktop ? null : l10n.clear,
                      icon: const Icon(Icons.clear),
                      onPressed: _clear,
                    ),
                  ),
                ),
        ),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(28)),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      ),
    );
    if (!isLinuxDesktop) return field;
    return CallbackShortcuts(
      bindings: {
        for (final key in const [
          LogicalKeyboardKey.arrowDown,
          LogicalKeyboardKey.enter,
          LogicalKeyboardKey.numpadEnter,
        ])
          SingleActivator(key): _focusResults,
      },
      child: field,
    );
  }

  Widget _body(AppLocalizations l10n) {
    if (_search.error != null) {
      return Center(child: Text(l10n.searchError));
    }
    if (_search.query.trim().isEmpty) {
      return focusAround(_FrontPage(entryCount: widget.dictionary.entryCount));
    }
    // No result yet: with the copy of the dictionary still on its way, "nothing
    // found" would stay there for seconds.
    if (identical(_search.result, SearchResult.empty)) {
      return const SizedBox.shrink();
    }
    return ResultsView(
      key: isLinuxDesktop ? _results : null,
      result: _search.result,
      onSearch: _focusSearch,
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

class _FrontPage extends StatelessWidget {
  const _FrontPage({required this.entryCount});

  final int entryCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    const padding = 16.0;
    return LayoutBuilder(
      builder: (context, box) {
        final width = max(0.0, box.maxWidth - 2 * padding);
        final logoSize = min(width * 0.8, box.maxHeight * 0.36);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(padding),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: max(0, box.maxHeight - 2 * padding),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (logoSize >= 64) ...[
                  Logo(size: logoSize),
                  const SizedBox(height: 24),
                ],
                Focus(
                  canRequestFocus: isLinuxDesktop,
                  child: Text(
                    l10n.welcomeTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.welcomeHint,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 20),
                Text(
                  l10n.slogan,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                if (entryCount > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.entryCount(entryCount),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
