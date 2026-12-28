import 'dart:io';

import 'package:sqflite/sqflite.dart' show getDatabasesPath;

import 'offline_translation.dart';
import 'translation.dart';

Future<Translation?> openTranslation() async => OfflineTranslation(
  // Next to the dictionary, where ApiProvider.kt reads the models too.
  Platform.isAndroid
      ? '${await getDatabasesPath()}/translation'
      : desktopTranslationDir,
);
