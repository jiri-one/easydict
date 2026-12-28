import 'package:easydict/app.dart';
import 'package:easydict/data/dictionary.dart';
import 'package:easydict/desktop_font.dart';
import 'package:easydict/l10n/app_localizations.dart';
import 'package:easydict/settings.dart';
import 'package:easydict/ui/about_page.dart';
import 'package:easydict/ui/desktop_menu.dart';
import 'package:easydict/ui/help_page.dart';
import 'package:easydict/ui/home_page.dart';
import 'package:easydict/ui/linux_window_frame.dart';
import 'package:easydict/ui/settings_page.dart';
import 'package:easydict/ui/shortcut_list.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_dictionary.dart';

void main() {
  late Settings settings;
  late AppLocalizations l10n;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    settings = await Settings.load();
    l10n = await AppLocalizations.delegate.load(const Locale('en'));
  });

  Widget app(
    Widget home, {
    double textScale = 1,
    GlobalKey<NavigatorState>? navigatorKey,
  }) => MaterialApp(
    navigatorKey: navigatorKey,
    locale: const Locale('en'),
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: navigatorKey == null
          ? child!
          : LinuxWindowFrame(navigatorKey: navigatorKey, child: child!),
    ),
    home: home,
  );

  void phone(WidgetTester tester, Size size, {FakeViewPadding? padding}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    if (padding != null) tester.view.padding = padding;
    addTearDown(tester.view.reset);
  }

  testWidgets('the title stays inside the bar with large text', (tester) async {
    phone(tester, const Size(360, 640));
    await tester.pumpWidget(
      app(
        HomePage(dictionary: FakeDictionary('x'), settings: settings),
        textScale: 2,
      ),
    );
    final bar = tester.getRect(find.byType(AppBar));
    Rect line(String text) => tester.getRect(
      find.descendant(of: find.byType(AppBar), matching: find.text(text)),
    );
    expect(line(l10n.appTitle).top, greaterThanOrEqualTo(bar.top));
    expect(line(l10n.appSubtitle).bottom, lessThanOrEqualTo(bar.bottom));
  });

  testWidgets(
    'the Linux bar houses the controls and leaves the full row for typing',
    (tester) async {
      phone(tester, const Size(298, 800));
      await tester.pumpWidget(
        app(HomePage(dictionary: FakeDictionary('x'), settings: settings)),
      );
      final header = find.byType(LinuxHeaderBar);
      final field = find.byType(TextField);
      final mode = find.descendant(
        of: header,
        matching: find.byType(PopupMenuButton<SearchMode>),
      );
      final language = find.descendant(
        of: header,
        matching: find.byTooltip('${l10n.searchingEnglish} (Alt+L)'),
      );
      final menu = find.descendant(
        of: header,
        matching: find.byType(PopupMenuButton<VoidCallback>),
      );
      expect(find.text(l10n.dictionary), findsNothing);
      expect(find.text(l10n.translateText), findsNothing);
      expect(
        tester.getTopLeft(field).dy,
        greaterThan(tester.getBottomLeft(header).dy),
      );
      expect(tester.getSize(field).width, greaterThan(250));
      await tester.tap(language);
      await tester.pumpAndSettle();
      expect(find.byTooltip('${l10n.searchingCzech} (Alt+L)'), findsOneWidget);

      await tester.tap(mode);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(DesktopMenuItem<SearchMode>, l10n.modeWholeWord),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.modeWholeWord), findsOneWidget);

      tester.view.physicalSize = const Size(200, 800);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      tester.view.physicalSize = const Size(800, 800);
      await tester.pumpAndSettle();
      expect(mode, findsNothing);
      final wideModes = find.descendant(
        of: header,
        matching: find.byType(SegmentedButton<SearchMode>),
      );
      expect(tester.widget<SegmentedButton<SearchMode>>(wideModes).selected, {
        SearchMode.wholeWord,
      });

      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.settings));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: header, matching: find.text(l10n.settings)),
        findsOneWidget,
      );
      await tester.tap(find.byType(BackButtonIcon));
      await tester.pumpAndSettle();
      expect(field, findsOneWidget);

      tester.view.physicalSize = const Size(1249, 800);
      await tester.pumpWidget(
        app(
          HomePage(dictionary: FakeDictionary('x'), settings: settings),
          textScale: 1.5,
        ),
      );
      await tester.pumpAndSettle();
      expect(wideModes, findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );

  testWidgets(
    'Linux follows the GTK font and DPI without duplicating accessibility scale',
    (tester) async {
      phone(tester, const Size(298, 800));
      tester.platformDispatcher.textScaleFactorTestValue = 1.25;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        EasyDictApp(
          settings: settings,
          desktopFont: (family: 'Liberation Sans', size: 24, dpiScale: 1),
        ),
      );
      final header = find.byType(LinuxHeaderBar);
      void expectFont(String family, double size) {
        final context = tester.element(header);
        expect(Theme.of(context).textTheme.bodyMedium!.fontFamily, family);
        expect(
          MediaQuery.textScalerOf(context).scale(14),
          closeTo(size, 0.001),
        );
      }

      expectFont('Liberation Sans', 30);
      Future<void> changeFont(double dpiScale) async {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          desktopFontChannel.name,
          desktopFontChannel.codec.encodeMethodCall(
            MethodCall('fontChanged', {
              'family': 'DejaVu Sans',
              'size': 20,
              'dpiScale': dpiScale,
            }),
          ),
          (_) {},
        );
        await tester.pump();
      }

      await changeFont(1.25);
      expectFont('DejaVu Sans', 25);
      await changeFont(1.5);
      expectFont('DejaVu Sans', 30);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );

  testWidgets(
    'Linux search and navigation can be operated with large text and a keyboard',
    (tester) async {
      phone(tester, const Size(298, 800));
      await tester.pumpWidget(
        app(
          HomePage(dictionary: FakeDictionary('x'), settings: settings),
          textScale: 24 / 14,
          navigatorKey: GlobalKey<NavigatorState>(),
        ),
      );
      final field = find.byType(TextField);
      final header = find.byType(LinuxHeaderBar);
      expect(tester.getSize(header).height, greaterThan(52));
      expect(
        MediaQuery.textScalerOf(tester.element(find.text(l10n.modeStartsWith)))
            .scale(14),
        closeTo(24, 0.01),
      );
      final focus = tester.widget<TextField>(field).focusNode!;
      expect(focus.hasFocus, isTrue);

      Future<void> chord(
        LogicalKeyboardKey modifier,
        LogicalKeyboardKey key,
      ) async {
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(modifier);
        await tester.pumpAndSettle();
      }

      await chord(LogicalKeyboardKey.altLeft, LogicalKeyboardKey.digit2);
      expect(find.text(l10n.modeWholeWord), findsOneWidget);
      await chord(LogicalKeyboardKey.altLeft, LogicalKeyboardKey.keyL);
      expect(find.byTooltip('${l10n.searchingCzech} (Alt+L)'), findsOneWidget);
      await tester.enterText(field, 'čokl');
      tester.widget<TextField>(field).controller!.selection =
          const TextSelection.collapsed(offset: 1);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text(l10n.modeFulltext), findsOneWidget);

      await chord(LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyF);
      expect(focus.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.f10);
      await tester.pumpAndSettle();
      expect(find.text(l10n.settings), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, 'čokl');

      await chord(LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.comma);
      expect(find.byType(SettingsPage), findsOneWidget);
      await chord(LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyW);
      expect(field, findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.f1);
      await tester.pumpAndSettle();
      expect(find.byType(HelpPage), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(0),
      );
      await tester.scrollUntilVisible(find.textContaining('Ctrl+Enter'), 300);
      expect(find.textContaining('easydict --translate TEXT'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(field, findsOneWidget);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await chord(LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.slash);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(find.byType(ShortcutList), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      tester.view.physicalSize = const Size(298, 390);
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isFalse);
      final welcomeScroll = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(SingleChildScrollView),
          matching: find.byType(Scrollable),
        ),
      );
      final start = welcomeScroll.position.pixels;
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(welcomeScroll.position.pixels, greaterThan(start));
      var closed = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('window_manager'),
        (call) async {
          if (call.method == 'close') closed = true;
          return null;
        },
      );
      await chord(LogicalKeyboardKey.altLeft, LogicalKeyboardKey.arrowLeft);
      expect(closed, isTrue);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );

  testWidgets('text selected in another app is looked up over the menu pages', (
    tester,
  ) async {
    const channel = MethodChannel('one.jiri.easydict/text');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      app(HomePage(dictionary: FakeDictionary('x'), settings: settings)),
    );
    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.settings));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);

    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(const MethodCall('text', {'text': 'dog'})),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsNothing);
    expect(find.widgetWithText(TextField, 'dog'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('menu pages keep clear of the system bars', (tester) async {
    // a phone on its side: a camera cutout on the left, navigation below
    phone(
      tester,
      const Size(640, 360),
      padding: const FakeViewPadding(left: 48, bottom: 24),
    );
    for (final page in [
      const HelpPage(),
      AboutPage(dictionary: FakeDictionary('x')),
      SettingsPage(settings: settings),
    ]) {
      await tester.pumpWidget(app(page));
      final list = tester.getRect(find.byType(ListView));
      expect(list.left, greaterThanOrEqualTo(48), reason: '$page');
      expect(list.bottom, lessThanOrEqualTo(360 - 24), reason: '$page');
      if (page is AboutPage) {
        await tester.scrollUntilVisible(find.text(l10n.modelCredits), 250);
        expect(find.text(l10n.modelCredits), findsOneWidget);
      }
    }
  });
}
