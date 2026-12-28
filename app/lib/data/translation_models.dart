import 'dictionary.dart';

/// The open models of Firefox Translations (MPL 2.0), at addresses that belong
/// to one training run and so never change.
const translationModels = {
  Language.eng: TranslationModel(
    'models/en-cs/retrain_hr_F_JF0vqvSjSwn3caQQcicA/exported',
    [
      ModelFile(
        'model.bin',
        'model.encs.intgemm.alphas.bin.gz',
        size: 31561787,
        downloadSize: 23192301,
        sha256:
            '363519c1560786f8c9c85737431ec61c770623b1ee99dff7b154019ab202d8d9',
      ),
      ModelFile(
        'shortlist.bin',
        'lex.50.50.encs.s2t.bin.gz',
        size: 3572436,
        downloadSize: 1896925,
        sha256:
            'e5e54ed7488b5beafef1947788534b6e3919ebe658d0a432ef00962bac1769ff',
      ),
      ModelFile(
        'vocabulary.spm',
        'vocab.encs.spm.gz',
        size: 815154,
        downloadSize: 412691,
        sha256:
            '842c1396415257eb864d1ce4722eece82f024a23ecdc4e1be5defcdf6b6d2c0e',
      ),
    ],
  ),
  Language.cze: TranslationModel(
    'models/cs-en/retrain_hr_EwWhUov8TP6D_oolATvbUA/exported',
    [
      ModelFile(
        'model.bin',
        'model.csen.intgemm.alphas.bin.gz',
        size: 31561787,
        downloadSize: 22830296,
        sha256:
            'b3a43eedf9ed1dc250ea44aaea3740c9e032a606eaae0e80ae5702f418b056f3',
      ),
      ModelFile(
        'shortlist.bin',
        'lex.50.50.csen.s2t.bin.gz',
        size: 4990588,
        downloadSize: 2493702,
        sha256:
            'ab2d7fdd47fab92bf27b80cdb32d5ec6820f784127e7c0d080ffe8005a6b58cc',
      ),
      ModelFile(
        'vocabulary.spm',
        'vocab.csen.spm.gz',
        size: 815154,
        downloadSize: 412691,
        sha256:
            '6c35be6ead9eddbc2c2bda2a059c9cb91690314c15139b347d8e1f79a318f973',
      ),
    ],
  ),
};

class TranslationModel {
  const TranslationModel(this.path, this.files);

  final String path;
  final List<ModelFile> files;

  int get downloadSize => files.fold(0, (sum, file) => sum + file.downloadSize);
  int get size => files.fold(0, (sum, file) => sum + file.size);
}

class ModelFile {
  const ModelFile(
    this.name,
    this.source, {
    required this.size,
    required this.downloadSize,
    required this.sha256,
  });

  /// The engine (app/translator) looks for the same name in every model.
  final String name;

  /// compressed by gzip, as are [downloadSize] and [sha256]
  final String source;

  final int size;
  final int downloadSize;
  final String sha256;
}
