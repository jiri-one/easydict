/// The web has neither dart:io nor dart:ffi.
library;

export 'open_translation_io.dart'
    if (dart.library.js_interop) 'open_translation_web.dart';
