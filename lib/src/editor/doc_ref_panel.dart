import 'dart:async';

import 'package:appflowy_editor/appflowy_editor.dart' hide Document;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/editor/editor_overlay_panel.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Divider, Expanded, Flexible, LucideIcons, Row;

const int kDocRefMaxResults = 8;

const double _kResultRowHeight = 40;
const double _kLoadMoreRowHeight = 36;
const double _kNewRowHeight = 40;
const double _kDividerHeight = 1;

double estimateDocRefPanelHeight({
  required int resultCount,
  bool hasLoadMore = false,
}) {
  final rows = resultCount.clamp(0, kDocRefMaxResults);
  var height = (rows == 0 ? 1 : rows) * _kResultRowHeight;
  if (hasLoadMore) height += _kLoadMoreRowHeight;
  return height + _kDividerHeight + _kNewRowHeight;
}

class DocRefTrigger {
  const DocRefTrigger({required this.nodeId, required this.startOffset});

  final String nodeId;

  final int startOffset;
}

CharacterShortcutEvent createDocRefShortcut({
  required Future<void> Function(EditorState editorState, DocRefTrigger trigger)
  onTrigger,
}) {
  return CharacterShortcutEvent(
    key: 'quinco.docRef',
    character: '[',
    handler: (editorState) async {
      final selection = editorState.selection;
      if (selection == null || !selection.isCollapsed) {
        return false;
      }
      final node = editorState.getNodeAtPath(selection.start.path);
      if (node == null || !_supportNodeTypes.contains(node.type)) {
        return false;
      }
      final delta = node.delta;
      if (delta == null) {
        return false;
      }
      final offset = selection.start.offset;
      final text = delta.toPlainText();
      if (offset < 1 || offset > text.length) {
        return false;
      }
      if (text.substring(offset - 1, offset) != '[') {
        return false;
      }

      final transaction = editorState.transaction;
      transaction.insertText(node, offset, '[');
      transaction.afterSelection = Selection.collapsed(
        Position(path: selection.start.path, offset: offset + 1),
      );
      await editorState.apply(transaction);
      await onTrigger(
        editorState,
        DocRefTrigger(nodeId: node.id, startOffset: offset - 1),
      );
      return true;
    },
  );
}

const Set<String> _supportNodeTypes = {
  ParagraphBlockKeys.type,
  HeadingBlockKeys.type,
  TodoListBlockKeys.type,
  BulletedListBlockKeys.type,
  NumberedListBlockKeys.type,
  QuoteBlockKeys.type,
};

EditorOverlayPanelHandle? showDocRefPanel({
  required BuildContext context,
  required EditorState editorState,
  required DocRefTrigger trigger,
  required List<Document> docs,
  required String currentDocId,
  Future<List<Document>> Function()? onLoadMore,
  required Future<void> Function(String docId) onInsert,
  required Future<void> Function(String? title) onCreate,
}) {
  final rects = editorState.service.selectionService.selectionRects;
  final editorBox = editorState.renderBox;
  if (rects.isEmpty || editorBox == null) {
    return null;
  }

  final rect = rects.first;
  final topLeft = rect.topLeft;
  const panelWidth = 300.0;
  const panelMaxHeight = 420.0;
  final resultCount = docs.where((doc) => doc.id != currentDocId).length;

  final origin = editorBox.localToGlobal(Offset.zero);
  return showEditorOverlayPanel(
    context: context,
    position: Offset(topLeft.dx, topLeft.dy + rect.height + 6),
    anchorTopY: topLeft.dy,
    width: panelWidth,
    maxHeight: panelMaxHeight,
    height: estimateDocRefPanelHeight(
      resultCount: resultCount,
      hasLoadMore: onLoadMore != null,
    ),
    bounds: origin & editorBox.size,
    panelBuilder: (close) => DocRefPanel(
      editorState: editorState,
      trigger: trigger,
      docs: docs,
      currentDocId: currentDocId,
      onLoadMore: onLoadMore,
      onInsert: (docId) async {
        await onInsert(docId);
        close();
      },
      onCreate: (title) async {
        await onCreate(title);
        close();
      },
      onClose: close,
    ),
  );
}

