import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/state/app_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, LucideIcons, Row, Stack;

import 'workspace_emoji_picker.dart';
import 'workspace_popover.dart';
import 'workspace_theme.dart';

void showWorkspaceActionsPopover(
  BuildContext anchorContext,
  AppController controller,
) {
  showOverlay<void>(
    anchorContext,
    PopoverConfiguration(
      anchor: ContextAnchor(anchorContext),
      alignment: Alignment.topCenter,
      anchorAlignment: Alignment.bottomCenter,
      offset: const Offset(0, 2),
      barrierDismissable: true,
    ),
    adaptive: false,
    builder: (context) => WorkspaceActionsPopover(
      controller: controller,
      anchorContext: anchorContext,
    ),
  );
}

class WorkspaceActionsPopover extends StatefulWidget {
  const WorkspaceActionsPopover({
    super.key,
    required this.controller,
    required this.anchorContext,
  });

  final AppController controller;

  final BuildContext anchorContext;

  @override
  State<WorkspaceActionsPopover> createState() =>
      _WorkspaceActionsPopoverState();
}

class _WorkspaceActionsPopoverState extends State<WorkspaceActionsPopover> {
  final GlobalKey _colorItemKey = GlobalKey();

  OverlayCompleter<void>? _submenu;

  Timer? _closeTimer;

  void _openSubmenu() {
    _closeTimer?.cancel();
    if (_submenu != null) return;
    final itemContext = _colorItemKey.currentContext;
    if (itemContext == null) return;
    _submenu = showOverlay<void>(
      itemContext,
      PopoverConfiguration(
        anchor: ContextAnchor(itemContext),
        alignment: Alignment.topLeft,
        anchorAlignment: Alignment.topRight,
        offset: const Offset(4, 0),
        barrierDismissable: true,
      ),
      adaptive: false,
      builder: (context) => MouseRegion(
        onEnter: (_) => _closeTimer?.cancel(),
        onExit: (_) => _scheduleCloseSubmenu(),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) => _buildColorSubmenu(
            Theme.of(context),
            AppLocalizations.of(context),
          ),
        ),
      ),
    );
  }

  void _scheduleCloseSubmenu() {
    _closeTimer?.cancel();
    _closeTimer = Timer(const Duration(milliseconds: 150), _closeSubmenu);
  }

  void _closeSubmenu() {
    _closeTimer?.cancel();
    _closeTimer = null;
    _submenu?.closeWithResult();
    _submenu = null;
  }

  Future<void> _selectColor(String? colorId) async {
    await widget.controller.updateCurrentColor(colorId);
    if (!mounted) return;
    _closeSubmenu();
    closeOverlay(context);
  }

  void _rename() {
    _closeSubmenu();
    showRenameWorkspaceDialog(context, widget.controller);
  }

  void _openEmojiPicker() {
    _closeSubmenu();
    final anchor = widget.anchorContext;
    closeOverlay(context);
    showOverlay<void>(
      anchor,
      PopoverConfiguration(
        anchor: ContextAnchor(anchor),
        alignment: Alignment.topCenter,
        anchorAlignment: Alignment.bottomCenter,
        offset: const Offset(0, 2),
      ),
      adaptive: false,
      builder: (context) => WorkspaceEmojiPickerPanel(
        onSelected: (emoji) async {
          await widget.controller.updateCurrentEmoji(emoji);
          if (context.mounted) closeOverlay(context);
        },
        actionLabel: AppLocalizations.of(context).noEmoji,
        onAction: () async {
          await widget.controller.updateCurrentEmoji(null);
          if (context.mounted) closeOverlay(context);
        },
      ),
    );
  }

  @override
  void dispose() {
    _closeTimer?.cancel();
    _submenu?.closeWithResult();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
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
      child: _buildMainMenu(theme, l10n),
    );
  }

  Widget _buildMainMenu(ThemeData theme, AppLocalizations l10n) {
    return SizedBox(
      width: 150,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildItem(
            theme: theme,
            icon: LucideIcons.pencil,
            label: l10n.renameAction,
            onPressed: _rename,
          ),
          MouseRegion(
            onEnter: (_) => _openSubmenu(),
            onExit: (_) => _scheduleCloseSubmenu(),
            child: _buildItem(
              key: _colorItemKey,
              theme: theme,
              icon: LucideIcons.palette,
              label: l10n.changeColor,
              onPressed: _openSubmenu,
              trailing: Icon(
                LucideIcons.chevron_right,
                size: 14,
                color: theme.colorScheme.mutedForeground,
              ),
            ),
          ),
          _buildItem(
            theme: theme,
            icon: LucideIcons.sticker,
            label: l10n.changeIcon,
            onPressed: _openEmojiPicker,
          ),
        ],
      ),
    );
  }

  Widget _buildItem({
    Key? key,
    required ThemeData theme,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    Widget? trailing,
  }) {
    return Clickable(
      key: key,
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: 14, color: theme.colorScheme.mutedForeground),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
            ?trailing,
          ],
        ),
      ),
    );
  }

  Widget _buildColorSubmenu(ThemeData theme, AppLocalizations l10n) {
    final currentColor = widget.controller.current?.color;
    return Container(
      width: 132,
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
          for (final option in workspaceColorOptions)
            _buildColorItem(theme, l10n, option, option.id == currentColor),
        ],
      ),
    );
  }

  Widget _buildColorItem(
    ThemeData theme,
    AppLocalizations l10n,
    WorkspaceColorOption option,
    bool selected,
  ) {
    final isDefault = option.id == null;
    return Clickable(
      onPressed: () => _selectColor(option.id),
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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDefault ? null : option.swatch,
                border: isDefault
                    ? Border.all(color: theme.colorScheme.mutedForeground)
                    : null,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                workspaceColorLabel(l10n, option),
                style: const TextStyle(fontSize: 13),
              ),
            ),
            if (selected)
              Icon(
                LucideIcons.check,
                size: 13,
                color: theme.colorScheme.primary,
              ),
          ],
        ),
      ),
    );
  }
}
