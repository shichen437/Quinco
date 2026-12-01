import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/rust/domain/workspace.dart';
import 'package:quinco/src/services/app_logger.dart';
import 'package:quinco/src/services/storage_info.dart';
import 'package:quinco/src/state/app_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Row;

import 'confirm_dialog.dart';

class StorageSettingsTab extends StatefulWidget {
  const StorageSettingsTab({
    super.key,
    this.storageLoader = loadStorageInfo,
    this.app,
  });

  final Future<StorageInfo> Function() storageLoader;

  final AppController? app;

  @override
  State<StorageSettingsTab> createState() => _StorageSettingsTabState();
}

class _StorageSettingsTabState extends State<StorageSettingsTab> {
  AppLocalizations get _l10n =>
      AppLocalizations.instance ?? const AppLocalizationsZh();

  bool _storageLoading = false;
  StorageInfo? _storage;
  String? _storageError;

  @override
  void initState() {
    super.initState();
    _loadStorage();
  }

  Future<void> _loadStorage() async {
    setState(() {
      _storageLoading = true;
      _storageError = null;
    });
    try {
      final info = await widget.storageLoader();
      if (!mounted) return;
      setState(() {
        _storage = info;
        _storageLoading = false;
      });
    } catch (e) {
      log.error('读取存储信息失败', error: e);
      if (!mounted) return;
      setState(() {
        _storage = null;
        _storageLoading = false;
        _storageError = _l10n.readFailedRefresh();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final info = _storage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.appDataDir).textSmall().semiBold(),
                  const SizedBox(height: 4),
                  Text(
                    l10n.appDataDirDescription,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),
            SizedBox(
              width: 320,
              child: _StoragePathField(
                path: info?.directory,
                loading: _storageLoading,
                error: _storageError,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.storageUsage).textSmall().semiBold(),
                  const SizedBox(height: 4),
                  Text(
                    l10n.storageUsageDescription,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 24),
            SizedBox(
              width: 320,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (_storageLoading)
                    Text(
                      l10n.reading,
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.mutedForeground,
                      ),
                    )
                  else if (info != null)
                    Text(
                      formatStorageSize(info.sizeInBytes),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else
                    Text(
                      _storageError ?? '--',
                      style: TextStyle(
                        fontSize: 13,
                        color: theme.colorScheme.mutedForeground,
                      ),
                    ),
                  const SizedBox(width: 12),
                  _RefreshButton(
                    loading: _storageLoading,
                    onPressed: _loadStorage,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(l10n.workspace).textSmall().semiBold(),
        const SizedBox(height: 4),
        Text(
          l10n.workspaceDangerDescription,
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.mutedForeground,
          ),
        ),
        const SizedBox(height: 8),
        Expanded(child: _buildWorkspaceList(theme, l10n)),
      ],
    );
  }

  Widget _buildWorkspaceList(ThemeData theme, AppLocalizations l10n) {
    final app = widget.app;
    if (app == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final workspaces = app.workspaces;
        if (workspaces.isEmpty) {
          return Center(
            child: Text(
              l10n.noWorkspaces,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.mutedForeground,
              ),
            ),
          );
        }
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final workspace in workspaces)
                _WorkspaceRow(workspace: workspace, controller: app),
            ],
          ),
        );
      },
    );
  }
}

class _StoragePathField extends StatelessWidget {
  const _StoragePathField({
    required this.path,
    required this.loading,
    required this.error,
  });

  final String? path;

  final bool loading;

  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final path = this.path;
    final placeholder =
        loading ? AppLocalizations.of(context).reading : (error ?? '--');

    final field = Container(
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.background,
        borderRadius: BorderRadius.circular(theme.radiusSm),
        border: Border.all(color: theme.colorScheme.border),
      ),
      child: Row(
        children: [
          Icon(
            LucideIcons.folder,
            size: 14,
            color: theme.colorScheme.mutedForeground,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              path == null ? placeholder : compactPath(path),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: path == null
                    ? theme.colorScheme.mutedForeground
                    : theme.colorScheme.foreground,
              ),
            ),
          ),
          _CopyButton(path: path),
        ],
      ),
    );

    if (path == null) return field;
    return Tooltip(
      alignment: Alignment.centerRight,
      anchorAlignment: Alignment.centerLeft,
      waitDuration: const Duration(seconds: 2),
      tooltip: (context) => TooltipContainer(
        child: Text(
          path,
          style: TextStyle(
            fontSize: 12,
            color: theme.colorScheme.primaryForeground,
          ),
        ),
      ),
      child: field,
    );
  }
}

