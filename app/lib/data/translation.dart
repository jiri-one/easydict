import 'dart:async';

import 'dictionary.dart';

/// Translates whole texts with one model for each direction. A direction is
/// named by its source language.
abstract interface class Translation {
  bool isInstalled(Language from);

  /// The sizes are in bytes.
  int downloadSize(Language from);
  int installedSize(Language from);

  /// Continues where an unfinished download stopped. [onProgress] gets a
  /// number from 0 to 1.
  Future<void> download(
    Language from, {
    required void Function(double done) onProgress,
    required Cancellation cancellation,
  });

  Future<void> delete(Language from);

  /// Works without a model.
  Language detectLanguage(String text);

  /// Keeps the line breaks. Translations wait for each other, because one
  /// already uses all the cores.
  Future<String> translate(
    String text,
    Language from,
    Cancellation cancellation,
  );
}

class Cancellation {
  final _cancelled = Completer<void>();

  bool get isCancelled => _cancelled.isCompleted;
  Future<void> get whenCancelled => _cancelled.future;

  void cancel() {
    if (!isCancelled) _cancelled.complete();
  }

  void check() {
    if (isCancelled) throw const CancelledException();
  }
}

class CancelledException implements Exception {
  const CancelledException();

  @override
  String toString() => 'Cancelled';
}
