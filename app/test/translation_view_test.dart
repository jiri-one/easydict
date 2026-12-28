import 'dart:async';

import 'package:easydict/app.dart';
import 'package:easydict/data/dictionary.dart';
import 'package:easydict/desktop_font.dart';
import 'package:easydict/l10n/app_localizations.dart';
import 'package:easydict/settings.dart';
import 'package:easydict/translation_controller.dart';
import 'package:easydict/ui/home_page.dart';
import 'package:easydict/ui/linux_window_frame.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_dictionary.dart';
import 'fake_translation.dart';

const _channel = MethodChannel('one.jiri.easydict/text');

void main() {
  late FakeTranslation engine;
  late FakeDictionary dictionary;
  late AppLocalizations l10n;
  final field = find.byType(TextField);

  setUp(() {
    engine = FakeTranslation();
    dictionary = FakeDictionary('dog');
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> start(
    WidgetTester tester, {
    String? text,
    Map<String, Object>? initial,
    Size size = const Size(674, 896),
    String locale = 'en',
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (call) async => initial);
    final nav = GlobalKey<NavigatorState>();
    l10n = await AppLocalizations.delegate.load(Locale(locale));
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        theme: appTheme(tester.platformDispatcher.platformBrightness),
        locale: Locale(locale),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: isLinuxDesktop
            ? (context, child) =>
                  LinuxWindowFrame(navigatorKey: nav, child: child!)
            : null,
        home: HomePage(
          dictionary: dictionary,
          settings: await Settings.load(),
          translation: TranslationController(engine),
          initialTranslate: text != null,
          initialQuery: text ?? '',
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> settings(WidgetTester tester) async {
    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await tester.pumpAndSettle();
    await tap(tester, l10n.settings);
  }

  Future<void> back(WidgetTester tester) async {
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
  }

  String input(WidgetTester tester) =>
      tester.widget<TextField>(field).controller!.text;

  Finder paragraph(String text) => find.text(text, findRichText: true);

  testWidgets('Back keeps the query, draft and result', (tester) async {
    engine.installed.add(Language.cze);
    engine.result = 'First line\n\nLast line';
    await start(tester);
    await tester.enterText(field, 'dog');
    await tester.pump(const Duration(milliseconds: 150));
    expect(dictionary.lastFromText, isFalse);
    await tap(tester, l10n.translateText);
    const draft = 'První řádek\n\nPoslední řádek';
    await tester.enterText(field, draft);
    await back(tester);
    expect(input(tester), 'dog');
    await tap(tester, l10n.translateText);
    expect(input(tester), draft);
    await tap(tester, l10n.translate);
    expect(engine.requests.single.$2, Language.cze);
    expect(find.text(l10n.detected(l10n.czech)), findsOneWidget);
    expect(find.text(l10n.machineTranslation), findsOneWidget);
    await back(tester);
    expect(await tester.binding.handlePopRoute(), isFalse);
    await tap(tester, l10n.translateText);
    final first = paragraph('First line');
    expect(
      tester.getTopLeft(paragraph('Last line')).dy -
          tester.getBottomLeft(first).dy,
      closeTo(tester.getSize(first).height, 1),
    );
    expect(engine.requests, hasLength(1));
    await tap(tester, l10n.edit);
    expect(input(tester), draft);
    await tap(tester, l10n.fromEnglish);
    await tap(tester, l10n.translate);
    expect(engine.requests.last.$2, Language.eng);
    await tap(tester, l10n.newText);
    expect(input(tester), isEmpty);
  });

  testWidgets('Paste, clear and copy all paragraphs', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.getData') return {'text': 'Good morning'};
        if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
        return null;
      },
    );
    engine.result = 'Dobré\n\nráno';
    await start(tester, text: '');
    expect(find.text(l10n.clear), findsNothing);
    await tap(tester, l10n.paste);
    expect(input(tester), 'Good morning');
    expect(find.text(l10n.paste), findsNothing);
    await tap(tester, l10n.clear);
    expect(input(tester), isEmpty);
    await tap(tester, l10n.paste);
    await tap(tester, l10n.translate);
    await tap(tester, l10n.copy);
    expect(copied, engine.result);
    expect(find.text(l10n.copied), findsOneWidget);
  });

  testWidgets('Cancel and retry keep the text', (tester) async {
    engine.pending = Completer<String>();
    await start(tester, text: 'hello');
    await settings(tester);
    await tap(tester, l10n.delete);
    expect(engine.installed, {Language.eng});
    await back(tester);
    await tap(tester, l10n.cancel);
    expect(engine.requests.single.$3.isCancelled, isTrue);
    expect(input(tester), 'hello');
    engine.pending = Completer<String>();
    await tap(tester, l10n.translate);
    engine.pending!.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.translationError), findsOneWidget);
    engine.pending = null;
    await tap(tester, l10n.retry);
    expect(paragraph(engine.result), findsOneWidget);
  });

  testWidgets('Retry starts only the waiting translation', (tester) async {
    engine.installed.clear();
    await start(tester, text: '');
    expect(find.text('English → Czech'), findsOneWidget);
    await tester.enterText(field, 'řeka');
    await tester.pump();
    await tap(tester, l10n.download);
    await tap(tester, l10n.translate);
    expect(find.text('Czech → English'), findsOneWidget);
    engine.downloads[Language.eng]!.complete();
    await tester.pumpAndSettle();
    expect(engine.requests, isEmpty);
    await tap(tester, l10n.download);
    final progress = engine.progress[Language.cze]!;
    progress(0.218);
    await tester.pumpAndSettle();
    expect(find.text(l10n.downloading(20)), findsOneWidget);
    progress(0.249);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await settings(tester);
    expect(find.text(l10n.downloading(20)), findsOneWidget);
    engine.downloads[Language.cze]!.completeError(Exception('offline'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.downloadError), findsOneWidget);
    await tap(tester, l10n.retry);
    await back(tester);
    engine.downloads[Language.cze]!.complete();
    await tester.pumpAndSettle();
    expect(engine.requests.single.$1, 'řeka');
    expect(engine.requests.single.$2, Language.cze);
    expect(find.text(l10n.copy), findsOneWidget);
  });

  testWidgets('Cancel and delete models in settings', (tester) async {
    await start(tester, text: '');
    expect(find.text(l10n.download), findsNothing);
    await tap(tester, l10n.fromCzech);
    await tap(tester, l10n.download);
    await settings(tester);
    await tap(tester, l10n.cancel);
    expect(engine.installed, {Language.eng});
    expect(find.text(l10n.onDisk(36)), findsOneWidget);
    await tap(tester, l10n.delete);
    expect(engine.installed, isEmpty);
    expect(find.text(l10n.download), findsNWidgets(2));
    await back(tester);
    await tap(tester, l10n.download);
    engine.downloads[Language.cze]!.complete();
    await tester.pumpAndSettle();
    await tap(tester, l10n.detectLanguage);
    expect(find.text(l10n.download), findsNothing);
    expect(engine.requests, isEmpty);
  });

  testWidgets('Word lookup preserves scroll and long press selects', (
    tester,
  ) async {
    engine.result = List.generate(600, (i) => 'řeka číslo $i').join('\n');
    await start(tester, text: 'Don’t go.');
    Offset word(String text) =>
        tester.getTopLeft(paragraph(text)) + const Offset(24, 12);
    // in the gap between two lines
    await tester.tapAt(word('Don’t go.') - const Offset(0, 11));
    await tester.pumpAndSettle();
    expect(input(tester), "Don't");
    expect(dictionary.lastLanguage, Language.eng);
    await back(tester);
    const line = 'řeka číslo 42';
    await tester.scrollUntilVisible(paragraph(line), 300);
    await tester.pumpAndSettle();
    final position = word(line);
    await tester.tapAt(position);
    await tester.pumpAndSettle();
    expect(input(tester), 'řeka');
    expect(dictionary.lastLanguage, Language.cze);
    expect(dictionary.lastFromText, isTrue);
    await back(tester);
    expect(word(line), position);
    await tester.longPressAt(position);
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    expect(dictionary.searches, 2);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('A long original leaves room for its translation', (
    tester,
  ) async {
    final text = List.generate(100, (i) => 'word$i').join(' ');
    await start(tester, text: text);
    expect(paragraph(text), findsNothing);
    expect(paragraph(engine.result).hitTestable(), findsOneWidget);
    await tap(tester, l10n.showFullText);
    expect(paragraph(text), findsOneWidget);
    expect(find.text(l10n.showFullText), findsNothing);
  });

  testWidgets('Android translates on request or after five words', (
    tester,
  ) async {
    Future<void> send(String text, {bool translate = false}) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        _channel.name,
        _channel.codec.encodeMethodCall(
          MethodCall('text', {'text': text, 'translate': translate}),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    await start(tester, initial: {'text': '“don’t!”'});
    expect(input(tester), "don't");
    await send('  this is\njust five\u2028words. ');
    expect(input(tester), 'this is just five words');
    await send('x' * 61);
    expect(input(tester), 'x' * 61);
    expect(engine.requests, isEmpty);
    await tap(tester, l10n.translateText);
    final old = engine.pending = Completer<String>();
    await send('one two three four five six');
    expect(engine.requests.single.$1, 'one two three four five six');
    expect(await tester.binding.handlePopRoute(), isFalse);
    engine.pending = null;
    await send('word', translate: true);
    old.completeError(Exception('late failure'));
    await tester.pumpAndSettle();
    expect(engine.requests.first.$3.isCancelled, isTrue);
    expect(engine.requests.last.$1, 'word');
    expect(find.text(l10n.copy), findsOneWidget);
    await send('', translate: true);
    expect(input(tester), isEmpty);
    expect(find.text(l10n.paste), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('Linux shortcuts handle both modes and leave downloads running', (
    tester,
  ) async {
    Future<void> key(
      LogicalKeyboardKey key, [
      LogicalKeyboardKey? modifier,
    ]) async {
      if (modifier != null) await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(key);
      if (modifier != null) await tester.sendKeyUpEvent(modifier);
      await tester.pumpAndSettle();
    }

    const alt = LogicalKeyboardKey.altLeft;
    const ctrl = LogicalKeyboardKey.controlLeft;
    const esc = LogicalKeyboardKey.escape;
    await start(tester, size: const Size(298, 800));
    await key(LogicalKeyboardKey.keyT, alt);
    await tester.enterText(field, 'Hello');
    await key(LogicalKeyboardKey.arrowLeft, alt);
    expect(input(tester), isEmpty);
    await key(LogicalKeyboardKey.keyT, alt);
    engine.pending = Completer<String>();
    await key(LogicalKeyboardKey.enter, ctrl);
    expect(find.text(l10n.translating), findsOneWidget);
    await key(esc);
    expect(input(tester), 'Hello');
    expect(engine.requests.single.$3.isCancelled, isTrue);
    engine.pending = null;
    await key(LogicalKeyboardKey.enter, ctrl);
    await tester.tapAt(
      tester.getTopLeft(paragraph('Hello')) + const Offset(16, 12),
    );
    await tester.pumpAndSettle();
    expect(input(tester), 'Hello');
    await key(LogicalKeyboardKey.arrowLeft, alt);
    expect(find.text(l10n.copy), findsOneWidget);
    await key(esc);
    expect(input(tester), 'Hello');
    await key(esc);
    expect(input(tester), isEmpty);
    await tester.enterText(field, 'řeka');
    await key(LogicalKeyboardKey.enter, ctrl);
    await tap(tester, l10n.download);
    await key(esc);
    expect(input(tester), 'řeka');
    engine.downloads[Language.cze]!.complete();
    await tester.pumpAndSettle();
    expect(engine.installed, contains(Language.cze));
    expect(engine.requests, hasLength(2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  for (final locale in ['cs', 'en']) {
    testWidgets('360 dp with 200% text in $locale', (tester) async {
      engine.installed.clear();
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await start(tester, size: const Size(360, 640), locale: locale);
      expect(find.text(l10n.appSubtitle), findsNothing);
      await tap(tester, l10n.translateText);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.enterText(field, 'Hello!');
      await tester.pumpAndSettle();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      for (final label in [l10n.translate, l10n.download]) {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tap(tester, label);
      }
      engine.downloads[Language.eng]!.complete();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(l10n.copy));
      await tester.pumpAndSettle();
      expect(find.text(l10n.copy).hitTestable(), findsOneWidget);
      await settings(tester);
      await tester.scrollUntilVisible(find.text(l10n.delete), 250);
      await tester.pumpAndSettle();
      await tap(tester, l10n.delete);
      expect(engine.installed, isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  }
}
