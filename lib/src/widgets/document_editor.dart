import 'dart:async';

import 'package:appflowy_editor/appflowy_editor.dart' hide Document;
import 'package:flutter/material.dart' as material;
import 'package:quinco/src/editor/code_block.dart';
import 'package:quinco/src/editor/doc_ref_block.dart';
import 'package:quinco/src/editor/doc_ref_panel.dart';
import 'package:quinco/src/editor/document_codec.dart';
import 'package:quinco/src/editor/document_commands.dart';
import 'package:quinco/src/editor/editor_overlay_panel.dart';
import 'package:quinco/src/editor/math_block.dart';
import 'package:quinco/src/editor/slash_menu_panel.dart';
import 'package:quinco/src/editor/table_builders.dart';
import 'package:quinco/src/editor/toolbar_items.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/document_repository.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/services/app_logger.dart';
import 'package:quinco/src/services/image_store.dart';
import 'package:quinco/src/widgets/block_handles.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

class DocumentEditor extends StatefulWidget {
  const DocumentEditor({
    super.key,
    required this.docId,
    this.onOpenDocument,
    this.repository,
    this.readOnly = false,
    this.contentOverride,
  });

  final String docId;

  final void Function(String docId)? onOpenDocument;

  final DocumentRepository? repository;

  final String? contentOverride;

  final bool readOnly;

  @override
  State<DocumentEditor> createState() => _DocumentEditorState();
}

class _DocumentEditorState extends State<DocumentEditor> {
  late final DocumentRepository _repository =
      widget.repository ?? Repositories.frb.document;

  EditorState? _editorState;
  EditorScrollController? _scrollController;
  Timer? _saveTimer;

  final FocusNode _focusNode = FocusNode();

  final ValueNotifier<Path?> _hoveredBlockPath = ValueNotifier(null);

  String _savedJson = '';

  bool _loading = true;
  Object? _loadError;

  static const int _kDocPageSize = 50;

  List<Document> _allDocs = const [];
  final Map<String, Document> _docsById = {};

  int _docsOffset = 0;
  bool _hasMoreDocs = false;

  final Map<String, Document?> _docCache = {};

  EditorOverlayPanelHandle? _docRefPanelEntry;

  DocRefTrigger? _docRefTrigger;

  @override
  void initState() {
    super.initState();
    _loadDocs();
    _loadContent();
  }

