import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:easydict/data/dictionary.dart';
import 'package:easydict/data/offline_translation.dart';
import 'package:easydict/data/translation.dart';
import 'package:easydict/data/translation_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;
  late HttpServer server;
  late OfflineTranslation translation;
  late List<String> requests;
  late List<int> breaks;
  late bool ignoreRange;

  final random = Random(1);
  final contents = {
    'model.bin': List.generate(300000, (_) => random.nextInt(256)),
    'vocabulary.spm': List.filled(5000, 42),
  };
  final packed = {
    for (final MapEntry(:key, :value) in contents.entries)
      '$key.gz': gzip.encode(value),
  };
  final model = TranslationModel('models/en-cs', [
    for (final MapEntry(:key, :value) in contents.entries)
      ModelFile(
        key,
        '$key.gz',
        size: value.length,
        downloadSize: packed['$key.gz']!.length,
        sha256: '${sha256.convert(packed['$key.gz']!)}',
      ),
  ]);

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('translation_test');
    requests = [];
    breaks = [];
    ignoreRange = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final name = request.uri.pathSegments.last;
      final requested = request.headers.value(HttpHeaders.rangeHeader);
      requests.add('$name ${requested ?? ''}'.trim());
      final range = ignoreRange ? null : requested;
      final file = packed[name]!;
      final start = range == null
          ? 0
          : int.parse(RegExp(r'^bytes=(\d+)-$').firstMatch(range)![1]!);
      final response = request.response
        ..statusCode = range == null ? 200 : 206
        ..contentLength = file.length - start;
      if (breaks.isEmpty) {
        response.add(file.sublist(start));
        await response.close();
      } else {
        final socket = await response.detachSocket();
        socket.add(file.sublist(start, start + breaks.removeAt(0)));
        await socket.flush();
        socket.destroy();
      }
    });
    translation = OfflineTranslation(
      directory.path,
      server: 'http://127.0.0.1:${server.port}',
      models: {Language.eng: model},
    );
  });

  tearDown(() async {
    await server.close(force: true);
    await directory.delete(recursive: true);
  });

  Future<void> download({
    void Function(double done)? onProgress,
    Cancellation? cancellation,
  }) => translation.download(
    Language.eng,
    onProgress: onProgress ?? (_) {},
    cancellation: cancellation ?? Cancellation(),
  );

  void expectInstalled() {
    expect(translation.isInstalled(Language.eng), isTrue);
    expect(
      [for (final entry in directory.listSync()) entry.path],
      ['${directory.path}/en-cs'],
    );
    final files = Directory('${directory.path}/en-cs').listSync();
    expect(files, hasLength(contents.length));
    for (final file in files.cast<File>()) {
      expect(file.readAsBytesSync(), contents[file.uri.pathSegments.last]);
    }
  }

  test('a download stores the unpacked files', () async {
    final progress = <double>[];
    expect(translation.isInstalled(Language.eng), isFalse);
    await download(onProgress: progress.add);
    expectInstalled();
    expect(progress.last, 1);
    expect(progress, orderedEquals([...progress]..sort()));
    expect(requests, ['model.bin.gz', 'vocabulary.spm.gz']);

    await download();
    expect(requests, hasLength(2));

    await translation.delete(Language.eng);
    expect(translation.isInstalled(Language.eng), isFalse);
    expect(directory.listSync(), isEmpty);
  });

  test('a broken connection is continued', () async {
    breaks = [100000, 50000];
    await download();
    expectInstalled();
    expect(requests, [
      'model.bin.gz',
      'model.bin.gz bytes=100000-',
      'model.bin.gz bytes=150000-',
      'vocabulary.spm.gz',
    ]);
  });

  test('a failed download is continued by the next one', () async {
    breaks = [100000, 0];
    await expectLater(download(), throwsException);
    expect(translation.isInstalled(Language.eng), isFalse);
    requests.clear();
    await download();
    expectInstalled();
    expect(requests.first, 'model.bin.gz bytes=100000-');
  });

  test('an ignored Range starts the file over', () async {
    breaks = [100000];
    ignoreRange = true;
    await download();
    expectInstalled();
    expect(requests[1], 'model.bin.gz bytes=100000-');
  });

  test('damaged data are thrown away', () async {
    final part = File('${directory.path}/en-cs.partial/model.bin.gz')
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(1000, 1));
    await expectLater(download(), throwsFormatException);
    expect(part.existsSync(), isFalse);
    await download();
    expectInstalled();
  });

  test('a cancelled download leaves nothing behind', () async {
    final cancellation = Cancellation();
    await expectLater(
      download(
        cancellation: cancellation,
        onProgress: (_) => cancellation.cancel(),
      ),
      throwsA(isA<CancelledException>()),
    );
    expect(directory.listSync(), isEmpty);
  });
}
