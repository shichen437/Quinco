import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:appflowy_editor/src/editor/block_component/table_block_component/table_action_menu.dart';
import 'package:appflowy_editor/src/editor/block_component/table_block_component/table_col_border.dart';
import 'package:appflowy_editor/src/editor/block_component/table_block_component/util.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class TableCol extends StatefulWidget {
  const TableCol({
    super.key,
    required this.tableNode,
    required this.editorState,
    required this.colIdx,
    required this.tableStyle,
    required this.widthScale,
    this.menuBuilder,
  });

  final int colIdx;
  final EditorState editorState;
  final TableNode tableNode;

  final TableBlockComponentMenuBuilder? menuBuilder;

  final TableStyle tableStyle;

  /// 列宽的渲染缩放系数，见 [TableWidthScope]。
  final double widthScale;

  @override
  State<TableCol> createState() => _TableColState();
}

class _TableColState extends State<TableCol> {
  Map<String, void Function()> listeners = {};

  @override
  Widget build(BuildContext context) {
    List<Widget> children = [];
    if (widget.colIdx == 0) {
      children.add(
        TableColBorder(
          resizable: false,
          tableNode: widget.tableNode,
          editorState: widget.editorState,
          colIdx: widget.colIdx,
          borderColor: widget.tableStyle.borderColor,
          borderHoverColor: widget.tableStyle.borderHoverColor,
        ),
      );
    }

    children.addAll([
      SizedBox(
        // 列宽属性是固定值，渲染时乘以缩放系数后才能撑满编辑区。
        width: (context.select(
                  (Node n) => getCellNode(n, widget.colIdx, 0)?.cellWidth,
                ) ??
                TableDefaults.colWidth) *
            widget.widthScale,
        child: Column(children: _buildCells(context)),
      ),
      TableColBorder(
        resizable: true,
        tableNode: widget.tableNode,
        editorState: widget.editorState,
        colIdx: widget.colIdx,
        borderColor: widget.tableStyle.borderColor,
        borderHoverColor: widget.tableStyle.borderHoverColor,
      ),
    ]);

    return Row(children: children);
  }

  List<Widget> _buildCells(BuildContext context) {
    final rowsLen = widget.tableNode.rowsLen;
    final List<Widget> cells = [];
    final Widget cellBorder = Container(
      height: widget.tableNode.config.borderWidth,
      color: widget.tableStyle.borderColor,
    );

    for (var i = 0; i < rowsLen; i++) {
      final node = widget.tableNode.getCell(widget.colIdx, i);
      updateRowHeightCallback(i);
      addListener(node, i);
      addListener(node.children.first, i);

      cells.addAll([
        _buildCell(context, node, i),
        cellBorder,
      ]);
    }

    return [
      cellBorder,
      ...cells,
    ];
  }

  Widget _buildCell(BuildContext context, Node node, int row) {
    return Listener(
      // 单元格内部只有文字等真实内容才参与 hit test，空白处不会命中任何子节点。
      // 这里用 opaque 让 Listener 自身覆盖整个单元格区域，保证右键一定能收到。
      behavior: HitTestBehavior.opaque,
      // 用 Listener 而不是 GestureDetector：编辑器外层的 SelectionGestureDetector
      // 会在手势竞技场中截获右键，导致单元格内的识别器收不到；Listener 只接收
      // 原始指针事件，不参与竞技场。
      onPointerDown: (event) {
        if (event.buttons != kSecondaryButton || !widget.editorState.editable) {
          return;
        }
        showTableCellMenu(
          context,
          event.position,
          widget.tableNode.node,
          widget.editorState,
          row,
          widget.colIdx,
        );
      },
      child: widget.editorState.renderer.build(context, node),
    );
  }

  void addListener(Node node, int row) {
    if (listeners.containsKey(node.id)) {
      return;
    }

    listeners[node.id] = () => updateRowHeightCallback(row);
    node.addListener(listeners[node.id]!);
  }

  void updateRowHeightCallback(int row) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (row >= widget.tableNode.rowsLen) {
          return;
        }

        final transaction = widget.editorState.transaction;
        widget.tableNode.updateRowHeight(
          row,
          editorState: widget.editorState,
          transaction: transaction,
        );
        if (transaction.operations.isNotEmpty) {
          transaction.afterSelection = transaction.beforeSelection;
          widget.editorState.apply(transaction);
        }
      });
}