class _CopyButton extends StatefulWidget {
  const _CopyButton({required this.path});

  final String? path;

  @override
  State<_CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<_CopyButton> {
  bool _copied = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    final path = widget.path;
    if (path == null || _copied) return;
    try {
      await Clipboard.setData(ClipboardData(text: path));
    } catch (_) {
    }
    if (!mounted) return;
    setState(() => _copied = true);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      onPressed: widget.path == null ? null : _copy,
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
        width: 26,
        height: 26,
        child: Center(
          child: Icon(
            _copied ? LucideIcons.check : LucideIcons.copy,
            size: 13,
            color: _copied
                ? theme.colorScheme.primary
                : theme.colorScheme.mutedForeground,
          ),
        ),
      ),
    );
  }
}

class _RefreshButton extends StatelessWidget {
  const _RefreshButton({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Clickable(
      onPressed: loading ? null : onPressed,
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
        width: 28,
        height: 28,
        child: Center(
          child: Icon(
            LucideIcons.refresh_cw,
            size: 14,
            color: theme.colorScheme.mutedForeground,
          ),
        ),
      ),
    );
  }
}

class _WorkspaceRow extends StatelessWidget {
  const _WorkspaceRow({required this.workspace, required this.controller});

  final Workspace workspace;
  final AppController controller;

  Future<void> _confirmReset(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    await showConfirmDialog(
      context,
      title: l10n.resetWorkspaceTitle,
      message: l10n.resetWorkspaceMessage(workspace.name),
      confirmLabel: l10n.reset,
      destructive: true,
      onConfirm: () => controller.resetWorkspace(workspace.id),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    await showConfirmDialog(
      context,
      title: l10n.deleteWorkspaceTitle,
      message: l10n.deleteWorkspaceMessage(workspace.name),
      confirmLabel: l10n.delete,
      destructive: true,
      onConfirm: () => controller.deleteWorkspace(workspace.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final isCurrent = workspace.isCurrent;
    final emoji = workspace.emoji;
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.border.withValues(alpha: 0.5),
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          if (emoji != null && emoji.isNotEmpty)
            Text(emoji, style: const TextStyle(fontSize: 14))
          else
            Icon(
              LucideIcons.folder,
              size: 15,
              color: theme.colorScheme.mutedForeground,
            ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              workspace.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
          if (isCurrent) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.accent,
                borderRadius: BorderRadius.circular(theme.radiusSm),
              ),
              child: Text(
                l10n.current,
                style: TextStyle(
                  fontSize: 11,
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
            ),
          ],
          const SizedBox(width: 8),
          _WorkspaceActionButton(
            key: ValueKey('workspace-reset-${workspace.id}'),
            tooltip: l10n.reset,
            icon: LucideIcons.rotate_ccw,
            onPressed: () => _confirmReset(context),
          ),
          const SizedBox(width: 2),
          _WorkspaceActionButton(
            key: ValueKey('workspace-delete-${workspace.id}'),
            tooltip: isCurrent
                ? l10n.currentWorkspaceUndeletable()
                : l10n.delete,
            icon: LucideIcons.trash,
            destructive: true,
            onPressed: isCurrent ? null : () => _confirmDelete(context),
          ),
        ],
      ),
    );
  }
}

class _WorkspaceActionButton extends StatelessWidget {
  const _WorkspaceActionButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.destructive = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = onPressed != null;
    final color = !enabled
        ? theme.colorScheme.mutedForeground.withValues(alpha: 0.4)
        : destructive
        ? theme.colorScheme.destructive
        : theme.colorScheme.mutedForeground;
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
        enableFeedback: false,
        decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
          if (!states.contains(WidgetState.hovered)) return null;
          return BoxDecoration(
            color: destructive
                ? theme.colorScheme.destructive.withValues(alpha: 0.12)
                : theme.colorScheme.accent,
            borderRadius: BorderRadius.circular(theme.radiusSm),
          );
        }),
        child: SizedBox(
          width: 26,
          height: 26,
          child: Center(child: Icon(icon, size: 13, color: color)),
        ),
      ),
    );
  }
}
