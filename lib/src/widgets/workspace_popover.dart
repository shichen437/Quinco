import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/state/app_controller.dart';
import 'package:quinco/src/rust/domain/workspace.dart';
import 'package:quinco/src/utils/frame_safe_text_editing_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, LucideIcons, Row, Stack;

import 'workspace_emoji_picker.dart';
import 'workspace_theme.dart';

void showCreateWorkspaceDialog(BuildContext context, AppController controller) {
  closeOverlay(context);
  showOverlay<void>(
    context,
    const DialogConfiguration(),
    builder: (context) => CreateWorkspaceDialog(controller: controller),
  );
}

class WorkspacePopover extends StatelessWidget {
  const WorkspacePopover({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      width: 264,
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
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => _buildList(context, theme, l10n),
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    final workspaces = controller.workspaces;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 10, top: 2, bottom: 4),
          child: Text(l10n.workspace).textSmall().muted(),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 260),
          child: workspaces.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Center(
                    child: Text(l10n.noWorkspaces).textSmall().muted(),
                  ),
                )
              : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final workspace in workspaces)
                        _buildRow(context, theme, workspace),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 4),
        _buildCreateRow(context, theme, l10n),
      ],
    );
  }

  Widget _buildRow(BuildContext context, ThemeData theme, Workspace workspace) {
    return Clickable(
      onPressed: () async {
        await controller.switchTo(workspace.id);
        if (context.mounted) closeOverlay(context);
      },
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
            _buildLeading(theme, workspace),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                workspace.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            if (workspace.isCurrent) ...[
              const SizedBox(width: 6),
              Icon(
                LucideIcons.check,
                size: 14,
                color: theme.colorScheme.primary,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCreateRow(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    return Clickable(
      onPressed: () => showCreateWorkspaceDialog(context, controller),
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
            Icon(
              LucideIcons.plus,
              size: 14,
              color: theme.colorScheme.mutedForeground,
            ),
            const SizedBox(width: 8),
            Text(l10n.actionCreateWorkspace, style: const TextStyle(fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildLeading(ThemeData theme, Workspace workspace) {
    final emoji = workspace.emoji;
    return SizedBox(
      width: 18,
      height: 18,
      child: Center(
        child: emoji != null && emoji.isNotEmpty
            ? Text(emoji, style: const TextStyle(fontSize: 14))
            : Icon(
                LucideIcons.folder,
                size: 14,
                color: theme.colorScheme.mutedForeground,
              ),
      ),
    );
  }

}

class CreateWorkspaceDialog extends StatefulWidget {
  const CreateWorkspaceDialog({super.key, required this.controller});

  final AppController controller;

  @override
  State<CreateWorkspaceDialog> createState() => _CreateWorkspaceDialogState();
}

class _CreateWorkspaceDialogState extends State<CreateWorkspaceDialog> {
  final FrameSafeTextEditingController _nameController =
      FrameSafeTextEditingController();

  String? _emoji;

  String? _colorId;

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.controller.createWorkspace(
        name,
        emoji: _emoji,
        color: _colorId,
      );
      if (mounted) closeOverlay(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = _l10n.createFailed(describeError(e, _l10n));
        });
      }
    }
  }

  void _openEmojiPicker(BuildContext anchorContext) {
    if (_submitting) return;
    showOverlay<void>(
      anchorContext,
      PopoverConfiguration(
        anchor: ContextAnchor(anchorContext),
        alignment: Alignment.topCenter,
        anchorAlignment: Alignment.bottomCenter,
        offset: const Offset(0, 6),
        barrierDismissable: true,
      ),
      adaptive: false,
      builder: (context) => WorkspaceEmojiPickerPanel(
        onSelected: (emoji) {
          setState(() => _emoji = emoji);
          closeOverlay(context);
        },
        actionLabel: AppLocalizations.of(context).noEmoji,
        onAction: () {
          setState(() => _emoji = null);
          closeOverlay(context);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      width: 400,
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
            _buildHeader(theme, l10n),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: TextField(
                    controller: _nameController,
                    placeholder: Text(l10n.name),
                    autofocus: true,
                    enabled: !_submitting,
                    onSubmitted: (_) => _submit(),
                  ),
                ),
                const SizedBox(width: 8),
                Builder(
                  builder: (buttonContext) => Clickable(
                    key: const ValueKey('workspace-emoji-button'),
                    onPressed: _submitting
                        ? null
                        : () => _openEmojiPicker(buttonContext),
                    decoration: WidgetStateProperty.resolveWith<Decoration?>((
                      states,
                    ) {
                      final radius = BorderRadius.circular(theme.radiusSm);
                      if (states.contains(WidgetState.hovered)) {
                        return BoxDecoration(
                          color: theme.colorScheme.accent,
                          borderRadius: radius,
                        );
                      }
                      return BoxDecoration(
                        borderRadius: radius,
                        border: Border.all(color: theme.colorScheme.border),
                      );
                    }),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: Center(child: _buildEmojiButtonContent(theme)),
                    ),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.destructive,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(l10n.color).textSmall().semiBold(),
            const SizedBox(height: 8),
            _buildColorSelect(context),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Button.ghost(
                    alignment: Alignment.center,
                    onPressed: _submitting ? null : () => closeOverlay(context),
                    child: Text(l10n.cancel),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Button.primary(
                    alignment: Alignment.center,
                    onPressed: _submitting ? null : _submit,
                    child: Text(l10n.create),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme, AppLocalizations l10n) {
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.actionCreateWorkspace,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
        Clickable(
          onPressed: _submitting ? null : () => closeOverlay(context),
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
        ),
      ],
    );
  }

  Widget _buildColorSelect(BuildContext context) {
    return Select<String?>(
      key: const ValueKey('workspace-color-select'),
      value: _colorId,
      onChanged: (value) => setState(() => _colorId = value),
      enabled: !_submitting,
      placeholder: _buildColorValue(context, null),
      itemBuilder: (context, value) =>
          _buildColorValue(context, workspaceColorById(value)),
      popup: (context) => SelectPopup<String?>(
        autoClose: true,
        items: SelectItemList(
          children: [
            for (final option in workspaceColorOptions)
              SelectItemButton<String?>(
                value: option.id,
                child: _buildColorValue(context, option),
              ),
          ],
        ),
      ),
      theme: const SelectTheme(
        popupConstraints: BoxConstraints(maxHeight: 420),
        adaptiveOverlay: false,
      ),
    );
  }

  Widget _buildColorValue(BuildContext context, WorkspaceColorOption? option) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final isDefault = option == null || option.id == null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isDefault ? theme.colorScheme.background : option.swatch,
            border: isDefault
                ? Border.all(color: theme.colorScheme.border)
                : null,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          option == null
              ? l10n.colorDefault
              : workspaceColorLabel(l10n, option),
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildEmojiButtonContent(ThemeData theme) {
    final emoji = _emoji;
    if (emoji != null && emoji.isNotEmpty) {
      return Text(emoji, style: const TextStyle(fontSize: 20));
    }
    return Icon(
      LucideIcons.folder,
      size: 17,
      color: theme.colorScheme.mutedForeground,
    );
  }
}

void showRenameWorkspaceDialog(BuildContext context, AppController controller) {
  closeOverlay(context);
  showOverlay<void>(
    context,
    const DialogConfiguration(),
    builder: (context) => RenameWorkspaceDialog(controller: controller),
  );
}

class RenameWorkspaceDialog extends StatefulWidget {
  const RenameWorkspaceDialog({super.key, required this.controller});

  final AppController controller;

  @override
  State<RenameWorkspaceDialog> createState() => _RenameWorkspaceDialogState();
}

class _RenameWorkspaceDialogState extends State<RenameWorkspaceDialog> {
  late final FrameSafeTextEditingController _nameController =
      FrameSafeTextEditingController(
        text: widget.controller.current?.name ?? '',
      );

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final current = widget.controller.current;
    if (name.isEmpty || current == null || _submitting) return;
    if (name == current.name) {
      closeOverlay(context);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.controller.renameCurrent(name);
      if (mounted) closeOverlay(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = _l10n.updateFailed(describeError(e, _l10n));
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      width: 400,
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
                    l10n.renameAction,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Clickable(
                  onPressed: _submitting ? null : () => closeOverlay(context),
                  decoration: WidgetStateProperty.resolveWith<Decoration?>((
                    states,
                  ) {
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
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              placeholder: Text(l10n.name),
              autofocus: true,
              enabled: !_submitting,
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.destructive,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Button.ghost(
                    alignment: Alignment.center,
                    onPressed: _submitting
                        ? null
                        : () => closeOverlay(context),
                    child: Text(l10n.cancel),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Button.primary(
                    alignment: Alignment.center,
                    onPressed: _submitting ? null : _submit,
                    child: Text(l10n.save),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
