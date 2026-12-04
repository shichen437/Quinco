import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;
import 'package:quinco/src/l10n/app_localizations.dart';

CommandShortcutEvent buildSelectBlockOrAllCommand(
  Path? Function() hoveredBlockPath,
) {
  return CommandShortcutEvent(
    key: 'quinco.selectBlockOrAll',
    getDescription: () => AppFlowyEditorL10n.current.cmdSelectAll,
    command: 'ctrl+a',
    macOSCommand: 'cmd+a',
    handler: (editorState) =>
        selectBlockOrAll(editorState, hoveredBlockPath()),
  );
}

KeyEventResult selectBlockOrAll(EditorState editorState, Path? hoveredPath) {
  if (editorState.document.root.children.isEmpty) {
    return KeyEventResult.ignored;
  }

  final selection = editorState.selection;
  Path? path;
  if (selection == null) {
    path = hoveredPath;
  } else if (selection.isCollapsed) {
    path = hoveredPath ?? selection.end.path;
  } else {
    path = selection.end.path;
  }
  if (path == null || path.isEmpty) {
    return KeyEventResult.ignored;
  }

  final node = editorState.getNodeAtPath(path);
  if (node == null) {
    return KeyEventResult.ignored;
  }

  final blockSelection = Selection(
    start: Position(path: path, offset: 0),
    end: Position(path: path, offset: node.delta?.length ?? 0),
  );

  final normalized = selection?.normalized;
  final blockSelected = editorState.selectionType == SelectionType.block &&
      normalized != null &&
      normalized.start == blockSelection.start &&
      normalized.end == blockSelection.end;

  if (blockSelected || _isWholeDocumentSelected(editorState, normalized)) {
    _selectAll(editorState);
    return KeyEventResult.handled;
  }

  editorState.updateSelectionWithReason(
    blockSelection,
    reason: SelectionUpdateReason.uiEvent,
    customSelectionType: SelectionType.block,
  );
  return KeyEventResult.handled;
}

bool _isWholeDocumentSelected(EditorState editorState, Selection? selection) {
  if (selection == null) {
    return false;
  }
  final first = editorState.getFirstSelectable();
  final last = editorState.getLastSelectable();
  if (first == null || last == null) {
    return false;
  }
  return selection.start == first.$2.start(first.$1) &&
      selection.end == last.$2.end(last.$1);
}

void _selectAll(EditorState editorState) {
  final lastSelectable = editorState.getLastSelectable();
  if (lastSelectable == null) {
    editorState.selectionType = null;
    return;
  }
  final start = Position(path: [0]);
  final end = lastSelectable.$2.end(lastSelectable.$1);
  editorState.updateSelectionWithReason(
    Selection(start: start, end: end),
    reason: SelectionUpdateReason.selectAll,
    customSelectionType: SelectionType.inline,
  );
}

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
