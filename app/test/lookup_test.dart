import 'dart:convert';
import 'dart:io';

import 'package:easydict/data/dictionary.dart';
import 'package:easydict/data/local_api.dart';
import 'package:easydict/data/sqlite_ffi.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_translation.dart';

/// LookupTest.kt runs the same cases against the Android API.
void main() {
  late Directory tmp;
  late SqlDictionary dictionary;
  late LocalApi api;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('easydict_lookup');
    final db = '${tmp.path}/lookup.sqlite';
    final build = await Process.run('python3', [
      '../data/tools/build_db.py',
      db,
      '--en-cs',
      'test/fixtures/lookup/en-cs.txt',
      '--english-forms',
      'test/fixtures/lookup/en-forms.tsv',
      '--wiktionary',
      'test/fixtures/lookup/cs-forms.tsv',
      '--hunspell-dir',
      'test/fixtures/hunspell',
    ]);
    expect(build.exitCode, 0, reason: '${build.stdout}${build.stderr}');
    dictionary = await SqlDictionary.open(
      DirectSqlReader(SqliteDatabase.openImmutable(db)),
    );
    api = LocalApi(() async => dictionary, FakeTranslation());
  });

  tearDownAll(() async {
    await dictionary.close();
    await tmp.delete(recursive: true);
  });

  final cases = jsonDecode(
    File('test/fixtures/lookup/cases.json').readAsStringSync(),
  ) as List<Object?>;
  for (final entry in cases.cast<Map<String, Object?>>()) {
    final params = entry['params']! as Map<String, Object?>;
    test('${entry['method']} $params', () async {
      Object? answer;
      try {
        answer = {'result': await api.call(entry['method']! as String, params)};
      } on ApiException catch (error) {
        answer = {'error': error.code};
      }
      expect(jsonDecode(jsonEncode(answer)), {
        for (final key in ['result', 'error'])
          if (entry.containsKey(key)) key: entry[key],
      });
    });
  }

  group('the search of the app', () {
    test('an English word in another form finds its base form', () async {
      for (final (typed, base, headwords) in [
        ('whispered', ['whisper'], ['whispered', 'whisper']),
        ('went', ['go'], ['go']),
        ('dog’s', ['dog'], ['dog', "a dog's life"]),
        ('gave up', ['give up'], ['give up', 'give up the ghost']),
      ]) {
        final result = await dictionary.search(
          typed,
          Language.eng,
          SearchMode.startsWith,
        );
        expect(result.baseForms, base);
        expect([for (final group in result.groups) group.headword], headwords);
      }
    });

    test('an unusual form counts only when nothing begins with it', () async {
      for (final (typed, base) in [
        ('to-day', ['today']),
        ('za', ['the']),
        ('t', <String>[]),
      ]) {
        final result = await dictionary.search(
          typed,
          Language.eng,
          SearchMode.startsWith,
        );
        expect(result.baseForms, base, reason: typed);
      }
    });

    test('a Czech headword gets a base form only from a text', () async {
      Future<List<String>> baseForms({required bool fromText}) async =>
          (await dictionary.search(
            'děti',
            Language.cze,
            SearchMode.wholeWord,
            fromText: fromText,
          )).baseForms;
      expect(await baseForms(fromText: false), isEmpty);
      expect(await baseForms(fromText: true), ['dítě']);
    });
  });
}
