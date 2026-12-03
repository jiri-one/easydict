import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show TextScaler;
import 'package:flutter/services.dart';

typedef DesktopFont = ({String family, double size, double dpiScale});

bool get isLinuxDesktop =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.linux;

const desktopFontChannel = MethodChannel('one.jiri.easydict/desktop');

DesktopFont? parseDesktopFont(Object? value) {
  if (value
      case {
        'family': final String families,
        'size': final num size,
        'dpiScale': final num dpiScale,
      }
      when size.isFinite && size > 0 && dpiScale.isFinite && dpiScale > 0) {
    final family = families.split(',').first.trim();
    if (family.isNotEmpty) {
      return (
        family: family,
        size: size.toDouble(),
        dpiScale: dpiScale.toDouble(),
      );
    }
  }
  return null;
}

TextScaler desktopTextScaler(DesktopFont font, TextScaler platform) {
  final platformSize = platform.scale(font.size);
  final gtkSize = font.size * font.dpiScale;
  // GTK's DPI can already include the accessibility scale.
  final size = platform == TextScaler.noScaling
      ? gtkSize
      : font.dpiScale == 1
      ? platformSize
      : max(platformSize, gtkSize);
  return TextScaler.linear(size / 14);
}

Future<DesktopFont?> readDesktopFont() async {
  if (!isLinuxDesktop) return null;
  try {
    return parseDesktopFont(
      await desktopFontChannel.invokeMethod<Object?>('getFont'),
    );
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
}
