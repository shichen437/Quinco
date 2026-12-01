import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/utils/formatters.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import 'document_info_dialog.dart';

class DocumentRow extends StatefulWidget {
  const DocumentRow({
    super.key,
    required this.document,
    required this.showDeletedAt,
    required this.showFavorite,
    this.onOpen,
    this.onToggleFavorite,
    this.onRestore,
    this.onDeleteForever,
    this.onMoveToTrash,
  });

  final Document document;
  final bool showDeletedAt;

  final bool showFavorite;
  final ValueChanged<Document>? onOpen;

  final ValueChanged<Document>? onToggleFavorite;

  final ValueChanged<Document>? onRestore;

  final ValueChanged<Document>? onDeleteForever;

  final ValueChanged<Document>? onMoveToTrash;

  @override
  State<DocumentRow> createState() => _DocumentRowState();
}

class _DocumentRowState extends State<DocumentRow> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final document = widget.document;
    final emoji = document.emoji;
    final title =
        (document.title?.isEmpty ?? true) ? l10n.untitled : document.title!;
    final time = formatRelativeTime(
      widget.showDeletedAt
          ? (document.deletedAt ?? '')
          : (document.updatedAt ?? document.createdAt),
      l10n,
    );
    final onOpen = widget.onOpen;
    final onToggleFavorite = widget.onToggleFavorite;
    final onRestore = widget.onRestore;
    final onDeleteForever = widget.onDeleteForever;
    final onMoveToTrash = widget.onMoveToTrash;
    return MouseRegion(
      cursor: onOpen != null
          ? SystemMouseCursors.click
          : MouseCursor.defer,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen == null ? null : () => onOpen(document),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: _hovering && onOpen != null
                ? theme.colorScheme.accent.withValues(alpha: 0.55)
                : null,
            borderRadius: BorderRadius.circular(theme.radiusSm),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: emoji != null && emoji.isNotEmpty
                    ? Text(emoji, style: const TextStyle(fontSize: 15))
                    : Icon(
                        LucideIcons.file_text,
                        size: 15,
                        color: theme.colorScheme.mutedForeground,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (time.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  time,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.mutedForeground,
                  ),
                ),
              ],
              if (widget.showFavorite) ...[
                const SizedBox(width: 4),
                _RowActionIcon(
                  tooltip: document.isFavorite
                      ? l10n.unfavorite
                      : l10n.favorite,
                  onPressed:
                      onToggleFavorite == null ? null : () => onToggleFavorite(document),
                  content: document.isFavorite
                      ? Icon(
                          LucideIcons.star,
                          size: 14,
                          color: theme.colorScheme.destructive,
                        )
                      : Icon(
                          LucideIcons.star,
                          size: 14,
                          color: theme.colorScheme.mutedForeground,
                        ),
                ),
              ],
              if (document.isLock) ...[
                const SizedBox(width: 8),
                Icon(
                  LucideIcons.lock,
                  size: 13,
                  color: theme.colorScheme.mutedForeground,
                ),
              ],
              if (onRestore != null) ...[
                const SizedBox(width: 4),
                _RowActionIcon(
                  content: Icon(
                    LucideIcons.rotate_ccw,
                    size: _RowActionIcon.iconSize,
                    color: theme.colorScheme.mutedForeground,
                  ),
                  tooltip: l10n.restore,
                  onPressed: () => onRestore(document),
                ),
              ],
              if (onDeleteForever != null) ...[
                const SizedBox(width: 4),
                _RowActionIcon(
                  content: Icon(
                    LucideIcons.trash,
                    size: _RowActionIcon.iconSize,
                    color: theme.colorScheme.destructive,
                  ),
                  tooltip: l10n.deleteForever,
                  destructive: true,
                  onPressed: () => onDeleteForever(document),
                ),
              ],
              if (onMoveToTrash != null) ...[
                const SizedBox(width: 4),
                _RowActionIcon(
                  content: Icon(
                    LucideIcons.ellipsis,
                    size: _RowActionIcon.iconSize,
                    color: theme.colorScheme.mutedForeground,
                  ),
                  tooltip: l10n.moreActions,
                  onPressed: () =>
                      _openMoreMenu(context, onMoveToTrash, document),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openMoreMenu(
    BuildContext anchorContext,
    ValueChanged<Document> onMoveToTrash,
    Document document,
  ) {
    showOverlay<void>(
      anchorContext,
      PopoverConfiguration(
        anchor: ContextAnchor(anchorContext),
        alignment: Alignment.topRight,
        anchorAlignment: Alignment.bottomRight,
        offset: const Offset(0, 2),
        barrierDismissable: true,
      ),
      adaptive: false,
      builder: (context) => _DocumentRowMoreMenu(
        onViewInfo: () {
          closeOverlay(context);
          showDocumentInfoDialog(anchorContext, document: document);
        },
        onMoveToTrash: () {
          closeOverlay(context);
          onMoveToTrash(document);
        },
      ),
    );
  }
}

class _DocumentRowMoreMenu extends StatelessWidget {
  const _DocumentRowMoreMenu({
    required this.onViewInfo,
    required this.onMoveToTrash,
  });

  final VoidCallback onViewInfo;

  final VoidCallback onMoveToTrash;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      width: 150,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.popover,
        borderRadius: BorderRadius.circular(theme.radiusMd),
        border: Border.all(color: theme.colorScheme.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MenuItem(
            icon: LucideIcons.info,
            label: l10n.viewInfo,
            onPressed: onViewInfo,
          ),
          _MenuItem(
            icon: LucideIcons.trash,
            label: l10n.moveToTrash,
            destructive: true,
            onPressed: onMoveToTrash,
          ),
        ],
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.label,
    this.onPressed,
    this.destructive = false,
  });

  static const double _iconSize = 14;

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final iconColor = destructive
        ? theme.colorScheme.destructive
        : theme.colorScheme.mutedForeground;
    final labelColor = destructive ? theme.colorScheme.destructive : null;
    return Clickable(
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: _iconSize, color: iconColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: labelColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RowActionIcon extends StatelessWidget {
  const _RowActionIcon({
    required this.content,
    required this.tooltip,
    required this.onPressed,
    this.destructive = false,
  });

  static const double _size = 24;
  static const double iconSize = 14;

  final Widget content;
  final String tooltip;
  final VoidCallback? onPressed;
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
