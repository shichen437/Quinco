import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import '../l10n/app_localizations.dart';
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
        _buttonSize;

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
  const _WorkspaceTitle({required this.workspace, this.section, this.onTap});

  final Workspace? workspace;
  final String? section;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final emoji = workspace?.emoji;
    final name = workspace?.name;
    final section = this.section;
    final onTap = this.onTap;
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
                    color: theme.colorScheme.foreground.withValues(alpha: 0.8),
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
      ),
    );
  }
}
