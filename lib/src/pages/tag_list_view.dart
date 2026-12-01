import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, LucideIcons, Positioned, Row, Stack;

import '../widgets/confirm_dialog.dart';
import '../widgets/tag_colors.dart';
import '../widgets/tag_edit_dialog.dart';

class TagListView extends StatefulWidget {
  const TagListView({
    super.key,
    required this.wid,
    this.loadTags,
    this.updateTag,
    this.deleteTag,
    this.onSelectTag,
  });

  final int? wid;

  final Future<List<Tag>> Function(int? wid)? loadTags;

  final Future<void> Function(Tag tag, String name, String color)? updateTag;

  final Future<void> Function(Tag tag)? deleteTag;

  final ValueChanged<Tag>? onSelectTag;

  @override
  State<TagListView> createState() => _TagListViewState();
}

class _TagListViewState extends State<TagListView> {
  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  List<Tag>? _tags;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TagListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.wid != widget.wid) {
      _load();
    }
  }

  Future<void> _load() async {
    final wid = widget.wid;
    if (wid == null) {
      setState(() {
        _tags = null;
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
      final tags = await (widget.loadTags ??
          (int? wid) => Repositories.frb.tag.list(wid: wid))(wid);
      if (!mounted) return;
      setState(() {
        _tags = tags;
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

  void _openEditDialog(Tag tag) {
    showEditTagDialog(
      context,
      tag: tag,
      onSubmit: (name, color) =>
          (widget.updateTag ?? _defaultUpdate)(tag, name, color),
      onUpdated: _load,
    );
  }

  Future<void> _defaultUpdate(Tag tag, String name, String color) =>
      Repositories.frb.tag.update(id: tag.id, name: name, color: color);

  Future<void> _confirmDelete(Tag tag) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showConfirmDialog(
      context,
      title: l10n.deleteTag,
      message: l10n.deleteTagMessage(tag.name),
      confirmLabel: l10n.delete,
      destructive: true,
      onConfirm: () => (widget.deleteTag ?? _defaultDelete)(tag),
    );
    if (!ok || !mounted) return;
    await _load();
  }

  Future<void> _defaultDelete(Tag tag) =>
      Repositories.frb.tag.delete(tag.id);

  @override
  Widget build(BuildContext context) {
    return _buildBody(
      Theme.of(context),
      AppLocalizations.of(context),
    );
  }

  Widget _buildBody(ThemeData theme, AppLocalizations l10n) {
    if (_loading && _tags == null) {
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
    final tags = _tags ?? const <Tag>[];
    if (tags.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.hash,
              size: 36,
              color: theme.colorScheme.mutedForeground.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.noTags,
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
      itemCount: tags.length,
      itemBuilder: (context, index) => _TagRow(
        tag: tags[index],
        onEdit: () => _openEditDialog(tags[index]),
        onDelete: () => _confirmDelete(tags[index]),
        onSelect: widget.onSelectTag == null
            ? null
            : () => widget.onSelectTag!(tags[index]),
      ),
    );
  }
}

class _TagRow extends StatelessWidget {
  const _TagRow({
    required this.tag,
    required this.onEdit,
    required this.onDelete,
    this.onSelect,
  });

  final Tag tag;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final onSelect = this.onSelect;
    return MouseRegion(
      cursor: onSelect != null ? SystemMouseCursors.click : MouseCursor.defer,
      child: Clickable(
        onPressed: onSelect,
        enableFeedback: false,
        decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
          if (states.contains(WidgetState.hovered) && onSelect != null) {
            return BoxDecoration(
              color: theme.colorScheme.accent.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(theme.radiusSm),
            );
          }
          return null;
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      parseHexColor(tag.color) ??
                      theme.colorScheme.mutedForeground,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tag.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              _TagActionIcon(
                tooltip: l10n.editTag,
                onPressed: onEdit,
                content: Icon(
                  LucideIcons.pencil,
                  size: 14,
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
              const SizedBox(width: 4),
              _TagActionIcon(
                tooltip: l10n.deleteTag,
                destructive: true,
                onPressed: onDelete,
                content: Icon(
                  LucideIcons.trash,
                  size: 14,
                  color: theme.colorScheme.destructive,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TagActionIcon extends StatelessWidget {
  const _TagActionIcon({
    required this.content,
    required this.tooltip,
    required this.onPressed,
    this.destructive = false,
  });

  static const double _size = 24;

  final Widget content;
  final String tooltip;
  final VoidCallback onPressed;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const tooltipColor = Color(0xFFFFFFFF);
    return Tooltip(
      waitDuration: const Duration(seconds: 2),
      tooltip: (context) => TooltipContainer(
        child: Text(
          tooltip,
          style: const TextStyle(fontSize: 12, color: tooltipColor),
        ),
      ),
      child: Clickable(
        onPressed: onPressed,
        decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
          if (states.contains(WidgetState.hovered)) {
            return BoxDecoration(
              color: destructive
                  ? theme.colorScheme.destructive.withValues(alpha: 0.08)
                  : theme.colorScheme.accent,
              borderRadius: BorderRadius.circular(theme.radiusSm),
            );
          }
          return null;
        }),
        child: SizedBox(
          width: _size,
          height: _size,
          child: Center(child: content),
        ),
      ),
    );
  }
}
