import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/extensions/document_extensions.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import '../widgets/confirm_dialog.dart';
import '../widgets/document_row.dart';
import '../widgets/error_toast.dart';

class DocumentListPage extends StatefulWidget {
  const DocumentListPage({
    super.key,
    required this.title,
    required this.wid,
    required this.loadPage,
    this.emptyText,
    this.onOpen,
    this.showDeletedAt = false,
    this.showFavorite = true,
    this.onToggleFavorite,
    this.onRestore,
    this.onDeleteForever,
    this.onMoveToTrash,
    this.onEmptyTrash,
    this.showHeader = true,
    this.reloadToken,
  });

  final String title;

  final bool showHeader;

  final int? wid;

  final Object? reloadToken;

  final Future<DocumentPage> Function(int wid, int offset, int limit) loadPage;

  final String? emptyText;

  final ValueChanged<Document>? onOpen;

  final bool showDeletedAt;

  final bool showFavorite;

  final Future<void> Function(Document document)? onToggleFavorite;

  final Future<void> Function(Document document)? onRestore;

  final Future<void> Function(Document document)? onDeleteForever;

  final Future<void> Function(Document document)? onMoveToTrash;

  final Future<void> Function()? onEmptyTrash;

  @override
  State<DocumentListPage> createState() => _DocumentListPageState();
}

