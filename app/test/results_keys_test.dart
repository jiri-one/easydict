import 'dart:async';

import 'package:easydict/data/dictionary.dart';
import 'package:easydict/l10n/app_localizations.dart';
import 'package:easydict/settings.dart';
import 'package:easydict/translation_controller.dart';
import 'package:easydict/ui/home_page.dart';
import 'package:easydict/ui/keyboard.dart';
import 'package:easydict/ui/results_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_dictionary.dart';
import 'fake_translation.dart';
import 'linux_app.dart';

class _Dictionary extends FakeDictionary {
  _Dictionary() : super('test');

  Completer<void>? delay;

  @override
  Future<SearchResult> search(
    String query,
    Language language,
    SearchMode mode, {
    bool fromText = false,
  }) async {
    await super.search(query, language, mode, fromText: fromText);
    await delay?.future;
    Entry entry(int i) => Entry(
      id: i,
      eng: query,
      cze: query == 'long' ? 'long $i ' * 40 : '$query $i',
      author: query == 'tall' && (i == 1 || i == 200) ? 'author ' * 400 : null,
      notes: i.isOdd ? 'n:' : null,
    );
    return SearchResult(
      query: query,
      language: language,
      mode: mode,
      groups: query == 'missing'
          ? []
          : [
              ResultGroup(query, [entry(0), entry(1)]),
              ResultGroup('second', List.generate(198, (i) => entry(i + 2))),
              ResultGroup('last', [entry(200)]),
            ],
    );
  }
}

