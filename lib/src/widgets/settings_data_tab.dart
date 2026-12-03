import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/services/app_logger.dart';
import 'package:quinco/src/services/backup_service.dart';
import 'package:quinco/src/state/app_controller.dart';
import 'package:quinco/src/state/settings_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Row;

import 'confirm_dialog.dart';
import 'error_toast.dart';

class DataSettingsTab extends StatelessWidget {
  DataSettingsTab({
    super.key,
    required this.controller,
    this.app,
    this.onRestored,
    BackupService? backupService,
  }) : backupService = backupService ?? BackupService();

  final SettingsController controller;
  final AppController? app;
  final VoidCallback? onRestored;
  final BackupService backupService;

  Future<void> _createManualBackup(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    try {
      await backupService.createBackup(controller.backupDirectory);
      if (!context.mounted) return;
      showToast(
        context: context,
        builder: (context, overlay) =>
            _ResultToastCard(message: l10n.backupSuccess),
      );
    } catch (e, st) {
      log.error('手动备份失败', tag: 'DataSettingsTab', error: e, stackTrace: st);
      if (context.mounted) showErrorToast(context, l10n.backupFailed);
    }
  }

  Future<void> _restoreBackup(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final picked = await FilePicker.platform.pickFiles(
      dialogTitle: l10n.chooseBackupFile,
      type: FileType.custom,
      allowedExtensions: const [kBackupExtension],
    );
    final path = picked?.files.singleOrNull?.path;
    if (path == null || !context.mounted) return;

    final confirmed = await showConfirmDialog(
      context,
      title: l10n.restoreConfirmTitle,
      message: l10n.restoreConfirmMessage,
      confirmLabel: l10n.restoreConfirmAction,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;

    try {
      await backupService.createBackup(
        controller.backupDirectory,
        kind: BackupKind.auto,
      );
    } catch (e, st) {
      log.error('恢复前自动备份失败', tag: 'DataSettingsTab', error: e, stackTrace: st);
      if (context.mounted) {
        showErrorToast(context, l10n.restoreAutoBackupFailed);
      }
      return;
    }

    try {
      await backupService.restoreFromFile(path);
      await app?.load();
      onRestored?.call();
      if (!context.mounted) return;
      showToast(
        context: context,
        builder: (context, overlay) =>
            _ResultToastCard(message: l10n.restoreSuccess),
      );
    } on InvalidBackupException catch (e, st) {
      log.error('备份文件无效', tag: 'DataSettingsTab', error: e, stackTrace: st);
      if (context.mounted) showErrorToast(context, l10n.invalidBackupFile);
    } catch (e, st) {
      log.error('恢复备份失败', tag: 'DataSettingsTab', error: e, stackTrace: st);
      if (context.mounted) showErrorToast(context, l10n.restoreFailed);
    }
  }

  Future<void> _chooseDirectory(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final picked = await FilePicker.platform.getDirectoryPath(
      dialogTitle: l10n.chooseDirectory,
    );
    if (picked == null || picked.trim().isEmpty) return;
    await controller.setBackupDirectory(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final l10n = AppLocalizations.of(context);

        Widget section(String title, String description) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title).textSmall().semiBold(),
            const SizedBox(height: 4),
            Text(
              description,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.mutedForeground,
              ),
            ),
          ],
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: section(
                    l10n.backupDirectory,
                    l10n.backupDirectoryDescription,
                  ),
                ),
                const SizedBox(width: 24),
                SizedBox(
                  width: 200,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        controller.backupDirectory,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.colorScheme.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Button.ghost(
                              onPressed: () => _chooseDirectory(context),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      l10n.chooseDirectory,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Button.ghost(
                              onPressed: controller.resetBackupDirectory,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      l10n.resetBackupDirectory,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: section(l10n.backup, l10n.backupDescription)),
                const SizedBox(width: 24),
                SizedBox(
                  width: 200,
                  child: Button.primary(
                    onPressed: () => _createManualBackup(context),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(LucideIcons.save, size: 14),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            l10n.createBackup,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: section(l10n.dataRestore, l10n.dataRestoreDescription),
                ),
                const SizedBox(width: 24),
                SizedBox(
                  width: 200,
                  child: Button.ghost(
                    onPressed: () => _restoreBackup(context),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(LucideIcons.folder_open, size: 14),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            l10n.chooseBackupFile,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _ResultToastCard extends StatelessWidget {
  const _ResultToastCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LucideIcons.circle_check,
            size: 15,
            color: Color(0xFF16A34A),
          ),
          const SizedBox(width: 8),
          Text(message, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}
