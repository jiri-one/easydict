import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/dictionary.dart';
import '../data/failover_dictionary.dart';
import '../data/speech.dart';
import '../desktop_font.dart';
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
  final _resultsFocus = FocusNode(skipTraversal: true, canRequestFocus: false);
  final _menu = GlobalKey<PopupMenuButtonState<VoidCallback>>();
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
    _resultsFocus.dispose();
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

  void _focusResults() {
    final first = _resultsFocus.traversalDescendants.firstOrNull;
    if (first != null) {
      FocusTraversalPolicy.defaultTraversalRequestFocusCallback(first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    void openSettings() => _open(SettingsPage(settings: widget.settings));
    void openHelp() => _open(const HelpPage());
    final menu = PopupMenuButton<VoidCallback>(
      key: _menu,
      padding: isLinuxDesktop ? EdgeInsets.zero : const EdgeInsets.all(8),
      style: isLinuxDesktop ? linuxHeaderButtonStyle(context) : null,
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        PopupMenuItem(value: openSettings, child: Text(l10n.settings)),
        PopupMenuItem(value: openHelp, child: Text(l10n.help)),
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
        if (isLinuxDesktop) ...{
          const SingleActivator(LogicalKeyboardKey.f10): () =>
              _menu.currentState?.showButtonMenu(),
          const SingleActivator(LogicalKeyboardKey.comma, control: true):
              openSettings,
          const SingleActivator(LogicalKeyboardKey.f1): openHelp,
          for (final shift in [false, true])
            SingleActivator(
              LogicalKeyboardKey.question,
              control: true,
              shift: shift,
            ): openHelp,
          const SingleActivator(
            LogicalKeyboardKey.slash,
            control: true,
            shift: true,
          ): openHelp,
          const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () =>
              _search.mode = SearchMode.startsWith,
          const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () =>
              _search.mode = SearchMode.wholeWord,
          const SingleActivator(LogicalKeyboardKey.digit3, alt: true): () =>
              _search.mode = SearchMode.fulltext,
          const SingleActivator(LogicalKeyboardKey.keyL, alt: true): () =>
              _search.language = _search.language.other,
        },
      },
      child: Scaffold(
        appBar: isLinuxDesktop
            ? null
            : AppBar(
                toolbarHeight: max(
                  kToolbarHeight,
                  MediaQuery.textScalerOf(context).scale(kToolbarHeight),
                ),
                title: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.appTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      l10n.appSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
                actions: [menu],
              ),
        body: isLinuxDesktop
            ? Column(
                children: [
                  ListenableBuilder(
                    listenable: _search,
                    builder: (context, _) => LinuxHeaderBar(
                      content: _modePicker(inHeader: true),
                      minimumContentWidth: _SearchModePicker.minimumWidth(
                        context,
                        searchModeLabels(l10n)[_search.mode]!,
                      ),
                      actions: [
                        _languageButton(compact: true),
                        SizedBox(width: 36, child: menu),
                      ],
                    ),
                  ),
                  Expanded(child: _content(l10n)),
                ],
              )
            : _content(l10n),
      ),
    );
  }

  Widget _content(AppLocalizations l10n) => SafeArea(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListenableBuilder(
          listenable: _changes,
          builder: (context, _) => Column(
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
                      _languageButton(),
                    ],
                  ],
                ),
              ),
              if (!isLinuxDesktop)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  child: SizedBox(width: double.infinity, child: _modePicker()),
                ),
              SizedBox(
                height: 2,
                width: double.infinity,
                child: _search.searching
                    ? ColoredBox(color: Theme.of(context).colorScheme.onSurface)
                    : null,
              ),
              Expanded(
                child: Focus(focusNode: _resultsFocus, child: _body(l10n)),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _languageButton({bool compact = false}) => _LanguageButton(
    language: _search.language,
    compact: compact,
    onPressed: () => _search.language = _search.language.other,
  );

  Widget _modePicker({bool inHeader = false}) => _SearchModePicker(
    mode: _search.mode,
    inHeader: inHeader,
    onChanged: (mode) => _search.mode = mode,
  );

  Widget _searchField(AppLocalizations l10n) {
    final field = TextField(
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
    return isLinuxDesktop
        ? CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowDown):
                  _focusResults,
            },
            child: field,
          )
        : field;
  }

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

class _SearchModePicker extends StatelessWidget {
  const _SearchModePicker({
    required this.mode,
    required this.inHeader,
    required this.onChanged,
  });

  final SearchMode mode;
  final bool inHeader;
  final ValueChanged<SearchMode> onChanged;

  static const _arrowSize = 18.0;

  static double minimumWidth(BuildContext context, String label) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = (painter.minIntrinsicWidth + _arrowSize).ceilToDouble();
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final labels = searchModeLabels(l10n);
    final segments = SegmentedButton<SearchMode>(
      showSelectedIcon: false,
      style: inHeader
          ? const ButtonStyle(
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 8),
              ),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            )
          : null,
      segments: [
        for (final entry in labels.entries)
          ButtonSegment(value: entry.key, label: Text(entry.value)),
      ],
      selected: {mode},
      onSelectionChanged: (modes) => onChanged(modes.single),
    );
    if (!inHeader) return segments;
    final scaler = MediaQuery.textScalerOf(context);
    final theme = Theme.of(context);
    final highlight = theme.colorScheme.onSurface.withValues(alpha: 0.12);
    return LayoutBuilder(
      builder: (context, box) {
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: box.maxWidth >= scaler.scale(330)
              ? segments
              : Theme(
                  data: theme.copyWith(
                    hoverColor: highlight,
                    focusColor: highlight,
                  ),
                  child: PopupMenuButton<SearchMode>(
                    initialValue: mode,
                    position: PopupMenuPosition.under,
                    tooltip: '${l10n.defaultMode}: ${labels[mode]}',
                    onSelected: onChanged,
                    itemBuilder: (context) => [
                      for (final entry in labels.entries)
                        CheckedPopupMenuItem(
                          checked: mode == entry.key,
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                    ],
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 36),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(child: Text(labels[mode]!)),
                            const Icon(Icons.arrow_drop_down, size: _arrowSize),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _LanguageButton extends StatelessWidget {
  const _LanguageButton({
    required this.language,
    required this.compact,
    required this.onPressed,
  });

  final Language language;
  final bool compact;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final english = language == Language.eng;
    final tooltip = english ? l10n.searchingEnglish : l10n.searchingCzech;
    final flag = Image.asset(
      english ? 'assets/images/flag_en.png' : 'assets/images/flag_cs.png',
      height: 16,
      semanticLabel: english ? l10n.english : l10n.czech,
    );
    if (compact) {
      return SizedBox(
        width: 36,
        child: IconButton(
          tooltip: tooltip,
          style: linuxHeaderButtonStyle(context),
          onPressed: onPressed,
          icon: flag,
        ),
      );
    }
    return Tooltip(
      message: tooltip,
      child: OutlinedButton(
        onPressed: onPressed,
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
