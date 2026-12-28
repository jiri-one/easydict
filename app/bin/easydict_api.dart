import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:easydict/data/bundled_assets.dart';
import 'package:easydict/data/dictionary.dart';
import 'package:easydict/data/local_api.dart';
import 'package:easydict/data/offline_translation.dart';
import 'package:easydict/data/sqlite_ffi.dart';

Future<void> main(List<String> arguments) async {
  final database = arguments.isEmpty
      ? '$desktopAssetsDir/assets/dictionary/easydict.sqlite'
      : arguments.single;
  late final dictionary = Future(
    () => SqlDictionary.open(
      DirectSqlReader(SqliteDatabase.openImmutable(database)),
    ),
  );
  final api = LocalApi(
    () => dictionary,
    OfflineTranslation(desktopTranslationDir),
  );
  // A closed pipe means the client has gone away.
  unawaited(stdout.done.catchError((_) => exit(0)));

  final running = <Future<void>>{};
  await for (final line
      in stdin
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())) {
    if (line.trim().isEmpty) continue;
    late final Future<void> request;
    request = _answer(
      api,
      line,
    ).then(stdout.writeln).whenComplete(() => running.remove(request));
    running.add(request);
  }
  await Future.wait(running);
  await stdout.flush().catchError((_) {});
  exit(0);
}

Future<String> _answer(LocalApi api, String line) async {
  Object? id;
  try {
    final Object? request;
    try {
      request = jsonDecode(line);
    } on FormatException catch (error) {
      throw ApiException.badRequest('Not JSON: ${error.message}');
    }
    if (request is! Map<String, Object?>) {
      throw const ApiException.badRequest('A request must be a JSON object.');
    }
    id = request['id'];
    final method = request['method'];
    final params = request['params'] ?? const <String, Object?>{};
    if (method is! String) {
      throw const ApiException.badRequest('method must be a string.');
    }
    if (params is! Map<String, Object?>) {
      throw const ApiException.badRequest('params must be a JSON object.');
    }
    return jsonEncode({'id': id, 'result': await api.call(method, params)});
  } on ApiException catch (error) {
    return _error(id, error);
  } catch (error, stack) {
    stderr.writeln('$error\n$stack');
    return _error(id, ApiException('failed', '$error'));
  }
}

String _error(Object? id, ApiException error) => jsonEncode({
  'id': id,
  'error': {'code': error.code, 'message': error.message},
});
