import 'package:flutter/widgets.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, Flexible, LucideIcons, Row;

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  String? cancelLabel,
  bool destructive = false,
  Future<void> Function()? onConfirm,
}) async {
  final completer = showOverlay<bool>(
    context,
    const DialogConfiguration(),
    builder: (context) => ConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      destructive: destructive,
      onConfirm: onConfirm,
    ),
  );
  return await completer.future ?? false;
}

class ConfirmDialog extends StatefulWidget {
  const ConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    this.destructive = false,
    this.onConfirm,
  });

  final String title;

  final String message;

  final String? confirmLabel;

  final String? cancelLabel;

  final bool destructive;

  final Future<void> Function()? onConfirm;

  @override
  State<ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<ConfirmDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _confirm() async {
    final action = widget.onConfirm;
    if (action == null) {
      closeOverlay(context, true);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (!mounted) return;
      closeOverlay(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final confirmLabel = widget.confirmLabel ?? l10n.confirm;
    final cancelLabel = widget.cancelLabel ?? l10n.cancel;
    final destructive = widget.destructive;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.message),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.destructive,
              ),
            ),
          ],
        ],
      ),
      actions: [
        Button.ghost(
          onPressed: _busy ? null : () => closeOverlay(context, false),
          child: Text(cancelLabel),
        ),
        destructive
            ? Button.destructive(
                onPressed: _busy ? null : _confirm,
                child: Text(_busy ? l10n.processing : confirmLabel),
              )
            : Button.primary(
                onPressed: _busy ? null : _confirm,
                child: Text(_busy ? l10n.processing : confirmLabel),
              ),
      ],
    );
  }
}
