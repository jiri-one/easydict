import 'dart:io';

import 'package:easydict/app.dart';
import 'package:easydict/data/dictionary.dart';
import 'package:easydict/l10n/app_localizations.dart';
import 'package:easydict/settings.dart';
import 'package:easydict/translation_controller.dart';
import 'package:easydict/ui/home_page.dart';
import 'package:easydict/ui/keyboard.dart';
import 'package:easydict/ui/linux_window_frame.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_dictionary.dart';
import 'fake_translation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final linux = TargetPlatformVariant.only(TargetPlatform.linux);
  const family = 'Header test';
  final field = find.byType(TextField);
  final header = find.byType(LinuxHeaderBar);

  setUpAll(() async {
    final font = FontLoader(family);
    final flutter = Platform.environment['FLUTTER_ROOT'];
    for (final weight in ['Regular', 'Bold']) {
      final local = File(
        '/usr/share/fonts/liberation/LiberationSans-$weight.ttf',
      );
      final file = local.existsSync()
          ? local
          : File(
              '$flutter/bin/cache/artifacts/material_fonts/Roboto-$weight.ttf',
            );
      font.addFont(file.readAsBytes().then(ByteData.sublistView));
    }
    await font.load();
  });

  Future<AppLocalizations> start(
    WidgetTester tester, {
    String language = 'en',
    double scale = 24 / 14,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final locale = Locale(language);
    final key = GlobalKey<NavigatorState>();
    tester.view.physicalSize = const Size(1249, 866);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        locale: locale,
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: appTheme(Brightness.light, fontFamily: family),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: LinuxWindowFrame(navigatorKey: key, child: child!),
        ),
        home: HomePage(
          dictionary: FakeDictionary('x'),
          settings: await Settings.load(),
          translation: TranslationController(FakeTranslation()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return AppLocalizations.delegate.load(locale);
  }

  for (final language in ['cs', 'en']) {
    for (final scale in [1.0, 24 / 14, 2.0]) {
      testWidgets('Header and fields fit at $scale in $language', (
        tester,
      ) async {
        final l10n = await start(tester, language: language, scale: scale);
        final dictionary = find.widgetWithText(TextButton, l10n.dictionary);
        final translator = find.widgetWithText(TextButton, l10n.translateText);
        for (final width in [1249, 1066, 800, 640, 533, 480, 320, 298, 200]) {
          tester.view.physicalSize = Size(width.toDouble(), 866);
          await tester.pumpAndSettle();
          for (final text in [false, true]) {
            final bar = tester.getRect(header);
            final first = tester.getRect(dictionary);
            final second = tester.getRect(translator);
            expect(first.height, greaterThanOrEqualTo(40));
            expect(first.size.height, second.size.height);
            expect(first.right, closeTo(second.left, 0.1));
            expect(first.left, inInclusiveRange(0, 8));
            expect(second.right, lessThanOrEqualTo(bar.right));
            expect(second.bottom, lessThanOrEqualTo(bar.bottom));
            expect(
              tester.getTopLeft(field).dy,
              greaterThanOrEqualTo(bar.bottom),
            );
            expect(field.hitTestable(), findsOneWidget);
            expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
            expect(
              tester.widget<Text>(find.text(l10n.translateText)).maxLines,
              isNull,
            );
            if (width == 1249 && scale <= 24 / 14) {
              final options = find.byType(
                text ? SegmentedButton<Direction> : SegmentedButton<SearchMode>,
              );
              expect(
                bar.height,
                closeTo(scale == 1 ? 52 : 30 * scale + 16, 0.1),
              );
              expect(options, findsOneWidget);
              expect(
                tester.getTopLeft(options).dx - second.right,
                greaterThanOrEqualTo(24),
              );
              expect(
                tester.widget<Icon>(find.byIcon(Icons.menu)).size,
                closeTo(24 * scale, 0.1),
              );
              if (!text) {
                final flag = find.descendant(
                  of: header,
                  matching: find.byType(Image),
                );
                expect(tester.getSize(flag).height, closeTo(16 * scale, 0.1));
              }
            }
            if (width <= 533 && scale >= 24 / 14) {
              expect(
                find.byType(
                  text
                      ? PopupMenuButton<Direction>
                      : PopupMenuButton<SearchMode>,
                ),
                findsOneWidget,
              );
              expect(
                first.top,
                greaterThan(tester.getBottomLeft(find.byIcon(Icons.menu)).dy),
              );
            }
            await tester.tap(text ? dictionary : translator);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }
      }, variant: linux);
    }
  }

  testWidgets('The current tab leaves the draft and focus alone', (
    tester,
  ) async {
    final l10n = await start(tester);
    await tester.enterText(field, 'children');
    await tester.tap(find.text(l10n.dictionary));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    await tester.tap(find.text(l10n.translateText));
    await tester.pumpAndSettle();
    await tester.enterText(field, 'Hello');
    await tester.tap(find.text(l10n.translateText));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, 'Hello');
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    await tester.tap(find.text(l10n.dictionary));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).controller!.text, 'children');
  }, variant: linux);

  testWidgets(
    'Tab reaches the header controls and bypasses the window buttons',
    (tester) async {
      final l10n = await start(tester);
      final focused = find.byWidgetPredicate(
        (w) => w is FocusOutline && w.focused,
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      for (final control in [
        find.byIcon(Icons.menu),
        find.byType(Image),
        find.text(l10n.modeFulltext),
        find.text(l10n.modeWholeWord),
        find.text(l10n.modeStartsWith),
        find.text(l10n.translateText),
        find.text(l10n.dictionary),
      ]) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(find.descendant(of: focused, matching: control), findsOneWidget);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      final focus = FocusManager.instance.primaryFocus;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus, focus);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text(l10n.translationHint), findsOneWidget);
    },
    variant: linux,
  );
}
