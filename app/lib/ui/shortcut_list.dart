import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'keyboard.dart';
import 'linux_window_frame.dart';
import 'page_list.dart';
import 'shortcuts.dart';

Map<ShortcutActivator, VoidCallback> shortcutListKeys(VoidCallback toggle) => {
  // GTK reports Shift+/ as question with Shift still held.
  for (final shift in [false, true])
    PressOnce(LogicalKeyboardKey.question, control: true, shift: shift): toggle,
  const PressOnce(LogicalKeyboardKey.slash, control: true, shift: true): toggle,
};

class ShortcutList extends StatefulWidget {
  const ShortcutList({super.key});

  @override
  State<ShortcutList> createState() => _ShortcutListState();
}

class _ShortcutListState extends State<ShortcutList> {
  final _scroll = ScrollController();
  String _query = '';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CallbackShortcuts(
      bindings: {
        ...shortcutListKeys(() => Navigator.pop(context)),
        ...scrollKeys(context, _scroll),
      },
      child: Scaffold(
        appBar: pageHeader(context, l10n.shortcuts),
        body: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: l10n.filterShortcuts,
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                ),
                onTapOutside: (_) {},
                onEditingComplete: () {},
                onChanged: (value) {
                  _scroll.jumpTo(0);
                  setState(() => _query = value);
                },
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scroll,
                  child: ShortcutTable(query: _query),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ShortcutTable extends StatelessWidget {
  const ShortcutTable({super.key, this.query = ''});

  final String query;

  static String _fold(String text) => text
      .toLowerCase()
      .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
      .replaceAllMapped(
        RegExp('[áčďéěíňóřšťúůýž]'),
        (match) => 'acdeeinorstuuyz'['áčďéěíňóřšťúůýž'.indexOf(match[0]!)],
      );

  Iterable<(String, String)> _matches(AppLocalizations l10n) sync* {
    final words = _fold(query.trim()).split(RegExp(r'\s+'));
    var section = '';
    var pending = false;
    for (final (label, keys) in shortcutEntries(l10n)) {
      if (keys.isEmpty) {
        section = label;
        pending = true;
        continue;
      }
      final text = _fold('$section $label $keys');
      if (!words.every(text.contains)) continue;
      if (pending) {
        yield (section, '');
        pending = false;
      }
      yield (label, keys);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = _matches(l10n).toList();
    if (rows.isEmpty) return Text(l10n.noShortcutFound);
    const bold = TextStyle(fontWeight: FontWeight.bold);
    return LayoutBuilder(
      builder: (context, box) {
        final narrow =
            box.maxWidth < MediaQuery.textScalerOf(context).scale(360);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (query.trim().isEmpty) Text(l10n.keysLettersNote),
            for (final (label, keys) in rows)
              if (keys.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 18, bottom: 6),
                  child: Text(label, style: bold),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: narrow
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label),
                            Text(keys, style: bold),
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 16,
                          children: [
                            Expanded(flex: 5, child: Text(label)),
                            Expanded(flex: 4, child: Text(keys, style: bold)),
                          ],
                        ),
                ),
          ],
        );
      },
    );
  }
}
