import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/dictionary.dart';
import '../data/notes.dart';
import '../desktop_font.dart';
import '../l10n/app_localizations.dart';
import 'keyboard.dart';
import 'speech_button.dart';

class ResultsView extends StatefulWidget {
  const ResultsView({
    super.key,
    required this.result,
    this.onSearch,
    required this.onLookUp,
    required this.onModeChange,
    required this.onLanguageChange,
  });

  final SearchResult result;
  final VoidCallback? onSearch;

  final void Function(String text, Language language) onLookUp;
  final ValueChanged<SearchMode> onModeChange;
  final ValueChanged<Language> onLanguageChange;

  @override
  ResultsViewState createState() => ResultsViewState();
}

class _Row {
  _Row(this.group, this.entry);

  final ResultGroup group;
  final Entry entry;
  late final key = GlobalKey();

  FocusNode? get focus {
    final context = key.currentContext;
    return context == null ? null : Focus.of(context, createDependency: false);
  }

  FocusNode? get tile => focus?.traversalDescendants.firstOrNull;

  Rect? get bounds {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final top = RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;
    return Offset(0, top) & box.size;
  }
}

class ResultsViewState extends State<ResultsView> {
  final _expandedEntries = <int>{};
  final _scroll = ScrollController(keepScrollOffset: false);
  late List<_Row> _rows = _rowsFor(widget.result);

  List<_Row> _rowsFor(SearchResult result) => [
    for (final group in result.groups)
      for (final entry in group.entries) _Row(group, entry),
  ];

