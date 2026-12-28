import 'dart:ui' show PointerDeviceKind;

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
    String? fontFamily,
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
        theme: appTheme(brightness, fontFamily: fontFamily),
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

  void onCopy(ValueChanged<String> copied) => binding.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied(call.arguments['text']);
        }
        return null;
      });

  Future<void> selectWithMouse(Rect box) async {
    await dragFrom(
      box.centerLeft + const Offset(1, 0),
      Offset(box.width - 2, 0),
      kind: PointerDeviceKind.mouse,
    );
    await pumpAndSettle();
  }

  Future<void> wheel(Finder over, double distance) async {
    final mouse = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(getCenter(over));
    await sendEventToBinding(mouse.scroll(Offset(0, distance)));
    await pumpAndSettle();
  }

  Future<void> switchWindows() async {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await pumpAndSettle();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpAndSettle();
  }

  Future<void> openAndClose(LogicalKeyboardKey key) async {
    await pressKey(key);
    await pressKey(esc);
  }

  Future<bool> repeatIsStopped(LogicalKeyboardKey key) async {
    await sendKeyDownEvent(key);
    await pumpAndSettle();
    final stopped = await sendKeyRepeatEvent(key);
    await sendKeyUpEvent(key);
    await pumpAndSettle();
    return stopped;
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
