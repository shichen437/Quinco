import 'dart:convert';

import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:path/path.dart' as p;


const String _imagesPrefix = 'images/';

String expandImageSrcs(String json, String dataDir) {
  return _transformImageSrcs(json, (src) {
    if (!src.startsWith(_imagesPrefix)) return src;
    return p.join(dataDir, src);
  });
}

String compressImageSrcs(String json, String dataDir) {
  return _transformImageSrcs(json, (src) => _toRelative(src, dataDir));
}

String _toRelative(String src, String dataDir) {
  final imagesDir = p.join(dataDir, 'images');
  if (!p.isWithin(imagesDir, src)) return src;
  return p.relative(src, from: dataDir);
}

String _transformImageSrcs(String json, String Function(String) convert) {
  if (json.isEmpty) return json;
  final Object? decoded;
  try {
    decoded = jsonDecode(json);
  } catch (_) {
    return json;
  }
  _walk(decoded, convert);
  return jsonEncode(decoded);
}

void _walk(Object? node, String Function(String) convert) {
  if (node is List) {
    for (var i = 0; i < node.length; i++) {
      _walk(node[i], convert);
    }
  } else if (node is Map) {
    _convertNodeAttributes(node, convert);
    for (final key in node.keys.toList()) {
      _walk(node[key], convert);
    }
  }
}

void _convertNodeAttributes(Map node, String Function(String) convert) {
  if (node['type'] != ImageBlockKeys.type) return;
  final attrs = node['data'] ?? node['attributes'];
  if (attrs is! Map) return;
  final url = attrs[ImageBlockKeys.url];
  if (url is String && url.isNotEmpty) {
    attrs[ImageBlockKeys.url] = convert(url);
  }
}
