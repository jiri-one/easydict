import 'dart:math';
import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/rendering.dart'
    show RenderAbstractViewport, RenderParagraph;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/dictionary.dart';
import '../data/lookup.dart';
import '../desktop_font.dart';
import '../l10n/app_localizations.dart';
import '../translation_controller.dart';
import 'keyboard.dart';
import 'mode_picker.dart';
import 'model_control.dart';
import 'results_view.dart';

ModePicker<Direction> directionPicker(
  AppLocalizations l10n,
  TranslationController controller,
) => ModePicker(
  mode: controller.direction,
  title: l10n.sourceLanguage,
  labels: {
    Direction.detect: l10n.detectLanguage,
    Direction.english: l10n.fromEnglish,
    Direction.czech: l10n.fromCzech,
  },
  onChanged: (value) => controller.direction = value,
);

class TranslationView extends StatefulWidget {
  const TranslationView({
    super.key,
    required this.controller,
    required this.focus,
    required this.autofocus,
    required this.onLookUp,
  });

  final TranslationController controller;
  final FocusNode focus;
  final bool autofocus;
  final void Function(String, Language) onLookUp;

  @override
  State<TranslationView> createState() => _TranslationViewState();
}

class _TranslationViewState extends State<TranslationView> {
  TranslationController get controller => widget.controller;
  final _status = FocusNode(canRequestFocus: false);
  final _words = FocusNode();
  Object? _shown;

  @override
  void dispose() {
    _status.dispose();
    _words.dispose();
    super.dispose();
  }

