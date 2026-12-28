import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:easydict/app.dart';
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
      cze: '$query $i',
      author: query == 'tall' && i == 1 ? 'author ' * 400 : null,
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
  const down = LogicalKeyboardKey.arrowDown;
  const up = LogicalKeyboardKey.arrowUp;
  const enter = LogicalKeyboardKey.enter;
  const tab = LogicalKeyboardKey.tab;
  const alt = LogicalKeyboardKey.altLeft;
  const ctrl = LogicalKeyboardKey.controlLeft;
  const keyL = LogicalKeyboardKey.keyL;
  final linux = TargetPlatformVariant.only(TargetPlatform.linux);
  final field = find.byType(TextField);
  late _Dictionary dictionary;
  late AppLocalizations l10n;
  late TextField search;

  Future<void> start(
    WidgetTester tester,
    Size size, {
    String query = 'word',
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    dictionary = _Dictionary();
    SharedPreferences.setMockInitialValues({});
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
          initialQuery: query,
          translation: TranslationController(FakeTranslation()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    search = tester.widget<TextField>(field);
    expect(search.focusNode!.hasPrimaryFocus, isTrue);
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

  void expectSearch(String text) {
    expect(search.focusNode!.hasPrimaryFocus, isTrue);
    expect(search.controller!.text, text);
    expect(search.controller!.selection.textInside(text), text);
  }

  String focused(WidgetTester tester, {bool tall = false}) {
    final row = find.descendant(
      of: find.byWidgetPredicate((w) => w is FocusOutline && w.focused),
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
      dictionary.delay = Completer<void>();
      await tester.enterText(field, 'new');
      await tester.pump(const Duration(milliseconds: 125));
      await tester.tap(find.text('word 0'));
      await tester.pumpAndSettle();
      expect(focused(tester), 'word 0');
      dictionary.delay!.complete();
      await tester.pumpAndSettle();
      expectSearch('new');
      await key(tester, down);
      expect(focused(tester), 'new 0');
      await tester.sendKeyDownEvent(down);
      await tester.pumpAndSettle();
      await tester.sendKeyRepeatEvent(down);
      await tester.sendKeyUpEvent(down);
      await tester.pumpAndSettle();
      expect(focused(tester), 'new 2');
    }, variant: linux);

    testWidgets('Reverse lookups still lead back to the translation at $size', (
      tester,
    ) async {
      await start(tester, size);
      await key(tester, LogicalKeyboardKey.keyT, alt);
      await tester.enterText(field, 'first second');
      await key(tester, enter, ctrl);
      await key(tester, LogicalKeyboardKey.arrowRight);
      await key(tester, enter);
      expectSearch('second');
      await key(tester, down);
      await key(tester, keyL);
      expectSearch('second 0');
      await key(tester, LogicalKeyboardKey.escape);
      expect(
        tester
            .widget<SelectionArea>(find.byType(SelectionArea))
            .focusNode!
            .hasPrimaryFocus,
        isTrue,
      );
      await key(tester, enter);
      expectSearch('second');
    }, variant: linux);

    testWidgets('Ctrl+C respects text selected in a detail at $size', (
      tester,
    ) async {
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
      await start(tester, size);
      await key(tester, down);
      await key(tester, enter);
      final word = find.widgetWithText(SelectableText, 'word').last;
      final rect = tester.getRect(word);
      final gesture = await tester.startGesture(
        rect.centerLeft + const Offset(1, 0),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveTo(rect.centerRight - const Offset(1, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      await key(tester, LogicalKeyboardKey.keyC, ctrl);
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
      await key(tester, up);
      expectSearch('early');
      dictionary.delay = Completer<void>();
      await tester.enterText(field, 'late');
      await tester.pump(const Duration(milliseconds: 125));
      await key(tester, enter);
      expect(search.focusNode!.hasFocus, isTrue);
      dictionary.delay!.complete();
      await tester.pumpAndSettle();
      expect(focused(tester), 'late 0');
      await key(tester, down);
      expect(focused(tester), 'late 1');
      await key(tester, down);
      expect(focused(tester), 'late 2');
      await key(tester, up);
      expect(focused(tester), 'late 1');
      await key(tester, LogicalKeyboardKey.keyP, alt);
      expect(find.text(l10n.speechError), findsOneWidget);
    }, variant: linux);

    testWidgets(
      'Home, End and pages keep a lazy row and headword visible at $size',
      (tester) async {
        await start(tester, size);
        await key(tester, enter);
        expect(find.text('word 200'), findsNothing);
        expect(focused(tester), 'word 0');
        await key(tester, LogicalKeyboardKey.pageUp);
        expect(focused(tester), 'word 0');
        await key(tester, LogicalKeyboardKey.pageDown);
        final middle = int.parse(focused(tester).split(' ').last);
        expect(middle, greaterThan(2));
        await key(tester, LogicalKeyboardKey.pageUp);
        expect(focused(tester), 'word 0');
        await key(tester, LogicalKeyboardKey.end);
        expect(focused(tester), 'word 200');
        expect(find.text('last').hitTestable(), findsOneWidget);
        await key(tester, up);
        expect(focused(tester), 'word 199');
        await key(tester, LogicalKeyboardKey.home);
        expect(focused(tester), 'word 0');
        expect(find.text('word').first.hitTestable(), findsOneWidget);
        await key(tester, down);
        await key(tester, down);
        await key(tester, LogicalKeyboardKey.pageDown);
        await key(tester, LogicalKeyboardKey.pageUp);
        expect(focused(tester), 'word 2');
        expect(find.text('second').hitTestable(), findsOneWidget);
      },
      variant: linux,
    );

    testWidgets(
      'Enter and Tab walk details and mouse collapse returns focus at $size',
      (tester) async {
        await start(tester, size);
        await key(tester, down);
        await key(tester, down);
        await tester.sendKeyDownEvent(enter);
        await tester.pumpAndSettle();
        await tester.sendKeyRepeatEvent(enter);
        await tester.sendKeyUpEvent(enter);
        await tester.pumpAndSettle();
        expect(find.text(l10n.copy).hitTestable(), findsOneWidget);
        expect(focused(tester), 'word 1');
        await key(tester, tab);
        expect(
          Focus.of(tester.element(find.byIcon(Icons.volume_up_outlined).at(1)))
              .hasFocus,
          isTrue,
        );
        await key(tester, up);
        expect(focused(tester), 'word 1');
        await key(tester, tab);
        await key(tester, tab);
        expect(
          Focus.of(tester.element(find.text(l10n.lookUp('word 1')))).hasFocus,
          isTrue,
        );
        await key(tester, tab);
        expect(Focus.of(tester.element(find.text(l10n.copy))).hasFocus, isTrue);
        await tester.tap(find.text('word 1').first);
        await tester.pumpAndSettle();
        expect(focused(tester), 'word 1');
        expect(find.text(l10n.copy), findsNothing);
        await key(tester, enter);
        await key(tester, tab);
        await key(tester, down);
        expect(focused(tester), 'word 2');
        await key(tester, up);
        await key(tester, enter);
        expect(find.text(l10n.copy), findsNothing);
      },
      variant: linux,
    );

    testWidgets('The next row can be beyond a screenful of details at $size', (
      tester,
    ) async {
      await start(tester, size, query: 'tall');
      await key(tester, down);
      await key(tester, down);
      await key(tester, enter);
      expect(focused(tester, tall: true), 'tall 1');
      expect(find.text('tall 2'), findsNothing);
      await key(tester, down);
      expect(focused(tester), 'tall 2');
      await key(tester, up);
      expect(focused(tester, tall: true), 'tall 1');
      await key(tester, tab);
      await key(tester, tab);
      expect(find.text(l10n.lookUp('tall 1')).hitTestable(), findsOneWidget);
      await key(tester, up);
      expect(focused(tester, tall: true), 'tall 1');
    }, variant: linux);

    testWidgets(
      'Reverse, mode and language searches focus selected input at $size',
      (tester) async {
        await start(tester, size);
        await key(tester, down);
        await key(tester, keyL);
        expectSearch('word 0');
        expect(dictionary.lastLanguage, Language.cze);
        await key(tester, enter);
        await key(tester, enter);
        await tester.tap(find.text(l10n.lookUp('word 0')));
        await tester.pumpAndSettle();
        expectSearch('word 0');
        expect(dictionary.lastLanguage, Language.eng);
        for (final action in [
          LogicalKeyboardKey.digit1,
          LogicalKeyboardKey.digit2,
          LogicalKeyboardKey.digit3,
          keyL,
        ]) {
          await key(tester, down);
          await key(tester, action, alt);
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
        await tester.sendKeyDownEvent(enter);
        await tester.pumpAndSettle();
        await tester.sendKeyRepeatEvent(enter);
        await tester.sendKeyUpEvent(enter);
        await tester.pumpAndSettle();
        expect(
          Focus.of(tester.element(find.text(l10n.searchAnywhere))).hasFocus,
          isTrue,
        );
        await key(tester, down);
        expect(
          Focus.of(tester.element(find.text(l10n.searchInCzech))).hasFocus,
          isTrue,
        );
        await key(tester, up);
        await key(tester, up);
        expectSearch('missing');
        await key(tester, down);
        await key(tester, enter);
        expectSearch('missing');
        await key(tester, down);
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
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            if (fail) throw PlatformException(code: 'clipboard');
            copied = call.arguments['text'];
          }
          return null;
        },
      );
      await start(tester, size);
      await key(tester, LogicalKeyboardKey.keyP);
      await key(tester, keyL);
      expect(find.text(l10n.speechError), findsNothing);
      expect(search.focusNode!.hasFocus, isTrue);
      await key(tester, LogicalKeyboardKey.keyP, alt);
      expect(find.text(l10n.speechError), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await key(tester, down);
      await key(tester, LogicalKeyboardKey.keyC, ctrl);
      expect(copied, 'word 0');
      expect(find.text(l10n.copied), findsOneWidget);
      fail = true;
      await key(tester, LogicalKeyboardKey.keyC, ctrl);
      expect(find.text(l10n.copyError), findsOneWidget);
      for (final modifier in [null, LogicalKeyboardKey.shiftLeft]) {
        await tester.pump(const Duration(seconds: 5));
        await key(tester, LogicalKeyboardKey.keyP, modifier);
        expect(find.text(l10n.speechError), findsOneWidget);
      }
      expect(find.text(l10n.copy), findsNothing);
    }, variant: linux);
  }
}
