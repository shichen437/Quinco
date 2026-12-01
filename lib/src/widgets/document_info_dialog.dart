import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Row, Stack;

import 'tag_colors.dart';

void showDocumentInfoDialog(
  BuildContext context, {
  required Document document,
  Future<List<Tag>> Function(String docId)? loadTags,
}) {
  showOverlay<void>(
    context,
    const DialogConfiguration(),
    builder: (context) => DocumentInfoDialog(
      document: document,
      loadTags: loadTags,
    ),
  );
}

class DocumentInfoDialog extends StatefulWidget {
  const DocumentInfoDialog({
    super.key,
    required this.document,
    this.loadTags,
  });

  final Document document;

  final Future<List<Tag>> Function(String docId)? loadTags;

  @override
  State<DocumentInfoDialog> createState() => _DocumentInfoDialogState();
}

class _DocumentInfoDialogState extends State<DocumentInfoDialog> {
  late Future<List<Tag>> _tags;

  @override
  void initState() {
    super.initState();
    _reloadTags();
  }

  @override
  void didUpdateWidget(covariant DocumentInfoDialog oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document.id != widget.document.id) {
      _reloadTags();
    }
  }

  void _reloadTags() {
    setState(() {
      _tags = (widget.loadTags ?? Repositories.frb.document.tags)(
        widget.document.id,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final document = widget.document;
    final title =
        (document.title?.isEmpty ?? true) ? l10n.untitled : document.title!;
    return Container(
      width: 360,
      clipBehavior: Clip.antiAlias,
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
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _CloseButton(onPressed: () => closeOverlay(context)),
              ],
            ),
            const SizedBox(height: 16),
            _MetaRow(label: l10n.tags, child: _buildTags(context)),
            _MetaRow(
              label: l10n.createdAt,
              child: _metaText(context, document.createdAt.isEmpty ? '—' : document.createdAt),
            ),
            _MetaRow(
              label: l10n.updatedAt,
              child: _metaText(
                context,
                (document.updatedAt == null || document.updatedAt!.isEmpty)
                    ? '—'
                    : document.updatedAt!,
              ),
            ),
          ],
        ),
      ),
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
          children: [for (final tag in tags) _TagBadge(tag: tag)],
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
      padding: const EdgeInsets.only(bottom: 12),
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

class _TagBadge extends StatelessWidget {
  const _TagBadge({required this.tag});

  final Tag tag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = parseHexColor(tag.color) ?? theme.colorScheme.primary;
    return Container(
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
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(tag.name, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      onPressed: onPressed,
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
        width: 26,
        height: 26,
        child: Center(
          child: Icon(
            LucideIcons.x,
            size: 15,
            color: theme.colorScheme.mutedForeground,
          ),
        ),
      ),
    );
  }
}