  @override
  void didUpdateWidget(covariant DocumentEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.docId != widget.docId) {
      _flushSave(oldWidget.docId);
      _disposeEditor();
      _loading = true;
      _loadError = null;
      _loadContent();
    }
  }

  @override
  void dispose() {
    _flushSave(widget.docId);
    _docRefPanelEntry?.close();
    _docRefPanelEntry = null;
    _disposeEditor();
    _focusNode.dispose();
    _hoveredBlockPath.dispose();
    super.dispose();
  }

  Future<void> _loadDocs() async {
    try {
      final docs = await _repository.search(limit: _kDocPageSize);
      if (!mounted) return;
      setState(() {
        _allDocs = docs;
        _docsOffset = docs.length;
        _hasMoreDocs = docs.length >= _kDocPageSize;
        _docsById
          ..clear()
          ..addEntries(docs.map((doc) => MapEntry(doc.id, doc)));
      });
    } catch (e) {
      log.warn('加载文档列表失败', tag: 'DocumentEditor', error: e);
    }
  }

  Future<List<Document>> _loadMoreDocs() async {
    try {
      final more = await _repository.search(
        limit: _kDocPageSize,
        offset: _docsOffset,
      );
      final fresh = more
          .where((doc) => !_docsById.containsKey(doc.id))
          .toList(growable: false);
      if (!mounted) return fresh;
      setState(() {
        _allDocs = [..._allDocs, ...fresh];
        _docsOffset += fresh.length;
        _hasMoreDocs = more.length >= _kDocPageSize;
        _docsById.addEntries(fresh.map((doc) => MapEntry(doc.id, doc)));
      });
      return fresh;
    } catch (e) {
      log.warn('加载更多文档失败', tag: 'DocumentEditor', error: e);
      return const [];
    }
  }

  Future<Document?> _resolveDoc(String id) async {
    final cached = _docsById[id];
    if (cached != null) {
      return cached;
    }
    if (_docCache.containsKey(id)) {
      return _docCache[id];
    }
    Document? doc;
    try {
      doc = await _repository.get(id);
    } catch (e) {
      log.warn('读取文档失败', tag: 'DocumentEditor', error: e);
      doc = null;
    }
    _docCache[id] = doc;
    return doc;
  }

  Future<void> _openDocRefPanel(
    EditorState editorState,
    DocRefTrigger trigger,
  ) async {
    if (!mounted) return;
    if (_docRefPanelEntry?.mounted ?? false) return;
    _docRefTrigger = trigger;
    final entry = showDocRefPanel(
      context: context,
      editorState: editorState,
      trigger: trigger,
      docs: _allDocs,
      currentDocId: widget.docId,
      onLoadMore: _hasMoreDocs ? _loadMoreDocs : null,
      onInsert: (docId) => _insertDocRef(editorState, docId),
      onCreate: (title) => _createDocAndInsert(editorState, title),
    );
    _docRefPanelEntry = entry;
  }

  Future<void> _deleteDocRefTrigger(EditorState editorState) async {
    final trigger = _docRefTrigger;
    if (trigger == null) return;
    final selection = editorState.selection;
    if (selection == null || !selection.isCollapsed) return;
    final node = editorState.getNodeAtPath(selection.start.path);
    if (node == null || node.id != trigger.nodeId) return;
    final delta = node.delta;
    if (delta == null) return;
    final text = delta.toPlainText();
    final start = trigger.startOffset;
    final end = selection.start.offset;
    if (start < 0 || start + 2 > text.length) return;
    if (end < start + 2 || end > text.length) return;
    final transaction = editorState.transaction;
    transaction.deleteText(node, start, end - start);
    transaction.afterSelection = Selection.collapsed(
      Position(path: node.path, offset: start),
    );
    await editorState.apply(transaction);
  }

  Future<void> _insertDocRef(EditorState editorState, String docId) async {
    await _deleteDocRefTrigger(editorState);
    final selection = editorState.selection;
    if (selection == null) return;
    final node = editorState.getNodeAtPath(selection.start.path);
    if (node == null) return;

    final isEmptyParagraph =
        node.type == ParagraphBlockKeys.type && (node.delta?.isEmpty ?? false);
    final transaction = editorState.transaction;
    if (isEmptyParagraph) {
      transaction
        ..insertNode(node.path, docRefNode(docId))
        ..insertNode(node.path, paragraphNode())
        ..deleteNode(node);
      transaction.afterSelection = Selection.collapsed(
        Position(path: node.path.next),
      );
    } else {
      final insertedPath = selection.start.path.next;
      transaction
        ..insertNode(insertedPath, docRefNode(docId))
        ..insertNode(insertedPath, paragraphNode());
      transaction.afterSelection = Selection.collapsed(
        Position(path: insertedPath.next),
      );
    }
    await editorState.apply(transaction);
  }

  Future<void> _createDocAndInsert(
    EditorState editorState,
    String? title,
  ) async {
    try {
      final doc = await _repository.init(title: title);
      await _insertDocRef(editorState, doc.id);
      await _loadDocs();
    } catch (e) {
      log.error('新建并插入文档失败', tag: 'DocumentEditor', error: e);
    }
  }

  Future<void> _loadContent() async {
    final docId = widget.docId;
    String? json;
    final override = widget.contentOverride;
    if (override != null) {
      json = override;
    } else {
      try {
        final content = await _repository.content(docId);
        json = content.content;
      } catch (error) {
        if (mounted) {
          setState(() {
            _loadError = error;
            _loading = false;
          });
        }
        return;
      }
    }
    if (!mounted) return;

    final editorState = EditorState(document: parseDocument(json));
    editorState.logConfiguration
      ..handler = _ignoreLog
      ..level = AppFlowyEditorLogLevel.off;
    editorState.transactionStream.listen((event) {
      if (event.$1 == TransactionTime.after) {
        _scheduleSave(editorState, docId);
      }
    });

    _editorState = editorState;
    _scrollController = EditorScrollController(
      editorState: editorState,
      shrinkWrap: false,
    );
    _savedJson = (json == null || json.isEmpty) ? '' : json;
    _loading = false;
    setState(() {});
  }

  void _disposeEditor() {
    _saveTimer?.cancel();
    _saveTimer = null;
    _scrollController?.dispose();
    _scrollController = null;
    _editorState?.dispose();
    _editorState = null;
  }

  void _flushSave(String docId) {
    _saveTimer?.cancel();
    _saveTimer = null;
    final editorState = _editorState;
    if (editorState == null) return;
    final json = encodeDocument(editorState.document);
    if (json == _savedJson) return;
    unawaited(
      _repository
          .setContent(
            id: docId,
            content: json,
            plainText: documentPlainText(editorState.document),
          )
          .then((_) {
            _savedJson = json;
            _loadDocs();
          })
          .catchError((Object e, StackTrace st) {
            log.error(
              '保存文档内容失败',
              tag: 'DocumentEditor',
              error: e,
              stackTrace: st,
            );
          }),
    );
  }

  void _scheduleSave(EditorState editorState, String docId) {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), () async {
      final json = encodeDocument(editorState.document);
      if (json == _savedJson) return;
      try {
        await _repository.setContent(
          id: docId,
          content: json,
          plainText: documentPlainText(editorState.document),
        );
        _savedJson = json;
        _loadDocs();
      } catch (e, st) {
        log.error(
          '保存文档内容失败',
          tag: 'DocumentEditor',
          error: e,
          stackTrace: st,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_loadError != null) {
      return _hint(l10n.contentLoadFailed());
    }
    if (_loading) {
      return _hint(l10n.loadingContent);
    }
    final editorState = _editorState;
    final scrollController = _scrollController;
    if (editorState == null || scrollController == null) {
      return _hint(l10n.loadingContent);
    }

    final editor = AppFlowyEditor(
      editorState: editorState,
      editorScrollController: scrollController,
      editorStyle: _buildEditorStyle(context),
      editable: !widget.readOnly,
      blockComponentBuilders: {
        ...standardBlockComponentBuilderMap,
        ...buildTableComponentBuilders(Theme.of(context).colorScheme),
        DocRefBlockKeys.type: DocRefBlockComponentBuilder(
          resolveDoc: _resolveDoc,
          onOpenDocument: widget.onOpenDocument,
        ),
        CodeBlockKeys.type: CodeBlockComponentBuilder(),
        MathBlockKeys.type: MathBlockComponentBuilder(),
      },
      characterShortcutEvents: _characterShortcutEvents(context),
      commandShortcutEvents: [
        buildSelectBlockOrAllCommand(() => _hoveredBlockPath.value),
        deleteBlockCommand,
        ...codeBlockCommandShortcutEvents(),
        ...standardCommandShortcutEvents,
      ],
      focusNode: _focusNode,
      blockWrapper: _buildBlockWrapper,
    );

    if (widget.readOnly) {
      return editor;
    }
    final theme = Theme.of(context);
    return FloatingToolbar(
      items: toolbarItems,
      editorState: editorState,
      editorScrollController: scrollController,
      textDirection: Directionality.of(context),
      style: FloatingToolbarStyle(
        backgroundColor: theme.colorScheme.popover,
        toolbarIconColor: theme.colorScheme.foreground,
        toolbarActiveColor: theme.colorScheme.accent.withValues(alpha: 0.55),
      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: editor,
    );
  }

  Widget _hint(String text) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          color: theme.colorScheme.mutedForeground.withValues(alpha: 0.6),
        ),
      ),
    );
  }

  Widget _buildBlockWrapper(
    BuildContext context, {
    required Node node,
    required Widget child,
  }) {
    return BlockHandles(
      node: node,
      editorState: _editorState!,
      focusNode: _focusNode,
      readOnly: widget.readOnly,
      onHoverChanged: (hovered) {
        if (hovered) {
          _hoveredBlockPath.value = node.path;
        } else if (_hoveredBlockPath.value?.equals(node.path) ?? false) {
          _hoveredBlockPath.value = null;
        }
      },
      child: child,
    );
  }

  EditorStyle _buildEditorStyle(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return EditorStyle.desktop(
      padding: const EdgeInsets.symmetric(vertical: 4),
      cursorColor: colorScheme.primary,
      selectionColor: colorScheme.primary.withValues(alpha: 0.25),
      textStyleConfiguration: TextStyleConfiguration(
        text: TextStyle(
          fontSize: 15,
          height: 1.6,
          color: colorScheme.foreground,
        ),
        bold: const TextStyle(fontWeight: FontWeight.w600),
        href: TextStyle(
          color: colorScheme.primary,
          decoration: TextDecoration.underline,
        ),
        code: TextStyle(
          color: colorScheme.primary,
          backgroundColor: colorScheme.accent,
        ),
      ),
    );
  }

  List<SelectionMenuItem> _slashMenuItems() {
    final items = <SelectionMenuItem>[];
    for (final item in standardSelectionMenuItems) {
      if (item.name == AppFlowyEditorL10n.current.image) {
        items.add(_imageMenuItem(item));
      } else {
        items.add(item);
      }
      if (item.name == AppFlowyEditorL10n.current.quote) {
        items.add(codeBlockMenuItem());
        items.add(mathBlockMenuItem());
      }
    }
    return items;
  }

  SelectionMenuItem _imageMenuItem(SelectionMenuItem original) {
    return SelectionMenuItem(
      getName: () => AppFlowyEditorL10n.current.image,
      icon: original.icon,
      keywords: original.keywords,
      handler: (editorState, menuService, context) {
        showImageMenu(
          material.Overlay.of(context, rootOverlay: true),
          editorState,
          menuService,
          onInsertImage: (src) async {
            final store = ImageStore.instance;
            final stored = store == null ? src : await store.store(src);
            await editorState.insertImageNode(stored);
          },
        );
      },
    );
  }

  List<CharacterShortcutEvent> _characterShortcutEvents(BuildContext context) {
    final isDark =
        material.Theme.of(context).brightness == material.Brightness.dark;
    return [
      ...codeBlockCharacterShortcutEvents(),
      createSlashMenuShortcut(
        buildGroups: () => defaultSlashMenuGroups(_slashMenuItems()),
        style: isDark ? SelectionMenuStyle.dark : SelectionMenuStyle.light,
      ),
      ...standardCharacterShortcutEvents.where(
        (event) => event.character != '/',
      ),
      createDocRefShortcut(onTrigger: _openDocRefPanel),
    ];
  }
}

void _ignoreLog(String message) {}
