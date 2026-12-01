import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;
import 'package:quinco/src/l10n/app_localizations.dart';

final CommandShortcutEvent deleteBlockCommand = CommandShortcutEvent(
  key: 'quinco.deleteSelectedBlock',
  getDescription: () =>
      (AppLocalizations.instance ?? const AppLocalizationsZh())
          .deleteSelectedBlock,
  command: 'backspace, delete, shift+backspace, shift+delete',
  handler: _deleteSelectedBlock,
);

KeyEventResult _deleteSelectedBlock(EditorState editorState) {
  if (editorState.selectionType != SelectionType.block) {
    return KeyEventResult.ignored;
  }
  final selection = editorState.selection;
  if (selection == null) {
    return KeyEventResult.ignored;
  }
  final path = selection.start.path;
  if (path.isEmpty) {
    return KeyEventResult.ignored;
  }
  final node = editorState.getNodeAtPath(path);
  if (node == null) {
    return KeyEventResult.ignored;
  }

  final transaction = editorState.transaction;
  final rootChildren = editorState.document.root.children;
  final isOnly = rootChildren.length <= 1;
  if (isOnly) {
    transaction.insertNode(path.next, paragraphNode());
  }
  transaction.deleteNode(node);
  if (isOnly) {
    transaction.afterSelection = Selection.collapsed(
      Position(path: path, offset: 0),
    );
  } else {
    final index = path.first.clamp(0, rootChildren.length - 2);
    transaction.afterSelection = Selection.collapsed(
      Position(path: [index], offset: 0),
    );
  }
  editorState.apply(transaction);
  editorState.selectionType = null;
  return KeyEventResult.handled;
}
