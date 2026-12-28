import 'dart:async';

import 'package:flutter/foundation.dart';

import 'data/dictionary.dart';
import 'data/lookup.dart';

class DictionarySearch extends ChangeNotifier {
  DictionarySearch(
    this._dictionary, {
    required this._language,
    required this._mode,
  });

  static const _debounce = Duration(milliseconds: 120);

  final Dictionary _dictionary;
  Timer? _timer;
  int _generation = 0;

  String _query = '';
  Language _language;
  SearchMode _mode;
  SearchResult _result = SearchResult.empty;
  bool _searching = false;
  Object? _error;

  Language? _fallback;
  bool _fromText = false;

  String get query => _query;
  Language get language => _language;
  SearchMode get mode => _mode;
  SearchResult get result => _result;
  bool get searching => _searching;
  bool get pending => _searching || (_timer?.isActive ?? false);
  Object? get error => _error;

  set query(String value) {
    if (value == _query) return;
    _query = value;
    _fallback = null;
    _fromText = false;
    _timer?.cancel();
    // A search of the previous text must not land (or switch the language).
    _generation++;
    if (value.trim().isEmpty) {
      _result = SearchResult.empty;
      _searching = false;
      _error = null;
      notifyListeners();
    } else {
      _timer = Timer(_debounce, _run);
    }
  }

  set language(Language value) {
    if (value == _language) return;
    _language = value;
    _restart();
  }

  set mode(SearchMode value) {
    if (value == _mode) return;
    _mode = value;
    _restart();
  }

  void lookUp(String text, Language language) => _start(text, language);

  /// Also drops a search still running, by its generation.
  void retry() => _restart();

  void lookUpText(String text) {
    final word = Lookup.clean(text);
    if (word.isEmpty) return;
    final language = Lookup.czechLetters.hasMatch(word)
        ? Language.cze
        : _language;
    _start(word, language, fallback: language.other);
  }

  void _start(String text, Language language, {Language? fallback}) {
    _query = text;
    _language = language;
    _fallback = fallback;
    _fromText = true;
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    if (_query.trim().isEmpty) {
      notifyListeners();
    } else {
      _run();
    }
  }

  Future<void> _run() async {
    final generation = ++_generation;
    final (query, mode, fallback, fromText) = (
      _query,
      _mode,
      _fallback,
      _fromText,
    );
    Future<SearchResult> search(Language language) =>
        _dictionary.search(query, language, mode, fromText: fromText);
    _fallback = null;
    _searching = true;
    notifyListeners();
    try {
      var result = await search(_language);
      if (generation != _generation) return;
      if (result.isEmpty && fallback != null) {
        final other = await search(fallback);
        if (generation != _generation) return;
        if (!other.isEmpty) {
          _language = fallback;
          result = other;
        }
      }
      _result = result;
      _error = null;
    } catch (error) {
      if (generation != _generation) return;
      _error = error;
    }
    _searching = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _generation++;
    super.dispose();
  }
}