  void _trackFocus(BuildContext context) {
    if (!Visibility.of(context)) {
      _shown = null;
      return;
    }
    if (ModalRoute.isCurrentOf(context) == false) return;
    final model = controller.neededModel;
    final state = (
      controller.source,
      controller.translating,
      model,
      controller.downloads[model]?.failed,
      controller.result,
      controller.showsFullText,
    );
    if (_shown == state) return;
    _shown = state;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted ||
          state != _shown ||
          !Visibility.of(context) ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      if (controller.result != null) {
        _words.requestFocus();
      } else if (controller.editing) {
        widget.focus.requestFocus();
      } else {
        final button = _status.traversalDescendants.firstOrNull;
        if (button != null) {
          FocusTraversalPolicy.defaultTraversalRequestFocusCallback(button);
        }
      }
    });
  }

  void _edit({bool clear = false}) {
    controller.edit(clear: clear);
    widget.focus.requestFocus();
  }

  Future<void> _paste(BuildContext context) async {
    final input = controller.input;
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (context.mounted && input.text.isEmpty && text != null) {
      input.text = text;
      if (isLinuxDesktop &&
          Visibility.of(context) &&
          ModalRoute.of(context)?.isCurrent != false) {
        widget.focus.requestFocus();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (isLinuxDesktop) _trackFocus(context);
        final body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isLinuxDesktop)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: directionPicker(l10n, controller),
              ),
            Expanded(
              child: controller.result == null
                  ? LayoutBuilder(
                      builder: (context, constraints) =>
                          _input(context, l10n, constraints.maxHeight),
                    )
                  : _result(context, l10n),
            ),
          ],
        );
        if (!isLinuxDesktop || controller.editing || controller.translating) {
          return body;
        }
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(
              LogicalKeyboardKey.keyE,
              includeRepeats: false,
            ): _edit,
          },
          child: body,
        );
      },
    );
  }

  Widget _input(BuildContext context, AppLocalizations l10n, double height) {
    final theme = Theme.of(context);
    final input = controller.input;
    final translating = controller.translating;
    final lineHeight = MediaQuery.textScalerOf(context).scale(27);
    Widget status(Widget button) =>
        isLinuxDesktop ? Focus(focusNode: _status, child: button) : button;
    return ListView(
      key: ValueKey(controller.editing),
      padding: const EdgeInsets.all(16),
      children: [
        if (controller.editing) ...[
          TextField(
            controller: input,
            focusNode: widget.focus,
            autofocus: widget.autofocus,
            minLines: 3,
            // The button below stays above the keyboard.
            maxLines: max(3, (height - 140) ~/ lineHeight),
            style: _readingStyle(context),
            decoration: InputDecoration(
              hintText: l10n.translationHint,
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(16)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: input,
            builder: (context, _) {
              final empty = input.text.isEmpty;
              return Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  keyTooltip(
                    empty ? l10n.paste : l10n.clear,
                    empty ? 'Ctrl+V' : 'Esc',
                    TextButton.icon(
                      onPressed: empty
                          ? () => _paste(context)
                          : isLinuxDesktop
                          ? () => _edit(clear: true)
                          : input.clear,
                      icon: Icon(empty ? Icons.content_paste : Icons.clear),
                      label: Text(empty ? l10n.paste : l10n.clear),
                    ),
                  ),
                  keyTooltip(
                    l10n.translate,
                    'Ctrl+Enter',
                    FilledButton(
                      onPressed: input.text.trim().isEmpty
                          ? null
                          : controller.translate,
                      child: Text(l10n.translate),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
        ],
        if (controller.neededModel case final from?)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.modelInfo, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 12),
                status(ModelControl(controller: controller, from: from)),
              ],
            ),
          )
        else if (!controller.editing)
          Wrap(
            spacing: 16,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  translating ? l10n.translating : l10n.translationError,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              status(
                translating
                    ? keyTooltip(
                        l10n.cancel,
                        'Esc',
                        OutlinedButton(
                          onPressed: controller.edit,
                          child: Text(l10n.cancel),
                        ),
                      )
                    : FilledButton(
                        onPressed: controller.translate,
                        child: Text(l10n.retry),
                      ),
              ),
            ],
          ),
        if (!controller.editing) ...[
          const Divider(height: 32),
          if (!translating) ...[_editActions(l10n), const SizedBox(height: 8)],
          Text(
            input.text,
            style: _readingStyle(context),
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }

  Widget _editActions(AppLocalizations l10n) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      keyTooltip(
        l10n.edit,
        'E',
        OutlinedButton.icon(
          onPressed: _edit,
          icon: const Icon(Icons.edit_outlined),
          label: Text(l10n.edit),
        ),
      ),
      keyTooltip(
        l10n.newText,
        'Ctrl+N',
        OutlinedButton.icon(
          onPressed: () => _edit(clear: true),
          icon: const Icon(Icons.add),
          label: Text(l10n.newText),
        ),
      ),
    ],
  );

  Widget _result(BuildContext context, AppLocalizations l10n) {
    final from = controller.source!;
    final result = controller.result!;
    final text = controller.input.text;
    // The translation of a long text would start several screens below.
    final end = controller.showsFullText || text.length <= 400
        ? -1
        : text.lastIndexOf(RegExp(r'\s'), 200);
    final (original, translated) = from == Language.eng
        ? (l10n.english, l10n.czech)
        : (l10n.czech, l10n.english);
    final title = Theme.of(context).textTheme.titleMedium;
    Widget heading(String label, Widget actions) => Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        Semantics(header: true, child: Text(label, style: title)),
        actions,
      ],
    );
    final source = end > 0 ? '${text.substring(0, end)} …' : text;
    Widget scrollView(Widget first, Widget second) => CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          sliver: SliverToBoxAdapter(
            child: heading(
              controller.direction == Direction.detect
                  ? l10n.detected(original)
                  : original,
              _editActions(l10n),
            ),
          ),
        ),
        first,
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (end > 0) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton(
                      onPressed: controller.showFullText,
                      child: Text(l10n.showFullText),
                    ),
                  ),
                ],
                const Divider(height: 32),
                heading(translated, CopyButton(text: result)),
                const SizedBox(height: 4),
                Text(l10n.machineTranslation),
              ],
            ),
          ),
        ),
        second,
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
    final key = ValueKey((text, from, result));
    if (isLinuxDesktop) {
      return _Words(
        key: key,
        focus: _words,
        source: source,
        result: result,
        from: from,
        style: _readingStyle(context),
        onLookUp: widget.onLookUp,
        scrollView: scrollView,
      );
    }
    return SelectionArea(
      key: key,
      child: scrollView(
        _paragraphs(context, source, from),
        _paragraphs(context, result, from.other),
      ),
    );
  }

  TextStyle? _readingStyle(BuildContext context) =>
      Theme.of(context).textTheme.bodyLarge
          ?.copyWith(fontSize: 18, height: 1.5);

  Widget _paragraphs(BuildContext context, String text, Language language) {
    final lines = text.split(RegExp(r'\r\n?|[\n\u2028\u2029]'));
    final style = _readingStyle(context);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.builder(
        itemCount: lines.length,
        itemBuilder: (context, index) => _Passage(
          lines[index],
          language,
        ).build(context, style, (word) => widget.onLookUp(word.text, language)),
      ),
    );
  }
}

