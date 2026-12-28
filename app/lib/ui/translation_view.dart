import 'dart:math';
import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/dictionary.dart';
import '../data/lookup.dart';
import '../desktop_font.dart';
import '../l10n/app_localizations.dart';
import '../translation_controller.dart';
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

class TranslationView extends StatelessWidget {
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

  void _edit({bool clear = false}) {
    controller.edit(clear: clear);
    focus.requestFocus();
  }

  Future<void> _paste(BuildContext context) async {
    final input = controller.input;
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (context.mounted && input.text.isEmpty && text != null) {
      input.text = text;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Column(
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
      ),
    );
  }

  Widget _input(BuildContext context, AppLocalizations l10n, double height) {
    final theme = Theme.of(context);
    final input = controller.input;
    final translating = controller.translating;
    final lineHeight = MediaQuery.textScalerOf(context).scale(27);
    return ListView(
      key: ValueKey(controller.editing),
      padding: const EdgeInsets.all(16),
      children: [
        if (controller.editing) ...[
          TextField(
            controller: input,
            focusNode: focus,
            autofocus: autofocus,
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
                  TextButton.icon(
                    onPressed: empty ? () => _paste(context) : input.clear,
                    icon: Icon(empty ? Icons.content_paste : Icons.clear),
                    label: Text(empty ? l10n.paste : l10n.clear),
                  ),
                  FilledButton(
                    onPressed: input.text.trim().isEmpty
                        ? null
                        : controller.translate,
                    child: Text(l10n.translate),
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
                ModelControl(controller: controller, from: from),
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
              if (translating)
                OutlinedButton(
                  onPressed: controller.edit,
                  child: Text(l10n.cancel),
                )
              else
                FilledButton(
                  onPressed: controller.translate,
                  child: Text(l10n.retry),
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
      OutlinedButton.icon(
        onPressed: _edit,
        icon: const Icon(Icons.edit_outlined),
        label: Text(l10n.edit),
      ),
      OutlinedButton.icon(
        onPressed: () => _edit(clear: true),
        icon: const Icon(Icons.add),
        label: Text(l10n.newText),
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
    return SelectionArea(
      key: ValueKey((text, from, result)),
      child: CustomScrollView(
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
          _paragraphs(
            context,
            end > 0 ? '${text.substring(0, end)} …' : text,
            from,
          ),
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
          _paragraphs(context, result, from.other),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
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
        itemBuilder: (context, index) {
          final line = lines[index];
          final key = GlobalKey();
          return GestureDetector(
            onTapUp: (details) {
              final paragraph =
                  key.currentContext!.findRenderObject()! as RenderParagraph;
              final word = _wordAt(paragraph, details.localPosition, line);
              if (word.isNotEmpty) onLookUp(word, language);
            },
            child: RichText(
              key: key,
              text: TextSpan(text: line, style: style),
              textScaler: MediaQuery.textScalerOf(context),
              selectionRegistrar: SelectionContainer.maybeOf(context),
              selectionColor: DefaultSelectionStyle.of(context).selectionColor,
            ),
          );
        },
      ),
    );
  }

  String _wordAt(RenderParagraph paragraph, Offset point, String text) {
    final caret = paragraph.getPositionForOffset(point).offset;
    // The nearest caret can sit on either side of the tapped letter.
    for (final offset in [caret, caret - 1]) {
      if (offset < 0 || offset >= text.length) continue;
      final word = paragraph.getWordBoundary(TextPosition(offset: offset));
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
        boxHeightStyle: BoxHeightStyle.max,
      );
      if (boxes.any((box) => box.toRect().contains(point))) {
        return Lookup.clean(word.textInside(text));
      }
    }
    return '';
  }
}
