import 'dart:async';

import 'package:easydict/data/dictionary.dart';
import 'package:easydict/data/translation.dart';

class FakeTranslation implements Translation {
  final installed = {Language.eng};
  final requests = <(String, Language, Cancellation)>[];
  final downloads = <Language, Completer<void>>{};
  final progress = <Language, void Function(double)>{};
  String result = 'Dobrý den.';

  /// Translations wait for it when it is there.
  Completer<String>? pending;

  @override
  bool isInstalled(Language from) => installed.contains(from);

  @override
  int downloadSize(Language from) => 26000000;

  @override
  int installedSize(Language from) => 36000000;

  @override
  Future<void> download(
    Language from, {
    required void Function(double done) onProgress,
    required Cancellation cancellation,
  }) async {
    final transfer = downloads[from] = Completer<void>();
    progress[from] = onProgress;
    await Future.any([transfer.future, cancellation.whenCancelled]);
    cancellation.check();
    installed.add(from);
  }

  @override
  Future<void> delete(Language from) async => installed.remove(from);

  @override
  Language detectLanguage(String text) =>
      text.contains('ř') ? Language.cze : Language.eng;

  @override
  Future<String> translate(
    String text,
    Language from,
    Cancellation cancellation,
  ) async {
    requests.add((text, from, cancellation));
    final translation = await Future.any([
      pending?.future ?? Future.value(result),
      cancellation.whenCancelled.then((_) => ''),
    ]);
    cancellation.check();
    return translation;
  }
}
