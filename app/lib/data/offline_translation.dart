import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:ffi/ffi.dart';

import 'bundled_assets.dart';
import 'dictionary.dart';
import 'translation.dart';
import 'translation_models.dart';

const _mozilla =
    'https://storage.googleapis.com/moz-fx-translations-data--303e-prod-translations-data';

/// Also in the sandbox of Flatpak and macOS, which move the home folder.
String get desktopTranslationDir {
  final environment = Platform.environment;
  if (Platform.isWindows) {
    return '${environment['LOCALAPPDATA']}/EasyDict/translation';
  }
  final home = environment['HOME'];
  if (Platform.isMacOS) {
    return '$home/Library/Application Support/one.jiri.easydict/translation';
  }
  final data = environment['XDG_DATA_HOME'] ?? '';
  return '${data.startsWith('/') ? data : '$home/.local/share'}'
      '/one.jiri.easydict/translation';
}

/// Translator.kt needs the same on-disk layout without Flutter.
class OfflineTranslation implements Translation {
  OfflineTranslation(
    this.directory, {
    this.server = _mozilla,
    this.models = translationModels,
  });

  final String directory;
  final String server;
  final Map<Language, TranslationModel> models;

  Future<void> _previous = Future.value();

  Directory _folder(Language from) =>
      Directory('$directory/${from.isoCode}-${from.other.isoCode}');

  Directory _partial(Language from) =>
      Directory('${_folder(from).path}.partial');

  @override
  bool isInstalled(Language from) => _folder(from).existsSync();

  @override
  int downloadSize(Language from) => models[from]!.downloadSize;

  @override
  int installedSize(Language from) => models[from]!.size;

  @override
  Future<void> download(
    Language from, {
    required void Function(double done) onProgress,
    required Cancellation cancellation,
  }) async {
    if (isInstalled(from)) return;
    final model = models[from]!;
    final total = model.downloadSize;
    final partial = _partial(from);
    final client = HttpClient()
      ..autoUncompress = false
      ..connectionTimeout = const Duration(seconds: 20);
    unawaited(
      cancellation.whenCancelled.then((_) => client.close(force: true)),
    );
    try {
      await partial.create(recursive: true);
      var done = 0;
      for (final file in model.files) {
        final target = File('${partial.path}/${file.name}');
        if (!target.existsSync()) {
          final packed = File('${target.path}.gz');
          await _fetch(
            client,
            Uri.parse('$server/${model.path}/${file.source}'),
            packed,
            file.downloadSize,
            (size) => onProgress((done + size) / total),
          );
          cancellation.check();
          await _unpack(packed.path, target.path, file.sha256);
        }
        done += file.downloadSize;
        cancellation.check();
      }
      await partial.rename(_folder(from).path);
    } catch (_) {
      if (!cancellation.isCancelled) rethrow;
      if (partial.existsSync()) await partial.delete(recursive: true);
      throw const CancelledException();
    } finally {
      client.close(force: true);
    }
  }

