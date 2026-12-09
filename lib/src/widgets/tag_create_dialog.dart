import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/repositories/repositories.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:quinco/src/utils/frame_safe_text_editing_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, LucideIcons, Row, Stack;

import 'tag_color_select.dart';
import 'tag_colors.dart';

void showCreateTagDialog(
  BuildContext context, {
  required int? wid,
  required VoidCallback onCreated,
  Future<Tag> Function(String name, String color)? create,
}) {
  showOverlay<void>(
    context,
    const DialogConfiguration(),
    builder: (context) => TagCreateDialog(
      wid: wid,
      onCreated: onCreated,
      create: create,
    ),
  );
}

class TagCreateDialog extends StatefulWidget {
  const TagCreateDialog({
    super.key,
    required this.wid,
    required this.onCreated,
    this.create,
  });

  final int? wid;

  final VoidCallback onCreated;

  final Future<Tag> Function(String name, String color)? create;

  @override
  State<TagCreateDialog> createState() => _TagCreateDialogState();
}

class _TagCreateDialogState extends State<TagCreateDialog> {
  final FrameSafeTextEditingController _nameController =
      FrameSafeTextEditingController();

  String _color = defaultTagColorHex;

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
      final create = widget.create;
      if (create != null) {
        await create(name, _color);
      } else {
        await Repositories.frb.tag.create(
          wid: widget.wid,
          name: name,
          color: _color,
        );
      }
      if (!mounted) return;
      widget.onCreated();
      closeOverlay(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = _l10n.createFailed(describeError(e, _l10n));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      width: 320,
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
            const SizedBox(height: 14),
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
            const SizedBox(height: 14),
            Text(l10n.color).textSmall().semiBold(),
            const SizedBox(height: 8),
            TagColorSelect(
              value: _color,
              onChanged: (value) => setState(() => _color = value),
              enabled: !_submitting,
            ),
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
            l10n.newTag,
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

}