class _Passage {
  _Passage(String text, this.language)
    : text = text.replaceAll(RegExp(r'\r\n?|[\u2028\u2029]'), '\n');

  final String text;
  final Language language;
  final key = GlobalKey();

  RenderParagraph get paragraph =>
      key.currentContext!.findRenderObject()! as RenderParagraph;

  _Word? _wordAt(Offset point) {
    final caret = paragraph.getPositionForOffset(point).offset;
    // The nearest caret can sit on either side of the tapped letter.
    for (final offset in [caret, caret - 1]) {
      if (offset < 0 || offset >= text.length) continue;
      final word = _Word(
        this,
        paragraph.getWordBoundary(TextPosition(offset: offset)),
      );
      if (word.boxes.any((box) => box.contains(point))) return word;
    }
    return null;
  }

  Widget build(
    BuildContext context,
    TextStyle? style,
    ValueChanged<_Word> onWord, [
    _Word? current,
  ]) {
    final richText = RichText(
      key: key,
      text: TextSpan(text: text, style: style),
      textScaler: MediaQuery.textScalerOf(context),
      selectionRegistrar: SelectionContainer.maybeOf(context),
      selectionColor: DefaultSelectionStyle.of(context).selectionColor,
    );
    return GestureDetector(
      onTapUp: (details) {
        final word = _wordAt(details.localPosition);
        if (word != null && word.text.isNotEmpty) onWord(word);
      },
      child: isLinuxDesktop
          ? CustomPaint(
              foregroundPainter: current?.passage == this
                  ? _Inverse(current!)
                  : null,
              child: richText,
            )
          : richText,
    );
  }

  _Word? next(TextRange? from, int direction) {
    var offset = direction > 0
        ? from?.end ?? 0
        : (from?.start ?? text.length) - 1;
    while (offset >= 0 && offset < text.length) {
      final range = paragraph.getWordBoundary(TextPosition(offset: offset));
      final word = _Word(this, range);
      if (word.text.isNotEmpty) return word;
      offset = direction > 0
          ? max(range.end, offset + 1)
          : min(range.start, offset) - 1;
    }
    return null;
  }
}

class _Word {
  _Word(this.passage, this.range);
  final _Passage passage;
  final TextRange range;

  String get text => Lookup.clean(range.textInside(passage.text));

  Iterable<Rect> get boxes => passage.paragraph
      .getBoxesForSelection(
        TextSelection(baseOffset: range.start, extentOffset: range.end),
        boxHeightStyle: BoxHeightStyle.max,
      )
      .map((box) => box.toRect());

  Rect get bounds {
    final paragraph = passage.paragraph;
    final top = RenderAbstractViewport.of(paragraph)
        .getOffsetToReveal(paragraph, 0)
        .offset;
    return boxes.reduce((a, b) => a.expandToInclude(b)).translate(0, top);
  }
}

// Changing the text spans during a drag would reset Flutter's selection.
class _Inverse extends CustomPainter {
  _Inverse(this.word);
  final _Word word;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..blendMode = BlendMode.difference;
    for (final box in word.boxes) {
      canvas.drawRect(box, paint);
    }
  }

  @override
  bool shouldRepaint(_Inverse old) => old.word != word;
}

class _Words extends StatefulWidget {
  const _Words({
    super.key,
    required this.focus,
    required this.source,
    required this.result,
    required this.from,
    required this.style,
    required this.onLookUp,
    required this.scrollView,
  });

  final FocusNode focus;
  final String source;
  final String result;
  final Language from;
  final TextStyle? style;
  final void Function(String, Language) onLookUp;
  final Widget Function(Widget, Widget) scrollView;

  @override
  State<_Words> createState() => _WordsState();
}

class _WordsState extends State<_Words> {
  final _area = GlobalKey<SelectionAreaState>();
  late _Passage _source = _Passage(widget.source, widget.from);
  late final _translation = _Passage(widget.result, widget.from.other);
  _Word? _current;
  bool _selecting = false;