  /// Goes on after a broken connection for as long as something new arrives.
  static Future<void> _fetch(
    HttpClient client,
    Uri address,
    File file,
    int size,
    void Function(int size) onProgress,
  ) async {
    const timeout = Duration(seconds: 30);
    int saved() => file.existsSync() ? file.lengthSync() : 0;
    var start = saved();
    while (start < size) {
      final request = await client.getUrl(address);
      if (start > 0) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$start-');
      }
      final response = await request.close().timeout(timeout);
      var received = switch (response.statusCode) {
        HttpStatus.ok => 0,
        HttpStatus.partialContent => start,
        final code => throw HttpException('HTTP $code', uri: address),
      };
      if (response.contentLength != size - received) {
        throw HttpException('Unexpected file size', uri: address);
      }
      try {
        final output = await file.open(
          mode: received == 0 ? FileMode.write : FileMode.append,
        );
        try {
          await for (final chunk in response.timeout(timeout)) {
            await output.writeFrom(chunk);
            onProgress(received += chunk.length);
          }
        } finally {
          await output.close();
        }
      } on Exception {
        // A failed write may have saved part of the last chunk.
        received = saved();
        if (received <= start) rethrow;
      }
      start = received;
    }
  }

  static Future<void> _unpack(String packed, String target, String checksum) =>
      Isolate.run(() async {
        final source = File(packed);
        if ('${await sha256.bind(source.openRead()).first}' != checksum) {
          await source.delete();
          throw const FormatException('The downloaded file is damaged.');
        }
        final unpacked = File('$target.unpacked');
        final output = await unpacked.open(mode: FileMode.write);
        try {
          await for (final chunk in source.openRead().transform(gzip.decoder)) {
            await output.writeFrom(chunk);
          }
          await output.flush();
        } finally {
          await output.close();
        }
        await source.delete();
        await unpacked.rename(target);
      });

  @override
  Future<void> delete(Language from) async {
    final partial = _partial(from);
    if (partial.existsSync()) await partial.delete(recursive: true);
    if (!isInstalled(from)) return;
    // Nobody can open a half-deleted model then.
    await _folder(from).rename(partial.path);
    await partial.delete(recursive: true);
  }

  @override
  Language detectLanguage(String text) => using(
    (arena) => _detectLanguage(_cString(text, arena)) == 0
        ? Language.eng
        : Language.cze,
  );

  @override
  Future<String> translate(
    String text,
    Language from,
    Cancellation cancellation,
  ) async {
    final previous = _previous;
    final done = Completer<void>();
    _previous = previous.then((_) => done.future);
    final cancel = calloc<Int32>();
    unawaited(
      cancellation.whenCancelled.then((_) {
        if (!done.isCompleted) cancel.value = 1;
      }),
    );
    try {
      await Future.any([previous, cancellation.whenCancelled]);
      cancellation.check();
      final result = await _run(_folder(from).path, text, cancel.address);
      cancellation.check();
      return result!;
    } finally {
      done.complete();
      calloc.free(cancel);
    }
  }

  static Future<String?> _run(String folder, String text, int cancel) =>
      Isolate.run(() => _translate(folder, text, Pointer.fromAddress(cancel)));
}

/// Null when cancelled. The model is only mapped from the disk, so opening it
/// again for each text is cheap and leaves no memory taken.
String? _translate(String folder, String text, Pointer<Int32> cancel) =>
    using((arena) {
      const errorSize = 256;
      final error = arena<Uint8>(errorSize).cast<Utf8>();
      final translation = _translateText(
        _cString(folder, arena),
        _cString(text, arena),
        cancel,
        error,
        errorSize,
      );
      if (translation == nullptr) {
        final message = error.toDartString();
        if (message.isEmpty) return null;
        throw Exception(message);
      }
      try {
        return translation.toDartString();
      } finally {
        _freeText(translation);
      }
    });

Pointer<Utf8> _cString(String text, Allocator allocator) =>
    text.replaceAll('\x00', ' ').toNativeUtf8(allocator: allocator);

final _library = DynamicLibrary.open(switch (Platform.operatingSystem) {
  'android' => 'libeasydict_translate.so',
  'macos' => '$executableDir/../Frameworks/libeasydict_translate.dylib',
  'windows' => '$executableDir/easydict_translate.dll',
  _ => '$executableDir/lib/libeasydict_translate.so',
});
final _translateText = _library
    .lookupFunction<
      Pointer<Utf8> Function(
        Pointer<Utf8>,
        Pointer<Utf8>,
        Pointer<Int32>,
        Pointer<Utf8>,
        Size,
      ),
      Pointer<Utf8> Function(
        Pointer<Utf8>,
        Pointer<Utf8>,
        Pointer<Int32>,
        Pointer<Utf8>,
        int,
      )
    >('ed_translate');
final _freeText = _library
    .lookupFunction<Void Function(Pointer<Utf8>), void Function(Pointer<Utf8>)>(
      'ed_text_free',
    );
final _detectLanguage = _library
    .lookupFunction<Int Function(Pointer<Utf8>), int Function(Pointer<Utf8>)>(
      'ed_detect_language',
    );
