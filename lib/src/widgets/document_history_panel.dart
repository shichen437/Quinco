import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/document_repository.dart';
import 'package:quinco/src/rust/domain/document.dart';
import 'package:quinco/src/services/app_paths.dart';
import 'package:quinco/src/services/image_src_codec.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Positioned, Row, Stack;

import 'confirm_dialog.dart';
import 'document_editor.dart';
import 'error_toast.dart';

void showDocumentHistoryPanel(
  BuildContext context, {
  required Document document,
  required DocumentRepository repository,
  VoidCallback? onRestored,
}) {
  showOverlay<void>(
    context,
    const DialogConfiguration(),
    builder: (context) => DocumentHistoryPanel(
      document: document,
      repository: repository,
      onRestored: onRestored,
    ),
  );
}

class DocumentHistoryPanel extends StatefulWidget {
  const DocumentHistoryPanel({
    super.key,
    required this.document,
    required this.repository,
    this.onRestored,
  });

  final Document document;

  final DocumentRepository repository;

  final VoidCallback? onRestored;

  @override
  State<DocumentHistoryPanel> createState() => _DocumentHistoryPanelState();
}

class _DocumentHistoryPanelState extends State<DocumentHistoryPanel> {
  static const int _pageSize = 10;

  List<DocumentVersion> _items = const [];
  Object? _error;
  bool _loading = true;

  int _page = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_fetch());
  }

  @override
  void didUpdateWidget(covariant DocumentHistoryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document.id != widget.document.id) {
      _items = const [];
      _error = null;
      _page = 0;
      unawaited(_fetch());
    }
  }

  Future<void> _fetch({bool silent = false}) async {
    if (!silent) {
      setState(() => _loading = true);
    }
    try {
      final items = await widget.repository.historyList(widget.document.id);
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
        _clampPage();
      });
    } catch (e) {
      if (!mounted) return;
      if (!silent) {
        setState(() {
          _error = e;
          _loading = false;
        });
      } else {
        rethrow;
      }
    } finally {
      if (!silent && mounted) {
        setState(() => _loading = false);
      }
    }
  }

  int get _pages => _items.isEmpty ? 1 : (_items.length / _pageSize).ceil();

  int get _currentPage => _page.clamp(0, _pages - 1);

  List<DocumentVersion> get _pageItems {
    final start = _currentPage * _pageSize;
    final end = (start + _pageSize).clamp(0, _items.length);
    return _items.sublist(start, end);
  }

  void _clampPage() {
    if (_page >= _pages) _page = _pages - 1;
    if (_page < 0) _page = 0;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      width: 560,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.72,
      ),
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
                    l10n.historyVersions,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _CloseButton(onPressed: () => closeOverlay(context)),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: theme.colorScheme.border),
            const SizedBox(height: 8),
            Flexible(child: _buildBody(context)),
            if (!_loading && _error == null && _items.isNotEmpty)
              _buildPager(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_loading && _items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(l10n.loading, style: const TextStyle(fontSize: 13)),
        ),
      );
    }
    if (_error != null && _items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          describeError(_error!, l10n),
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context).colorScheme.destructive,
          ),
        ),
      );
    }
    if (_items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            l10n.historyEmpty,
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).colorScheme.mutedForeground,
            ),
          ),
        ),
      );
    }
    return ListView.builder(
      shrinkWrap: true,
      itemCount: _pageItems.length,
      itemBuilder: (context, index) => _VersionRow(
        version: _pageItems[index],
        readOnly: widget.document.isLock,
        repository: widget.repository,
        onReload: () => _fetch(silent: true),
        onRestored: widget.onRestored,
      ),
    );
  }

  Widget _buildPager(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final hasPrev = _currentPage > 0;
    final hasNext = _currentPage < _pages - 1;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          _ActionIcon(
            icon: LucideIcons.chevron_left,
            onPressed: hasPrev ? () => setState(() => _page--) : null,
          ),
          Expanded(
            child: Center(
              child: Text(
                l10n.pageIndicator(_currentPage + 1, _pages),
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.mutedForeground,
                ),
              ),
            ),
          ),
          _ActionIcon(
            icon: LucideIcons.chevron_right,
            onPressed: hasNext ? () => setState(() => _page++) : null,
          ),
        ],
      ),
    );
  }
}

class _VersionRow extends StatelessWidget {
  const _VersionRow({
    required this.version,
    required this.readOnly,
    required this.repository,
    required this.onReload,
    required this.onRestored,
  });

  final DocumentVersion version;

  final bool readOnly;

  final DocumentRepository repository;

  final Future<void> Function() onReload;

