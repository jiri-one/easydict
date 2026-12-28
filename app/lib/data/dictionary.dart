import 'dart:convert';

enum Language {
  eng,
  cze;

  Language get other => this == eng ? cze : eng;

  /// as words.lang in the database
  int get code => index;

  String get isoCode => this == eng ? 'en' : 'cs';
}

enum SearchMode { startsWith, wholeWord, fulltext }

/// Thrown by [Dictionary.search] when the server is down or something in front
/// of it answers instead, so asking elsewhere can help. Other errors would
/// repeat there.
class ServerUnavailable implements Exception {
  const ServerUnavailable(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

/// The web app searches on the website (RemoteDictionary), with a copy of the
/// database for when that does not answer (FailoverDictionary).
abstract interface class Dictionary {
  /// Longer queries are cut: nobody types them, and SQLite rejects too long
  /// LIKE patterns.
  static const maxQueryLength = 100;

  int get entryCount;

  Map<String, String> get meta;

  /// A word [fromText] has the right diacritics, and its base form is wanted
  /// even when it is a headword ("děti"). The website takes every word for a
  /// typed one.
  Future<SearchResult> search(
    String query,
    Language language,
    SearchMode mode, {
    bool fromText = false,
  });

  Future<void> close();
}

abstract interface class SqlReader {
  Future<List<Map<String, Object?>>> select(
    String sql, [
    List<Object?> arguments = const [],
  ]);

  Future<void> close();
}

class Entry {
  const Entry({
    required this.id,
    required this.eng,
    required this.cze,
    this.notes,
    this.special,
    this.author,
    this.engRank = 0,
    this.czeRank = 0,
  });

  factory Entry.fromRow(Map<String, Object?> row) => Entry(
    id: row['id']! as int,
    eng: row['eng']! as String,
    cze: row['cze']! as String,
    notes: row['notes'] as String?,
    special: row['special'] as String?,
    author: row['author'] as String?,
    engRank: row['eng_rank']! as int,
    czeRank: row['cze_rank']! as int,
  );

  final int id;
  final String eng;
  final String cze;
  final String? notes;
  final String? special;
  final String? author;

  final int engRank;
  final int czeRank;

  String text(Language language) => language == Language.eng ? eng : cze;

  int rank(Language language) => language == Language.eng ? engRank : czeRank;
}

class ResultGroup {
  ResultGroup(this.headword, this.entries);

  final String headword;
  final List<Entry> entries;
}

class SearchResult {
  const SearchResult({
    required this.query,
    required this.language,
    required this.mode,
    required this.groups,
    this.baseForms = const [],
    this.truncated = false,
  });

  static const empty = SearchResult(
    query: '',
    language: Language.eng,
    mode: SearchMode.startsWith,
    groups: [],
  );

  final String query;
  final Language language;
  final SearchMode mode;
  final List<ResultGroup> groups;

  final List<String> baseForms;
  final bool truncated;

  bool get isEmpty => groups.isEmpty;
}

/// Dictionary.kt and web/web/dictionary.py share these ranking rules.
class SqlDictionary implements Dictionary {
  SqlDictionary._(this._db, this._foldMap, this._negationPrefixes, this.meta);

  static const schemaVersion = '2';

  static const rowLimit = 300;

  /// A 1.5-point Zipf gap excludes rare readings like "žena" from "hnát".
  static const _rarerBaseForm = 150;

  static final _wordPattern = RegExp(r'[\p{L}\p{N}]+', unicode: true);
  static const _columns =
      'e.id, e.eng, e.cze, e.notes, e.special, e.author, e.eng_rank, e.cze_rank';

  final SqlReader _db;
  final Map<String, String> _foldMap;
  final List<String> _negationPrefixes;
  @override
  final Map<String, String> meta;

  static Future<SqlDictionary> open(SqlReader db) async {
    final meta = {
      for (final row in await db.select('SELECT key, value FROM meta'))
        row['key']! as String: row['value']! as String,
    };
    if (meta['schema_version'] != schemaVersion) {
      throw StateError(
        'Unsupported dictionary schema ${meta['schema_version']}, '
        'expected $schemaVersion.',
      );
    }
    final foldMap = (jsonDecode(meta['fold_map']!) as Map<String, Object?>)
        .cast<String, String>();
    final prefixes = (jsonDecode(meta['negation_prefixes']!) as List<Object?>)
        .cast<String>();
    return SqlDictionary._(db, foldMap, prefixes, meta);
  }

  @override
  int get entryCount => int.parse(meta['entries'] ?? '0');

  @override
  Future<void> close() => _db.close();

  String fold(String text) {
    final buffer = StringBuffer();
    for (final rune in text.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      buffer.write(_foldMap[char] ?? char);
    }
    return buffer.toString();
  }

  static List<String> words(String text) => [
    for (final match in _wordPattern.allMatches(text)) match[0]!,
  ];

  static final _unsafeCharacters = RegExp(r'[\u0000-\u001F\u007F]');
  static final _decomposed = RegExp(r'[A-Za-z][\u0301\u030A\u030C]');

  /// Some macOS apps write Czech letters decomposed; typed text and the
  /// dictionary are composed.
  static const _compositions = {
    'a\u0301': 'á',
    'e\u0301': 'é',
    'i\u0301': 'í',
    'o\u0301': 'ó',
    'u\u0301': 'ú',
    'y\u0301': 'ý',
    'A\u0301': 'Á',
    'E\u0301': 'É',
    'I\u0301': 'Í',
    'O\u0301': 'Ó',
    'U\u0301': 'Ú',
    'Y\u0301': 'Ý',
    'u\u030A': 'ů',
    'U\u030A': 'Ů',
    'c\u030C': 'č',
    'd\u030C': 'ď',
    'e\u030C': 'ě',
    'n\u030C': 'ň',
    'r\u030C': 'ř',
    's\u030C': 'š',
    't\u030C': 'ť',
    'z\u030C': 'ž',
    'C\u030C': 'Č',
    'D\u030C': 'Ď',
    'E\u030C': 'Ě',
    'N\u030C': 'Ň',
    'R\u030C': 'Ř',
    'S\u030C': 'Š',
    'T\u030C': 'Ť',
    'Z\u030C': 'Ž',
  };

  static String _composeCzech(String text) => text.replaceAllMapped(
    _decomposed,
    (match) => _compositions[match[0]!] ?? match[0]!,
  );

  @override
  Future<SearchResult> search(
    String query,
    Language language,
    SearchMode mode, {
    bool fromText = false,
  }) async {
    var text = _composeCzech(query.replaceAll(_unsafeCharacters, ' ')).trim();
    if (text.length > Dictionary.maxQueryLength) {
      text = text.substring(0, Dictionary.maxQueryLength).trim();
    }
    final key = fold(text);
    final tokens = words(key);
    if (tokens.isEmpty) {
      return SearchResult(
        query: text,
        language: language,
        mode: mode,
        groups: const [],
      );
    }

    var (direct, truncated) = mode == SearchMode.wholeWord
        ? await _wholeWord(tokens, key, language)
        : await _startsWith(key, language);
    // Only the row limit can hide matches at the start of a headword.
    if (mode == SearchMode.wholeWord && truncated) {
      direct.addAll(await _startsWithWords(tokens, key, language));
    } else if (mode == SearchMode.fulltext) {
      for (final (entries, more) in [
        await _wholeWord(tokens, key, language),
        await _fulltext(key, language),
      ]) {
        direct.addAll(entries);
        truncated |= more;
      }
      // Whole words can match even when the separators differ.
      direct.removeWhere((entry) => !fold(entry.text(language)).contains(key));
    }

    final lowerText = text.toLowerCase();
    final (spelling, czechLemmas) = switch (tokens) {
      [final word] when language == Language.cze => await _czechBaseForms(
        lowerText,
        word,
        fromText: fromText,
      ),
      _ => (null, const <String>[]),
    };
    // SQL puts the highest-ranked exact match first.
    final headwordRank = direct
        .takeWhile((entry) => fold(entry.text(language)) == key)
        .where((entry) => _isSpelled(entry.text(language), spelling))
        .firstOrNull
        ?.rank(language);
    final lemmas = switch (language) {
      // "whispered" is a headword with fewer translations than "whisper".
      Language.eng => await _englishBaseForms(
        lowerText,
        key,
        tokens.length,
        isUnknown: mode == SearchMode.wholeWord
            ? headwordRank == null
            : direct.isEmpty,
      ),
      Language.cze when headwordRank == null || fromText => czechLemmas,
      Language.cze => const <String>[],
    };
    final baseForms = <String>[];
    final viaBaseForm = <Entry>[];
    for (final lemma in lemmas) {
      if (lemma == lowerText) continue;
      final lemmaKey = fold(lemma);
      final (rows, more) = await _wholeWord(
        words(lemmaKey),
        lemmaKey,
        language,
      );
      // Folding also finds "byt" for "být".
      final lemmaWords = words(lemma);
      final exact = [
        for (final entry in rows)
          if (_containsPhrase(
            words(entry.text(language).toLowerCase()),
            lemmaWords,
          ))
            entry,
      ];
      final entries = exact.isEmpty ? rows : exact;
      if (entries.isEmpty ||
          headwordRank != null &&
              entries.first.rank(language) < headwordRank - _rarerBaseForm) {
        continue;
      }
      baseForms.add(lemma);
      truncated |= more;
      viaBaseForm.addAll(entries);
    }

    return SearchResult(
      query: text,
      language: language,
      mode: mode,
      groups: _rankAndGroup(
        lowerText,
        spelling,
        key,
        tokens,
        language,
        direct,
        viaBaseForm,
        baseForms,
      ),
      baseForms: baseForms,
      truncated: truncated,
    );
  }

  Future<List<Entry>> _entries(String sql, List<Object?> arguments) async => [
    for (final row in await _db.select(sql, arguments)) Entry.fromRow(row),
  ];

  static String _order(Language language, int limit, [int offset = 0]) {
    final column = 'e.${language.name}_key';
    return 'ORDER BY $column = ? DESC, e.${language.name}_rank DESC, '
        'length($column), $column, e.id LIMIT $limit OFFSET $offset';
  }

  Future<(List<Entry>, bool)> _startsWith(String key, Language language) async {
    final column = '${language.name}_key';
    final entries = await _entries(
      'SELECT $_columns FROM entries e '
      'WHERE e.$column >= ? AND e.$column < ? ${_order(language, rowLimit + 1)}',
      [key, '$key\u{10FFFF}', key],
    );
    return _limited(entries);
  }

  Future<Iterable<Entry>> _startsWithWords(
    List<String> tokens,
    String key,
    Language language,
  ) async {
    final column = '${language.name}_key';
    // The word must end where the typed text ends ("car thing", not
    // "carving"), checked before the limit.
    final entries = await _entries(
      'SELECT $_columns FROM entries e '
      'WHERE e.$column >= ? AND e.$column < ? AND (length(e.$column) = ? '
      "OR substr(e.$column, ? + 1, 1) NOT GLOB '[a-z0-9]') "
      '${_order(language, rowLimit + 1)}',
      [key, '$key\u{10FFFF}', key.length, key.length, key],
    );
    return entries
        .where(
          (entry) =>
              _startsWithPhrase(words(fold(entry.text(language))), tokens),
        )
        .take(rowLimit);
  }

  Future<(List<Entry>, bool)> _wholeWord(
    List<String> tokens,
    String key,
    Language language,
  ) async {
    final column = '${language.name}_key';
    if (tokens.length == 1) {
      final entries = await _entries(
        'SELECT $_columns FROM words w JOIN entries e ON e.id = w.entry_id '
        'WHERE w.lang = ? AND w.word = ? ${_order(language, rowLimit + 1)}',
        [language.code, tokens.single, key],
      );
      return _limited(entries);
    }
    // the rarest word of a phrase gives the fewest candidates
    var rarest = tokens.first;
    var fewest = -1;
    for (final token in tokens.toSet()) {
      final rows = await _db.select(
        'SELECT count(*) AS n FROM words WHERE lang = ? AND word = ?',
        [language.code, token],
      );
      final count = rows.single['n']! as int;
      if (count == 0) return (const <Entry>[], false);
      if (fewest < 0 || count < fewest) {
        fewest = count;
        rarest = token;
      }
    }
    // One LIMIT could end before the real matches: many candidates fail the
    // boundary check.
    const page = 2000;
    final matches = <Entry>[];
    for (var offset = 0; matches.length <= rowLimit; offset += page) {
      final candidates = await _entries(
        'SELECT $_columns FROM words w JOIN entries e ON e.id = w.entry_id '
        'WHERE w.lang = ? AND w.word = ? AND e.$column LIKE ? ESCAPE ? '
        '${_order(language, page, offset)}',
        [
          language.code,
          rarest,
          '%${tokens.map(_escapeLike).join('%')}%',
          r'\',
          key,
        ],
      );
      matches.addAll(
        candidates.where(
          (entry) => _containsPhrase(words(fold(entry.text(language))), tokens),
        ),
      );
      if (candidates.length < page) break;
    }
    return _limited(matches);
  }

  Future<(List<Entry>, bool)> _fulltext(String key, Language language) async {
    final column = '${language.name}_key';
    final entries = await _entries(
      'SELECT $_columns FROM entries e WHERE e.$column LIKE ? ESCAPE ? '
      '${_order(language, rowLimit + 1)}',
      ['%${_escapeLike(key)}%', r'\', key],
    );
    return _limited(entries);
  }

  static (List<Entry>, bool) _limited(List<Entry> entries) =>
      entries.length > rowLimit
      ? (entries.sublist(0, rowLimit), true)
      : (entries, false);

  static final _contraction = RegExp(r"^.+?(n't|'(?:s|d|m|ll|re|ve))$");
  static const _irregularContractions = {
    "ain't": 'be',
    "can't": 'can',
    "shan't": 'shall',
    "won't": 'will',
  };

  /// Someone typing "de" is unlikely to mean the dialectal "the".
  Future<List<String>> _englishBaseForms(
    String text,
    String key,
    int wordCount, {
    required bool isUnknown,
  }) async {
    final lemmas = await _englishLemmas(key, unusual: isUnknown);
    if (lemmas.isNotEmpty || wordCount == 1) return lemmas;
    if (_contraction.firstMatch(key) case final match?) {
      final word =
          _irregularContractions[key] ??
          text.substring(0, text.length - match[1]!.length);
      return [word, ...await _englishLemmas(fold(word))];
    }
    if (wordCount > 4) return const [];
    var phrases = [''];
    var end = 0;
    for (final match in _wordPattern.allMatches(key)) {
      final word = match[0]!;
      final variants = [word, ...(await _englishLemmas(word)).map(fold)];
      final separator = key.substring(end, match.start);
      phrases = [
        for (final phrase in phrases)
          for (final variant in variants) '$phrase$separator$variant',
      ];
      end = match.end;
    }
    if (phrases.singleOrNull == key) return const [];
    final known = {
      for (final row in await _db.select(
        'SELECT DISTINCT eng_key FROM entries WHERE eng_key IN '
        "(${List.filled(phrases.length, '?').join(', ')})",
        phrases,
      ))
        row['eng_key'],
    };
    return phrases.where(known.contains).toList();
  }

  Future<List<String>> _englishLemmas(
    String form, {
    bool unusual = false,
  }) async => [
    for (final row in await _db.select(
      'SELECT lemma FROM en_forms WHERE form_key = ? AND unusual <= ?',
      [form, unusual ? 1 : 0],
    ))
      row['lemma']! as String,
  ];

  /// Also the word itself if it is known with its diacritics, which tell "nové"
  /// (new) from "nově" (newly).
  Future<(String?, List<String>)> _czechBaseForms(
    String text,
    String key, {
    required bool fromText,
  }) async {
    final word = words(text).singleOrNull;
    // Many people type without diacritics.
    if (word != null && (fromText || fold(word) != word)) {
      final lemmas = await _baseFormsMatching(key, word);
      if (lemmas == null) return (word, const <String>[]);
      if (lemmas.isNotEmpty) return (word, lemmas);
    }
    return (null, await _baseFormsMatching(key, null) ?? const []);
  }

  /// Null when the word is a base form itself.
  Future<List<String>?> _baseFormsMatching(String key, String? exact) async {
    final lemmas = _lemmasOf(await _formRows(key), exact);
    if (lemmas.isNotEmpty) return lemmas;
    final word = await _czechWord(key, exact);
    if (word != null && (exact == null || word == exact)) return null;
    // negated and superlative forms are not stored
    for (final prefix in _negationPrefixes) {
      if (key.length <= prefix.length + 1 ||
          !key.startsWith(prefix) ||
          // "něco" folds to "neco" but has no "ne-" to strip
          (exact != null && !exact.startsWith(prefix))) {
        continue;
      }
      final restKey = key.substring(prefix.length);
      final restExact = exact?.substring(prefix.length);
      final restLemmas = _lemmasOf(await _formRows(restKey), restExact);
      if (restLemmas.isNotEmpty) return restLemmas;
      final restWord = await _czechWord(restKey, restExact);
      if (restWord != null && (restExact == null || restWord == restExact)) {
        return [restWord];
      }
    }
    return const [];
  }

  Future<List<(String, String)>> _formRows(String key) async => [
    for (final row in await _db.select(
      'SELECT form, lemma FROM cs_forms_hunspell WHERE form_key = ? '
      'UNION SELECT form, lemma FROM cs_forms_wiktionary WHERE form_key = ?',
      [key, key],
    ))
      (row['form']! as String, row['lemma']! as String),
  ];

  static List<String> _lemmasOf(List<(String, String)> rows, String? exact) => {
    for (final (form, lemma) in rows)
      if (exact == null || form == exact) lemma,
  }.toList();

  Future<String?> _czechWord(String key, String? exact) async {
    if (exact != null) {
      // Twins such as "dostat" and "dostát" fold alike, and the first entries
      // may all hold the other one.
      final rows = await _db.select(
        'SELECT e.cze FROM words w JOIN entries e ON e.id = w.entry_id '
        'WHERE w.lang = 1 AND w.word = ? AND instr(e.cze, ?) > 0 LIMIT 20',
        [key, exact],
      );
      for (final row in rows) {
        if (words((row['cze']! as String).toLowerCase()).contains(exact)) {
          return exact;
        }
      }
    }
    final rows = await _db.select(
      'SELECT e.cze FROM words w JOIN entries e ON e.id = w.entry_id '
      'WHERE w.lang = 1 AND w.word = ? LIMIT 20',
      [key],
    );
    for (final row in rows) {
      for (final word in words((row['cze']! as String).toLowerCase())) {
        if (fold(word) == key) return word;
      }
    }
    return null;
  }

  List<ResultGroup> _rankAndGroup(
    String lowerText,
    String? spelling,
    String key,
    List<String> tokens,
    Language language,
    List<Entry> direct,
    List<Entry> viaBaseForm,
    List<String> baseForms,
  ) {
    final baseKeys = {for (final lemma in baseForms) fold(lemma)};
    final scored = <int, _Score>{};

    void add(Entry entry, {required bool fromBaseForm}) {
      final head = entry.text(language).toLowerCase();
      final headKey = fold(head);
      final int tier;
      if (fromBaseForm) {
        tier = baseKeys.contains(headKey) ? 1 : 4;
      } else if (!_isSpelled(head, spelling)) {
        tier = 6;
      } else if (headKey == key) {
        tier = 0;
      } else if (headKey.startsWith(key)) {
        tier = 2;
      } else if (_containsPhrase(words(headKey), tokens)) {
        tier = 3;
      } else {
        tier = 5;
      }
      // "být" before "byt" when "být" was typed
      final exact = head == lowerText || baseForms.contains(head) ? 0 : 1;
      final score = _Score(tier, exact, headKey, entry, language);
      final previous = scored[entry.id];
      if (previous == null || score.compareTo(previous) < 0) {
        scored[entry.id] = score;
      }
    }

    for (final entry in direct) {
      add(entry, fromBaseForm: false);
    }
    for (final entry in viaBaseForm) {
      add(entry, fromBaseForm: true);
    }

    final sorted = scored.values.toList()..sort();
    final groups = <String, ResultGroup>{};
    for (final _Score(:entry) in sorted) {
      final head = entry.text(language);
      groups.putIfAbsent(head, () => ResultGroup(head, [])).entries.add(entry);
    }
    return groups.values.toList();
  }

  static bool _isSpelled(String headword, String? spelling) =>
      spelling == null || headword.toLowerCase().contains(spelling);

  static bool _startsWithPhrase(List<String> haystack, List<String> phrase) =>
      haystack.length >= phrase.length &&
      _containsPhrase(haystack.sublist(0, phrase.length), phrase);

  static bool _containsPhrase(List<String> haystack, List<String> phrase) {
    for (var start = 0; start + phrase.length <= haystack.length; start++) {
      var matches = true;
      for (var i = 0; i < phrase.length && matches; i++) {
        matches = haystack[start + i] == phrase[i];
      }
      if (matches) return true;
    }
    return false;
  }

  static String _escapeLike(String text) => text
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}

class _Score implements Comparable<_Score> {
  _Score(this.tier, this.exact, this.headKey, this.entry, Language language)
    : headRank = entry.rank(language),
      translationRank = entry.rank(language.other);

  final int tier;
  final int exact;
  final String headKey;
  final Entry entry;
  final int headRank;
  final int translationRank;

  @override
  int compareTo(_Score other) {
    var result = tier.compareTo(other.tier);
    if (result == 0) result = exact.compareTo(other.exact);
    if (result == 0) result = other.headRank.compareTo(headRank);
    if (result == 0) result = headKey.length.compareTo(other.headKey.length);
    if (result == 0) result = headKey.compareTo(other.headKey);
    if (result == 0) result = other.translationRank.compareTo(translationRank);
    if (result == 0) result = entry.id.compareTo(other.entry.id);
    return result;
  }
}
