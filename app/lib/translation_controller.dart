import 'package:flutter/widgets.dart';

import 'data/dictionary.dart';
import 'data/translation.dart';

enum Direction {
  detect(null),
  english(Language.eng),
  czech(Language.cze);

  const Direction(this.language);
  final Language? language;
}

class ModelDownload {
  final cancellation = Cancellation();
  final percent = ValueNotifier(0);
  bool failed = false;
}

class TranslationController extends ChangeNotifier {
  TranslationController(this.engine);

  final Translation engine;
  final input = TextEditingController();
  final downloads = <Language, ModelDownload>{};
  Direction _direction = Direction.detect;
  Language? _source;
  Cancellation? _job;
  String? _result;
  bool _showsFullText = false;

  Direction get direction => _direction;
  Language? get source => _source;
  String? get result => _result;
  bool get translating => _job != null;
  bool get editing => _source == null;
  bool get showsFullText => _showsFullText;

  Language? get neededModel {
    final from = _source ?? direction.language;
    if (from != null) return engine.isInstalled(from) ? null : from;
    return Language.values.any(engine.isInstalled) ? null : Language.eng;
  }

  set direction(Direction value) {
    if (_direction == value) return;
    _direction = value;
    if (editing) {
      notifyListeners();
    } else {
      translate();
    }
  }

  void edit({bool clear = false}) {
    _job?.cancel();
    _job = null;
    _source = null;
    _result = null;
    if (clear) input.clear();
    notifyListeners();
  }

  void showFullText() {
    _showsFullText = true;
    notifyListeners();
  }

  void openText(String text) {
    _direction = Direction.detect;
    input.text = text;
    translate();
  }

  Future<void> translate() => _translate(direction.language);

  Future<void> _translate(Language? language) async {
    final text = input.text;
    if (text.trim().isEmpty) return edit(clear: true);
    _job?.cancel();
    _source = language;
    _result = null;
    _showsFullText = false;
    final job = Cancellation();
    String? answer;
    Object? failure;
    try {
      final from = _source ??= engine.detectLanguage(text);
      if (engine.isInstalled(from)) {
        _job = job;
        notifyListeners();
        answer = await engine.translate(text, from, job);
      }
    } catch (error) {
      failure = error;
    }
    if (job.isCancelled) return;
    if (failure != null) debugPrint('Translation failed: $failure');
    _job = null;
    _result = answer;
    notifyListeners();
  }

  Future<void> download(Language from) async {
    if (downloads[from]?.failed == false) return;
    final download = downloads[from] = ModelDownload();
    notifyListeners();
    try {
      await engine.download(
        from,
        cancellation: download.cancellation,
        onProgress: (done) => download.percent.value = (done * 20).floor() * 5,
      );
      downloads.remove(from);
      if (_source == from) return await _translate(from);
    } on CancelledException {
      downloads.remove(from);
    } catch (error) {
      debugPrint('Model download failed: $error');
      download.failed = true;
    }
    notifyListeners();
  }

  Future<void> delete(Language from) async {
    if (translating) return;
    try {
      await engine.delete(from);
    } catch (error) {
      debugPrint('Could not delete the model: $error');
    }
    notifyListeners();
  }
}
