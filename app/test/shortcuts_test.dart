import 'dart:io';
import 'dart:ui' as ui;

import 'package:easydict/data/dictionary.dart';
import 'package:easydict/l10n/app_localizations.dart';
import 'package:easydict/settings.dart';
import 'package:easydict/translation_controller.dart';
import 'package:easydict/ui/about_page.dart';
import 'package:easydict/ui/help_page.dart';
import 'package:easydict/ui/home_page.dart';
import 'package:easydict/ui/keyboard.dart';
import 'package:easydict/ui/linux_window_frame.dart';
import 'package:easydict/ui/settings_page.dart';
import 'package:easydict/ui/shortcut_list.dart';
import 'package:easydict/ui/shortcuts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_dictionary.dart';
import 'fake_translation.dart';
import 'linux_app.dart';

extension on WidgetTester {
  Future<void> shortcuts({bool repeat = false}) async {
    await sendKeyDownEvent(ctrl);
    await sendKeyDownEvent(shift);
    // Flutter's test key map has no Linux key code for question.
    Future<void> question(ui.KeyEventType type) async {
      final down = type != ui.KeyEventType.up;
      binding.platformDispatcher.onKeyData!(
        ui.KeyData(
          type: type,
          timeStamp: Duration.zero,
          physical: PhysicalKeyboardKey.comma.usbHidUsage,
          logical: LogicalKeyboardKey.question.keyId,
          character: down ? '?' : null,
          synthesized: false,
        ),
      );
      await binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.keyEvent.name,
        SystemChannels.keyEvent.codec.encodeMessage(<String, Object>{
          'type': down ? 'keydown' : 'keyup',
          'keymap': 'linux',
          'toolkit': 'gtk',
          'keyCode': 0x3f,
          'scanCode': 0x3b,
          'modifiers': 5,
          'unicodeScalarValues': 0x3f,
        }),
        (_) {},
      );
    }

    await question(ui.KeyEventType.down);
    if (repeat) {
      await pumpAndSettle();
      await question(ui.KeyEventType.repeat);
    }
    await question(ui.KeyEventType.up);
    await sendKeyUpEvent(shift);
    await sendKeyUpEvent(ctrl);
    await pumpAndSettle();
  }

  bool focused(String label) => Focus.of(element(find.text(label))).hasFocus;

  ScrollPosition get page => state<ScrollableState>(
    find
        .descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable),
        )
        .first,
  ).position;
}

