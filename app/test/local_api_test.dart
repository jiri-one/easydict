import 'dart:async';

import 'package:easydict/data/dictionary.dart';
import 'package:easydict/data/local_api.dart';
import 'package:easydict/version.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_translation.dart';

/// Lookups are in lookup_test.dart. TranslateTest.kt checks the same on Android.
void main() {
  late FakeTranslation translation;
  late LocalApi api;

  setUp(() {
    translation = FakeTranslation();
    api = LocalApi(() => throw StateError('no dictionary'), translation);
  });

  Matcher fails(String code) =>
      throwsA(isA<ApiException>().having((error) => error.code, 'code', code));

  test('the status says which models are there', () async {
    final status = await api.call('status', {});
    expect(status['api'], 1);
    expect(status['version'], appVersion);
    expect(status['translation'], {'en-cs': true, 'cs-en': false});
  });

  test('the missing language follows from the other one or the text', () async {
    translation.installed.add(Language.cze);
    for (final (params, from, to) in [
      ({'text': 'a dog'}, 'en', 'cs'),
      ({'text': 'kůň a kráva, řeka'}, 'cs', 'en'),
      ({'text': 'řeka', 'from': 'en'}, 'en', 'cs'),
      ({'text': 'a dog', 'to': 'en'}, 'cs', 'en'),
      ({'text': 'a dog', 'from': 'en', 'to': 'cs'}, 'en', 'cs'),
    ]) {
      expect(await api.call('translate', params), {
        'text': translation.result,
        'from': from,
        'to': to,
      });
      expect(translation.requests.last.$1, params['text']);
    }
  });

  test('wrong requests', () {
    Future<Object?> call(Map<String, Object?> params) async =>
        api.call('translate', params);
    expect(call({'from': 'en'}), fails('bad_request'));
    expect(call({'text': 1}), fails('bad_request'));
    expect(call({'text': 'a', 'from': 'de'}), fails('bad_request'));
    expect(call({'text': 'a', 'from': 'en', 'to': 'en'}), fails('bad_request'));
    expect(call({'text': 'a', 'request': 1}), fails('bad_request'));
    expect(call({'text': 'a' * 10001}), fails('too_long'));
    expect(call({'text': 'a', 'from': 'cs'}), fails('model_missing'));
    expect(() async => api.call('cancel', {}), fails('bad_request'));
  });

  test('cancel stops the translations with its request', () async {
    final pending = translation.pending = Completer();
    final page = api.call('translate', {'text': 'page', 'request': 'p1'});
    final other = api.call('translate', {'text': 'other', 'request': 'p2'});
    final unnamed = api.call('translate', {'text': 'unnamed'});
    expect(page, fails('cancelled'));
    expect(await api.call('cancel', {'request': 'p1'}), isEmpty);
    expect(await api.call('cancel', {'request': 'p1'}), isEmpty);
    pending.complete('hotovo');
    expect((await other)['text'], 'hotovo');
    expect((await unnamed)['text'], 'hotovo');
  });
}
