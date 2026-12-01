import 'package:appflowy_editor/appflowy_editor.dart';

List<ToolbarItem> get toolbarItems => [
  paragraphItem,
  ...headingItems,
  ...markdownFormatItems,
  quoteItem,
  bulletedListItem,
  numberedListItem,
  linkItem,
  ...colorToolbarItems,
  ...textDirectionItems,
  ...alignmentItems,
];

List<ToolbarItem> get colorToolbarItems => [
  buildTextColorItem(),
  buildHighlightColorItem(),
];