  final VoidCallback? onRestored;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: version.pinned
              ? theme.colorScheme.primary.withValues(alpha: 0.10)
              : null,
          borderRadius: BorderRadius.circular(theme.radiusSm),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                formatVersionTime(version.createdAt),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 8),
            _ActionIcon(
              icon: LucideIcons.eye,
              tooltip: l10n.historyPreview,
              onPressed: () => _preview(context),
            ),
            _ActionIcon(
              icon: version.pinned ? LucideIcons.pin_off : LucideIcons.pin,
              tooltip: version.pinned ? l10n.historyUnpin : l10n.historyPin,
              onPressed: () => _togglePin(context),
            ),
            if (!readOnly)
              _ActionIcon(
                icon: LucideIcons.refresh_ccw,
                tooltip: l10n.restore,
                onPressed: () => _restore(context),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _togglePin(BuildContext context) async {
    try {
      await repository.setHistoryPinned(
        versionId: version.id,
        pinned: !version.pinned,
      );
      await onReload();
    } catch (e) {
      if (context.mounted) {
        showErrorToast(
          context,
          describeError(e, AppLocalizations.of(context)),
        );
      }
    }
  }

  Future<void> _preview(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final String raw;
    try {
      raw = await repository.historyContent(version.id);
    } catch (e) {
      if (context.mounted) {
        showErrorToast(
          context,
          describeError(e, AppLocalizations.of(context)),
        );
      }
      return;
    }
    if (!context.mounted) return;

    final dataDir = appDataDirSync;
    final content =
        dataDir == null || raw.isEmpty ? raw : expandImageSrcs(raw, dataDir);

    showOverlay<void>(
      context,
      const DialogConfiguration(),
      builder: (context) => _PreviewDialog(
        title: l10n.historyPreviewTitle,
        time: formatVersionTime(version.createdAt),
        docId: version.docId,
        repository: repository,
        content: content,
      ),
    );
  }

  Future<void> _restore(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: l10n.historyRestoreTitle,
      message: l10n.historyRestoreConfirmMessage,
      confirmLabel: l10n.restore,
      destructive: false,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await repository.restoreHistory(versionId: version.id);
      onRestored?.call();
      if (context.mounted) {
        _showSuccessToast(context, l10n.historyRestoreSuccess);
        closeOverlay(context);
      }
    } catch (e) {
      if (context.mounted) {
        showErrorToast(
          context,
          describeError(e, AppLocalizations.of(context)),
        );
      }
    }
  }

  void _showSuccessToast(BuildContext context, String message) {
    showToast(
      context: context,
      builder: (context, overlay) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.popover,
          borderRadius: BorderRadius.circular(Theme.of(context).radiusMd),
          border: Border.all(color: Theme.of(context).colorScheme.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.circle_check,
              size: 15,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Text(message, style: const TextStyle(fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

String formatVersionTime(String raw) {
  if (raw.isEmpty) return raw;
  final DateTime? parsed;
  if (raw.contains('T')) {
    parsed = DateTime.tryParse(raw)?.toLocal();
  } else {
    parsed = DateTime.tryParse(raw);
  }
  if (parsed == null) return raw;
  String pad(int value) => value.toString().padLeft(2, '0');
  return '${parsed.year}-${pad(parsed.month)}-${pad(parsed.day)} '
      '${pad(parsed.hour)}:${pad(parsed.minute)}';
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({required this.icon, this.tooltip, this.onPressed});

  final IconData icon;
  final String? tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = onPressed != null;
    final child = Clickable(
      onPressed: onPressed,
      decoration: WidgetStateProperty.resolveWith<Decoration?>((states) {
        if (enabled && states.contains(WidgetState.hovered)) {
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
            icon,
            size: 14,
            color: theme.colorScheme.mutedForeground.withValues(
              alpha: enabled ? 0.8 : 0.3,
            ),
          ),
        ),
      ),
    );
    final label = tooltip;
    if (label == null) return child;
    return Tooltip(
      waitDuration: const Duration(seconds: 1),
      tooltip: (context) => TooltipContainer(
        child: Text(
          label,
          style: const TextStyle(fontSize: 12, color: Color(0xFFFFFFFF)),
        ),
      ),
      child: child,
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

class _PreviewDialog extends StatelessWidget {
  const _PreviewDialog({
    required this.title,
    required this.time,
    required this.docId,
    required this.repository,
    required this.content,
  });

  final String title;
  final String time;
  final String docId;
  final DocumentRepository repository;

  final String content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 640,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.72,
      ),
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
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _CloseButton(onPressed: () => closeOverlay(context)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              time,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.mutedForeground,
              ),
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: theme.colorScheme.border),
            const SizedBox(height: 12),
            Expanded(
              child: DocumentEditor(
                key: ValueKey('version-preview-$docId-${content.hashCode}'),
                docId: docId,
                repository: repository,
                readOnly: true,
                contentOverride: content,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