  @override
  void initState() {
    super.initState();
    widget.focus.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(_Words oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.source != oldWidget.source) {
      _source = _Passage(widget.source, widget.from);
      _current = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusChanged();
      });
    }
  }

  @override
  void dispose() {
    widget.focus.removeListener(_focusChanged);
    super.dispose();
  }

  void _focusChanged() {
    if (widget.focus.hasPrimaryFocus) {
      _current ??= _step(null, 1);
      _reveal();
    }
    setState(() {});
  }

  _Word? _step(_Word? word, int direction) {
    final first = direction > 0 ? _source : _translation;
    final second = direction > 0 ? _translation : _source;
    if (word?.passage == second) return second.next(word!.range, direction);
    return first.next(word?.range, direction) ?? second.next(null, direction);
  }

  ScrollPosition get _scroll =>
      Scrollable.of(_source.key.currentContext!).position;

  void _reveal() {
    if (!widget.focus.hasPrimaryFocus || _current == null || _selecting) return;
    final bounds = _current!.bounds;
    final position = _scroll;
    if (bounds.top < position.pixels ||
        bounds.height > position.viewportDimension) {
      position.moveTo(bounds.top);
    } else if (bounds.bottom > position.pixels + position.viewportDimension) {
      position.moveTo(bounds.bottom - position.viewportDimension);
    }
  }

  _Word? _vertical(int direction, {bool page = false}) {
    final current = _current;
    if (current == null) return null;
    final origin = current.bounds.center;
    final distance = page ? _scroll.viewportDimension * 0.85 : 1;
    var best = current;
    var dx = double.infinity;
    double? line;
    for (
      var next = _step(current, direction);
      next != null;
      next = _step(next, direction)
    ) {
      final center = next.bounds.center;
      if ((center.dy - origin.dy) * direction < distance) {
        if (page) best = next;
        continue;
      }
      line ??= center.dy;
      if ((center.dy - line).abs() > 1) break;
      final delta = (center.dx - origin.dx).abs();
      if (delta < dx) {
        best = next;
        dx = delta;
      }
    }
    return best;
  }

  void _move(_Word? word) {
    if (_selecting) _area.currentState!.selectableRegion.clearSelection();
    setState(() => _current = word ?? _current);
    _reveal();
  }

  void _page(int direction) {
    final word = _vertical(direction, page: true);
    if (word == null) return;
    final offset = word.bounds.top - _current!.bounds.top;
    _scroll.moveTo(_scroll.pixels + offset);
    _move(word);
  }

  void _lookUp(_Word? word) {
    if (word == null || word.text.isEmpty) return;
    _current = word;
    widget.onLookUp(word.text, word.passage.language);
  }

  Widget _paragraph(_Passage passage) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Builder(
        builder: (context) => passage.build(
          context,
          widget.style,
          _lookUp,
          widget.focus.hasPrimaryFocus && !_selecting ? _current : null,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      if (!_selecting)
        const SingleActivator(
          LogicalKeyboardKey.keyC,
          control: true,
          includeRepeats: false,
        ): () =>
            copyTranslation(context, widget.result),
      if (widget.focus.hasPrimaryFocus) ...{
        const SingleActivator(
          LogicalKeyboardKey.enter,
          includeRepeats: false,
        ): () =>
            _lookUp(_current),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _move(_step(_current, -1)),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _move(_step(_current, 1)),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            _move(_vertical(-1)),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _move(_vertical(1)),
        const SingleActivator(LogicalKeyboardKey.pageUp): () => _page(-1),
        const SingleActivator(LogicalKeyboardKey.pageDown): () => _page(1),
        const SingleActivator(LogicalKeyboardKey.home): () =>
            _move(_step(null, 1)),
        const SingleActivator(LogicalKeyboardKey.end): () =>
            _move(_step(null, -1)),
      },
    },
    child: SelectionArea(
      key: _area,
      focusNode: widget.focus,
      onSelectionChanged: (content) {
        final selecting = content?.plainText.isNotEmpty ?? false;
        if (_selecting != selecting) setState(() => _selecting = selecting);
      },
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (_) {
          _reveal();
          return false;
        },
        child: FocusOutline(
          focused:
              widget.focus.hasPrimaryFocus && !_selecting && _current == null,
          child: widget.scrollView(
            _paragraph(_source),
            _paragraph(_translation),
          ),
        ),
      ),
    ),
  );
}
