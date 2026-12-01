import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:collection/collection.dart';
import 'package:flutter/widgets.dart';

Node? getCellNode(Node tableNode, int col, int row) {
  return tableNode.children.firstWhereOrNull(
    (n) =>
        n.attributes[TableCellBlockKeys.colPosition] == col &&
        n.attributes[TableCellBlockKeys.rowPosition] == row,
  );
}

extension TableCellNodeDynamicExtension on dynamic {
  double toDouble({double defaultValue = 0.0}) {
    if (this is int) {
      return this.toDouble();
    } else if (this is double) {
      return this;
    } else {
      return double.tryParse(toString()) ?? defaultValue;
    }
  }
}

extension TableCellNodeAttributesExtension on Node {
  double get cellWidth {
    assert(type == TableCellBlockKeys.type);
    return attributes[TableCellBlockKeys.width]?.toDouble() ??
        TableDefaults.colWidth;
  }

  double get cellHeight {
    assert(type == TableCellBlockKeys.type);
    return attributes[TableCellBlockKeys.height]?.toDouble() ??
        TableDefaults.rowHeight;
  }

  double get colHeight {
    assert(type == TableBlockKeys.type);
    return attributes[TableBlockKeys.colsHeight]?.toDouble() ??
        TableDefaults.rowHeight;
  }
}

/// 表格渲染时的列宽缩放系数。
///
/// 列宽以固定值（默认 160）持久化在单元格属性上，与编辑区宽度无关；
/// [TableBlockComponentWidget] 会在渲染时按可用宽度计算一个系数，把各列
/// 等比撑满编辑区（超出时不缩放，交给横向滚动）。凡是依赖「列宽累加」
/// 来定位的元素（例如行操作图标），都要通过 [of] 取到该系数并换算到
/// 缩放后的坐标系，否则会与真实列位置错位。
class TableWidthScope extends InheritedWidget {
  const TableWidthScope({
    super.key,
    required this.scale,
    required super.child,
  });

  final double scale;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TableWidthScope>()?.scale ??
      1.0;

  @override
  bool updateShouldNotify(TableWidthScope oldWidget) => oldWidget.scale != scale;
}
