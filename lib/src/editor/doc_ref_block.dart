import 'package:appflowy_editor/appflowy_editor.dart' hide Document;
import 'package:flutter/material.dart' hide Theme;
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:provider/provider.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

class DocRefBlockKeys {
  const DocRefBlockKeys._();

  static const String type = 'doc_ref';
  static const String docId = 'doc_id';
}

Node docRefNode(String docId) => Node(
  type: DocRefBlockKeys.type,
  attributes: {DocRefBlockKeys.docId: docId},
);

typedef DocRefResolver = Future<Document?> Function(String docId);

class DocRefBlockComponentBuilder extends BlockComponentBuilder {
  DocRefBlockComponentBuilder({
    super.configuration,
    required this.resolveDoc,
    this.onOpenDocument,
  });

  final DocRefResolver resolveDoc;
  final void Function(String docId)? onOpenDocument;

  @override
  BlockComponentWidget build(BlockComponentContext blockComponentContext) {
    final node = blockComponentContext.node;
    return DocRefBlockComponentWidget(
      key: node.key,
      node: node,
      configuration: configuration,
      resolveDoc: resolveDoc,
      onOpenDocument: onOpenDocument,
      showActions: showActions(node),
      actionBuilder: (context, state) =>
          actionBuilder(blockComponentContext, state),
      actionTrailingBuilder: (context, state) =>
          actionTrailingBuilder(blockComponentContext, state),
    );
  }

  @override
  BlockComponentValidate get validate =>
      (node) => node.children.isEmpty;
}

class DocRefBlockComponentWidget extends BlockComponentStatefulWidget {
  const DocRefBlockComponentWidget({
    super.key,
    required super.node,
    super.showActions,
    super.actionBuilder,
    super.actionTrailingBuilder,
    super.configuration = const BlockComponentConfiguration(),
    required this.resolveDoc,
    this.onOpenDocument,
  });

  final DocRefResolver resolveDoc;
  final void Function(String docId)? onOpenDocument;

  @override
  State<DocRefBlockComponentWidget> createState() =>
      _DocRefBlockComponentWidgetState();
}

