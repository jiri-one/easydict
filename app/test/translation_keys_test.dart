import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:easydict/app.dart';
import 'package:easydict/data/dictionary.dart';
import 'package:easydict/l10n/app_localizations.dart';
import 'package:easydict/settings.dart';
import 'package:easydict/translation_controller.dart';
import 'package:easydict/ui/help_page.dart';
import 'package:easydict/ui/home_page.dart';
import 'package:easydict/ui/translation_view.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_dictionary.dart';
import 'fake_translation.dart';

void main() {
  const down = LogicalKeyboardKey.arrowDown;
  const up = LogicalKeyboardKey.arrowUp;
  const right = LogicalKeyboardKey.arrowRight;
  const left = LogicalKeyboardKey.arrowLeft;
  const enter = LogicalKeyboardKey.enter;
  const tab = LogicalKeyboardKey.tab;
  const esc = LogicalKeyboardKey.escape;
  const alt = LogicalKeyboardKey.altLeft;
  const ctrl = LogicalKeyboardKey.controlLeft;
  const home = LogicalKeyboardKey.home;
  const end = LogicalKeyboardKey.end;
  const edit = LogicalKeyboardKey.keyE;
  const copy = LogicalKeyboardKey.keyC;
  final linux = TargetPlatformVariant.only(TargetPlatform.linux);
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

  Future<void> start(WidgetTester tester, Size size, [String text = '']) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(size.width > 500 ? 1.714 : 1),
          ),
          child: child!,
        ),
        home: HomePage(
          dictionary: dictionary,
          settings: await Settings.load(),
          translation: controller,
          initialTranslate: true,
          initialQuery: text,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> key(
    WidgetTester tester,
    LogicalKeyboardKey key, [
    LogicalKeyboardKey? modifier,
  ]) async {
    if (modifier != null) await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(key);
    if (modifier != null) await tester.sendKeyUpEvent(modifier);
    await tester.pumpAndSettle();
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
    await key(tester, enter);
    expectField(tester, text, selected: true);
    expect(dictionary.lastLanguage, language);
    expect(dictionary.lastFromText, isTrue);
    if (back) {
      await key(tester, left, alt);
    } else {
      await key(tester, esc);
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
    testWidgets('Only arrows repeat through a translation at $size', (
      tester,
    ) async {
      await start(tester, size);
      await tester.enterText(field, 'one two three');
      await tester.sendKeyDownEvent(ctrl);
      await tester.sendKeyDownEvent(enter);
      await tester.pumpAndSettle();
      await tester.sendKeyRepeatEvent(enter);
      await tester.sendKeyUpEvent(enter);
      await tester.sendKeyUpEvent(ctrl);
      await tester.pumpAndSettle();
      expect(engine.requests, hasLength(1));
      await tester.sendKeyDownEvent(right);
      await tester.pumpAndSettle();
      await tester.sendKeyRepeatEvent(right);
      await tester.sendKeyUpEvent(right);
      await tester.pumpAndSettle();
      await checkWord(tester, 'three');
      await tester.sendKeyDownEvent(esc);
      await tester.pumpAndSettle();
      await tester.sendKeyRepeatEvent(esc);
      await tester.sendKeyUpEvent(esc);
      await tester.pumpAndSettle();
      expectField(tester, 'one two three', selected: true);
    }, variant: linux);

    testWidgets(
      'A missing model can be left or installed without losing focus at $size',
      (tester) async {
        engine.installed.clear();
        await start(tester, size, 'Hello');
        expectButton(tester, l10n.download);
        await key(tester, esc);
        expectField(tester, 'Hello', selected: true);
        await key(tester, enter, ctrl);
        expectButton(tester, l10n.download);
        await key(tester, enter);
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
      await key(tester, enter, ctrl);
      await checkWord(tester, "Don't");
      await key(tester, right);
      await checkWord(tester, 'go', back: true);
      await key(tester, down);
      await checkWord(tester, 'Home');
      await key(tester, right);
      await checkWord(tester, 'Dobrý', language: Language.cze);
      await key(tester, left);
      await checkWord(tester, 'Home');
      await key(tester, end);
      await checkWord(tester, '42', language: Language.cze);
      await key(tester, up);
      await checkWord(tester, 'Dobrý', language: Language.cze);
      await key(tester, up);
      await checkWord(tester, 'Home');
      await key(tester, home);
      await checkWord(tester, "Don't");
      await key(tester, tab);
      expectButton(tester, l10n.edit);
      await key(tester, tab);
      expectButton(tester, l10n.newText);
      await key(tester, tab);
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
        await key(tester, esc);
        expect(engine.requests.single.$3.isCancelled, isTrue);
        expectField(tester, 'Please keep this');
        engine.pending = null;
        await key(tester, enter, ctrl);
        expectWords(tester);
        await key(tester, edit);
        expectField(tester, 'Please keep this');
        await key(tester, enter, ctrl);
        await key(tester, esc);
        expectField(tester, 'Please keep this', selected: true);
        await key(tester, esc);
        expectField(tester, '');
      },
      variant: linux,
    );

    testWidgets(
      'Typing changes Escape but Alt+Left still returns to the word at $size',
      (tester) async {
        await start(tester, size, 'Hello there');
        await key(tester, right);
        await key(tester, enter);
        expectField(tester, 'there', selected: true);
        await tester.enterText(field, 'typed');
        await tester.pump(const Duration(milliseconds: 125));
        await key(tester, esc);
        expectField(tester, '');
        await key(tester, left, alt);
        await checkWord(tester, 'there');
      },
      variant: linux,
    );

    testWidgets(
      'Model, download, retry and error keep the next action focused at $size',
      (tester) async {
        await start(tester, size, 'řeka');
        expectButton(tester, l10n.download);
        await key(tester, enter);
        expectButton(tester, l10n.cancel);
        engine.downloads[Language.cze]!.completeError(Exception('offline'));
        await tester.pumpAndSettle();
        expectButton(tester, l10n.retry);
        await key(tester, enter);
        engine.pending = Completer<String>();
        engine.downloads[Language.cze]!.complete();
        await tester.pumpAndSettle();
        expectButton(tester, l10n.cancel);
        engine.pending!.completeError(Exception('failed'));
        await tester.pumpAndSettle();
        expectButton(tester, l10n.retry);
        await key(tester, esc);
        expectField(tester, 'řeka', selected: true);
        engine.pending = null;
        await key(tester, enter, ctrl);
        await checkWord(tester, 'řeka', language: Language.cze);
      },
      variant: linux,
    );

    testWidgets(
      'An answer behind help or the dictionary leaves focus there at $size',
      (tester) async {
        engine.pending = Completer<String>();
        await start(tester, size, 'Hello');
        await key(tester, LogicalKeyboardKey.f1);
        expect(find.byType(HelpPage), findsOneWidget);
        final previous = primaryFocus;
        engine.pending!.complete('Ahoj');
        await tester.pumpAndSettle();
        expect(primaryFocus, same(previous));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await checkWord(tester, 'Hello');
        engine.pending = Completer<String>();
        await key(tester, enter, ctrl);
        await key(tester, LogicalKeyboardKey.keyT, alt);
        await tester.enterText(field, 'query');
        await tester.pump(const Duration(milliseconds: 125));
        engine.pending!.complete('Zdravím');
        await tester.pumpAndSettle();
        expectField(tester, 'query');
        await key(tester, LogicalKeyboardKey.keyT, alt);
        await key(tester, end);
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
      await key(tester, down);
      await key(tester, enter);
      final firstWrap = dictionary.lastQuery!;
      expect(firstWrap, isNot('word0'));
      await key(tester, esc);
      await key(tester, up);
      await checkWord(tester, 'word0');
      await key(tester, LogicalKeyboardKey.pageDown);
      await key(tester, LogicalKeyboardKey.pageDown);
      final offset = scroll(tester);
      expect(offset, greaterThan(300));
      await key(tester, enter);
      final word = dictionary.lastQuery!;
      await key(tester, esc);
      await checkWord(tester, word);
      await key(tester, LogicalKeyboardKey.pageUp);
      expect(scroll(tester), lessThan(offset));
      await key(tester, end);
      await checkWord(tester, 'slovo999', language: Language.cze);
      await key(tester, home);
      tester.view.physicalSize = const Size(325, 719);
      await tester.pumpAndSettle();
      await key(tester, down);
      await key(tester, enter);
      final secondWrap = dictionary.lastQuery!;
      expect(secondWrap, isNot(firstWrap));
      await key(tester, esc);
      expect(
        wordBox(tester, original, secondWrap).top,
        greaterThan(wordBox(tester, original, 'word0').top),
      );
    }, variant: linux);

    testWidgets(
      'Mouse selection keeps Ctrl+C and the next arrow resumes words at $size',
      (tester) async {
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = call.arguments['text'];
            }
            return null;
          },
        );
        const text = 'Hello there';
        await start(tester, size, text);
        await key(tester, copy, ctrl);
        expect(copied, engine.result);
        expect(find.text(l10n.copied), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        final box = wordBox(tester, text, 'Hello');
        final gesture = await tester.startGesture(
          box.centerLeft + const Offset(1, 0),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await gesture.moveTo(box.centerRight - const Offset(1, 0));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        await key(tester, copy, ctrl);
        expect(copied, 'Hello');
        await key(tester, right);
        await key(tester, copy, ctrl);
        expect(copied, engine.result);
        await checkWord(tester, 'there');
        await tester.tapAt(wordBox(tester, engine.result, 'den').center);
        await tester.pumpAndSettle();
        expectField(tester, 'den', selected: true);
        await key(tester, esc);
        await checkWord(tester, 'den', language: Language.cze);
        expect(find.byType(TranslationView), findsOneWidget);
      },
      variant: linux,
    );
  }
}