void main() {
  final field = find.byType(TextField);
  final outline = find.byWidgetPredicate((w) => w is FocusOutline && w.focused);
  late Settings settings;
  late TranslationController translation;
  late AppLocalizations l10n;
  late int closed;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await Settings.load();
    translation = TranslationController(FakeTranslation());
    closed = 0;
  });

  Future<void> start(
    WidgetTester tester, {
    String language = 'en',
    double width = 1249,
    double height = 600,
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('window_manager');
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'close') closed++;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    l10n = await tester.startApp(
      HomePage(
        dictionary: FakeDictionary('test'),
        settings: settings,
        translation: translation,
      ),
      size: Size(width, height),
      textScale: textScale,
      language: language,
      brightness: brightness,
    );
  }

  test('The README table matches the English list', () async {
    final english = await AppLocalizations.delegate.load(const Locale('en'));
    final readme = File('../README.md').readAsStringSync();
    final rows = readme
        .split('## Keyboard\n')
        .last
        .split('\n## ')
        .first
        .split('| --- | --- |\n')
        .last
        .trim()
        .split('\n');
    expect(rows, [
      for (final MapEntry(key: title, value: entries) in shortcutSections(
        english,
      ).entries) ...[
        '| **$title** | |',
        for (final MapEntry(key: label, value: keys) in entries.entries)
          '| $keys | $label |',
      ],
    ]);
  });

  testWidgets(
    'Switch modes and languages, clear a draft from the header and go back',
    (tester) async {
      await start(tester);
      final modes = find.byType(SegmentedButton<SearchMode>);
      final search = tester.widget<TextField>(field).focusNode!;
      await tester.pressKey(
        LogicalKeyboardKey.keyL,
        modifier: alt,
        repeat: true,
      );
      expect(find.byTooltip('${l10n.searchingCzech} (Alt+L)'), findsOneWidget);
      for (final (key, mode) in const [
        (LogicalKeyboardKey.digit3, SearchMode.fulltext),
        (LogicalKeyboardKey.digit2, SearchMode.wholeWord),
        (LogicalKeyboardKey.digit1, SearchMode.startsWith),
      ]) {
        await tester.pressKey(key, modifier: alt);
        expect(tester.widget<SegmentedButton<SearchMode>>(modes).selected, {
          mode,
        });
      }
      await tester.pressKey(pageUp, modifier: ctrl, repeat: true);
      expect(find.text(l10n.translationHint), findsOneWidget);
      await tester.enterText(field, 'keep');
      await tester.pressKey(pageDown, modifier: ctrl, repeat: true);
      expect(search.hasFocus, isTrue);
      await tester.pressKey(
        LogicalKeyboardKey.keyT,
        modifier: alt,
        repeat: true,
      );
      expect(translation.input.text, 'keep');
      for (final (key, direction) in const [
        (LogicalKeyboardKey.digit2, Direction.english),
        (LogicalKeyboardKey.digit3, Direction.czech),
        (LogicalKeyboardKey.digit1, Direction.detect),
      ]) {
        await tester.pressKey(key, modifier: alt);
        expect(translation.direction, direction);
      }
      await tester.pressKey(tab, modifier: shift);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isFalse);
      await tester.pressKey(LogicalKeyboardKey.keyN, modifier: ctrl);
      expect(translation.input.text, isEmpty);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      await tester.enterText(field, 'translate');
      await tester.pressKey(enter, modifier: ctrl, repeat: true);
      expect(translation.result, isNotNull);
      await tester.pressKey(LogicalKeyboardKey.keyN, modifier: ctrl);
      expect(translation.input.text, isEmpty);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      await tester.pressKey(LogicalKeyboardKey.arrowLeft, modifier: alt);
      expect(search.hasFocus, isTrue);
      await tester.pressKey(LogicalKeyboardKey.keyW, modifier: ctrl);
      expect(closed, 1);
      await tester.pressKey(LogicalKeyboardKey.keyQ, modifier: ctrl);
      expect(closed, 2);
    },
    variant: linux,
  );

  testWidgets(
    'F10 and clicking the menu focus the first command and restore focus',
    (tester) async {
      await start(tester);
      final focus = FocusManager.instance.primaryFocus;
      await tester.pressKey(LogicalKeyboardKey.f10);
      expect(tester.focused(l10n.settings), isTrue);
      for (final keys in ['Ctrl+,', 'Ctrl+?', 'F1']) {
        expect(find.text(keys), findsOneWidget);
      }
      await tester.pressKey(down);
      expect(tester.focused(l10n.shortcuts), isTrue);
      await tester.pressKey(up);
      expect(tester.focused(l10n.settings), isTrue);
      await tester.pressKey(esc);
      expect(FocusManager.instance.primaryFocus, focus);
      await tester.tap(find.byTooltip('${l10n.menu} (F10)'));
      await tester.pumpAndSettle();
      expect(tester.focused(l10n.settings), isTrue);
      await tester.pressKey(down);
      await tester.pressKey(enter);
      expect(find.byType(ShortcutList), findsOneWidget);
      await tester.pressKey(esc);
      expect(FocusManager.instance.primaryFocus, focus);
    },
    variant: linux,
  );

  testWidgets(
    'Escape dismisses a tooltip and clears the query on the first press',
    (tester) async {
      await start(tester);
      await tester.enterText(field, 'test');
      final message = '${l10n.menu} (F10)';
      final mouse = await tester.createGesture(
        kind: ui.PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.byTooltip(message)));
      await tester.pump(const Duration(milliseconds: 490));
      expect(find.text(message), findsNothing);
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pump();
      expect(find.text(message), findsOneWidget);
      await tester.pressKey(esc);
      expect(find.text(message), findsNothing);
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    },
    variant: linux,
  );

  testWidgets(
    'GTK Ctrl+? toggles the list, which filters Czech actions, sections and keys',
    (tester) async {
      await start(tester, language: 'cs', width: 480, height: 390);
      final focus = FocusManager.instance.primaryFocus;
      await tester.shortcuts(repeat: true);
      expect(find.byType(ShortcutList), findsOneWidget);
      expect(find.text(l10n.keysLettersNote), findsOneWidget);
      final search = tester
          .widget<EditableText>(find.byType(EditableText))
          .focusNode;
      expect(search.hasFocus, isTrue);
      await tester.pressKey(down, repeat: true);
      expect(tester.page.pixels, greaterThan(30));
      await tester.pressKey(up);
      expect(tester.page.pixels, closeTo(30, .1));
      await tester.pressKey(pageDown, repeat: true);
      expect(tester.page.pixels, greaterThan(tester.page.viewportDimension));
      await tester.pressKey(pageUp);
      expect(tester.page.pixels, lessThan(tester.page.viewportDimension));
      await tester.enterText(field, '  SLOVNIK  preklad PřeHRÁT  ');
      await tester.pumpAndSettle();
      expect(find.text(l10n.keysSpeakTranslation), findsOneWidget);
      expect(find.text(l10n.keysChooseTranslation), findsNothing);
      expect(find.text(l10n.keysGeneral), findsNothing);
      expect(tester.page.pixels, 0);
      await tester.enterText(field, 'CTRL+N');
      await tester.pumpAndSettle();
      expect(find.text(l10n.keysNewText), findsOneWidget);
      await tester.enterText(field, 'xyz');
      await tester.pumpAndSettle();
      expect(find.text(l10n.noShortcutFound), findsOneWidget);
      expect(search.hasFocus, isTrue);
      await tester.shortcuts();
      expect(FocusManager.instance.primaryFocus, focus);
      for (final (key, modifier) in const [
        (esc, null),
        (LogicalKeyboardKey.arrowLeft, alt),
        (LogicalKeyboardKey.keyW, ctrl),
      ]) {
        await tester.shortcuts();
        expect(find.byType(ShortcutList), findsOneWidget);
        await tester.pressKey(key, modifier: modifier);
        expect(FocusManager.instance.primaryFocus, focus);
      }
      expect(closed, 0);
    },
    variant: linux,
  );

  testWidgets(
    'Settings, help, about and licences work by keyboard and restore focus',
    (tester) async {
      LicenseRegistry.reset();
      addTearDown(LicenseRegistry.reset);
      LicenseRegistry.addLicense(() async* {
        for (var index = 0; index < 12; index++) {
          yield LicenseEntryWithLineBreaks([
            'Package $index',
          ], 'Paragraph.\n\n' * 40);
        }
      });
      await start(tester, width: 700, height: 350);
      final focus = FocusManager.instance.primaryFocus;
      Future<void> scroll({String? first}) async {
        final back = FocusManager.instance.primaryFocus;
        expect(outline, findsOneWidget);
        await tester.pressKey(down);
        if (first == null) {
          expect(tester.page.pixels, greaterThan(0));
        } else {
          expect(
            find.descendant(of: outline, matching: find.text(first)),
            findsOneWidget,
          );
        }
        await tester.pressKey(up);
        expect(FocusManager.instance.primaryFocus, back);
        expect(tester.page.pixels, 0);
        await tester.pressKey(pageDown);
        final page = tester.page.pixels;
        await tester.pressKey(up);
        expect(tester.page.pixels, inExclusiveRange(0, page));
        expect(FocusManager.instance.primaryFocus, back);
        await tester.pressKey(pageUp);
        expect(tester.page.pixels, 0);
        await tester.pressKey(LogicalKeyboardKey.end);
        expect(tester.page.pixels, tester.page.maxScrollExtent);
        await tester.pressKey(LogicalKeyboardKey.home);
        expect(tester.page.pixels, 0);
      }

      await tester.pressKey(LogicalKeyboardKey.f1);
      expect(find.byType(HelpPage), findsOneWidget);
      expect(find.byType(ShortcutTable), findsOneWidget);
      await scroll();
      await tester.pressKey(esc);
      expect(FocusManager.instance.primaryFocus, focus);
      await tester.pressKey(LogicalKeyboardKey.comma, modifier: ctrl);
      expect(find.byType(SettingsPage), findsOneWidget);
      await scroll(first: l10n.english);
      await tester.pressKey(LogicalKeyboardKey.arrowLeft, modifier: alt);
      expect(FocusManager.instance.primaryFocus, focus);
      await tester.pressKey(LogicalKeyboardKey.f10);
      await tester.pressKey(down, repeat: true);
      await tester.pressKey(down);
      await tester.pressKey(enter);
      expect(find.byType(AboutPage), findsOneWidget);
      await scroll(first: l10n.website);
      for (final label in [l10n.website, l10n.sourceCode, l10n.licenses]) {
        await tester.pressKey(tab);
        expect(tester.focused(label), isTrue);
        expect(outline, findsOneWidget);
      }
      final license = FocusManager.instance.primaryFocus;
      await tester.pressKey(enter);
      await scroll(first: 'Package 0');
      await tester.pressKey(tab);
      expect(tester.focused('Package 0'), isTrue);
      await tester.pressKey(enter);
      await scroll();
      await tester.pressKey(LogicalKeyboardKey.keyW, modifier: ctrl);
      expect(tester.focused('Package 0'), isTrue);
      await tester.pressKey(esc);
      expect(FocusManager.instance.primaryFocus, license);
      await tester.pressKey(tab);
      expect(
        find.descendant(of: outline, matching: find.byType(ExpansionTile)),
        findsOneWidget,
      );
      await tester.pressKey(enter);
      expect(find.byType(SelectableText), findsNWidgets(2));
      await tester.pressKey(esc);
      expect(FocusManager.instance.primaryFocus, focus);
      expect(closed, 0);
    },
    variant: linux,
  );

  testWidgets('Arrows walk through the settings and then scroll', (
    tester,
  ) async {
    await start(tester, height: 350);
    await tester.pressKey(LogicalKeyboardKey.comma, modifier: ctrl);
    await tester.pressKey(tab);
    void expectFocus(Finder control) {
      expect(outline, findsOneWidget);
      expect(find.descendant(of: outline, matching: control), findsOneWidget);
    }

    expectFocus(find.text(l10n.english));
    for (final label in [
      l10n.modeStartsWith,
      l10n.clipboardLookup,
      l10n.delete,
      l10n.download,
    ]) {
      await tester.pressKey(down);
      expectFocus(find.text(label));
    }
    for (var index = 0; index < 5; index++) {
      await tester.pressKey(down);
    }
    expectFocus(find.byType(BackButtonIcon));
    expect(tester.page.pixels, tester.page.maxScrollExtent);
  }, variant: linux);

  testWidgets('Tab goes around a page and back to its start', (tester) async {
    await start(tester, height: 350);
    await tester.pressKey(LogicalKeyboardKey.comma, modifier: ctrl);
    await tester.pressKey(tab, modifier: shift);
    final last = find.descendant(of: outline, matching: find.text('English'));
    expect(last.hitTestable(), findsOneWidget);
    await tester.pressKey(tab);
    expect(
      find.descendant(of: outline, matching: find.byType(BackButtonIcon)),
      findsOneWidget,
    );
    expect(tester.page.pixels, 0);
    await tester.pressKey(esc);
    await tester.pressKey(LogicalKeyboardKey.f1);
    await tester.pressKey(end);
    await tester.pressKey(tab);
    expect(tester.page.pixels, tester.page.maxScrollExtent);
  }, variant: linux);

  testWidgets('A click beside a field leaves it ready for typing', (
    tester,
  ) async {
    await start(tester);
    for (final _ in ['dictionary', 'translator']) {
      await tester.tapAt(const Offset(9, 590), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      await tester.pressKey(LogicalKeyboardKey.keyT, modifier: alt);
    }
  }, variant: linux);

  testWidgets('A held Enter writes lines but presses a button once', (
    tester,
  ) async {
    await start(tester);
    await tester.pressKey(LogicalKeyboardKey.keyT, modifier: alt);
    expect(await tester.repeatIsStopped(enter), isFalse);
    await tester.pressKey(LogicalKeyboardKey.f10);
    expect(await tester.repeatIsStopped(enter), isTrue);
    expect(find.byType(SettingsPage), findsOneWidget);
  }, variant: linux);

  for (final brightness in Brightness.values) {
    testWidgets('Visible settings focus in the ${brightness.name} theme', (
      tester,
    ) async {
      await start(tester, brightness: brightness, height: 350);
      await tester.pressKey(LogicalKeyboardKey.comma, modifier: ctrl);
      for (final label in [
        l10n.english,
        l10n.czech,
        l10n.modeStartsWith,
        l10n.modeWholeWord,
        l10n.modeFulltext,
        l10n.clipboardLookup,
        l10n.delete,
        l10n.download,
        l10n.themeSystem,
        l10n.themeLight,
        l10n.themeDark,
      ]) {
        await tester.pressKey(tab);
        expect(outline, findsOneWidget, reason: label);
        expect(
          find.descendant(of: outline, matching: find.text(label)),
          findsOneWidget,
        );
        expect(
          tester
              .getRect(outline)
              .overlaps(const Rect.fromLTWH(0, 52, 1249, 298)),
          isTrue,
        );
        if (label == l10n.clipboardLookup) {
          await tester.pressKey(enter, repeat: true);
          expect(settings.clipboardLookup, isTrue);
        }
      }
      await tester.pressKey(enter);
      expect(settings.themeMode, ThemeMode.dark);
    }, variant: linux);
  }

  testWidgets('A model action keeps focus while the available action changes', (
    tester,
  ) async {
    await start(tester);
    await tester.pressKey(LogicalKeyboardKey.comma, modifier: ctrl);
    for (var index = 0; index < 7; index++) {
      await tester.pressKey(tab);
    }
    expect(tester.focused(l10n.delete), isTrue);
    await tester.pressKey(enter);
    expect(
      find.descendant(of: outline, matching: find.text(l10n.download)),
      findsOneWidget,
    );
    await tester.pressKey(enter);
    expect(tester.focused(l10n.cancel), isTrue);
    await tester.pressKey(enter);
    expect(
      find.descendant(of: outline, matching: find.text(l10n.download)),
      findsOneWidget,
    );
  }, variant: linux);

  testWidgets(
    'The header dropdown is fully keyboard controlled even in a small window',
    (tester) async {
      await start(tester, width: 200, textScale: 2);
      await tester.pressKey(tab, modifier: shift);
      await tester.pressKey(tab, modifier: shift);
      expect(outline, findsOneWidget);
      await tester.pressKey(enter);
      expect(find.text('Alt+2'), findsOneWidget);
      await tester.pressKey(down);
      await tester.pressKey(enter);
      expect(find.text(l10n.modeWholeWord), findsOneWidget);
      expect(outline, findsOneWidget);
      await tester.pressKey(LogicalKeyboardKey.f10);
      await tester.pressKey(down);
      await tester.pressKey(enter);
      expect(find.byType(ShortcutList), findsOneWidget);
      await tester.pressKey(esc);
      expect(outline, findsOneWidget);
    },
    variant: linux,
  );

  testWidgets(
    'A narrow settings dropdown opens, changes and closes by keyboard',
    (tester) async {
      await start(tester, width: 200, textScale: 24 / 14);
      await tester.pressKey(LogicalKeyboardKey.comma, modifier: ctrl);
      await tester.pressKey(tab);
      await tester.pressKey(tab);
      expect(outline, findsOneWidget);
      await tester.pressKey(enter);
      expect(
        Focus.of(tester.element(find.text(l10n.modeStartsWith).last)).hasFocus,
        isTrue,
      );
      await tester.pressKey(down);
      await tester.pressKey(enter);
      expect(settings.mode, SearchMode.wholeWord);
      expect(outline, findsOneWidget);
    },
    variant: linux,
  );

  testWidgets('A dropdown keeps its choice when the window widens', (
    tester,
  ) async {
    await start(tester, width: 200);
    await tester.tap(find.text(l10n.modeStartsWith));
    await tester.pumpAndSettle();
    await tester.pressKey(down);
    tester.view.physicalSize = const Size(1249, 600);
    await tester.pumpAndSettle();
    await tester.pressKey(enter);
    expect(
      tester
          .widget<SegmentedButton<SearchMode>>(
            find.byType(SegmentedButton<SearchMode>),
          )
          .selected,
      {SearchMode.wholeWord},
    );
    tester.view.physicalSize = const Size(200, 600);
    await tester.pressKey(LogicalKeyboardKey.comma, modifier: ctrl);
    await tester.tap(find.text(l10n.modeStartsWith));
    await tester.pumpAndSettle();
    await tester.pressKey(down);
    tester.view.physicalSize = const Size(1249, 600);
    await tester.pumpAndSettle();
    await tester.pressKey(enter);
    expect(settings.mode, SearchMode.wholeWord);
    expect(outline, findsOneWidget);
    for (final label in [l10n.english, l10n.czech, l10n.modeStartsWith]) {
      await tester.pressKey(tab);
      expect(
        find.descendant(of: outline, matching: find.text(label)),
        findsOneWidget,
      );
    }
  }, variant: linux);

  testWidgets('A failed download leaves Retry in a narrow window', (
    tester,
  ) async {
    final engine = translation.engine as FakeTranslation;
    engine.installed.clear();
    await start(tester, width: 298, textScale: 24 / 14);
    await tester.pressKey(LogicalKeyboardKey.comma, modifier: ctrl);
    for (var index = 0; index < 4; index++) {
      await tester.pressKey(tab);
    }
    await tester.pressKey(enter);
    await tester.wheel(find.byType(SettingsPage), 900);
    final end = tester.page.pixels;
    engine.progress.values.single(.5);
    await tester.pumpAndSettle();
    expect(tester.page.pixels, end);
    engine.downloads.values.single.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    final retry = find.text(l10n.retry);
    expect(find.descendant(of: outline, matching: retry), findsOneWidget);
    expect(retry.hitTestable(), findsOneWidget);
  }, variant: linux);

  testWidgets('The phone retains its app bar and three menu commands', (
    tester,
  ) async {
    await start(tester, width: 360);
    expect(find.byType(LinuxHeaderBar), findsNothing);
    expect(find.widgetWithText(AppBar, l10n.translateText), findsOneWidget);
    expect(find.text(l10n.dictionary), findsNothing);
    expect(find.byTooltip(l10n.searchingEnglish), findsOneWidget);
    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuItem<VoidCallback>), findsNWidgets(3));
    expect(find.text(l10n.shortcuts), findsNothing);
    expect(find.text('Ctrl+,'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
