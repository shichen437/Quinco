import 'dart:convert';

import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:quinco/src/editor/math_block.dart';
import 'package:quinco/src/services/app_logger.dart';

Document parseDocument(String? json) {
  if (json == null || json.isEmpty) {
    return Document.blank(withInitialText: true);
  }
  try {
    final decoded = jsonDecode(json);
    if (decoded is! Map) {
      return Document.blank(withInitialText: true);
    }
    final document = Document.fromJson(Map<String, Object>.from(decoded));
    return document.root.children.isEmpty
        ? Document.blank(withInitialText: true)
        : document;
  } catch (e) {
    log.warn('解析文档内容失败，已回退为空白文档', error: e, tag: 'DocumentCodec');
    return Document.blank(withInitialText: true);
  }
}

String encodeDocument(Document document) => jsonEncode(document.toJson());

String documentPlainText(Document document) {
  final buffer = StringBuffer();
  for (final node in document.root.children) {
    buffer.writeln(_nodePlainText(node));
  }
  return buffer.toString();
}

String _nodePlainText(Node node) {
  if (node.type == MathBlockKeys.type) {
    return node.attributes[MathBlockKeys.tex] as String? ?? '';
  }
  final delta = node.delta;
  final own = (delta == null || delta.isEmpty) ? '' : delta.toPlainText();
  if (node.children.isEmpty) return own;
  return [
    own,
    ...node.children.map(_nodePlainText),
  ].where((text) => text.isNotEmpty).join('\n');
}
