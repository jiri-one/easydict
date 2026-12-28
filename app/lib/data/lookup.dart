import 'dictionary.dart';
import 'notes.dart';

/// The answer of `lookup` in the API for other applications. Lookup.kt gives
/// the same one on Android; test/fixtures/lookup checks both.
class Lookup {
  const Lookup(this.text, this.language, this.result);

  static const maxEntries = 60;

  static final _hidden = RegExp('[\u00AD\u200B-\u200F\u2060\uFEFF]');
  static final _apostrophes = RegExp('[\u2018\u2019\u02BC\u2032\u00B4`]');
  static final _hyphens = RegExp('[\u2010\u2011]');
  static final _spaces = RegExp(r'\s+');
  static final _edges = RegExp(
    r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}\p{M}]+$',
    unicode: true,
  );

  /// also the combining marks of decomposed text
  static final czechLetters = RegExp(
    '[ěščřžýáíéůúňťď\u030C\u0301\u030A]',
    caseSensitive: false,
  );

  static String _normalize(String text) => text
      .replaceAll(_hidden, '')
      .replaceAll(_apostrophes, "'")
      .replaceAll(_hyphens, '-')
      .replaceAll(_spaces, ' ')
      .trim();

  /// A word as it stands in a book, without what surrounds or splits it there.
  static String clean(String text) => _normalize(text).replaceAll(_edges, '');

  static Future<Lookup> find(
    SqlDictionary dictionary,
    String text, [
    Language? expected,
  ]) async {
    final selected = _normalize(text);
    final word = selected.replaceAll(_edges, '');
    final first =
        expected ?? (czechLetters.hasMatch(word) ? Language.cze : Language.eng);
    final lookups = <Lookup>[];
    for (final language in [first, first.other]) {
      final result = await dictionary.search(
        word,
        language,
        SearchMode.wholeWord,
        fromText: true,
      );
      // the punctuation of "e.g." and "50%"
      final isWhole = result.groups.any((group) => group.headword == selected);
      final isHeadword =
          isWhole ||
          !result.isEmpty &&
              dictionary.fold(result.groups.first.headword) ==
                  dictionary.fold(word);
      final lookup = Lookup(isWhole ? selected : word, language, result);
      if (isHeadword || expected != null && !result.isEmpty) return lookup;
      lookups.add(lookup);
    }
    // An inflected word is better than a part of some phrase.
    return lookups.where((it) => it.result.baseForms.isNotEmpty).firstOrNull ??
        lookups.where((it) => !it.result.isEmpty).firstOrNull ??
        lookups.first;
  }

  /// cleaned
  final String text;
  final Language language;
  final SearchResult result;

  Map<String, Object?> toJson(String locale) {
    // "Polish" and "polish" are two headwords.
    final groups = [
      ...result.groups.where((group) => group.headword == text),
      ...result.groups.where((group) => group.headword != text),
    ];
    var left = maxEntries;
    final shown = <Map<String, Object?>>[];
    for (final group in groups) {
      if (left == 0) break;
      final entries = group.entries.take(left).toList();
      left -= entries.length;
      shown.add({
        'headword': group.headword,
        'entries': [
          for (final entry in entries)
            {
              'text': entry.text(language.other),
              'labels': [
                for (final label in parseNotes(entry.notes))
                  label.displayText(locale),
              ],
              'note': ?entry.special,
            },
        ],
      });
    }
    final count = groups.fold(0, (sum, group) => sum + group.entries.length);
    return {
      'text': text,
      'from': language.isoCode,
      'to': language.other.isoCode,
      'baseForms': result.baseForms,
      'groups': shown,
      'truncated': result.truncated || count > maxEntries,
    };
  }
}