class DocRefPanel extends StatefulWidget {
  const DocRefPanel({
    super.key,
    required this.editorState,
    required this.trigger,
    required this.docs,
    required this.currentDocId,
    this.onLoadMore,
    required this.onInsert,
    required this.onCreate,
    required this.onClose,
  });

  final EditorState editorState;
  final DocRefTrigger trigger;
  final List<Document> docs;
  final String currentDocId;

  final Future<List<Document>> Function()? onLoadMore;
  final Future<void> Function(String docId) onInsert;
  final Future<void> Function(String? title) onCreate;
  final VoidCallback onClose;

  @override
  State<DocRefPanel> createState() => _DocRefPanelState();
}

class _DocRefPanelState extends EditorPanelState<DocRefPanel> {
  @override
  VoidCallback? get onClosePanel => widget.onClose;

  @override
  EditorState? get panelEditorState => widget.editorState;

  late final StreamSubscription<EditorTransactionValue> _subscription;

  late List<Document> _docs;

  String _query = '';
  int _selectedIndex = 0;
  bool _creating = false;
  bool _loadingMore = false;
  bool _exhausted = false;

  @override
  void initState() {
    super.initState();
    _docs = List.of(widget.docs);
    _query = _queryFromEditor();
    _subscription = widget.editorState.transactionStream.listen((event) {
      if (event.$1 == TransactionTime.after) {
        _refreshQuery();
      }
    });
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  String _queryFromEditor() {
    final editorState = widget.editorState;
    final selection = editorState.selection;
    if (selection == null || !selection.isCollapsed) return '';
    final node = editorState.getNodeAtPath(selection.start.path);
    if (node == null || node.id != widget.trigger.nodeId) return '';
    final text = node.delta?.toPlainText() ?? '';
    final start = widget.trigger.startOffset + 2;
    if (text.length < start) return '';
    return text.substring(start);
  }

  void _refreshQuery() {
    final editorState = widget.editorState;
    final selection = editorState.selection;
    if (selection == null || !selection.isCollapsed) {
      widget.onClose();
      return;
    }
    final node = editorState.getNodeAtPath(selection.start.path);
    final text = node == null ? '' : (node.delta?.toPlainText() ?? '');
    final start = widget.trigger.startOffset + 2;
    final prefix = widget.trigger.startOffset;
    if (node == null ||
        node.id != widget.trigger.nodeId ||
        text.length < start ||
        text.substring(prefix, start) != '[[') {
      widget.onClose();
      return;
    }
    final query = text.substring(start);
    if (query != _query && mounted) {
      setState(() => _query = query);
    }
  }

  List<Document> get _results {
    final query = _query.trim().toLowerCase();
    return _docs
        .where((doc) => doc.id != widget.currentDocId)
        .where(
          (doc) =>
              query.isEmpty || (doc.title ?? '').toLowerCase().contains(query),
        )
        .take(kDocRefMaxResults)
        .toList();
  }

  Future<void> _loadMore() async {
    final loader = widget.onLoadMore;
    if (loader == null || _loadingMore || _exhausted) return;
    setState(() => _loadingMore = true);
    final more = await loader();
    if (!mounted) return;
    setState(() {
      _docs.addAll(more);
      _loadingMore = false;
      _exhausted = more.isEmpty;
    });
  }

  int get _itemCount => _results.length + 1;

  void _moveSelection(int delta) {
    setState(() {
      _selectedIndex = (_selectedIndex + delta) % _itemCount;
    });
  }

  @override
  bool handlePanelKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return false;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      _moveSelection(1);
      return true;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _moveSelection(-1);
      return true;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _confirm();
      return true;
    }
    return super.handlePanelKey(event);
  }

  Future<void> _confirm() async {
    final results = _results;
    if (_selectedIndex < results.length) {
      await widget.onInsert(results[_selectedIndex].id);
    } else {
      await _create();
    }
  }

  Future<void> _create() async {
    if (_creating) return;
    final title = _query.trim();
    setState(() => _creating = true);
    try {
      await widget.onCreate(title.isEmpty ? null : title);
    } finally {
      if (mounted) {
        setState(() => _creating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final results = _results;
    final newDocSelected = _selectedIndex == results.length;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.popover,
        borderRadius: BorderRadius.circular(theme.radiusLg),
        border: Border.all(color: theme.colorScheme.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 40,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(
              maxHeight: kDocRefMaxResults * _kResultRowHeight,
            ),
            child: results.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      _query.trim().isEmpty
                          ? l10n.noDocuments
                          : l10n.noMatchDocuments,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.mutedForeground,
                      ),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: results.length,
                    itemBuilder: (context, index) => _DocRefResultRow(
                      document: results[index],
                      selected: _selectedIndex == index,
                      onTap: () => widget.onInsert(results[index].id),
                    ),
                  ),
          ),
          if (widget.onLoadMore != null && !_exhausted)
            _DocRefLoadMoreRow(loading: _loadingMore, onTap: _loadMore),
          Container(height: 1, color: theme.colorScheme.border),
          _DocRefNewRow(
            title: _query.trim(),
            selected: newDocSelected,
            creating: _creating,
            onTap: _create,
          ),
        ],
      ),
    );
  }
}

