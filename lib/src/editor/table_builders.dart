import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/material.dart' hide ColorScheme;
import 'package:shadcn_flutter/shadcn_flutter.dart';

Map<String, BlockComponentBuilder> buildTableComponentBuilders(
  ColorScheme colorScheme,
) {
  return {
    TableBlockKeys.type: TableBlockComponentBuilder(
      tableStyle: TableStyle(
        borderColor: colorScheme.border,
        borderHoverColor: colorScheme.primary,
        borderWidth: 1.0,
        colWidth: 180.0,
        rowHeight: 40.0,
        addIcon: Icon(
          Icons.add,
          size: 18,
          color: colorScheme.mutedForeground,
        ),
        handlerIcon: Icon(
          Icons.drag_indicator,
          size: 18,
          color: colorScheme.mutedForeground,
        ),
      ),
    ),
    TableCellBlockKeys.type: TableCellBlockComponentBuilder(
      colorBuilder: (context, node) =>
          node.attributes[TableCellBlockKeys.rowPosition] == 0 &&
              node.attributes[TableCellBlockKeys.colBackgroundColor] == null &&
              node.attributes[TableCellBlockKeys.rowBackgroundColor] == null
          ? colorScheme.muted
          : null,
    ),
  };
}
