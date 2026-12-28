import 'dart:async';

import 'package:easydict/data/dictionary.dart';
import 'package:easydict/l10n/app_localizations.dart';
import 'package:easydict/settings.dart';
import 'package:easydict/translation_controller.dart';
import 'package:easydict/ui/help_page.dart';
import 'package:easydict/ui/home_page.dart';
import 'package:easydict/ui/keyboard.dart';
import 'package:easydict/ui/linux_window_frame.dart';
import 'package:easydict/ui/translation_view.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_dictionary.dart';
import 'fake_translation.dart';
import 'linux_app.dart';

void main() {
  final field = find.byType(TextField);
  final area = find.byType(SelectionArea);
  late FakeDictionary dictionary;
  late FakeTranslation engine;
  late AppLocalizations l10n;
  late TranslationController controller;

  setUp(() {
    engine = FakeTranslation();
    dictionary = FakeDictionary('test');
    controller = TranslationController(engine);
    SharedPreferences.setMockInitialValues({});
  });

  final toolbar = find.byType(AdaptiveTextSelectionToolbar);

  Future<void> openTextMenu(WidgetTester tester, Offset position) async {
    await tester.tapAt(position, buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(toolbar, findsOneWidget);
  }

  Future<void> start(WidgetTester tester, Size size, [String text = '']) async {
    l10n = await tester.startApp(
      HomePage(
        dictionary: dictionary,
        settings: await Settings.load(),
        translation: controller,
        initialTranslate: true,
        initialQuery: text,
      ),
      size: size,
      textScale: size.width > 500 ? 1.714 : 1,
    );
  }

  void expectField(WidgetTester tester, String text, {bool selected = false}) {
    final input = tester.widget<TextField>(field);
    expect(input.focusNode!.hasPrimaryFocus, isTrue);
    expect(input.controller!.text, text);
    if (selected) expect(input.controller!.selection.textInside(text), text);
  }

  void expectWords(WidgetTester tester) {
    expect(
      tester.widget<SelectionArea>(area).focusNode!.hasPrimaryFocus,
      isTrue,
    );
  }

  double scroll(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(of: area, matching: find.byType(Scrollable)).first,
      )
      .position
      .pixels;

  Future<void> checkWord(
    WidgetTester tester,
    String text, {
    Language language = Language.eng,
    bool back = false,
  }) async {
    expectWords(tester);
    final before = scroll(tester);
    await tester.pressKey(enter);
    expectField(tester, text, selected: true);
    expect(dictionary.lastLanguage, language);
    expect(dictionary.lastFromText, isTrue);
    if (back) {
      await tester.pressKey(left, modifier: alt);
    } else {
      await tester.pressKey(esc);
    }
    expectWords(tester);
    expect(scroll(tester), closeTo(before, 0.1));
  }

  Rect wordBox(WidgetTester tester, String text, String word) {
    final rich = find.text(text, findRichText: true);
    final paragraph = tester.renderObject<RenderParagraph>(rich);
    final start = text.indexOf(word);
    final box = paragraph
        .getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: start + word.length),
        )
        .first;
    return box.toRect().shift(tester.getTopLeft(rich));
  }

  void expectButton(WidgetTester tester, String label) {
    expect(Focus.of(tester.element(find.text(label))).hasFocus, isTrue);
    expect(find.text(label).hitTestable(), findsOneWidget);
  }

  for (final size in [const Size(1249, 866), const Size(480, 800)]) {
    testWidgets('Tab shows every button of a scrolled translation at $size', (
      tester,
    ) async {
      engine.result = 'Dobrý den.\n' * 100;
      await start(tester, size, 'Hello there.\n' * 100);
      await tester.pressKey(end);
      for (final label in [
        l10n.edit,
        l10n.newText,
        l10n.showFullText,
        l10n.copy,
      ]) {
        await tester.pressKey(tab);
        expectButton(tester, label);
      }
      tester.view.physicalSize = const Size(298, 600);
      await tester.pumpAndSettle();
      expectButton(tester, l10n.copy);
      await tester.pressKey(tab);
      expect(
        find.descendant(
          of: find.byType(LinuxHeaderBar),
          matching: find.byWidgetPredicate(
            (w) => w is FocusOutline && w.focused,
          ),
        ),
        findsOneWidget,
      );
    }, variant: linux);

    testWidgets('Escape closes the text menu before anything else at $size', (
      tester,
    ) async {
      await start(tester, size);
      await tester.enterText(field, 'Hello');
      await openTextMenu(tester, tester.getCenter(field));
      await tester.pressKey(esc);
      expect(toolbar, findsNothing);
      expectField(tester, 'Hello');
      await tester.pressKey(enter, modifier: ctrl);
      await openTextMenu(tester, wordBox(tester, 'Hello', 'Hello').center);
      await tester.pressKey(esc);
      expect(toolbar, findsNothing);
      expect(area, findsOneWidget);
      await tester.pressKey(esc);
      expectField(tester, 'Hello', selected: true);
    }, variant: linux);

    testWidgets('A quick answer in another language has a cursor at $size', (
      tester,
    ) async {
      engine.installed.add(Language.cze);
      await start(tester, size, 'Hello there');
      await tester.pressKey(right);
      await tester.pressKey(LogicalKeyboardKey.digit3, modifier: alt);
      expect(engine.requests.last.$2, Language.cze);
      await checkWord(tester, 'Hello', language: Language.cze);
    }, variant: linux);

    testWidgets('The keypad translates and looks up a word at $size', (
      tester,
    ) async {
      await start(tester, size);
      await tester.enterText(field, 'Hello there');
      await tester.pressKey(LogicalKeyboardKey.numpadEnter, modifier: ctrl);
      await tester.pressKey(right);
      await tester.pressKey(LogicalKeyboardKey.numpadEnter);
      expectField(tester, 'there', selected: true);
    }, variant: linux);

    testWidgets(
      'An existing result keeps focus on its Edit action after Help at $size',
      (tester) async {
        await start(tester, size, 'one two three');
        await tester.pressKey(right);
        await tester.pressKey(tab);
        expectButton(tester, l10n.edit);
        final previous = primaryFocus;
        await tester.pressKey(LogicalKeyboardKey.f1);
        expect(find.byType(HelpPage), findsOneWidget);
        await tester.pressKey(esc);
        expect(primaryFocus, same(previous));
        expectButton(tester, l10n.edit);
        await tester.pressKey(tab, modifier: shift);
        await checkWord(tester, 'two');
      },
      variant: linux,
    );

    testWidgets('Enter on Show full text focuses word zero at $size', (
      tester,
    ) async {
      final original = List.generate(300, (i) => 'word$i').join(' ');
      await start(tester, size, original);
      await tester.pressKey(right);
      await tester.pressKey(tab);
      await tester.pressKey(tab);
      await tester.pressKey(tab);
      expectButton(tester, l10n.showFullText);
      await tester.pressKey(enter);
      await checkWord(tester, 'word0');
    }, variant: linux);

    testWidgets('Only arrows repeat through a translation at $size', (
      tester,
    ) async {
      await start(tester, size);
      await tester.enterText(field, 'one two three');
      await tester.pressKey(enter, modifier: ctrl, repeat: true);
      expect(engine.requests, hasLength(1));
      await tester.pressKey(right, repeat: true);
      await checkWord(tester, 'three');
      await tester.pressKey(esc, repeat: true);
      expectField(tester, 'one two three', selected: true);
    }, variant: linux);

    testWidgets(
      'A missing model can be left or installed without losing focus at $size',
      (tester) async {
        engine.installed.clear();
        await start(tester, size, 'Hello');
        expectButton(tester, l10n.download);
        await tester.pressKey(esc);
        expectField(tester, 'Hello', selected: true);
        await tester.pressKey(enter, modifier: ctrl);
        expectButton(tester, l10n.download);
        await tester.pressKey(enter);
        expectButton(tester, l10n.cancel);
        engine.downloads[Language.eng]!.complete();
        await tester.pumpAndSettle();
        await checkWord(tester, 'Hello');
      },
      variant: linux,
    );

    testWidgets('Both texts share a word cursor and one Tab stop at $size', (
      tester,
    ) async {
      engine.result = 'Dobrý!\n\n... den. 42';
      await start(tester, size);
      await tester.enterText(field, '  “Don’t” ... go.\n\n !!!\nHome.');
      await tester.pressKey(enter, modifier: ctrl);
      await checkWord(tester, "Don't");
      await tester.pressKey(right);
      await checkWord(tester, 'go', back: true);
      await tester.pressKey(down);
      await checkWord(tester, 'Home');
      await tester.pressKey(right);
      await checkWord(tester, 'Dobrý', language: Language.cze);
      await tester.pressKey(left);
      await checkWord(tester, 'Home');
      await tester.pressKey(end);
      await checkWord(tester, '42', language: Language.cze);
      await tester.pressKey(up);
      await checkWord(tester, 'Dobrý', language: Language.cze);
      await tester.pressKey(up);
      await checkWord(tester, 'Home');
      await tester.pressKey(home);
      await checkWord(tester, "Don't");
      await tester.pressKey(tab);
      expectButton(tester, l10n.edit);
      await tester.pressKey(tab);
      expectButton(tester, l10n.newText);
      await tester.pressKey(tab);
      expectButton(tester, l10n.copy);
    }, variant: linux);

    testWidgets(
      'Escape cancels, selects a result for replacement and clears at $size',
      (tester) async {
        engine.pending = Completer<String>();
        await start(tester, size);
        await tester.enterText(field, 'Please keep this');
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.translate));
        await tester.pumpAndSettle();
        expectButton(tester, l10n.cancel);
        await tester.pressKey(esc);
        expect(engine.requests.single.$3.isCancelled, isTrue);
        expectField(tester, 'Please keep this');
        engine.pending = null;
        await tester.pressKey(enter, modifier: ctrl);
        expectWords(tester);
        expect(await tester.repeatIsStopped(LogicalKeyboardKey.keyE), isTrue);
        expectField(tester, 'Please keep this');
        await tester.pressKey(enter, modifier: ctrl);
        await tester.pressKey(esc);
        expectField(tester, 'Please keep this', selected: true);
        await tester.pressKey(esc);
        expectField(tester, '');
      },
      variant: linux,
    );

    testWidgets(
      'Typing changes Escape but Alt+Left still returns to the word at $size',
      (tester) async {
        await start(tester, size, 'Hello there');
        await tester.pressKey(right);
        await tester.pressKey(enter);
        expectField(tester, 'there', selected: true);
        await tester.enterText(field, 'typed');
        await tester.pump(const Duration(milliseconds: 125));
        await tester.pressKey(esc);
        expectField(tester, '');
        await tester.pressKey(left, modifier: alt);
        await checkWord(tester, 'there');
      },
      variant: linux,
    );

    testWidgets(
      'Model, download, retry and error keep the next action focused at $size',
      (tester) async {
        await start(tester, size, 'řeka');
        expectButton(tester, l10n.download);
        await tester.pressKey(enter);
        expectButton(tester, l10n.cancel);
        engine.downloads[Language.cze]!.completeError(Exception('offline'));
        await tester.pumpAndSettle();
        expectButton(tester, l10n.retry);
        await tester.pressKey(enter);
        engine.pending = Completer<String>();
        engine.downloads[Language.cze]!.complete();
        await tester.pumpAndSettle();
        expectButton(tester, l10n.cancel);
        engine.pending!.completeError(Exception('failed'));
        await tester.pumpAndSettle();
        expectButton(tester, l10n.retry);
        await tester.pressKey(esc);
        expectField(tester, 'řeka', selected: true);
        engine.pending = null;
        await tester.pressKey(enter, modifier: ctrl);
        await checkWord(tester, 'řeka', language: Language.cze);
      },
      variant: linux,
    );

    testWidgets(
      'An answer behind help or the dictionary leaves focus there at $size',
      (tester) async {
        engine.pending = Completer<String>();
        await start(tester, size, 'Hello');
        await tester.pressKey(LogicalKeyboardKey.f1);
        expect(find.byType(HelpPage), findsOneWidget);
        final previous = primaryFocus;
        engine.pending!.complete('Ahoj');
        await tester.pumpAndSettle();
        expect(primaryFocus, same(previous));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await checkWord(tester, 'Hello');
        engine.pending = Completer<String>();
        await tester.pressKey(enter, modifier: ctrl);
        await tester.pressKey(LogicalKeyboardKey.keyT, modifier: alt);
        await tester.enterText(field, 'query');
        await tester.pump(const Duration(milliseconds: 125));
        engine.pending!.complete('Zdravím');
        await tester.pumpAndSettle();
        expectField(tester, 'query');
        await tester.pressKey(LogicalKeyboardKey.keyT, modifier: alt);
        await tester.pressKey(end);
        await checkWord(tester, 'Zdravím', language: Language.cze);
      },
      variant: linux,
    );

    testWidgets('Long text, wrapped lines, paging and resize at $size', (
      tester,
    ) async {
      final original = List.generate(3100, (i) => 'word$i').join(' ');
      engine.result = List.generate(1000, (i) => 'slovo$i').join('\r\n');
      await start(tester, size, original);
      await tester.ensureVisible(find.text(l10n.showFullText));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.showFullText));
      await tester.pumpAndSettle();
      expect(find.text(l10n.showFullText), findsNothing);
      await checkWord(tester, 'word0');
      await tester.pressKey(down);
      await tester.pressKey(enter);
      final firstWrap = dictionary.lastQuery!;
      expect(firstWrap, isNot('word0'));
      await tester.pressKey(esc);
      await tester.pressKey(up);
      await checkWord(tester, 'word0');
      await tester.pressKey(pageDown);
      await tester.pressKey(pageDown);
      final offset = scroll(tester);
      expect(offset, greaterThan(300));
      await tester.pressKey(enter);
      final word = dictionary.lastQuery!;
      await tester.pressKey(esc);
      await checkWord(tester, word);
      await tester.pressKey(pageUp);
      expect(scroll(tester), lessThan(offset));
      await tester.pressKey(end);
      await checkWord(tester, 'slovo999', language: Language.cze);
      await tester.pressKey(home);
      tester.view.physicalSize = const Size(325, 719);
      await tester.pumpAndSettle();
      await tester.pressKey(down);
      await tester.pressKey(enter);
      final secondWrap = dictionary.lastQuery!;
      expect(secondWrap, isNot(firstWrap));
      await tester.pressKey(esc);
      expect(
        wordBox(tester, original, secondWrap).top,
        greaterThan(wordBox(tester, original, 'word0').top),
      );
    }, variant: linux);

    testWidgets('Page keys cross a page without words at $size', (
      tester,
    ) async {
      await start(tester, size, 'Hello${'\n' * 60}there');
      await tester.pressKey(end);
      for (final key in [pageUp, pageDown]) {
        for (var page = 0; page < 6; page++) {
          await tester.pressKey(key);
        }
        await checkWord(
          tester,
          key == pageUp ? 'Hello' : 'den',
          language: key == pageUp ? Language.eng : Language.cze,
        );
      }
    }, variant: linux);

    testWidgets('The wheel reads on without the word cursor at $size', (
      tester,
    ) async {
      engine.result = 'Dobrý den.\n' * 100;
      await start(tester, size, 'Hello there.\n' * 10);
      await tester.wheel(area, 900);
      await tester.switchWindows();
      await tester.openAndClose(LogicalKeyboardKey.f1);
      await tester.openAndClose(LogicalKeyboardKey.f10);
      await tester.pressKey(LogicalKeyboardKey.keyT, modifier: alt);
      await tester.pressKey(LogicalKeyboardKey.keyT, modifier: alt);
      tester.view.physicalSize = size - const Offset(0, 100) as Size;
      await tester.pumpAndSettle();
      expect(scroll(tester), 900);
      await tester.pressKey(pageDown);
      expect(scroll(tester), inInclusiveRange(1100, 1700));
      await checkWord(tester, 'Dobrý', language: Language.cze);
      await tester.wheel(area, -900);
      final offset = scroll(tester);
      await tester.pressKey(right);
      expect(scroll(tester), greaterThan(offset));
      await checkWord(tester, 'den', language: Language.cze);
    }, variant: linux);

    testWidgets(
      'Mouse selection keeps Ctrl+C and the next arrow resumes words at $size',
      (tester) async {
        String? copied;
        tester.onCopy((text) => copied = text);
        const text = 'Hello there';
        await start(tester, size, text);
        await tester.pressKey(LogicalKeyboardKey.keyC, modifier: ctrl);
        expect(copied, engine.result);
        expect(find.text(l10n.copied), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        final box = wordBox(tester, text, 'Hello');
        await tester.selectWithMouse(box);
        await tester.pressKey(LogicalKeyboardKey.keyC, modifier: ctrl);
        expect(copied, 'Hello');
        await tester.pressKey(enter);
        expect(dictionary.searches, 0);
        await tester.pressKey(right);
        await tester.pressKey(LogicalKeyboardKey.keyC, modifier: ctrl);
        expect(copied, engine.result);
        await checkWord(tester, 'there');
        await tester.tapAt(wordBox(tester, engine.result, 'den').center);
        await tester.pumpAndSettle();
        expectField(tester, 'den', selected: true);
        await tester.pressKey(esc);
        await checkWord(tester, 'den', language: Language.cze);
        expect(find.byType(TranslationView), findsOneWidget);
      },
      variant: linux,
    );
  }

  testWidgets('A new text can be started below a scrolled form', (
    tester,
  ) async {
    engine.installed.clear();
    await start(tester, const Size(240, 490));
    await tester.enterText(field, 'the dog');
    for (var index = 0; index < 3; index++) {
      await tester.pressKey(tab);
    }
    expectButton(tester, l10n.download);
    await tester.pressKey(LogicalKeyboardKey.keyN, modifier: ctrl);
    expectField(tester, '');
    expect(field.hitTestable(), findsOneWidget);
  }, variant: linux);
}