class _DocRefResultRow extends StatefulWidget {
  const _DocRefResultRow({
    required this.document,
    required this.selected,
    required this.onTap,
  });

  final Document document;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_DocRefResultRow> createState() => _DocRefResultRowState();
}

class _DocRefResultRowState extends State<_DocRefResultRow> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final document = widget.document;
    final title = (document.title == null || document.title!.isEmpty)
        ? l10n.untitled
        : document.title!;
    final highlighted = widget.selected || _hovering;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: _kResultRowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: highlighted
                ? theme.colorScheme.accent.withValues(alpha: 0.55)
                : null,
          ),
          child: Row(
            children: [
              Icon(
                LucideIcons.file,
                size: 14,
                color: theme.colorScheme.mutedForeground,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocRefNewRow extends StatefulWidget {
  const _DocRefNewRow({
    required this.title,
    required this.selected,
    required this.creating,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final bool creating;
  final VoidCallback onTap;

  @override
  State<_DocRefNewRow> createState() => _DocRefNewRowState();
}

class _DocRefNewRowState extends State<_DocRefNewRow> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final highlighted = widget.selected || _hovering;
    final label = widget.title.isEmpty
        ? l10n.newDocument
        : l10n.createDocumentWith(widget.title);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: _kResultRowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: highlighted
                ? theme.colorScheme.accent.withValues(alpha: 0.55)
                : null,
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(theme.radiusLg),
              bottomRight: Radius.circular(theme.radiusLg),
            ),
          ),
          child: Row(
            children: [
              Icon(
                LucideIcons.plus,
                size: 14,
                color: theme.colorScheme.mutedForeground,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    widget.creating ? l10n.creating : label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.colorScheme.mutedForeground,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocRefLoadMoreRow extends StatefulWidget {
  const _DocRefLoadMoreRow({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback onTap;

  @override
  State<_DocRefLoadMoreRow> createState() => _DocRefLoadMoreRowState();
}

class _DocRefLoadMoreRowState extends State<_DocRefLoadMoreRow> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.loading ? null : widget.onTap,
        child: Container(
          height: _kLoadMoreRowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: _hovering
                ? theme.colorScheme.accent.withValues(alpha: 0.55)
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                LucideIcons.chevrons_down,
                size: 14,
                color: theme.colorScheme.mutedForeground,
              ),
              const SizedBox(width: 6),
              Text(
                widget.loading ? l10n.loading : l10n.loadMore,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