  @override
  void didUpdateWidget(ResultsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.result, widget.result)) {
      _expandedEntries.clear();
      _rows = _rowsFor(widget.result);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void focusFirst() => _goTo(0);

  void speakHeadword() {
    if (_rows.isEmpty) return;
    final row = _rows.firstWhere(
      (row) => row.focus?.hasFocus ?? false,
      orElse: () => _rows.first,
    );
    speakWord(context, row.group.headword, widget.result.language);
  }

  void _reveal(_Row row) {
    final bounds = row.bounds;
    if (bounds == null) return;
    final position = _scroll.position;
    final height = position.viewportDimension;
    var start = bounds.top;
    if (bounds.height > height && row.group.entries.first == row.entry) {
      final tile = row.tile?.context?.findRenderObject();
      if (tile != null) {
        final top = RenderAbstractViewport.of(tile)
            .getOffsetToReveal(tile, 0)
            .offset;
        if (top + tile.paintBounds.height > start + height) start = top;
      }
    }
    final end = bounds.bottom - height;
    if (start < position.pixels || end > start) {
      position.moveTo(start);
    } else if (end > position.pixels) {
      position.moveTo(end);
    }
  }

  Future<void> _goTo(int index) async {
    if (index < 0) return widget.onSearch?.call();
    if (index >= _rows.length) return;
    final rows = _rows;
    final row = rows[index];
    final previous = primaryFocus;
    // The end of a lazy list is an estimate until the last row is built.
    while (row.bounds == null) {
      final position = _scroll.position;
      final before = index == 0 ? null : rows[index - 1].bounds;
      final after = rows.elementAtOrNull(index + 1)?.bounds;
      final target =
          before?.bottom ??
          (after != null
              ? after.top - position.viewportDimension
              : index == 0
              ? 0.0
              : position.maxScrollExtent);
      final offset = target.clamp(0.0, position.maxScrollExtent);
      if (offset == position.pixels) return;
      position.jumpTo(offset);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || rows != _rows || primaryFocus != previous) return;
    }
    row.tile?.requestFocus();
    _reveal(row);
  }

  Future<void> _page(int index, int direction) async {
    final rows = _rows;
    final position = _scroll.position;
    final page = position.viewportDimension * 0.85 * direction;
    final y = rows[index].bounds!.top.clamp(
      position.pixels,
      position.pixels + position.viewportDimension,
    );
    position.moveTo(position.pixels + page);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || rows != _rows || rows[index].focus?.hasFocus != true) {
      return;
    }
    var nearest = index;
    var distance = double.infinity;
    for (var i = index; i >= 0 && i < rows.length; i += direction) {
      final bounds = rows[i].bounds;
      if (bounds == null) continue;
      if (bounds.height > position.viewportDimension &&
          bounds.top <= position.pixels &&
          bounds.bottom >= position.pixels + position.viewportDimension) {
        rows[i].tile?.requestFocus();
        return;
      }
      final delta = (bounds.top - y - page).abs();
      if (delta <= distance) {
        nearest = i;
        distance = delta;
      }
    }
    if (nearest == index) {
      nearest = (index + direction).clamp(0, rows.length - 1);
    }
    _goTo(nearest);
  }

  KeyEventResult _rowKey(int index, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final row = _rows[index];
    final language = widget.result.language;
    final translation = row.entry.text(language.other);
    final key = event.logicalKey;
    if (keyboard.isControlPressed) {
      if (key != LogicalKeyboardKey.keyC ||
          keyboard.isShiftPressed ||
          primaryFocus?.context
                  ?.findAncestorWidgetOfExactType<EditableText>() !=
              null) {
        return KeyEventResult.ignored;
      }
      if (event is KeyDownEvent) copyTranslation(context, translation);
    } else if (key == LogicalKeyboardKey.keyP) {
      if (event is KeyDownEvent) {
        if (keyboard.isShiftPressed) {
          speakWord(context, translation, language.other);
        } else {
          speakHeadword();
        }
      }
    } else if (!keyboard.isShiftPressed) {
      switch (key) {
        case LogicalKeyboardKey.keyL:
          if (event is KeyDownEvent) {
            widget.onLookUp(translation, language.other);
          }
        case LogicalKeyboardKey.arrowDown:
          _goTo(index + 1);
        case LogicalKeyboardKey.arrowUp:
          _goTo(row.tile?.hasPrimaryFocus == true ? index - 1 : index);
        case LogicalKeyboardKey.home:
          _goTo(0);
        case LogicalKeyboardKey.end:
          _goTo(_rows.length - 1);
        case LogicalKeyboardKey.pageUp:
          _page(index, -1);
        case LogicalKeyboardKey.pageDown:
          _page(index, 1);
        default:
          return KeyEventResult.ignored;
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _setExpanded(_Row row, bool expanded) {
    if (expanded) {
      _expandedEntries.add(row.entry.id);
    } else {
      _expandedEntries.remove(row.entry.id);
    }
    if (!isLinuxDesktop) return;
    row.tile?.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && row.focus?.hasFocus == true) _reveal(row);
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = widget.result;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (result.isEmpty) {
      return _NoResults(
        result: result,
        onModeChange: widget.onModeChange,
        onLanguageChange: widget.onLanguageChange,
      );
    }
    final header = result.baseForms.isEmpty
        ? null
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              l10n.baseForms(
                result.baseForms.length,
                result.baseForms.join(', '),
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          );
    final footer = result.truncated
        ? Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              l10n.truncated,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          )
        : null;
    final list = ListView.builder(
      key: ObjectKey(result),
      controller: isLinuxDesktop ? _scroll : null,
      padding: const EdgeInsets.only(bottom: 24),
      itemCount:
          _rows.length + (header == null ? 0 : 1) + (footer == null ? 0 : 1),
      itemBuilder: (context, index) {
        if (header != null && index == 0) return header;
        final i = index - (header == null ? 0 : 1);
        if (i == _rows.length) return footer!;
        final row = _rows[i];
        final tile = _TranslationRow(
          entry: row.entry,
          language: result.language,
          onLookUp: widget.onLookUp,
          initiallyExpanded: _expandedEntries.contains(row.entry.id),
          onExpansionChanged: (expanded) => _setExpanded(row, expanded),
        );
        final item = Column(
          key: isLinuxDesktop ? row.key : null,
          children: [
            if (row.entry == row.group.entries.first)
              ExcludeFocusTraversal(
                excluding: isLinuxDesktop,
                child: _HeadwordBar(
                  headword: row.group.headword,
                  language: result.language,
                ),
              ),
            tile,
          ],
        );
        if (!isLinuxDesktop) return item;
        return Focus(
          canRequestFocus: false,
          onKeyEvent: (_, event) => _rowKey(i, event),
          onFocusChange: (focused) {
            if (focused && row.tile?.hasPrimaryFocus == true) _reveal(row);
          },
          child: item,
        );
      },
    );
    if (!isLinuxDesktop) return list;
    return Theme(
      data: theme.copyWith(focusColor: Colors.transparent),
      child: list,
    );
  }
}

class _HeadwordBar extends StatelessWidget {
  const _HeadwordBar({required this.headword, required this.language});

