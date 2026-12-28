import '../version.dart';
import 'dictionary.dart';
import 'lookup.dart';
import 'translation.dart';

/// The methods other applications can call. Api.kt answers the same ones on
/// Android.
class LocalApi {
  LocalApi(this._dictionary, this._translation);

  static const version = 1;
  static const _maxTranslationLength = 10000;

  final Future<SqlDictionary> Function() _dictionary;
  final Translation _translation;
  final _translations = <Cancellation, String?>{};

  Future<Map<String, Object?>> call(
    String method,
    Map<String, Object?> params,
  ) => switch (method) {
    'status' => _status(),
    'lookup' => _lookup(params),
    'translate' => _translate(params),
    'cancel' => _cancel(params),
    _ => throw ApiException.badRequest('Unknown method: $method'),
  };

  Future<Map<String, Object?>> _status() async => {
    'api': version,
    'version': appVersion,
    'translation': {
      'en-cs': _translation.isInstalled(Language.eng),
      'cs-en': _translation.isInstalled(Language.cze),
    },
  };

  Future<Map<String, Object?>> _lookup(Map<String, Object?> params) async {
    final text = _text(params, Dictionary.maxQueryLength);
    final from = _language(params, 'from');
    final locale = _choice(params, 'locale', const ['cs', 'en']) ?? 'en';
    final lookup = await Lookup.find(await _dictionary(), text, from);
    return lookup.toJson(locale);
  }

  Future<Map<String, Object?>> _translate(Map<String, Object?> params) async {
    final text = _text(params, _maxTranslationLength);
    final to = _language(params, 'to');
    final from =
        _language(params, 'from') ??
        to?.other ??
        _translation.detectLanguage(text);
    if (from == to) {
      throw const ApiException.badRequest('from and to are the same language.');
    }
    final request = _string(params, 'request');
    if (!_translation.isInstalled(from)) {
      throw ApiException(
        'model_missing',
        'No model to translate from ${from.isoCode} is on this device.',
      );
    }
    final cancellation = Cancellation();
    _translations[cancellation] = request;
    try {
      return {
        'text': await _translation.translate(text, from, cancellation),
        'from': from.isoCode,
        'to': from.other.isoCode,
      };
    } on CancelledException {
      throw const ApiException('cancelled', 'The translation was cancelled.');
    } finally {
      _translations.remove(cancellation);
    }
  }

  Future<Map<String, Object?>> _cancel(Map<String, Object?> params) async {
    final request = _string(params, 'request');
    if (request == null) {
      throw const ApiException.badRequest('Missing parameter: request');
    }
    for (final MapEntry(key: cancellation, :value) in _translations.entries) {
      if (value == request) cancellation.cancel();
    }
    return const {};
  }

  static String _text(Map<String, Object?> params, int limit) {
    final text = _string(params, 'text');
    if (text == null) throw ApiException.badRequest('Missing parameter: text');
    if (text.length > limit) {
      throw ApiException('too_long', 'The text has over $limit characters.');
    }
    return text;
  }

  static Language? _language(Map<String, Object?> params, String name) =>
      switch (_choice(params, name, const ['en', 'cs'])) {
        'en' => Language.eng,
        'cs' => Language.cze,
        _ => null,
      };

  static String? _choice(
    Map<String, Object?> params,
    String name,
    List<String> values,
  ) {
    final value = _string(params, name);
    if (value == null || values.contains(value)) return value;
    throw ApiException.badRequest('$name must be ${values.join(' or ')}.');
  }

  static String? _string(Map<String, Object?> params, String name) =>
      switch (params[name]) {
        final String? value => value,
        _ => throw ApiException.badRequest('$name must be a string.'),
      };
}

class ApiException implements Exception {
  const ApiException(this.code, this.message);

  const ApiException.badRequest(this.message) : code = 'bad_request';

  final String code;
  final String message;

  @override
  String toString() => '$code: $message';
}
