import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'app_logger.dart';
import 'app_paths.dart';

const String _kBackupSettingsFileName = 'quinco_backup_settings.json';
const String _kCustomDirectoryKey = 'customDirectory';

class BackupSettingsStore {
  const BackupSettingsStore({this.directoryResolver});

  final String? Function()? directoryResolver;

  Future<String?> loadCustomDirectory() async {
    try {
      final file = File(p.join(await _resolveDir(), _kBackupSettingsFileName));
      if (!await file.exists()) return null;
      final Object? decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return null;
      final value = decoded[_kCustomDirectoryKey];
      if (value is! String || value.trim().isEmpty) return null;
      return value;
    } catch (e) {
      log.warn('读取备份目录偏好失败', error: e);
      return null;
    }
  }

  Future<void> saveCustomDirectory(String? directory) async {
    try {
      final file = File(p.join(await _resolveDir(), _kBackupSettingsFileName));
      await file.writeAsString(jsonEncode({_kCustomDirectoryKey: directory}));
    } catch (e) {
      log.warn('保存备份目录偏好失败', error: e);
    }
  }

  Future<String> _resolveDir() async =>
      directoryResolver?.call() ?? await resolveAppDataDir();
}
