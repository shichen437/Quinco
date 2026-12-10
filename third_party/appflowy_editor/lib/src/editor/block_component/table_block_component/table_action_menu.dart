import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:appflowy_editor/src/editor/block_component/table_block_component/util.dart';
import 'package:appflowy_editor/src/editor/toolbar/desktop/items/utils/overlay_util.dart';
import 'package:flutter/material.dart';

void showActionMenu(
  BuildContext context,
  Node node,
  EditorState editorState,
  int position,
  TableDirection dir,
) {
  final Offset pos =
      (context.findRenderObject() as RenderBox).localToGlobal(Offset.zero);
  final rect = Rect.fromLTWH(
    pos.dx,
    pos.dy,
    context.size?.width ?? 0,
    context.size?.height ?? 0,
  );
  OverlayEntry? overlay;

  var (top, bottom, left) = positionFromRect(rect, editorState);
  top = top != null ? top - 35 : top;

  void dismissOverlay() {
    overlay?.remove();
    overlay = null;
  }

  overlay = FullScreenOverlayEntry(
    top: top,
    bottom: bottom,
    left: left,
    builder: (context) {
      return basicOverlay(
        context,
        width: 200,
        height: 230,
        children: [
          _menuItem(
              context,
              dir == TableDirection.col
                  ? AppFlowyEditorL10n.current.colAddBefore
                  : AppFlowyEditorL10n.current.rowAddBefore,
              dir == TableDirection.col
                  ? Icons.first_page
                  : Icons.vertical_align_top, () {
            TableActions.add(node, position, editorState, dir);
            dismissOverlay();
          }),
          _menuItem(
              context,
              dir == TableDirection.col
                  ? AppFlowyEditorL10n.current.colAddAfter
                  : AppFlowyEditorL10n.current.rowAddAfter,
              dir == TableDirection.col
                  ? Icons.last_page
                  : Icons.vertical_align_bottom, () {
            TableActions.add(node, position + 1, editorState, dir);
            dismissOverlay();
          }),
          _menuItem(
              context,
              dir == TableDirection.col
                  ? AppFlowyEditorL10n.current.colRemove
                  : AppFlowyEditorL10n.current.rowRemove,
              Icons.delete, () {
            TableActions.delete(node, position, editorState, dir);
            dismissOverlay();
          }),
          _menuItem(
              context,
              dir == TableDirection.col
                  ? AppFlowyEditorL10n.current.colDuplicate
                  : AppFlowyEditorL10n.current.rowDuplicate,
              Icons.content_copy, () {
            TableActions.duplicate(node, position, editorState, dir);
            dismissOverlay();
          }),
          _menuItem(
            context,
            AppFlowyEditorL10n.current.backgroundColor,
            Icons.format_color_fill,
            () {
              final cell = dir == TableDirection.col
                  ? getCellNode(node, position, 0)
                  : getCellNode(node, 0, position);
              final key = dir == TableDirection.col
                  ? TableCellBlockKeys.colBackgroundColor
                  : TableCellBlockKeys.rowBackgroundColor;

              _showColorMenu(
                context,
                (color) {
                  TableActions.setBgColor(
                    node,
                    position,
                    editorState,
                    color,
                    dir,
                  );
                },
                top: top,
                bottom: bottom,
                left: left,
                selectedColorHex: cell?.attributes[key],
              );
              dismissOverlay();
            },
          ),
          _menuItem(
              context,
              dir == TableDirection.col
                  ? AppFlowyEditorL10n.current.colClear
                  : AppFlowyEditorL10n.current.rowClear,
              Icons.clear, () {
            TableActions.clear(node, position, editorState, dir);
            dismissOverlay();
          }),
        ],
      );
    },
  ).build();
  Overlay.of(context, rootOverlay: true).insert(overlay!);
}