  final String headword;
  final Language language;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final headerColor = theme.colorScheme.surface;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Container(
        color: theme.colorScheme.onSurface,
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: TextSelectionTheme(
          data: TextSelectionTheme.of(context).copyWith(
            selectionColor: headerColor.withValues(alpha: 0.4),
            selectionHandleColor: headerColor,
          ),
          child: IconTheme.merge(
            data: IconThemeData(color: headerColor),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: SelectableText(
                      headword,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: headerColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                SpeechButton(text: headword, language: language, keys: 'P'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TranslationRow extends StatelessWidget {
  const _TranslationRow({
    required this.entry,
    required this.language,
    required this.onLookUp,
    required this.initiallyExpanded,
    required this.onExpansionChanged,
  });

  final Entry entry;
  final Language language;
  final void Function(String text, Language language) onLookUp;
  final bool initiallyExpanded;
  final ValueChanged<bool> onExpansionChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelLanguage = Localizations.localeOf(context).languageCode;
    final labels = parseNotes(entry.notes)
        .map((label) => label.displayText(labelLanguage))
        .join(' · ');
    final tile = ExpansionTile(
      initiallyExpanded: initiallyExpanded,
      onExpansionChanged: onExpansionChanged,
      tilePadding: const EdgeInsets.fromLTRB(28, 4, 16, 4),
      childrenPadding: const EdgeInsets.fromLTRB(28, 0, 16, 16),
      shape: Border(bottom: BorderSide(color: theme.colorScheme.outline)),
      collapsedShape: Border(
        bottom: BorderSide(color: theme.colorScheme.outline),
      ),
      title: Text(
        entry.text(language.other),
        style: theme.textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: labels.isEmpty && entry.special == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (labels.isNotEmpty)
                  Text(labels, style: theme.textTheme.bodyLarge),
                if (entry.special != null)
                  Text(entry.special!, style: theme.textTheme.bodyLarge),
              ],
            ),
      children: [
        _EntryDetails(entry: entry, language: language, onLookUp: onLookUp),
      ],
    );
    if (!isLinuxDesktop) return tile;
    return FocusOutline(focused: Focus.of(context).hasFocus, child: tile);
  }
}

class _EntryDetails extends StatelessWidget {
  const _EntryDetails({
    required this.entry,
    required this.language,
    required this.onLookUp,
  });

  final Entry entry;
  final Language language;
  final void Function(String text, Language language) onLookUp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final translation = entry.text(language.other);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(left: 16),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: theme.colorScheme.outline, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            entry.text(language),
            style: theme.textTheme.bodyLarge,
          ),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  translation,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              SpeechButton(
                text: translation,
                language: language.other,
                keys: 'Shift+P',
              ),
            ],
          ),
          if (entry.author != null) ...[
            const SizedBox(height: 12),
            Text(l10n.author, style: theme.textTheme.labelLarge),
            SelectableText(entry.author!),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              keyTooltip(
                l10n.lookUp(translation),
                'L',
                OutlinedButton.icon(
                  icon: const Icon(Icons.search),
                  label: Text(l10n.lookUp(translation)),
                  onPressed: () => onLookUp(translation, language.other),
                ),
              ),
              CopyButton(text: translation),
            ],
          ),
        ],
      ),
    );
  }
}

Widget keyTooltip(String label, String keys, Widget child) => isLinuxDesktop
    ? Tooltip(message: withKeys(label, keys), child: child)
    : child;

Future<bool> _copyText(String text) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> copyTranslation(BuildContext context, String text) async {
  final success = await _copyText(text);
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context);
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(success ? l10n.copied : l10n.copyError)),
      snackBarAnimationStyle: AnimationStyle.noAnimation,
    );
}

class CopyButton extends StatefulWidget {
  const CopyButton({super.key, required this.text});

  final String text;

  @override
  State<CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<CopyButton> {
  bool? _copySucceeded;
  final _copyStatusKey = GlobalKey();

  Future<void> _copy() async {
    final succeeded = await _copyText(widget.text);
    if (!mounted) return;
    setState(() => _copySucceeded = succeeded);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final statusContext = _copyStatusKey.currentContext;
      if (statusContext != null) {
        Scrollable.ensureVisible(
          statusContext,
          duration: Duration.zero,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        keyTooltip(
          l10n.copy,
          'Ctrl+C',
          OutlinedButton.icon(
            icon: const Icon(Icons.copy),
            label: Text(l10n.copy),
            onPressed: _copy,
          ),
        ),
        if (_copySucceeded != null) ...[
          const SizedBox(height: 8),
          Semantics(
            key: _copyStatusKey,
            liveRegion: true,
            child: Text(_copySucceeded! ? l10n.copied : l10n.copyError),
          ),
        ],
      ],
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({
    required this.result,
    required this.onModeChange,
    required this.onLanguageChange,
  });

  final SearchResult result;
  final ValueChanged<SearchMode> onModeChange;
  final ValueChanged<Language> onLanguageChange;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const padding = EdgeInsets.all(24);
    final buttons = [
      Text(
        l10n.noResults(result.query),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 16),
      if (result.mode != SearchMode.fulltext)
        Center(
          child: TextButton(
            onPressed: () => onModeChange(SearchMode.fulltext),
            child: Text(l10n.searchAnywhere),
          ),
        ),
      Center(
        child: TextButton(
          onPressed: () => onLanguageChange(result.language.other),
          child: Text(
            result.language == Language.eng
                ? l10n.searchInCzech
                : l10n.searchInEnglish,
          ),
        ),
      ),
    ];
    if (!isLinuxDesktop) return ListView(padding: padding, children: buttons);
    return SingleChildScrollView(
      key: ObjectKey(result),
      padding: padding,
      child: Column(children: buttons),
    );
  }
}
