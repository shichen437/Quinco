import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import '../widgets/document_filter_panel.dart';
import '../widgets/tag_colors.dart';
import 'document_list_page.dart';
import 'tag_list_view.dart';

class DocumentsPage extends StatefulWidget {
  const DocumentsPage({
    super.key,
    required this.wid,
    required this.onOpenDocument,
    this.loadDocuments,
    this.loadTagDocuments,
    this.loadTags,
    this.updateTag,
    this.deleteTag,
    this.initialSelectedTag,
    this.initialFilter,
    this.onSelectTag,
  });

  final int? wid;

  final ValueChanged<Document> onOpenDocument;

  final Future<DocumentPage> Function(int wid, int offset, int limit)?
  loadDocuments;

  final Future<List<Document>> Function(int tagId)? loadTagDocuments;

  final Future<List<Tag>> Function(int? wid)? loadTags;
  final Future<void> Function(Tag tag, String name, String color)? updateTag;
  final Future<void> Function(Tag tag)? deleteTag;

  final Tag? initialSelectedTag;

  final DocumentFilterDraft? initialFilter;

  final ValueChanged<Tag>? onSelectTag;

  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage> {
  int _tabIndex = 0;

  late DocumentFilterDraft _draft;
  int _filterRevision = 0;
  bool _filterExpanded = false;
  int _filterResetToken = 0;

  @override
  void initState() {
    super.initState();
    _selectedTag = widget.initialSelectedTag;
    _draft = widget.initialFilter ?? DocumentFilterDraft();
    _filterExpanded = _draft.isActive;
  }

  Tag? _selectedTag;

  List<Document>? _tagDocsCache;
  int? _tagDocsCacheTagId;

  @override
  void didUpdateWidget(covariant DocumentsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wid != widget.wid ||
        oldWidget.initialSelectedTag?.id != widget.initialSelectedTag?.id) {
      setState(() {
        _clearSelectedTag();
        _selectedTag = widget.initialSelectedTag;
      });
    }
  }

  void _clearSelectedTag() {
    _selectedTag = null;
    _tagDocsCache = null;
    _tagDocsCacheTagId = null;
  }

  void _openAllTags() {
    setState(() {
      _clearSelectedTag();
      _tabIndex = 1;
    });
  }

  void _openTag(Tag tag) {
    widget.onSelectTag?.call(tag);
    setState(() {
      _clearSelectedTag();
      _selectedTag = tag;
      _tabIndex = 0;
    });
  }

  Future<List<Document>> _defaultLoadTagDocuments(int tagId) =>
      Repositories.frb.tag.documents(tagId);

  Future<List<Document>> _fetchTagDocuments(Tag tag) async {
    final cached = _tagDocsCache;
    if (_tagDocsCacheTagId == tag.id && cached != null) return cached;
    final docs = await (widget.loadTagDocuments ?? _defaultLoadTagDocuments)(
      tag.id,
    );
    _tagDocsCache = docs;
    _tagDocsCacheTagId = tag.id;
    return docs;
  }

  Future<DocumentPage> _defaultLoadDocuments(int wid, int offset, int limit) =>
      Repositories.frb.document.listPage(
        wid: wid,
        offset: offset,
        limit: limit,
      );

  void _applyDraft(DocumentFilterDraft draft) {
    setState(() {
      _draft = draft;
      _filterRevision += 1;
    });
  }

