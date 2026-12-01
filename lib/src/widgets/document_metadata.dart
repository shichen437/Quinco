import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/document_repository.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import 'document_tag_panel.dart';
import 'error_toast.dart';
import 'tag_colors.dart';

class DocumentMetadataSection extends StatefulWidget {
  const DocumentMetadataSection({
    super.key,
    required this.document,
    this.wid,
    this.repository,
    this.loadTags,
    this.loadDocumentTags,
    this.addTag,
    this.removeTag,
    this.readOnly = false,
  });

  final Document document;

  final int? wid;

  final DocumentRepository? repository;

  final bool readOnly;

  final Future<List<Tag>> Function(int? wid)? loadTags;

  final Future<List<Tag>> Function(String docId)? loadDocumentTags;

  final Future<Tag> Function(String docId, String name)? addTag;

  final Future<void> Function(String docId, int tagId)? removeTag;

  @override
  State<DocumentMetadataSection> createState() =>
      _DocumentMetadataSectionState();
}

class _DocumentMetadataSectionState extends State<DocumentMetadataSection> {
  final GlobalKey _addButtonKey = GlobalKey();

  Future<List<Tag>>? _tags;

  bool _removing = false;

  @override
  void initState() {
    super.initState();
    _reloadTags();
  }

  @override
  void didUpdateWidget(covariant DocumentMetadataSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document.id != widget.document.id) {
      _reloadTags();
    }
  }

  void _reloadTags() {
    final future =
        (widget.loadDocumentTags ?? (String id) => Repositories.frb.document.tags(id))(
          widget.document.id,
        );
    setState(() {
      _tags = future;
    });
  }

  void _openTagPanel() {
    final anchor = _addButtonKey.currentContext;
    if (anchor == null) return;
    showDocumentTagPanel(
      anchor,
      docId: widget.document.id,
      wid: widget.wid,
      loadTags: widget.loadTags,
      loadDocumentTags: widget.loadDocumentTags,
      addTag: widget.addTag,
      onChanged: _reloadTags,
    );
  }

  Future<void> _removeTag(Tag tag) async {
    if (_removing) return;
    setState(() => _removing = true);
    try {
      await (widget.removeTag ??
              (String id, int tagId) => Repositories.frb.document.removeTag(
                id: id,
                tagId: tagId,
              ))(
            widget.document.id,
            tag.id,
          );
      if (!mounted) return;
      _reloadTags();
    } catch (e) {
      if (!mounted) return;
      setState(() => _removing = false);
      final l10n = AppLocalizations.of(context);
      _showError(l10n.removeTagFailed(describeError(e, l10n)));
    }
  }

  void _showError(String message) {
    showErrorToast(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final document = widget.document;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _MetaRow(
          label: l10n.tags,
          child: Row(
            children: [
              if (!widget.readOnly)
                _AddTagButton(key: _addButtonKey, onPressed: _openTagPanel),
              if (!widget.readOnly) const SizedBox(width: 2),
              Expanded(child: _buildTags(context)),
            ],
          ),
        ),
        _MetaRow(
          label: l10n.createdAt,
          child: _metaText(context, document.createdAt),
        ),
        _MetaRow(
          label: l10n.updatedAt,
          child: _metaText(context, document.updatedAt ?? '—'),
        ),
      ],
    );
  }

  Widget _buildTags(BuildContext context) {
    return FutureBuilder<List<Tag>>(
      future: _tags,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _metaText(
            context,
            AppLocalizations.of(context).loadErrorShort,
            destructive: true,
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return _metaText(
            context,
            AppLocalizations.of(context).loading,
          );
        }
        final tags = snapshot.data ?? const <Tag>[];
        if (tags.isEmpty) {
          return _metaText(context, AppLocalizations.of(context).noTags);
        }
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final tag in tags)
              _TagBadge(
                tag: tag,
                enabled: !_removing && !widget.readOnly,
                onRemove: () => _removeTag(tag),
              ),
          ],
        );
      },
    );
  }

  Widget _metaText(
    BuildContext context,
    String text, {
    bool destructive = false,
  }) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        color: destructive
            ? theme.colorScheme.destructive
            : theme.colorScheme.mutedForeground,
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.mutedForeground,
                ),
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _AddTagButton extends StatelessWidget {
  const _AddTagButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  static const double _size = 24;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      onPressed: onPressed,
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
      child: SizedBox(
        width: _size,
        height: _size,
        child: Center(
          child: Icon(
            LucideIcons.plus,
            size: 15,
            color: theme.colorScheme.mutedForeground,
          ),
        ),
      ),
    );
  }
}

class _TagBadge extends StatefulWidget {
  const _TagBadge({required this.tag, required this.onRemove, this.enabled = true});

  final Tag tag;
  final VoidCallback onRemove;
  final bool enabled;

  @override
  State<_TagBadge> createState() => _TagBadgeState();
}

class _TagBadgeState extends State<_TagBadge> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = parseHexColor(widget.tag.color) ?? theme.colorScheme.primary;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: theme.colorScheme.accent.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(theme.radiusXl),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(widget.tag.name, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
          Positioned(
            top: -6,
            right: -6,
            child: AnimatedOpacity(
              opacity: _hovered ? 1 : 0,
              duration: const Duration(milliseconds: 90),
              child: _RemoveBadge(
                onRemove:
                    widget.enabled && _hovered ? widget.onRemove : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RemoveBadge extends StatelessWidget {
  const _RemoveBadge({required this.onRemove});

  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onRemove = this.onRemove;
    return Clickable(
      onPressed: onRemove,
      enableFeedback: false,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (states.contains(WidgetState.hovered) && onRemove != null) {
          return BoxDecoration(
            color: theme.colorScheme.destructive,
            shape: BoxShape.circle,
          );
        }
        return BoxDecoration(
          color: theme.colorScheme.primary,
          shape: BoxShape.circle,
        );
      }),
      child: const SizedBox(
        width: 14,
        height: 14,
        child: Center(
          child: Icon(LucideIcons.x, size: 9, color: Color(0xFFFFFFFF)),
        ),
      ),
    );
  }
}