class _DocumentListPageState extends State<DocumentListPage> {
  static const int _pageSize = 50;

  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  int _page = 0;
  DocumentPage? _data;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant DocumentListPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wid != widget.wid ||
        oldWidget.reloadToken != widget.reloadToken) {
      _page = 0;
      _load();
    }
  }

  int get _total => _data?.total ?? 0;

  int get _pageCount => _total == 0 ? 1 : (_total / _pageSize).ceil();

  Future<void> _load() async {
    final wid = widget.wid;
    if (wid == null) {
      setState(() {
        _data = null;
        _loading = false;
        _error = _l10n.errorNoWorkspace;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.loadPage(wid, _page * _pageSize, _pageSize);
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _l10n.loadFailed(describeError(e, _l10n));
        _loading = false;
      });
    }
  }

  void _replaceItem(Document updated) {
    final data = _data;
    if (data == null) return;
    setState(() {
      _data = DocumentPage(
        items:
            data.items.map((d) => d.id == updated.id ? updated : d).toList(),
        total: data.total,
      );
    });
  }

  Future<void> _toggleFavorite(Document document) async {
    final action = widget.onToggleFavorite;
    if (action == null) return;
    try {
      await action(document);
    } catch (e) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      showErrorToast(context, l10n.favoriteFailed(describeError(e, l10n)));
      return;
    }
    _replaceItem(document.copyWith(isFavorite: !document.isFavorite));
  }

  Future<void> _confirmMoveToTrash(Document document) async {
    final action = widget.onMoveToTrash;
    if (action == null) return;
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.moveToTrash,
      message: l10n.moveToTrashMessage(_documentName(document, l10n)),
      confirmLabel: l10n.moveToTrash,
      destructive: true,
      onConfirm: () => action(document),
    );
    if (ok) await _loadClamped();
  }

  Future<void> _confirmRestore(Document document) async {
    final action = widget.onRestore;
    if (action == null) return;
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.restore,
      message: l10n.restoreMessage(_documentName(document, l10n)),
      confirmLabel: l10n.restore,
      onConfirm: () => action(document),
    );
    if (ok) await _load();
  }

  Future<void> _confirmDeleteForever(Document document) async {
    final action = widget.onDeleteForever;
    if (action == null) return;
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.deleteForever,
      message: l10n.deleteForeverMessage(_documentName(document, l10n)),
      confirmLabel: l10n.deleteForever,
      destructive: true,
      onConfirm: () => action(document),
    );
    if (ok) await _loadClamped();
  }

  Future<void> _confirmEmptyTrash() async {
    final action = widget.onEmptyTrash;
    if (action == null) return;
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.emptyTrash,
      message: l10n.emptyTrashMessage(),
      confirmLabel: l10n.clearAction,
      destructive: true,
      onConfirm: action,
    );
    if (!ok || !mounted) return;
    setState(() => _page = 0);
    await _load();
  }

  String _documentName(Document document, AppLocalizations l10n) {
    final title = document.title;
    return (title == null || title.isEmpty) ? l10n.untitled : title;
  }

  Future<void> _loadClamped() async {
    final wid = widget.wid;
    if (wid == null) {
      await _load();
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var data = await widget.loadPage(wid, _page * _pageSize, _pageSize);
      if (!mounted) return;
      var page = _page;
      if (data.items.isEmpty && data.total > 0) {
        final lastPage = (data.total - 1) ~/ _pageSize;
        if (lastPage != page) {
          page = lastPage;
          data = await widget.loadPage(wid, page * _pageSize, _pageSize);
        }
      }
      if (!mounted) return;
      setState(() {
        _page = page;
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _l10n.loadFailed(describeError(e, _l10n));
        _loading = false;
      });
    }
  }

  void _goToPage(int page) {
    final clamped = page.clamp(0, _pageCount - 1);
    if (clamped == _page) return;
    setState(() => _page = clamped);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(theme, l10n),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: widget.showHeader ? 0 : 12),
            child: _buildBody(theme, l10n),
          ),
        ),
        _buildFooter(theme, l10n),
      ],
    );
  }

  Widget _buildHeader(ThemeData theme, AppLocalizations l10n) {
    if (!widget.showHeader) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Text(
                widget.title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              if (_total > 0) ...[
                const SizedBox(width: 8),
                Text(
                  l10n.totalCount(_total),
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.mutedForeground,
                  ),
                ),
              ],
            ],
          ),
          if (widget.onEmptyTrash != null && _total > 0)
            Button.destructive(
              onPressed: _confirmEmptyTrash,
              style: const ButtonStyle.destructive(size: ButtonSize.small),
              leading: const Icon(LucideIcons.trash, size: 15),
              child: Text(l10n.emptyTrash),
            ),
        ],
      ),
    );
  }

  Widget _buildBody(ThemeData theme, AppLocalizations l10n) {
    if (_loading && _data == null) {
      return Center(
        child: Text(
          l10n.loading,
          style: TextStyle(
            fontSize: 13,
            color: theme.colorScheme.mutedForeground,
          ),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Text(
          _error!,
          style: TextStyle(fontSize: 13, color: theme.colorScheme.destructive),
        ),
      );
    }
    final items = _data?.items ?? const <Document>[];
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              widget.showDeletedAt ? LucideIcons.trash : LucideIcons.file_text,
              size: 36,
              color: theme.colorScheme.mutedForeground.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 8),
            Text(
              widget.emptyText ?? l10n.noDocuments,
              style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.mutedForeground,
              ),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 4),
      itemCount: items.length,
      itemBuilder: (context, index) => DocumentRow(
        document: items[index],
        showDeletedAt: widget.showDeletedAt,
        showFavorite: widget.showFavorite,
        onOpen: widget.onOpen,
        onToggleFavorite:
            widget.onToggleFavorite == null ? null : _toggleFavorite,
        onRestore: widget.onRestore == null ? null : _confirmRestore,
        onDeleteForever:
            widget.onDeleteForever == null ? null : _confirmDeleteForever,
        onMoveToTrash: widget.onMoveToTrash == null ? null : _confirmMoveToTrash,
      ),
    );
  }

  Widget _buildFooter(ThemeData theme, AppLocalizations l10n) {
    if (_total <= _pageSize) return const SizedBox.shrink();
    final pageCount = _pageCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            l10n.pageIndicator(_page + 1, pageCount),
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.mutedForeground,
            ),
          ),
          const SizedBox(width: 8),
          Button.ghost(
            onPressed: _page > 0 ? () => _goToPage(_page - 1) : null,
            style: const ButtonStyle.ghost(size: ButtonSize.small),
            child: const Icon(LucideIcons.chevron_left, size: 15),
          ),
          const SizedBox(width: 4),
          Button.ghost(
            onPressed: _page < pageCount - 1
                ? () => _goToPage(_page + 1)
                : null,
            style: const ButtonStyle.ghost(size: ButtonSize.small),
            child: const Icon(LucideIcons.chevron_right, size: 15),
          ),
        ],
      ),
    );
  }
}
