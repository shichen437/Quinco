import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:quinco/src/services/app_logger.dart';
import 'package:quinco/src/services/app_paths.dart';

@immutable
class StorageInfo {
  const StorageInfo({required this.directory, required this.sizeInBytes});

  final String directory;

  final int sizeInBytes;
}

Future<StorageInfo> loadStorageInfo() async {
  final dir = Directory(await resolveAppDataDir());
  return StorageInfo(
    directory: dir.path,
    sizeInBytes: await computeDirectorySize(dir),
  );
}

Future<int> computeDirectorySize(Directory dir) async {
  if (!await dir.exists()) return 0;
  var total = 0;
  try {
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        try {
          total += await entity.length();
        } catch (e) {
          log.warn('无法读取文件大小 ${entity.path}', error: e);
        }
      }
    }
  } catch (e) {
    log.warn('遍历目录失败 ${dir.path}', error: e);
  }
  return total;
}

String formatStorageSize(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unitIndex = 0;
  while (value >= 1024 && unitIndex < units.length - 1) {
    value /= 1024;
    unitIndex++;
  }
  if (unitIndex == 0) return '${value.toInt()} ${units[0]}';
  final String text;
  if (value >= 100) {
    text = value.round().toString();
  } else {
    final fixed = value.toStringAsFixed(1);
    text = fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
  }
  return '$text ${units[unitIndex]}';
}

String compactPath(String path, {int maxLength = 56}) {
  if (path.length <= maxLength) return path;
  const ellipsis = '…';
  final tailLength = maxLength * 2 ~/ 5;
  var headLength = maxLength - tailLength - ellipsis.length;

  final headCut = _lastSeparatorBefore(path, headLength);
  if (headCut > 0) headLength = headCut;

  var tailStart = path.length - tailLength;
  final tailCut = _firstSeparatorAfter(path, tailStart);
  if (tailCut >= 0) {
    tailStart = tailCut;
  } else {
    final last = _lastSeparatorBefore(path, path.length);
    if (last > 0) tailStart = last + 1;
  }

  return '${path.substring(0, headLength)}$ellipsis${path.substring(tailStart)}';
}

int _lastSeparatorBefore(String path, int limit) {
  var best = -1;
  for (var i = 0; i < limit && i < path.length; i++) {
    final ch = path.codeUnitAt(i);
    if (ch == 0x2F  || ch == 0x5C  ) best = i;
  }
  return best;
}

int _firstSeparatorAfter(String path, int start) {
  for (var i = start < 0 ? 0 : start; i < path.length; i++) {
    final ch = path.codeUnitAt(i);
    if (ch == 0x2F  || ch == 0x5C  ) return i + 1;
  }
  return -1;
}
