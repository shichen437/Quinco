import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'app_logger.dart';
import 'app_paths.dart';

const String _kWelcomeFileName = 'quinco_welcome.json';
const String _kCompletedKey = 'completed';

class WelcomeStore {
  const WelcomeStore({this.directoryResolver});

  final String? Function()? directoryResolver;

  Future<bool> shouldShow() async {
    try {
      final file = File(p.join(await _resolveDir(), _kWelcomeFileName));
      if (!await file.exists()) return true;
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return true;
      return decoded[_kCompletedKey] != true;
    } catch (e) {
      log.warn('读取欢迎页状态失败', error: e);
      return false;
    }
  }

  Future<void> markCompleted() async {
    try {
      final file = File(p.join(await _resolveDir(), _kWelcomeFileName));
      await file.writeAsString(jsonEncode({_kCompletedKey: true}));
    } catch (e) {
      log.warn('保存欢迎页状态失败', error: e);
    }
  }

  Future<String> _resolveDir() async =>
      directoryResolver?.call() ?? await resolveAppDataDir();
}
