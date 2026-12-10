import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:appflowy_editor/src/editor/block_component/table_block_component/table_col.dart';
import 'package:appflowy_editor/src/editor/block_component/table_block_component/util.dart';
import 'package:flutter/material.dart';

class TableView extends StatefulWidget {
  const TableView({
    super.key,
    required this.editorState,
    required this.tableNode,
    required this.tableStyle,
    this.menuBuilder,
    this.widthScale = 1.0,
  });

  final EditorState editorState;
  final TableNode tableNode;
  final TableBlockComponentMenuBuilder? menuBuilder;
  final TableStyle tableStyle;

  /// 列宽的渲染缩放系数。
  ///
  /// 表格自然宽度小于编辑区可用宽度时 > 1，把各列等比撑满；
  /// 超出可用宽度时为 1，保持持久化的列宽并交给横向滚动。
  final double widthScale;

  @override
  State<TableView> createState() => _TableViewState();
}

class _TableViewState extends State<TableView> {
  /// 表格外框圆角半径。
  ///
  /// 内部网格线仍是直线，四角由外层圆角边框 + [ClipRRect] 裁出弧度。
  static const double _borderRadius = 8.0;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(_borderRadius);
    return TableWidthScope(
      scale: widget.widthScale,
      child: DecoratedBox(
        // 表格网格外框：圆角描边画在底层，与列 / 单元格原有的外边缘线完全
        // 重合；子内容裁剪到圆角内，四角即为弧形。用 DecoratedBox 而非
        // Container：后者会把边框宽度当成内边距垫给子组件。
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          border: Border.all(
            color: widget.tableStyle.borderColor,
            width: widget.tableNode.config.borderWidth,
          ),
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: Row(children: _buildColumns(context)),
        ),
      ),
    );
  }

  List<Widget> _buildColumns(BuildContext context) {
    return List.generate(
      widget.tableNode.colsLen,
      (i) => TableCol(
        colIdx: i,
        editorState: widget.editorState,
        tableNode: widget.tableNode,
        menuBuilder: widget.menuBuilder,
        tableStyle: widget.tableStyle,
        widthScale: widget.widthScale,
      ),
    );
  }
}
