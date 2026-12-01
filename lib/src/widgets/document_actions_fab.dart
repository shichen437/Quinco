import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Row;

class DocumentActionsFab extends StatelessWidget {
  const DocumentActionsFab({
    super.key,
    required this.document,
    required this.onToggleFavorite,
    required this.onToggleLock,
    required this.onMoveToTrash,
    required this.onShowHistory,
  });

  final Document document;

  final VoidCallback onToggleFavorite;

  final VoidCallback onToggleLock;

  final VoidCallback onMoveToTrash;

  final VoidCallback onShowHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: theme.colorScheme.card,
        borderRadius: BorderRadius.circular(theme.radiusMd),
        border: Border.all(color: theme.colorScheme.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2E000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _FabIcon(
            icon: LucideIcons.star,
            tooltip:
                document.isFavorite ? l10n.unfavorite : l10n.favorite,
            active: document.isFavorite,
            activeColor: theme.colorScheme.destructive,
            onPressed: onToggleFavorite,
          ),
          _FabIcon(
            icon: document.isLock ? LucideIcons.lock : LucideIcons.lock_open,
            tooltip: document.isLock ? l10n.unlock : l10n.lock,
            active: document.isLock,
            onPressed: onToggleLock,
          ),
          _FabIcon(
            icon: LucideIcons.ellipsis,
            tooltip: l10n.moreActions,
            onPressed: () => _openMoreMenu(context),
          ),
        ],
      ),
    );
  }

  void _openMoreMenu(BuildContext anchorContext) {
    showOverlay<void>(
      anchorContext,
      PopoverConfiguration(
        anchor: ContextAnchor(anchorContext),
        alignment: Alignment.topRight,
        anchorAlignment: Alignment.topLeft,
        offset: const Offset(-6, 0),
        barrierDismissable: true,
      ),
      adaptive: false,
      builder: (context) => _MoreMenu(
        onMoveToTrash: onMoveToTrash,
        onShowHistory: onShowHistory,
      ),
    );
  }
}

class _FabIcon extends StatelessWidget {
  const _FabIcon({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
    this.activeColor,
  });

  static const double _size = 32;
  static const double _iconSize = 16;

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  final bool active;

  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      alignment: Alignment.centerRight,
      anchorAlignment: Alignment.centerLeft,
      waitDuration: const Duration(seconds: 2),
      tooltip: (context) => TooltipContainer(
        child: Text(
          tooltip,
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.primaryForeground,
          ),
        ),
      ),
      child: Clickable(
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
          width: _size,
          height: _size,
          child: Center(
            child: Icon(
              icon,
              size: _iconSize,
              color: active
                  ? (activeColor ?? theme.colorScheme.primary)
                  : theme.colorScheme.mutedForeground.withValues(alpha: 0.7),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({
    required this.onMoveToTrash,
    required this.onShowHistory,
  });

  final VoidCallback onMoveToTrash;

  final VoidCallback onShowHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      key: const ValueKey('fab-more-menu'),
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
        children: [
          _MenuItem(
            icon: LucideIcons.clock,
            label: l10n.historyVersions,
            onPressed: () {
              closeOverlay(context);
              onShowHistory();
            },
          ),
          _MenuItem(
            icon: LucideIcons.trash,
            label: l10n.moveToTrash,
            destructive: true,
            onPressed: () {
              closeOverlay(context);
              onMoveToTrash();
            },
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
    required this.onPressed,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = destructive
        ? theme.colorScheme.destructive
        : theme.colorScheme.foreground;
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
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(fontSize: 13, color: color)),
          ],
        ),
      ),
    );
  }
}