import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app_logger.dart';

const String appBundleId = 'com.shichen437.quinco';

String? _cachedAppDataDir;

Future<String> resolveAppDataDir() async {
  // macOS 的 path_provider 会以 bundle id 作为子目录返回
  // （~/Library/Application Support/<bundle-id>，沙盒下位于容器内）。
  // Xcode 工程中 Debug/Profile 的 bundle id 是 com.shichen437.quinco-dev，
  // Release 是 com.shichen437.quinco，因此调试与正式数据天然分离，
  // 不需要再按 kDebugMode 追加后缀。
  final base = await getApplicationSupportDirectory();
  _cachedAppDataDir = base.path;
  return base.path;
}

String? get appDataDirSync => _cachedAppDataDir;

/// 更早的 path_provider 不会自动追加 bundle id，数据可能直接平铺在
/// Application Support（或沙盒容器内对应目录）根下。只迁移这些已知名称，
/// 避免误动同目录下其他应用的数据。
const List<String> _kLegacyTopLevelEntries = [
  'quinco.db',
  'quinco.db-wal',
  'quinco.db-shm',
  'images',
];

Future<void> migrateLegacyAppDataDir() async {
  final dest = Directory(await resolveAppDataDir());
  if (!await dest.exists()) {
    await dest.create(recursive: true);
  }
  final legacyRoot = Directory(p.dirname(dest.path));

  for (final name in _kLegacyTopLevelEntries) {
    final srcPath = p.join(legacyRoot.path, name);
    final type = FileSystemEntity.typeSync(srcPath, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      continue;
    }
    final target = p.join(dest.path, name);
    if (type == FileSystemEntityType.directory) {
      await _mergeDirectory(Directory(srcPath), Directory(target));
    } else if (type == FileSystemEntityType.file) {
      await _moveFileWithBackup(srcPath, target);
    } else {
      log.debug('跳过非常规条目 $srcPath');
    }
  }
}

Future<void> _mergeDirectory(Directory source, Directory target) async {
  if (!await target.exists()) {
    await target.create(recursive: true);
  }
  final entries = await source.list(followLinks: false).toList();
  for (final entity in entries) {
    final name = p.basename(entity.path);
    final dest = p.join(target.path, name);
    if (entity is Directory) {
      await _mergeDirectory(entity, Directory(dest));
    } else if (entity is File) {
      await _moveFileWithBackup(entity.path, dest);
    } else {
      log.debug('跳过非常规条目 ${entity.path}');
    }
  }
}

Future<void> _moveFileWithBackup(String source, String dest) async {
  final destFile = File(dest);
  if (await destFile.exists()) {
    final backup = '$dest.legacy-${DateTime.now().millisecondsSinceEpoch}';
    await destFile.rename(backup);
    log.debug('目标已存在，备份为 $backup');
  }
  await File(source).rename(dest);
  log.debug('已合并 $source -> $dest');
}