  Future<DocumentPage> _loadDocuments(int wid, int offset, int limit) async {
    final tag = _selectedTag;
    if (!_draft.isActive) {
      if (tag == null) {
        return (widget.loadDocuments ?? _defaultLoadDocuments)(
          wid,
          offset,
          limit,
        );
      }
      final docs = await _fetchTagDocuments(tag);
      final total = docs.length;
      final start = offset.clamp(0, total).toInt();
      final end = (start + limit).clamp(0, total).toInt();
      return DocumentPage(items: docs.sublist(start, end), total: total);
    }
    final filter = _draft.toFilter(tagId: _draft.tag?.id ?? tag?.id);
    return Repositories.frb.document.filterPage(
      wid: wid,
      filter: filter,
      offset: offset,
      limit: limit,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(
            children: [
              Tabs(
                index: _tabIndex,
                onChanged: (index) => setState(() {
                  _tabIndex = index;
                  _clearSelectedTag();
                }),
                children: [
                  TabItem(child: Text(l10n.documents)),
                  TabItem(child: Text(l10n.tags)),
                ],
              ),
            ],
          ),
        ),
        _buildBreadcrumb(),
        if (_tabIndex == 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 4, 32, 4),
            child: DocumentFilterPanel(
              wid: widget.wid,
              loadTags: widget.loadTags,
              initialValue: _draft,
              refreshKey: widget.wid,
              expanded: _filterExpanded,
              resetToken: _filterResetToken,
              onChanged: _applyDraft,
            ),
          ),
        Expanded(
          child: IndexedStack(
            index: _tabIndex,
            children: [
              DocumentListPage(
                key: ValueKey('documents-list:${_selectedTag?.id ?? "all"}'),
                title: l10n.allDocuments,
                wid: widget.wid,
                showHeader: false,
                emptyText: _draft.isActive
                    ? l10n.noMatchDocuments
                    : (_selectedTag == null ? null : l10n.noDocumentsInTag),
                reloadToken: _filterRevision,
                loadPage: _loadDocuments,
                onOpen: widget.onOpenDocument,
                onToggleFavorite: (document) =>
                    Repositories.frb.document.setFavorite(
                      id: document.id,
                      favorite: !document.isFavorite,
                    ),
                onMoveToTrash: (document) =>
                    Repositories.frb.document.moveToTrash(document.id),
              ),
              TagListView(
                key: const ValueKey('tags-list'),
                wid: widget.wid,
                loadTags: widget.loadTags,
                updateTag: widget.updateTag,
                deleteTag: widget.deleteTag,
                onSelectTag: _openTag,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBreadcrumb() {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final tag = _selectedTag;
    final separator = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Icon(
        LucideIcons.chevron_right,
        size: 12,
        color: theme.colorScheme.mutedForeground,
      ),
    );
    final List<Widget> crumbs;
    if (tag != null) {
      crumbs = [
        _BreadcrumbLink(label: l10n.allTags, onTap: _openAllTags),
        separator,
        _BreadcrumbCurrent(label: tag.name, colorHex: tag.color),
      ];
    } else if (_tabIndex == 1) {
      crumbs = [_BreadcrumbCurrent(label: l10n.allTags)];
    } else {
      crumbs = [_BreadcrumbCurrent(label: l10n.allDocuments)];
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 8, 16, 4),
      child: Row(
        children: [
          ...crumbs,
          if (_tabIndex == 0) ...[
            const SizedBox(width: 4),
            _FilterToggle(
              expanded: _filterExpanded,
              onTap: () =>
                  setState(() => _filterExpanded = !_filterExpanded),
            ),
            if (_filterExpanded) ...[
              const SizedBox(width: 4),
              Button.ghost(
                onPressed:
                    _draft.isActive ? () => setState(() => _filterResetToken += 1) : null,
                style: const ButtonStyle.ghost(size: ButtonSize.small),
                child: Text(l10n.filterReset),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _FilterToggle extends StatelessWidget {
  const _FilterToggle({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Clickable(
      onPressed: onTap,
      enableFeedback: false,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: theme.colorScheme.accent,
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        return null;
      }),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              expanded
                  ? LucideIcons.chevron_down
                  : LucideIcons.chevron_right,
              size: 12,
              color: theme.colorScheme.mutedForeground,
            ),
            const SizedBox(width: 4),
            Text(
              l10n.filter,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.mutedForeground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BreadcrumbLink extends StatelessWidget {
  const _BreadcrumbLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      onPressed: onTap,
      enableFeedback: false,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: theme.colorScheme.accent,
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }
        return null;
      }),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.mutedForeground,
          ),
        ),
      ),
    );
  }
}

class _BreadcrumbCurrent extends StatelessWidget {
  const _BreadcrumbCurrent({required this.label, this.colorHex});

  final String label;
  final String? colorHex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hex = colorHex;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hex != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: parseHexColor(hex) ?? theme.colorScheme.mutedForeground,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: theme.colorScheme.foreground,
            ),
          ),
        ],
      ),
    );
  }
}