void main() {
  const keyL = LogicalKeyboardKey.keyL;
  final field = find.byType(TextField);
  final outline = find.byWidgetPredicate((w) => w is FocusOutline && w.focused);
  late _Dictionary dictionary;
  late AppLocalizations l10n;
  late TextField search;

  Future<void> start(
    WidgetTester tester,
    Size size, {
    String query = 'word',
    bool clipboard = false,
  }) async {
    dictionary = _Dictionary();
    SharedPreferences.setMockInitialValues({'clipboard_lookup': clipboard});
    l10n = await tester.startApp(
      HomePage(
        dictionary: dictionary,
        settings: await Settings.load(),
        initialQuery: query,
        translation: TranslationController(FakeTranslation()),
      ),
      size: size,
      textScale: size.width > 500 ? 1.714 : 1,
    );
    search = tester.widget<TextField>(field);
    expect(search.focusNode!.hasPrimaryFocus, isTrue);
  }

  void expectSearch(String text) {
    expect(search.focusNode!.hasPrimaryFocus, isTrue);
    expect(search.controller!.text, text);
    expect(search.controller!.selection.textInside(text), text);
  }

  Future<void> searchSlowly(WidgetTester tester, String text) async {
    dictionary.delay = Completer<void>();
    await tester.enterText(field, text);
    await tester.pump(const Duration(milliseconds: 125));
  }

  ScrollPosition scroll(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(ResultsView),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  String focused(WidgetTester tester, {bool tall = false}) {
    final row = find.descendant(
      of: outline,
      matching: find.byType(ExpansionTile),
    );
    final rect = tester.getRect(row);
    final viewport = tester.getRect(find.byType(ResultsView));
    expect(rect.top, greaterThanOrEqualTo(viewport.top - 0.1));
    if (!tall) expect(rect.bottom, lessThanOrEqualTo(viewport.bottom + 0.1));
    return (tester.widget<ExpansionTile>(row).title as Text).data!;
  }

  for (final size in [const Size(1249, 866), const Size(480, 800)]) {
    testWidgets('A result can arrive while the old row is focused at $size', (
      tester,
    ) async {
      await start(tester, size);
      await searchSlowly(tester, 'new');
      await tester.tap(find.text('word 0'));
      await tester.pumpAndSettle();
      expect(focused(tester), 'word 0');
      dictionary.delay!.complete();
      await tester.pumpAndSettle();
      expectSearch('new');
      await tester.pressKey(down);
      expect(focused(tester), 'new 0');
      await tester.pressKey(down, repeat: true);
      expect(focused(tester), 'new 2');
    }, variant: linux);

    for (final key in [LogicalKeyboardKey.f1, LogicalKeyboardKey.f10]) {
      testWidgets('${key.keyLabel} can cover a disappearing row at $size', (
        tester,
      ) async {
        await start(tester, size);
        await searchSlowly(tester, 'new');
        await tester.tap(find.text('word 0'));
        await tester.pumpAndSettle();
        await tester.pressKey(key);
        dictionary.delay!.complete();
        await tester.pumpAndSettle();
        expect(search.focusNode!.hasFocus, isFalse);
        await tester.pressKey(esc);
        expectSearch('new');
      }, variant: linux);
    }

    testWidgets('A newer choice cancels waiting for a result at $size', (
      tester,
    ) async {
      String clipboard = 'other';
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async =>
            call.method == 'Clipboard.getData' ? {'text': clipboard} : null,
      );
      await start(tester, size, clipboard: true);
      await searchSlowly(tester, 'new');
      await tester.pressKey(down);
      await tester.pressKey(LogicalKeyboardKey.keyF, modifier: ctrl);
      dictionary.delay!.complete();
      await tester.pumpAndSettle();
      expectSearch('new');
      await searchSlowly(tester, 'newer');
      await tester.pressKey(down);
      await tester.switchWindows();
      dictionary.delay!.complete();
      await tester.pumpAndSettle();
      expectSearch('other');
      clipboard = '???';
      await tester.switchWindows();
      expectSearch('other');
    }, variant: linux);

    testWidgets('A row survives a narrower window at $size', (tester) async {
      await start(tester, size, query: 'long');
      await tester.pressKey(down);
      await tester.pressKey(end);
      tester.view.physicalSize = const Size(298, 600);
      await tester.pumpAndSettle();
      expect(focused(tester, tall: true), startsWith('long 200'));
      await tester.pressKey(up);
      expect(focused(tester, tall: true), startsWith('long 199'));
      await tester.pressKey(enter);
      for (final (icon, window) in [
        (Icons.volume_up_outlined, const Size(298, 500)),
        (Icons.search, size),
        (Icons.copy, const Size(298, 600)),
      ]) {
        await tester.pressKey(tab);
        tester.view.physicalSize = window;
        await tester.pumpAndSettle();
        expect(
          find
              .descendant(of: outline, matching: find.byIcon(icon))
              .hitTestable(),
          findsOneWidget,
          reason: '$icon',
        );
      }
      await tester.pressKey(tab);
      expect(focused(tester, tall: true), startsWith('long 200'));
    }, variant: linux);

    for (final (key, row) in [
      (LogicalKeyboardKey.f1, 'long 4'),
      (LogicalKeyboardKey.f10, 'long'),
    ]) {
      testWidgets('A row survives a resize under ${key.keyLabel} at $size', (
        tester,
      ) async {
        await start(tester, size, query: 'long');
        for (var step = 0; step < 5; step++) {
          await tester.pressKey(down);
        }
        await tester.pressKey(key);
        tester.view.physicalSize = const Size(298, 600);
        await tester.pumpAndSettle();
        await tester.pressKey(esc);
        expect(focused(tester, tall: true), startsWith(row));
      }, variant: linux);
    }

    testWidgets('The wheel reads on without the focused row at $size', (
      tester,
    ) async {
      final results = find.byType(ResultsView);
      await start(tester, size);
      await tester.pressKey(down);
      await tester.wheel(results, 90);
      await tester.switchWindows();
      await tester.openAndClose(LogicalKeyboardKey.f1);
      await tester.openAndClose(LogicalKeyboardKey.f10);
      expect(scroll(tester).pixels, 90);
      await tester.pressKey(down);
      expect(focused(tester), 'word 1');
      await tester.wheel(results, 3000);
      await tester.pressKey(enter);
      expect(focused(tester, tall: true), 'word 1');
      await tester.wheel(results, 3000);
      final offset = scroll(tester).pixels;
      await tester.switchWindows();
      expect(scroll(tester).pixels, offset);
      expectSearch('word');
      await tester.pressKey(down);
      expect(focused(tester), 'word 0');
    }, variant: linux);

    testWidgets('Page keys go on from the rows shown by the wheel at $size', (
      tester,
    ) async {
      await start(tester, size);
      await tester.pressKey(down);
      for (var page = 0; page < 4; page++) {
        await tester.pressKey(pageDown);
      }
      final position = scroll(tester);
      for (final (key, direction) in [(pageUp, -1), (pageDown, 1)]) {
        await tester.wheel(find.byType(ResultsView), -3000.0 * direction);
        final before = position.pixels;
        await tester.pressKey(key);
        focused(tester);
        expect(
          (position.pixels - before) * direction,
          inInclusiveRange(300, position.viewportDimension),
        );
      }
    }, variant: linux);

    testWidgets('Reverse lookups still lead back to the translation at $size', (
      tester,
    ) async {
      await start(tester, size);
      await tester.pressKey(LogicalKeyboardKey.keyT, modifier: alt);
      await tester.enterText(field, 'first second');
      await tester.pressKey(enter, modifier: ctrl);
      await tester.pressKey(right);
      await tester.pressKey(enter);
      expectSearch('second');
      await tester.pressKey(down);
      expect(await tester.repeatIsStopped(keyL), isTrue);
      expectSearch('second 0');
      await tester.pressKey(esc);
      expect(
        tester
            .widget<SelectionArea>(find.byType(SelectionArea))
            .focusNode!
            .hasPrimaryFocus,
        isTrue,
      );
      await tester.pressKey(enter);
      expectSearch('second');
    }, variant: linux);

    testWidgets('Ctrl+C respects text selected in a detail at $size', (
      tester,
    ) async {
      String? copied;
      tester.onCopy((text) => copied = text);
      await start(tester, size);
      await tester.pressKey(down);
      await tester.pressKey(enter);
      final word = find.widgetWithText(SelectableText, 'word').last;
      await tester.selectWithMouse(tester.getRect(word));
      tester.view.physicalSize = const Size(298, 600);
      await tester.pumpAndSettle();
      await tester.pressKey(LogicalKeyboardKey.keyC, modifier: ctrl);
      expect(copied, 'word');
      expect(find.text(l10n.copied), findsNothing);
    }, variant: linux);

    testWidgets('Down and Enter wait for the requested result at $size', (
      tester,
    ) async {
      await start(tester, size);
      await tester.enterText(field, 'early');
      await tester.sendKeyEvent(down);
      await tester.pump(const Duration(milliseconds: 125));
      await tester.pumpAndSettle();
      expect(focused(tester), 'early 0');
      await tester.pressKey(up);
      expectSearch('early');
      dictionary.delay = Completer<void>();
      await tester.enterText(field, 'late');
      await tester.pump(const Duration(milliseconds: 125));
      await tester.pressKey(enter);
      expect(search.focusNode!.hasFocus, isTrue);
      dictionary.delay!.complete();
      await tester.pumpAndSettle();
      expect(focused(tester), 'late 0');
      await tester.pressKey(down);
      expect(focused(tester), 'late 1');
      await tester.pressKey(down);
      expect(focused(tester), 'late 2');
      await tester.pressKey(up);
      expect(focused(tester), 'late 1');
      await tester.pressKey(LogicalKeyboardKey.keyP, modifier: alt);
      expect(find.text(l10n.speechError), findsOneWidget);
    }, variant: linux);

    testWidgets(
      'Home, End and pages keep a lazy row and headword visible at $size',
      (tester) async {
        await start(tester, size);
        await tester.pressKey(enter);
        expect(find.text('word 200'), findsNothing);
        expect(focused(tester), 'word 0');
        await tester.pressKey(pageUp);
        expect(focused(tester), 'word 0');
        await tester.pressKey(pageDown);
        final middle = int.parse(focused(tester).split(' ').last);
        expect(middle, greaterThan(2));
        await tester.pressKey(pageUp);
        expect(focused(tester), 'word 0');
        await tester.pressKey(end);
        expect(focused(tester), 'word 200');
        expect(find.text('last').hitTestable(), findsOneWidget);
        await tester.pressKey(up);
        expect(focused(tester), 'word 199');
        await tester.pressKey(home);
        expect(focused(tester), 'word 0');
        expect(find.text('word').first.hitTestable(), findsOneWidget);
        await tester.pressKey(down);
        await tester.pressKey(down);
        await tester.pressKey(pageDown);
        await tester.pressKey(pageUp);
        expect(focused(tester), 'word 2');
        expect(find.text('second').hitTestable(), findsOneWidget);
      },
      variant: linux,
    );

    testWidgets(
      'Enter and Tab walk details and mouse collapse returns focus at $size',
      (tester) async {
        await start(tester, size);
        await tester.pressKey(down);
        await tester.pressKey(down);
        await tester.pressKey(enter, repeat: true);
        expect(find.text(l10n.copy).hitTestable(), findsOneWidget);
        expect(focused(tester), 'word 1');
        await tester.pressKey(tab);
        expect(
          Focus.of(tester.element(find.byIcon(Icons.volume_up_outlined).at(1)))
              .hasFocus,
          isTrue,
        );
        await tester.pressKey(up);
        expect(focused(tester), 'word 1');
        await tester.pressKey(tab);
        await tester.pressKey(tab);
        expect(
          Focus.of(tester.element(find.text(l10n.lookUp('word 1')))).hasFocus,
          isTrue,
        );
        await tester.pressKey(tab);
        expect(Focus.of(tester.element(find.text(l10n.copy))).hasFocus, isTrue);
        await tester.tap(find.text('word 1').first);
        await tester.pumpAndSettle();
        expect(focused(tester), 'word 1');
        expect(find.text(l10n.copy), findsNothing);
        await tester.pressKey(enter);
        await tester.pressKey(tab);
        await tester.pressKey(down);
        expect(focused(tester), 'word 2');
        await tester.pressKey(up);
        await tester.pressKey(enter);
        expect(find.text(l10n.copy), findsNothing);
      },
      variant: linux,
    );

    testWidgets('Page Down reads tall last details to the end at $size', (
      tester,
    ) async {
      await start(tester, size, query: 'tall');
      await tester.pressKey(down);
      await tester.pressKey(end);
      await tester.pressKey(enter);
      final position = scroll(tester);
      for (var page = 0; page < 6; page++) {
        final before = position.pixels;
        await tester.pressKey(pageDown);
        expect(position.pixels, greaterThanOrEqualTo(before));
      }
      expect(position.pixels, position.maxScrollExtent);
      expect(find.text(l10n.copy).hitTestable(), findsOneWidget);
    }, variant: linux);

    testWidgets('The next row can be beyond a screenful of details at $size', (
      tester,
    ) async {
      await start(tester, size, query: 'tall');
      await tester.pressKey(down);
      await tester.pressKey(down);
      await tester.pressKey(enter);
      expect(focused(tester, tall: true), 'tall 1');
      expect(find.text('tall 2'), findsNothing);
      await tester.pressKey(down);
      expect(focused(tester), 'tall 2');
      await tester.pressKey(up);
      expect(focused(tester, tall: true), 'tall 1');
      await tester.pressKey(tab);
      await tester.pressKey(tab);
      expect(find.text(l10n.lookUp('tall 1')).hitTestable(), findsOneWidget);
      await tester.pressKey(up);
      expect(focused(tester, tall: true), 'tall 1');
    }, variant: linux);

    testWidgets(
      'Reverse, mode and language searches focus selected input at $size',
      (tester) async {
        await start(tester, size);
        await tester.pressKey(down);
        await tester.pressKey(keyL);
        expectSearch('word 0');
        expect(dictionary.lastLanguage, Language.cze);
        await tester.pressKey(enter);
        await tester.pressKey(enter);
        await tester.tap(find.text(l10n.lookUp('word 0')));
        await tester.pumpAndSettle();
        expectSearch('word 0');
        expect(dictionary.lastLanguage, Language.eng);
        for (final action in [
          LogicalKeyboardKey.digit2,
          LogicalKeyboardKey.digit1,
          LogicalKeyboardKey.digit3,
          keyL,
        ]) {
          await tester.pressKey(down);
          await tester.pressKey(action, modifier: alt);
          expectSearch('word 0');
        }
        expect(dictionary.lastLanguage, Language.cze);
        expect(
          tester.widget<ResultsView>(find.byType(ResultsView)).result.mode,
          SearchMode.fulltext,
        );
      },
      variant: linux,
    );

    testWidgets(
      'Empty results have two reachable buttons and an exit at $size',
      (tester) async {
        await start(tester, size, query: 'missing');
        await tester.pressKey(enter, repeat: true);
        expect(
          Focus.of(tester.element(find.text(l10n.searchAnywhere))).hasFocus,
          isTrue,
        );
        await tester.pressKey(down);
        expect(
          Focus.of(tester.element(find.text(l10n.searchInCzech))).hasFocus,
          isTrue,
        );
        await tester.pressKey(up);
        await tester.pressKey(up);
        expectSearch('missing');
        await tester.pressKey(down);
        await tester.pressKey(enter);
        expectSearch('missing');
        await tester.pressKey(down);
        expect(
          Focus.of(tester.element(find.text(l10n.searchInCzech))).hasFocus,
          isTrue,
        );
      },
      variant: linux,
    );

    testWidgets('Closed rows can be copied and spoken at $size', (
      tester,
    ) async {
      String? copied;
      var fail = false;
      tester.onCopy((text) {
        if (fail) throw PlatformException(code: 'clipboard');
        copied = text;
      });
      await start(tester, size);
      await tester.pressKey(LogicalKeyboardKey.keyP);
      await tester.pressKey(keyL);
      expect(find.text(l10n.speechError), findsNothing);
      expect(search.focusNode!.hasFocus, isTrue);
      await tester.pressKey(LogicalKeyboardKey.keyP, modifier: alt);
      expect(find.text(l10n.speechError), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pressKey(down);
      await tester.pressKey(LogicalKeyboardKey.keyC, modifier: ctrl);
      expect(copied, 'word 0');
      expect(find.text(l10n.copied), findsOneWidget);
      fail = true;
      await tester.pressKey(LogicalKeyboardKey.keyC, modifier: ctrl);
      expect(find.text(l10n.copyError), findsOneWidget);
      for (final modifier in [null, shift]) {
        await tester.pump(const Duration(seconds: 5));
        await tester.pressKey(LogicalKeyboardKey.keyP, modifier: modifier);
        expect(find.text(l10n.speechError), findsOneWidget);
      }
      expect(find.text(l10n.copy), findsNothing);
    }, variant: linux);
  }
}