class _DocRefBlockComponentWidgetState extends State<DocRefBlockComponentWidget>
    with SelectableMixin, BlockComponentConfigurable {
  @override
  BlockComponentConfiguration get configuration => widget.configuration;

  @override
  Node get node => widget.node;

  final GlobalKey _cardKey = GlobalKey();

  RenderBox? get _renderBox => context.findRenderObject() as RenderBox?;

  String? get _docId => node.attributes[DocRefBlockKeys.docId] as String?;

  @override
  Widget build(BuildContext context) {
    final docId = _docId;
    Widget child = _buildCard(context, docId);
    child = Padding(key: _cardKey, padding: padding, child: child);

    final editorState = context.read<EditorState>();
    child = BlockSelectionContainer(
      node: node,
      delegate: this,
      listenable: editorState.selectionNotifier,
      remoteSelection: editorState.remoteSelections,
      blockColor: editorState.editorStyle.selectionColor,
      cursorColor: editorState.editorStyle.cursorColor,
      selectionColor: editorState.editorStyle.selectionColor,
      supportTypes: const [
        BlockSelectionType.block,
        BlockSelectionType.cursor,
        BlockSelectionType.selection,
      ],
      child: child,
    );

    if (widget.showActions && widget.actionBuilder != null) {
      child = BlockComponentActionWrapper(
        node: node,
        actionBuilder: widget.actionBuilder!,
        actionTrailingBuilder: widget.actionTrailingBuilder,
        child: child,
      );
    }
    return child;
  }

  Widget _buildCard(BuildContext context, String? docId) {
    final theme = Theme.of(context);
    final resolver = widget.resolveDoc;
    return FutureBuilder<Document?>(
      future: docId == null ? Future.value() : resolver(docId),
      builder: (context, snapshot) {
        final l10n = AppLocalizations.of(context);
        final doc = snapshot.data;
        final deleted = docId == null || doc == null || doc.isDelete;
        final emoji = doc?.emoji;
        final rawTitle = doc?.title;
        final title = deleted
            ? (rawTitle ?? l10n.documentDeleted)
            : (rawTitle == null || rawTitle.isEmpty ? l10n.untitled : rawTitle);
        final opacity = deleted ? 0.55 : 1.0;

        return Opacity(
          opacity: opacity,
          child: Clickable(
            onPressed: (deleted || widget.onOpenDocument == null)
                ? null
                : () => widget.onOpenDocument!(docId),
            enableFeedback: false,
            decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
              if (states.contains(WidgetState.hovered) && !deleted) {
                return BoxDecoration(
                  color: theme.colorScheme.accent.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(theme.radiusSm),
                  border: Border.all(
                    color: theme.colorScheme.border.withValues(alpha: 0.9),
                  ),
                );
              }
              return BoxDecoration(
                borderRadius: BorderRadius.circular(theme.radiusSm),
                border: Border.all(
                  color: deleted
                      ? theme.colorScheme.border.withValues(alpha: 0.5)
                      : theme.colorScheme.border,
                ),
              );
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  if (emoji != null && emoji.isNotEmpty)
                    Text(emoji, style: const TextStyle(fontSize: 14))
                  else
                    Icon(
                      LucideIcons.file_text,
                      size: 14,
                      color: deleted
                          ? theme.colorScheme.mutedForeground
                          : theme.colorScheme.foreground,
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: deleted
                            ? theme.colorScheme.mutedForeground
                            : theme.colorScheme.foreground,
                        decoration: deleted ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                  if (deleted) ...[
                    const SizedBox(width: 6),
                    Text(
                      l10n.deleted,
                      style: TextStyle(
                        fontSize: 11,
                        color: theme.colorScheme.mutedForeground,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Position start() => Position(path: widget.node.path, offset: 0);

  @override
  Position end() => Position(path: widget.node.path, offset: 1);

  @override
  Position getPositionInOffset(Offset start) => end();

  @override
  bool get shouldCursorBlink => false;

  @override
  CursorStyle get cursorStyle => CursorStyle.cover;

  @override
  Rect getBlockRect({bool shiftWithBaseOffset = false}) {
    final rects = getRectsInSelection(Selection.invalid());
    if (rects.isNotEmpty) return rects.first;
    final box = context.findRenderObject();
    if (box is RenderBox) return Offset.zero & box.size;
    return Rect.zero;
  }

  @override
  Rect? getCursorRectInPosition(
    Position position, {
    bool shiftWithBaseOffset = false,
  }) {
    if (_renderBox == null) {
      return null;
    }
    return getRectsInSelection(
      Selection.collapsed(position),
      shiftWithBaseOffset: shiftWithBaseOffset,
    ).firstOrNull;
  }

  @override
  List<Rect> getRectsInSelection(
    Selection selection, {
    bool shiftWithBaseOffset = false,
  }) {
    if (_renderBox == null) {
      return [];
    }
    final parentBox = context.findRenderObject();
    final cardBox = _cardKey.currentContext?.findRenderObject();
    if (parentBox is RenderBox && cardBox is RenderBox) {
      return [
        (shiftWithBaseOffset
                ? cardBox.localToGlobal(Offset.zero, ancestor: parentBox)
                : Offset.zero) &
            cardBox.size,
      ];
    }
    return [Offset.zero & _renderBox!.size];
  }

  @override
  Selection getSelectionInRange(Offset start, Offset end) =>
      Selection.single(path: widget.node.path, startOffset: 0, endOffset: 1);

  @override
  Offset localToGlobal(Offset offset, {bool shiftWithBaseOffset = false}) =>
      _renderBox!.localToGlobal(offset);

  @override
  TextDirection textDirection() {
    return Directionality.maybeOf(context) ?? TextDirection.ltr;
  }
}
