import 'package:easydict/app.dart';
import 'package:easydict/desktop_font.dart';
import 'package:easydict/l10n/app_localizations.dart';
import 'package:easydict/ui/linux_window_frame.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final linux = TargetPlatformVariant.only(TargetPlatform.linux);

const ctrl = LogicalKeyboardKey.controlLeft;
const alt = LogicalKeyboardKey.altLeft;
const shift = LogicalKeyboardKey.shiftLeft;
const esc = LogicalKeyboardKey.escape;
const enter = LogicalKeyboardKey.enter;
const tab = LogicalKeyboardKey.tab;
const up = LogicalKeyboardKey.arrowUp;
const down = LogicalKeyboardKey.arrowDown;
const left = LogicalKeyboardKey.arrowLeft;
const right = LogicalKeyboardKey.arrowRight;
const pageUp = LogicalKeyboardKey.pageUp;
const pageDown = LogicalKeyboardKey.pageDown;
const home = LogicalKeyboardKey.home;
const end = LogicalKeyboardKey.end;

extension App on WidgetTester {
  Future<AppLocalizations> startApp(
    Widget page, {
    required Size size,
    double textScale = 1,
    String language = 'en',
    Brightness brightness = Brightness.light,
  }) async {
    view.physicalSize = size;
    view.devicePixelRatio = 1;
    platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(view.reset);
    addTearDown(platformDispatcher.clearTextScaleFactorTestValue);
    final navigator = GlobalKey<NavigatorState>();
    await pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: appTheme(brightness),
        locale: Locale(language),
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: isLinuxDesktop
            ? (_, child) =>
                  LinuxWindowFrame(navigatorKey: navigator, child: child!)
            : null,
        home: page,
      ),
    );
    await pumpAndSettle();
    return AppLocalizations.delegate.load(Locale(language));
  }

  Future<void> pressKey(
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? modifier,
    bool repeat = false,
  }) async {
    if (modifier != null) await sendKeyDownEvent(modifier);
    await sendKeyDownEvent(key);
    if (repeat) {
      await pumpAndSettle();
      await sendKeyRepeatEvent(key);
    }
    await sendKeyUpEvent(key);
    if (modifier != null) await sendKeyUpEvent(modifier);
    await pumpAndSettle();
  }
}
