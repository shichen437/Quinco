import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import '../l10n/app_localizations.dart';
import '../rust/domain/document.dart';
import '../rust/domain/workspace.dart';
import '../window/window_channel.dart';
import 'traffic_lights.dart';
import 'workspace_theme.dart';

class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.expanded,
    required this.onToggleSidebar,
    this.workspace,
    this.section,
    this.onWorkspaceTap,
    this.canGoBack = false,
    this.canGoForward = false,
    this.onGoBack,
    this.onGoForward,
    this.editorDocument,
    this.onToggleFavorite,
    this.onToggleLock,
    this.onMoveToTrash,
    this.onShowHistory,
  });

  final bool expanded;
  final VoidCallback onToggleSidebar;

  final Workspace? workspace;

  final String? section;

  final VoidCallback? onWorkspaceTap;

  final bool canGoBack;

  final bool canGoForward;

  final VoidCallback? onGoBack;

  final VoidCallback? onGoForward;

  final Document? editorDocument;

  final VoidCallback? onToggleFavorite;

  final VoidCallback? onToggleLock;

  final VoidCallback? onMoveToTrash;

  final VoidCallback? onShowHistory;

  static const double height = 48;

  static const double sidebarWidth = 248;

  static const double contentGap = 8;

  static const double _buttonSize = 28;
  static const double _navGap = 4;
  static const double _leading = 12;
  static const double _trafficWidth = 52;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMacOS = defaultTargetPlatform == TargetPlatform.macOS;
    final double expandedTriggerLeft =
        sidebarWidth - _buttonSize - _leading - _trafficWidth;
    final double expandedNavLeft =
        sidebarWidth + contentGap - _leading - _trafficWidth;
    const double collapsedTriggerLeft = 8;
    final double collapsedNavLeft =
        collapsedTriggerLeft + _buttonSize + _navGap;

    final double titleRegionLeft =
        _leading +
        _trafficWidth +
        (expanded ? expandedTriggerLeft : collapsedTriggerLeft) +
        _buttonSize +
        _navGap;

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => WindowControls.dragStart(),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            Positioned.fill(
              child: WorkspaceColorBackground(
                colorId: workspace?.color,
                brightness: theme.colorScheme.brightness,
              ),
            ),
            Row(
              children: [
                const SizedBox(width: _leading),
                if (isMacOS)
                  const TrafficLights()
                else
                  const SizedBox(width: _trafficWidth),
                Expanded(
                  child: Stack(
                    children: [
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        top: 0,
                        bottom: 0,
                        left: expanded
                            ? expandedTriggerLeft
                            : collapsedTriggerLeft,
                        width: _buttonSize,
                        child: Center(
                          child: _IconAction(
                            icon: expanded
                                ? LucideIcons.panel_left_close
                                : LucideIcons.panel_left_open,
                            onPressed: onToggleSidebar,
                          ),
                        ),
                      ),
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        top: 0,
                        bottom: 0,
                        left: expanded ? expandedNavLeft : collapsedNavLeft,
                        width: _buttonSize * 2 + _navGap,
                        child: Center(
                          child: Row(
                            children: [
                              _IconAction(
                                icon: LucideIcons.arrow_left,
                                enabled: canGoBack,
                                onPressed: onGoBack,
                              ),
                              const SizedBox(width: _navGap),
                              _IconAction(
                                icon: LucideIcons.arrow_right,
                                enabled: canGoForward,
                                onPressed: onGoForward,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Positioned.fill(
              child: AnimatedPadding(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.only(left: titleRegionLeft),
                child: Center(
                  child: _WorkspaceTitle(
                    workspace: workspace,
                    section: section,
                    onTap: onWorkspaceTap,
                    truncateSection: editorDocument != null,
                    trailing: editorDocument == null
                        ? null
                        : _EditorActions(
                            key: ValueKey(
                              'editor-actions-${editorDocument!.id}',
                            ),
                            document: editorDocument!,
                            onToggleFavorite: onToggleFavorite,
                            onToggleLock: onToggleLock,
                            onMoveToTrash: onMoveToTrash,
                            onShowHistory: onShowHistory,
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({required this.icon, this.onPressed, this.enabled = true});

  static const double _size = 28;
  static const double _iconSize = 16;

  final IconData icon;
  final VoidCallback? onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      onPressed: enabled ? onPressed : null,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (!enabled) return null;
        if (states.contains(WidgetState.hovered)) {
          return BoxDecoration(
            color: theme.colorScheme.accent.withValues(alpha: 0.55),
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
            color: enabled
                ? theme.colorScheme.foreground
                : theme.colorScheme.mutedForeground.withValues(alpha: 0.45),
          ),
        ),
      ),
    );
  }
}

class _WorkspaceTitle extends StatelessWidget {
  const _WorkspaceTitle({
    required this.workspace,
    this.section,
    this.onTap,
    this.truncateSection = false,
    this.trailing,
  });

  static const int _maxSectionChars = 12;

  final Workspace? workspace;
  final String? section;

  final VoidCallback? onTap;
  final bool truncateSection;

  final Widget? trailing;

  static String _truncate(String value) {
    if (value.length <= _maxSectionChars) return value;
    return '${value.substring(0, _maxSectionChars)}...';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final emoji = workspace?.emoji;
    final name = workspace?.name;
    final section =
        truncateSection && this.section != null && this.section!.isNotEmpty
        ? _truncate(this.section!)
        : this.section;
    final onTap = this.onTap;
    final trailing = this.trailing;
    return Clickable(
      onPressed: onTap,
      enableFeedback: false,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        final hovered = onTap != null && states.contains(WidgetState.hovered);
        return BoxDecoration(
          color: theme.colorScheme.accent.withValues(
            alpha: hovered ? 0.85 : 0.55,
          ),
          borderRadius: BorderRadius.circular(theme.radiusSm),
        );
      }),
      child: Container(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        constraints: const BoxConstraints(minWidth: 400),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 280),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (emoji != null && emoji.isNotEmpty) ...[
                      Text(emoji, style: const TextStyle(fontSize: 14)),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        (name == null || name.isEmpty) ? l10n.workspace : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: theme.colorScheme.foreground.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                    ),
                    if (section != null && section.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Text(
                        '/',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.mutedForeground,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          section,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: theme.colorScheme.foreground.withValues(
                              alpha: 0.8,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing],
            ],
          ),
        ),
      ),
    );
  }
}

class _EditorActions extends StatelessWidget {
  const _EditorActions({
    super.key,
    required this.document,
    this.onToggleFavorite,
    this.onToggleLock,
    this.onMoveToTrash,
    this.onShowHistory,
  });

  final Document document;

  final VoidCallback? onToggleFavorite;

  final VoidCallback? onToggleLock;

  final VoidCallback? onMoveToTrash;

  final VoidCallback? onShowHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _TopBarActionButton(
          icon: LucideIcons.star,
          tooltip: document.isFavorite ? l10n.unfavorite : l10n.favorite,
          active: document.isFavorite,
          activeColor: theme.colorScheme.destructive,
          onPressed: onToggleFavorite,
        ),
        const SizedBox(width: 2),
        _TopBarActionButton(
          icon: document.isLock ? LucideIcons.lock : LucideIcons.lock_open,
          tooltip: document.isLock ? l10n.unlock : l10n.lock,
          active: document.isLock,
          onPressed: onToggleLock,
        ),
        const SizedBox(width: 2),
        _TopBarActionButton(
          icon: LucideIcons.ellipsis,
          tooltip: l10n.moreActions,
          onPressed: () => _openMoreMenu(context),
        ),
      ],
    );
  }

  void _openMoreMenu(BuildContext anchorContext) {
    showOverlay<void>(
      anchorContext,
      PopoverConfiguration(
        anchor: ContextAnchor(anchorContext),
        alignment: Alignment.bottomRight,
        anchorAlignment: Alignment.topRight,
        offset: const Offset(0, 6),
        barrierDismissable: true,
      ),
      adaptive: false,
      builder: (context) =>
          _MoreMenu(onMoveToTrash: onMoveToTrash, onShowHistory: onShowHistory),
    );
  }
}

class _TopBarActionButton extends StatelessWidget {
  const _TopBarActionButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
    this.activeColor,
  });

  static const double _size = 24;
  static const double _iconSize = 13;

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  final bool active;

  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      alignment: Alignment.bottomCenter,
      anchorAlignment: Alignment.topCenter,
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
          if (onPressed == null) return null;
          if (states.contains(WidgetState.hovered)) {
            return BoxDecoration(
              color: theme.colorScheme.accent.withValues(alpha: 0.55),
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
  const _MoreMenu({required this.onMoveToTrash, required this.onShowHistory});

  final VoidCallback? onMoveToTrash;

  final VoidCallback? onShowHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      key: const ValueKey('topbar-more-menu'),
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
              onShowHistory?.call();
            },
          ),
          _MenuItem(
            icon: LucideIcons.trash,
            label: l10n.moveToTrash,
            destructive: true,
            onPressed: () {
              closeOverlay(context);
              onMoveToTrash?.call();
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