Widget _menuItem(
  BuildContext context,
  String text,
  IconData icon,
  Function() action,
) {
  return SizedBox(
    height: 36,
    child: TextButton.icon(
      onPressed: () {
        action();
      },
      icon: Icon(icon, color: Theme.of(context).iconTheme.color),
      style: buildOverlayButtonStyle(context),
      label: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              text,
              softWrap: false,
              maxLines: 1,
              overflow: TextOverflow.fade,
              style: TextStyle(
                color: Theme.of(context).textTheme.labelLarge?.color,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 单元格右键菜单。
///
/// 表格右侧 / 下侧的加号与悬停出现的六个点图标已移除，行、列操作统一收进
/// 这个菜单：左半部分是当前列的操作，右半部分是当前行的操作。
///
/// [position] 为右键按下时的全局坐标，菜单锚定在光标附近并避免溢出屏幕。
void showTableCellMenu(
  BuildContext context,
  Offset position,
  Node node,
  EditorState editorState,
  int row,
  int col,
) {
  const menuWidth = 380.0;
  const menuHeight = 252.0;

  final rect = Rect.fromCenter(center: position, width: 0, height: 0);

  OverlayEntry? overlay;

  var (top, bottom, left) = positionFromRect(rect, editorState);
  top = top != null ? top - 35 : top;

  // 菜单锚定在被右键的单元格上；贴近屏幕边缘时向内收，避免溢出视口。
  final screenSize = MediaQuery.of(context).size;
  if (left != null && left + menuWidth > screenSize.width) {
    left = screenSize.width - menuWidth - 8;
  }
  if (top != null && top + menuHeight > screenSize.height) {
    top = screenSize.height - menuHeight - 8;
  }

  void dismissOverlay() {
    overlay?.remove();
    overlay = null;
  }

  List<Widget> sectionItems(TableDirection dir, int position) {
    final l10n = AppFlowyEditorL10n.current;
    final isCol = dir == TableDirection.col;
    return [
      _menuItem(
        context,
        isCol ? l10n.colAddBefore : l10n.rowAddBefore,
        isCol ? Icons.first_page : Icons.vertical_align_top,
        () {
          TableActions.add(node, position, editorState, dir);
          dismissOverlay();
        },
      ),
      _menuItem(
        context,
        isCol ? l10n.colAddAfter : l10n.rowAddAfter,
        isCol ? Icons.last_page : Icons.vertical_align_bottom,
        () {
          TableActions.add(node, position + 1, editorState, dir);
          dismissOverlay();
        },
      ),
      _menuItem(
        context,
        isCol ? l10n.colRemove : l10n.rowRemove,
        Icons.delete,
        () {
          TableActions.delete(node, position, editorState, dir);
          dismissOverlay();
        },
      ),
      _menuItem(
        context,
        isCol ? l10n.colDuplicate : l10n.rowDuplicate,
        Icons.content_copy,
        () {
          TableActions.duplicate(node, position, editorState, dir);
          dismissOverlay();
        },
      ),
      _menuItem(
        context,
        l10n.backgroundColor,
        Icons.format_color_fill,
        () {
          final cell = isCol
              ? getCellNode(node, position, 0)
              : getCellNode(node, 0, position);
          final key = isCol
              ? TableCellBlockKeys.colBackgroundColor
              : TableCellBlockKeys.rowBackgroundColor;
          _showColorMenu(
            context,
            (color) {
              TableActions.setBgColor(node, position, editorState, color, dir);
            },
            top: top,
            bottom: bottom,
            left: left,
            selectedColorHex: cell?.attributes[key],
          );
          dismissOverlay();
        },
      ),
      _menuItem(
        context,
        isCol ? l10n.colClear : l10n.rowClear,
        Icons.clear,
        () {
          TableActions.clear(node, position, editorState, dir);
          dismissOverlay();
        },
      ),
    ];
  }

  Widget section(String title, List<Widget> items) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 2, bottom: 2),
            child: Text(
              title,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).hintColor,
                  ),
            ),
          ),
          ...items,
        ],
      ),
    );
  }

  overlay = FullScreenOverlayEntry(
    top: top,
    bottom: bottom,
    left: left,
    builder: (context) {
      return basicOverlay(
        context,
        width: menuWidth,
        height: menuHeight,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              section(AppFlowyEditorL10n.current.column,
                  sectionItems(TableDirection.col, col)),
              Container(width: 1, color: Theme.of(context).dividerColor),
              section(AppFlowyEditorL10n.current.row,
                  sectionItems(TableDirection.row, row)),
            ],
          ),
        ],
      );
    },
  ).build();
  Overlay.of(context, rootOverlay: true).insert(overlay!);
}

void _showColorMenu(
  BuildContext context,
  Function(String?) action, {
  double? top,
  double? bottom,
  double? left,
  String? selectedColorHex,
}) {
  OverlayEntry? overlay;

  void dismissOverlay() {
    overlay?.remove();
    overlay = null;
  }

  overlay = FullScreenOverlayEntry(
    top: top,
    bottom: bottom,
    left: left,
    builder: (context) {
      return ColorPicker(
        title: AppFlowyEditorL10n.current.highlightColor,
        selectedColorHex: selectedColorHex,
        colorOptions: generateHighlightColorOptions(),
        onSubmittedColorHex: (color, _) {
          action(color);
          dismissOverlay();
        },
        resetText: AppFlowyEditorL10n.current.clearHighlightColor,
        resetIconName: 'clear_highlight_color',
      );
    },
  ).build();
  Overlay.of(context, rootOverlay: true).insert(overlay!);
}
