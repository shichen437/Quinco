import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import 'package:quinco/src/services/app_logger.dart';
import 'package:quinco/src/services/app_paths.dart';

class ImageStore {
  ImageStore._(this._dir);

  final Directory _dir;

  static ImageStore? _instance;

  static ImageStore? get instance => _instance;

  static Future<ImageStore> create() async {
    final dir = Directory(p.join(await resolveAppDataDir(), 'images'));
    await dir.create(recursive: true);
    return _instance = ImageStore._(dir);
  }

  Future<String> store(String src) async {
    final bytes = await _readBytes(src);
    if (bytes == null || bytes.isEmpty) {
      return src;
    }

    final file = File(p.join(_dir.path, '${sha256.convert(bytes)}${_ext(src)}'));
    if (!await file.exists()) {
      await file.writeAsBytes(bytes, flush: true);
    }
    return file.path;
  }

  Future<List<int>?> _readBytes(String src) async {
    if (_isHttpUrl(src)) {
      try {
        final response = await http.get(Uri.parse(src));
        if (response.statusCode == 200) {
          return response.bodyBytes;
        }
      } catch (e) {
        log.warn('下载网络图片失败: $src', error: e, tag: 'ImageStore');
      }
      return null;
    }

    final path = _stripFileScheme(src);
    try {
      final file = File(path);
      if (await file.exists()) {
        return await file.readAsBytes();
      }
    } catch (e) {
      log.warn('读取本地图片失败: $path', error: e, tag: 'ImageStore');
    }
    return null;
  }

  bool _isHttpUrl(String src) {
    final s = src.toLowerCase();
    return s.startsWith('http://') || s.startsWith('https://');
  }

  String _stripFileScheme(String src) {
    return src.toLowerCase().startsWith('file://')
        ? Uri.parse(src).toFilePath()
        : src;
  }

  String _ext(String src) {
    final path = src.split('?').first.split('#').first.toLowerCase();
    for (final ext in _imageExtensions) {
      if (path.endsWith(ext)) return ext;
    }
    return '.png';
  }

  static const List<String> _imageExtensions = [
    '.png',
    '.jpg',
    '.jpeg',
    '.gif',
    '.webp',
    '.bmp',
    '.heic',
    '.heif',
    '.tiff',
    '.svg',
  ];
}
