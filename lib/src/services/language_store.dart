import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../state/settings_controller.dart';
import 'app_logger.dart';
import 'app_paths.dart';

const String _kLanguageFileName = 'quinco_language.json';

class LanguageStore {
  const LanguageStore({this.directoryResolver});

  final String? Function()? directoryResolver;

  Future<AppLanguage?> load() async {
    try {
      final file = File(p.join(await _resolveDir(), _kLanguageFileName));
      if (!await file.exists()) return null;
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final value = decoded['language'];
      if (value is! String) return null;
      return parseAppLanguage(value);
    } catch (e) {
      log.warn('读取语言偏好失败', error: e);
      return null;
    }
  }

  Future<void> save(AppLanguage language) async {
    try {
      final file = File(p.join(await _resolveDir(), _kLanguageFileName));
      await file.writeAsString(jsonEncode({'language': language.name}));
    } catch (e) {
      log.warn('保存语言偏好失败', error: e);
    }
  }

  Future<String> _resolveDir() async =>
      directoryResolver?.call() ?? await resolveAppDataDir();
}

AppLanguage? parseAppLanguage(String value) {
  for (final language in AppLanguage.values) {
    if (language.name == value) return language;
  }
  return null;
}
