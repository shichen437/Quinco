import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import '../rust/api/system.dart';
import 'app_paths.dart';

const String _kDbFileName = 'quinco.db';
const String _kSettingsFileName = 'quinco_settings.json';
const String _kImagesDirName = 'images';
const String kBackupExtension = 'quinco';

enum BackupKind {
  manual('manual'),
  auto('auto');

  const BackupKind(this.label);

  final String label;
}

class InvalidBackupException implements Exception {
  const InvalidBackupException([this.message]);

  final String? message;

  @override
  String toString() => message ?? '无效的备份文件';
}

typedef DbSnapshotFn = Future<void> Function(File dbFile, File destination);

class BackupService {
  BackupService({
    DateTime Function()? clock,
    Future<Directory> Function()? tempDirFactory,
    Future<String> Function()? dataDirResolver,
    DbSnapshotFn? snapshotDatabase,
    Future<void> Function(String path)? reopenDatabase,
  }) : _clock = clock ?? DateTime.now,
       _tempDirFactory = tempDirFactory ?? _defaultTempDirFactory,
       _dataDirResolver = dataDirResolver ?? resolveAppDataDir,
       _snapshotDatabase = snapshotDatabase ?? _defaultSnapshotDatabase,
       _reopenDatabase = reopenDatabase ?? _defaultReopenDatabase;

  final DateTime Function() _clock;
  final Future<Directory> Function() _tempDirFactory;
  final Future<String> Function() _dataDirResolver;
  final DbSnapshotFn _snapshotDatabase;
  final Future<void> Function(String path) _reopenDatabase;

  Future<String> createBackup(
    String backupDirectory, {
    BackupKind kind = BackupKind.manual,
  }) async {
    final dataDir = await _dataDirResolver();
    final base = p.normalize(backupDirectory);
    await Directory(base).create(recursive: true);

    final targetFile = await _uniqueTargetFile(base, kind);

    final staging = await _tempDirFactory();
    try {
      final dbSource = File(p.join(dataDir, _kDbFileName));
      if (!await dbSource.exists()) {
        throw Exception('数据库文件不存在: ${dbSource.path}');
      }
      final dbStage = File(p.join(staging.path, _kDbFileName));
      await _snapshotDatabase(dbSource, dbStage);

      await _copyFileIfExists(
        File(p.join(dataDir, _kSettingsFileName)),
        File(p.join(staging.path, _kSettingsFileName)),
      );
      final imagesSource = Directory(p.join(dataDir, _kImagesDirName));
      if (await imagesSource.exists()) {
        await _copyTreeInto(
          imagesSource,
          Directory(p.join(staging.path, _kImagesDirName)),
        );
      }

      final archive = Archive();
      await for (final entry in _archiveFiles(staging)) {
        archive.addFile(entry);
      }
      await targetFile.writeAsBytes(ZipEncoder().encode(archive), flush: true);
    } finally {
      if (await staging.exists()) {
        await staging.delete(recursive: true);
      }
    }
    return targetFile.path;
  }

  Future<void> restoreFromFile(String archivePath) async {
    final dataDir = await _dataDirResolver();
    final bytes = await File(archivePath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    final hasDb = archive.files.any(
      (f) =>
          f.isFile &&
          p.equals(p.normalize(f.name.replaceAll('\\', '/')), _kDbFileName),
    );
    if (!hasDb) {
      throw const InvalidBackupException('备份文件中缺少 quinco.db');
    }

    final staging = await _tempDirFactory();
    try {
      for (final file in archive.files) {
        if (!file.isFile) continue;
        final normalized = p.normalize(file.name.replaceAll('\\', '/'));
        if (p.isAbsolute(normalized) ||
            normalized == '..' ||
            normalized.startsWith('../')) {
          throw const InvalidBackupException('备份文件包含非法路径');
        }
        final outPath = p.normalize(p.join(staging.path, normalized));
        if (!p.isWithin(staging.path, outPath)) {
          throw const InvalidBackupException('备份文件包含非法路径');
        }
        final outFile = File(outPath);
        await outFile.create(recursive: true);
        await outFile.writeAsBytes(file.content, flush: true);
      }

      for (final name in [
        _kDbFileName,
        '$_kDbFileName-wal',
        '$_kDbFileName-shm',
      ]) {
        final live = File(p.join(dataDir, name));
        if (await live.exists()) {
          await live.delete();
        }
      }
      await _copyTreeInto(staging, Directory(dataDir));

      await _reopenDatabase(p.join(dataDir, _kDbFileName));
    } finally {
      if (await staging.exists()) {
        await staging.delete(recursive: true);
      }
    }
  }

  Future<File> _uniqueTargetFile(String base, BackupKind kind) async {
    final now = _clock();
    final stamp =
        '${now.year.toString().padLeft(4, '0')}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}'
        '_'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}'
        '${now.second.toString().padLeft(2, '0')}';
    var candidate = File(
      p.join(base, 'backup_${kind.label}_$stamp.$kBackupExtension'),
    );
    var suffix = 2;
    while (await candidate.exists()) {
      candidate = File(
        p.join(base, 'backup_${kind.label}_${stamp}_$suffix.$kBackupExtension'),
      );
      suffix++;
    }
    return candidate;
  }

  Stream<ArchiveFile> _archiveFiles(Directory staging) async* {
    await for (final entity in staging.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) continue;
      final relative = p.relative(entity.path, from: staging.path);
      final posixName = p.posix.joinAll(p.split(relative));
      final bytes = await entity.readAsBytes();
      yield ArchiveFile(posixName, bytes.length, bytes);
    }
  }

  Future<void> _copyFileIfExists(File source, File destination) async {
    if (!await source.exists()) return;
    await destination.parent.create(recursive: true);
    await source.copy(destination.path);
  }

  Future<void> _copyTreeInto(Directory source, Directory destination) async {
    await for (final entity in source.list(
      recursive: true,
      followLinks: false,
    )) {
      final relative = p.relative(entity.path, from: source.path);
      final target = p.normalize(p.join(destination.path, relative));
      if (entity is Directory) {
        await Directory(target).create(recursive: true);
      } else if (entity is File) {
        await File(target).parent.create(recursive: true);
        await entity.copy(target);
      }
    }
  }
}

Future<Directory> _defaultTempDirFactory() =>
    Directory.systemTemp.createTemp('quinco_backup_');

Future<void> _defaultReopenDatabase(String path) => initDbPath(path: path);

Future<void> _defaultSnapshotDatabase(File dbFile, File destination) async {
  final escaped = destination.path.replaceAll("'", "''");
  try {
    final result = await Process.run('sqlite3', [
      dbFile.path,
      ".backup '$escaped'",
    ]);
    if (result.exitCode != 0) {
      throw Exception('sqlite3 备份快照失败: ${result.stderr}');
    }
  } on ProcessException catch (e) {
    throw Exception('无法执行 sqlite3 命令: $e');
  }
}
