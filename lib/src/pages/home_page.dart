import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/extensions/document_extensions.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/models/nav_destination.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:quinco/src/services/app_logger.dart';
import 'package:quinco/src/services/app_shortcuts.dart';
import 'package:quinco/src/state/app_controller.dart';
import 'package:quinco/src/state/navigation_history.dart';
import 'package:quinco/src/state/settings_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import '../services/navigation_store.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/document_filter_panel.dart';
import '../widgets/document_history_panel.dart';
import '../widgets/error_toast.dart';
import '../widgets/search_panel.dart';
import '../widgets/settings_dialog.dart';
import '../widgets/sidebar.dart';
import '../widgets/top_bar.dart';
import '../widgets/workspace_theme.dart';
import 'document_editor_page.dart';
import 'document_list_page.dart';
import 'documents_page.dart';
import 'graph_page.dart';
import 'journals_page.dart';
import 'workbench_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.settings,
    this.controller,
    this.loadTags,
    this.loadDocument,
    this.navigationStore,
  });

  final SettingsController settings;

  final AppController? controller;

  final Future<List<Tag>> Function(int? wid)? loadTags;

  final Future<Document> Function(String id)? loadDocument;

  final NavigationStore? navigationStore;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  late final AppController _controller = widget.controller ?? AppController();

  bool _ownsController = false;

  late final NavigationStore _navigationStore =
      widget.navigationStore ?? const NavigationStore();

  final NavigationHistory _history = NavigationHistory();

  bool _sidebarExpanded = true;

  NavDestination _destination = NavDestination.home;

  Document? _editorDocument;

  int _editorReloadToken = 0;

  String? _createError;

  Tag? _selectedSidebarTag;

  DocumentFilterDraft? _documentsFilter;
  int _documentsToken = 0;

  int? _lastWorkspaceId;

  final ValueNotifier<int> _searchCloseSignal = ValueNotifier<int>(0);

  final ValueNotifier<int> _settingsCloseSignal = ValueNotifier<int>(0);

  bool _searchPanelOpen = false;

  bool _settingsPanelOpen = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller.addListener(_onControllerChanged);
    HardwareKeyboard.instance.addHandler(_handleShortcutKey);
    _initialize();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleShortcutKey);
    _controller.removeListener(_onControllerChanged);
    if (_ownsController) _controller.dispose();
    _searchCloseSignal.dispose();
    _settingsCloseSignal.dispose();
    super.dispose();
  }

  bool _handleShortcutKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    final keyboard = HardwareKeyboard.instance;
    if (!keyboard.isMetaPressed || !keyboard.isAltPressed) return false;
    final shortcut = AppShortcut.forLogicalKey(event.logicalKey);
    if (shortcut == null) return false;
    _runShortcut(shortcut);
    return true;
  }

  void _runShortcut(AppShortcut shortcut) {
    switch (shortcut.id) {
      case AppShortcutId.workbench:
        _navigateTo(const NavEntry(destination: NavDestination.home));
      case AppShortcutId.allDocuments:
        _showDocuments(null);
      case AppShortcutId.newDocument:
        _createDocument();
      case AppShortcutId.searchPanel:
        _toggleSearchPanel();
      case AppShortcutId.graph:
        _navigateTo(const NavEntry(destination: NavDestination.graph));
      case AppShortcutId.journals:
        _navigateTo(const NavEntry(destination: NavDestination.journals));
      case AppShortcutId.toggleSidebar:
        setState(() => _sidebarExpanded = !_sidebarExpanded);
      case AppShortcutId.toggleSettings:
        _toggleSettings();
      case AppShortcutId.goBack:
        _goBack();
      case AppShortcutId.goForward:
        _goForward();
    }
  }

  Future<void> _initialize() async {
    await _controller.load();
    if (!mounted) return;
    await _restoreLastPage();
  }

  void _onControllerChanged() {
    final wid = _controller.currentWorkspaceId;
    if (wid == _lastWorkspaceId) return;
    _lastWorkspaceId = wid;
    if (!mounted) return;
    setState(() {
      final doc = _editorDocument;
      if (doc != null && doc.wid != wid) {
        _editorDocument = null;
      }
      _documentsFilter = null;
      _resetHistory();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return Container(
          color: theme.colorScheme.background,
          child: WorkspaceColorBackground(
            colorId: _controller.current?.color,
            brightness: theme.colorScheme.brightness,
            vertical: true,
            child: Column(
              children: [
                TopBar(
                  expanded: _sidebarExpanded,
                  onToggleSidebar: () =>
                      setState(() => _sidebarExpanded = !_sidebarExpanded),
                  workspace: _controller.current,
                  section: _sectionTitle,
                  onWorkspaceTap: _toggleSearchPanel,
                  canGoBack: _history.canGoBack,
                  canGoForward: _history.canGoForward,
                  onGoBack: _goBack,
                  onGoForward: _goForward,
                  editorDocument: _editorDocument,
                  onToggleFavorite: _toggleFavorite,
                  onToggleLock: _toggleLock,
                  onMoveToTrash: _moveEditorDocumentToTrash,
                  onShowHistory: () {
                    final doc = _editorDocument;
                    if (doc != null) _showDocumentHistory(doc);
                  },
                ),
                Expanded(
                  child: Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        width: _sidebarExpanded ? 248 : 0,
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.centerLeft,
                            minWidth: 0,
                            maxWidth: 248,
                            child: SizedBox(
                              width: 248,
                              child: Sidebar(
                                controller: _controller,
                                selected: _destination,
                                onSelect: _onSelect,
                                onOpenFavorite: _openDocument,
                                loadTags: widget.loadTags ?? _loadTags,
                                onSelectTag: _openSidebarTag,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: AnimatedPadding(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          padding: EdgeInsets.only(
                            left: _sidebarExpanded ? 0 : TopBar.contentGap,
                            right: TopBar.contentGap,
                            bottom: TopBar.contentGap,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(theme.radiusXl),
                            child: Container(
                              width: double.infinity,
                              height: double.infinity,
                              color: theme.colorScheme.card,
                              child: _buildContent(theme),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<List<Tag>> _loadTags(int? wid) => Repositories.frb.tag.list(wid: wid);

  Future<Document> _loadDocumentFromRepository(String id) =>
      Repositories.frb.document.get(id);

  /// 开关式搜索面板：已打开时再次触发则关闭。
  void _toggleSearchPanel() {
    if (_searchPanelOpen) {
      _searchCloseSignal.value += 1;
      return;
    }
    _searchPanelOpen = true;
    showSearchPanel(
      context,
      wid: _controller.currentWorkspaceId,
      onCreateDocument: _createDocument,
      onOpenTrash: () =>
          _navigateTo(const NavEntry(destination: NavDestination.trash)),
      onOpenDocument: _openDocument,
      closeToken: _searchCloseSignal,
    ).whenComplete(() => _searchPanelOpen = false);
  }

  /// 开关式设置面板：已打开时再次触发则关闭。
  void _toggleSettings() {
    if (_settingsPanelOpen) {
      _settingsCloseSignal.value += 1;
      return;
    }
    _settingsPanelOpen = true;
    showSettingsDialog(
      context,
      widget.settings,
      app: _controller,
      closeToken: _settingsCloseSignal,
      onRestored: _handleRestored,
    ).whenComplete(() => _settingsPanelOpen = false);
  }

  Future<void> _createDocument() async {
    setState(() => _createError = null);
    try {
      final doc = await Repositories.frb.document.init(
        wid: _controller.currentWorkspaceId,
      );
      if (!mounted) return;
      _navigateTo(
        NavEntry(destination: _destination, documentId: doc.id),
        doc: doc,
      );
    } catch (e) {
      log.error('创建文档', tag: 'HomePage', error: e);
      if (!mounted) return;
      setState(
        () =>
            _createError = _l10n.createDocumentFailed(describeError(e, _l10n)),
      );
    }
  }

  void _onSelect(NavDestination destination) {
    if (destination == NavDestination.create) {
      _createDocument();
      return;
    }
    if (destination == NavDestination.settings) {
      _toggleSettings();
      return;
    }
    if (destination == NavDestination.documents) {
      _showDocuments(null);
      return;
    }
    _navigateTo(NavEntry(destination: destination));
  }

  void _showDocuments(DocumentFilterDraft? filter) {
    setState(() {
      _documentsFilter = filter;
      _documentsToken += 1;
    });
    _navigateTo(const NavEntry(destination: NavDestination.documents));
  }

  void _openSidebarTag(Tag tag) {
    setState(() => _documentsFilter = null);
    _navigateTo(
      NavEntry(destination: NavDestination.documents, tagId: tag.id),
      tag: tag,
    );
  }

  void _openMainTag(TagUsage usage) {
    _openSidebarTag(
      Tag(
        id: usage.id,
        wid: usage.wid,
        name: usage.name,
        color: usage.color,
        createdAt: usage.createdAt,
        updatedAt: usage.updatedAt,
      ),
    );
  }

  Future<void> _openDocument(Document doc) => _openDocumentById(doc.id);

  Future<void> _openDocumentById(String id) => _loadDocument(id).then((latest) {
    if (latest == null || !mounted) return;
    _navigateTo(
      NavEntry(destination: _destination, documentId: latest.id),
      doc: latest,
    );
  });

  Future<Document?> _loadDocument(String id) async {
    try {
      return await (widget.loadDocument ?? _loadDocumentFromRepository)(id);
    } catch (e) {
      log.warn('读取文档 $id', tag: 'HomePage', error: e);
      return null;
    }
  }

  void _onEditorTitleChanged(String title) {
    final doc = _editorDocument;
    if (doc == null) return;
    setState(() {
      _editorDocument = doc.copyWith(title: title.isEmpty ? null : title);
    });
  }

  Future<void> _toggleFavorite() async {
    final doc = _editorDocument;
    if (doc == null) return;
    final target = !doc.isFavorite;
    try {
      await Repositories.frb.document.setFavorite(id: doc.id, favorite: target);
    } catch (e) {
      log.error('收藏文档', tag: 'HomePage', error: e);
      _showActionError(_l10n.favoriteFailed(describeError(e, _l10n)));
      return;
    }
    if (!mounted) return;
    setState(() => _editorDocument = doc.copyWith(isFavorite: target));
  }

  Future<void> _toggleLock() async {
    final doc = _editorDocument;
    if (doc == null) return;
    final target = !doc.isLock;
    try {
      await Repositories.frb.document.setLock(id: doc.id, lock: target);
    } catch (e) {
      log.error('锁定文档', tag: 'HomePage', error: e);
      _showActionError(
        target
            ? _l10n.lockFailed(describeError(e, _l10n))
            : _l10n.unlockFailed(describeError(e, _l10n)),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _editorDocument = doc.copyWith(isLock: target));
  }

  Future<void> _moveEditorDocumentToTrash() async {
    final doc = _editorDocument;
    if (doc == null) return;
    final l10n = AppLocalizations.of(context);
    final title = (doc.title == null || doc.title!.isEmpty)
        ? l10n.untitled
        : doc.title!;
    final ok = await showConfirmDialog(
      context,
      title: l10n.moveToTrash,
      message: l10n.moveToTrashMessage(title),
      confirmLabel: l10n.moveToTrash,
      destructive: true,
      onConfirm: () => Repositories.frb.document.moveToTrash(doc.id),
    );
    if (!ok || !mounted) return;
    _navigateTo(NavEntry(destination: _destination));
  }

  void _showDocumentHistory(Document document) {
    if (!mounted) return;
    showDocumentHistoryPanel(
      context,
      document: document,
      repository: Repositories.frb.document,
      onRestored: () => setState(() => _editorReloadToken += 1),
    );
  }

  void _showActionError(String message) {
    if (!mounted) return;
    showErrorToast(context, message);
  }

  NavEntry get _currentEntry => NavEntry(
    destination: _destination,
    documentId: _editorDocument?.id,
    tagId: _selectedSidebarTag?.id,
  );

  void _navigateTo(NavEntry entry, {Tag? tag, Document? doc}) {
    setState(() {
      if (entry.destination != NavDestination.documents) {
        _documentsFilter = null;
      }
      _destination = entry.destination;
      _editorDocument = doc;
      if (doc == null && entry.destination == NavDestination.documents) {
        _selectedSidebarTag = tag;
      }
      _createError = null;
    });
    _pushEntry(entry);
  }

  void _pushEntry(NavEntry entry) {
    _history.push(entry);
    _persistCurrentPage();
  }

  void _resetHistory() {
    _history.reset(_currentEntry);
    _persistCurrentPage();
  }

  void _goBack() => _goToHistoryIndex(_history.index - 1);

  void _goForward() => _goToHistoryIndex(_history.index + 1);

  Future<void> _goToHistoryIndex(int index) async {
    final target = _history.goTo(index);
    if (target == null) return;
    final baseIndex = index;

    Document? doc;
    final docId = target.documentId;
    if (docId != null) {
      doc = await _loadDocument(docId);
      if (doc == null) return;
    }
    Tag? tag;
    final tagId = target.tagId;
    if (doc == null && tagId != null) {
      tag = await _findTag(tagId);
    }
    if (!mounted || _history.index != baseIndex) return;
    setState(() {
      if (target.destination != NavDestination.documents) {
        _documentsFilter = null;
      }
      _destination = target.destination;
      _editorDocument = doc;
      if (doc == null && target.destination == NavDestination.documents) {
        _selectedSidebarTag = tag;
      }
      _createError = null;
    });
    _persistCurrentPage();
  }

  Future<Tag?> _findTag(int tagId) async {
    try {
      final tags = await (widget.loadTags ?? _loadTags)(
        _controller.currentWorkspaceId,
      );
      for (final tag in tags) {
        if (tag.id == tagId) return tag;
      }
    } catch (e) {
      log.warn('查找标签 $tagId', tag: 'HomePage', error: e);
    }
    return null;
  }

  void _persistCurrentPage() {
    final wid = _controller.currentWorkspaceId;
    if (wid == null) return;
    final entry = _currentEntry;
    if (!_destinationExists(entry.destination)) return;
    _navigationStore.save(
      NavSnapshot(
        workspaceId: wid,
        destination: entry.destination.name,
        documentId: entry.documentId,
        tagId: entry.tagId,
      ),
    );
  }

  bool _destinationExists(NavDestination destination) {
    for (final value in NavDestination.values) {
      if (value == destination) return true;
    }
    return false;
  }

  Future<void> _restoreLastPage() async {
    final snapshot = await _navigationStore.load();
    if (!mounted || snapshot == null) return;
    final destination = _parseDestination(snapshot.destination);
    if (destination == null) return;

    if (snapshot.workspaceId != _controller.currentWorkspaceId) {
      final exists = _controller.workspaces.any(
        (w) => w.id == snapshot.workspaceId,
      );
      if (!exists) return;
      try {
        await _controller.switchTo(snapshot.workspaceId);
      } catch (e) {
        log.error('恢复上次工作空间', tag: 'HomePage', error: e);
        return;
      }
      if (!mounted) return;
    }

    Document? doc;
    final docId = snapshot.documentId;
    if (docId != null) {
      doc = await _loadDocument(docId);
      if (!mounted) return;
    }

    Tag? tag;
    final tagId = snapshot.tagId;
    if (doc == null && tagId != null) {
      tag = await _findTag(tagId);
      if (!mounted) return;
    }

    setState(() {
      _documentsFilter = null;
      _destination = destination;
      _editorDocument = doc;
      if (doc == null && destination == NavDestination.documents) {
        _selectedSidebarTag = tag;
      }
      _createError = null;
      _history.reset(_currentEntry);
    });
    _persistCurrentPage();
  }

  NavDestination? _parseDestination(String name) {
    if (name == 'workbench') return NavDestination.home;
    for (final value in NavDestination.values) {
      if (value.name == name) return value;
    }
    return null;
  }

  void _handleRestored() {
    if (!mounted) return;
    setState(() {
      _documentsFilter = null;
      _destination = NavDestination.home;
      _editorDocument = null;
      _selectedSidebarTag = null;
      _createError = null;
    });
    _history.reset(const NavEntry(destination: NavDestination.home));
  }

  Widget _buildContent(ThemeData theme) {
    final l10n = AppLocalizations.of(context);
    final error = _createError ?? _controller.error;
    if (error != null) {
      return Center(
        child: Text(
          error,
          style: TextStyle(fontSize: 13, color: theme.colorScheme.destructive),
        ),
      );
    }
    final editorDocument = _editorDocument;
    if (editorDocument != null && _destination != NavDestination.journals) {
      return DocumentEditorPage(
        key: ValueKey('editor-${editorDocument.id}-$_editorReloadToken'),
        document: editorDocument,
        onTitleChanged: _onEditorTitleChanged,
        onOpenDocument: _openDocumentById,
      );
    }
    switch (_destination) {
      case NavDestination.home:
        final wid = _controller.currentWorkspaceId;
        if (wid == null) {
          return Center(
            child: Text(
              l10n.errorNoWorkspace,
              style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.mutedForeground,
              ),
            ),
          );
        }
        return WorkbenchPage(
          key: ValueKey('home:$wid'),
          wid: wid,
          onOpenDocument: _openDocument,
          onSelectTag: _openMainTag,
          onShowAllDocuments: () => _showDocuments(null),
          onShowFilteredDocuments: _showDocuments,
          onShowTrash: () =>
              _navigateTo(const NavEntry(destination: NavDestination.trash)),
        );
      case NavDestination.documents:
        final selectedTag = _selectedSidebarTag;
        final effectiveTag =
            selectedTag != null &&
                selectedTag.wid == _controller.currentWorkspaceId
            ? selectedTag
            : null;
        return DocumentsPage(
          key: ValueKey(
            'documents:${effectiveTag?.id ?? "all"}:$_documentsToken',
          ),
          wid: _controller.currentWorkspaceId,
          onOpenDocument: _openDocument,
          initialSelectedTag: effectiveTag,
          initialFilter: _documentsFilter,
          loadTags: widget.loadTags,
        );
      case NavDestination.trash:
        final currentWid = _controller.currentWorkspaceId;
        return DocumentListPage(
          key: const ValueKey('trash'),
          title: l10n.trash,
          wid: _controller.currentWorkspaceId,
          emptyText: l10n.trashEmpty,
          showDeletedAt: true,
          showFavorite: false,
          onRestore: (document) =>
              Repositories.frb.document.restore(document.id),
          onDeleteForever: (document) =>
              Repositories.frb.document.delete(document.id),
          onEmptyTrash: currentWid == null
              ? null
              : () => Repositories.frb.document.emptyTrash(wid: currentWid),
          loadPage: (wid, offset, limit) => Repositories.frb.document.trashPage(
            wid: wid,
            offset: offset,
            limit: limit,
          ),
        );
      case NavDestination.graph:
        return GraphPage(
          wid: _controller.currentWorkspaceId,
          onOpenDocument: _openDocumentById,
          colorId: _controller.current?.color,
        );
      case NavDestination.journals:
        return JournalsPage(
          key: ValueKey('journals:${_controller.currentWorkspaceId}'),
          wid: _controller.currentWorkspaceId,
          editorDocument: _editorDocument,
          onOpenJournal: (journal) => _navigateTo(
            NavEntry(
              destination: NavDestination.journals,
              documentId: journal.id,
            ),
            doc: journal,
          ),
          onCloseEditor: () =>
              _navigateTo(const NavEntry(destination: NavDestination.journals)),
          onTitleChanged: _onEditorTitleChanged,
          onOpenDocument: _openDocumentById,
        );
      case NavDestination.create:
      case NavDestination.settings:
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.file_text,
                size: 40,
                color: theme.colorScheme.mutedForeground.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.notImplemented,
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
            ],
          ),
        );
    }
  }

  String? get _sectionTitle {
    final editorDocument = _editorDocument;
    if (editorDocument != null) {
      final title = editorDocument.title;
      return (title == null || title.isEmpty) ? _l10n.unnamed : title;
    }
    switch (_destination) {
      case NavDestination.home:
        return _l10n.workbench;
      case NavDestination.documents:
        return _l10n.allDocuments;
      case NavDestination.trash:
        return _l10n.trash;
      case NavDestination.graph:
        return _l10n.graph;
      case NavDestination.journals:
        return _l10n.journals;
      case NavDestination.create:
      case NavDestination.settings:
        return null;
    }
  }
}
