import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/errors/app_failure.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:quinco/src/rust/domain/tag.dart';
import 'package:quinco/src/utils/frame_safe_text_editing_controller.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, LucideIcons, Row, Stack;

import 'tag_color_select.dart';
import 'tag_colors.dart';

void showEditTagDialog(
  BuildContext context, {
  required Tag tag,
  required Future<void> Function(String name, String color) onSubmit,
  required VoidCallback onUpdated,
}) {
  showOverlay<void>(
    context,
    const DialogConfiguration(),
    builder: (context) => TagEditDialog(
      tag: tag,
      onSubmit: onSubmit,
      onUpdated: onUpdated,
    ),
  );
}

class TagEditDialog extends StatefulWidget {
  const TagEditDialog({
    super.key,
    required this.tag,
    required this.onSubmit,
    required this.onUpdated,
  });

  final Tag tag;

  final Future<void> Function(String name, String color) onSubmit;

  final VoidCallback onUpdated;

  @override
  State<TagEditDialog> createState() => _TagEditDialogState();
}

class _TagEditDialogState extends State<TagEditDialog> {
  late final FrameSafeTextEditingController _nameController =
      FrameSafeTextEditingController(text: widget.tag.name);

  late String _color =
      tagColorByHex(widget.tag.color)?.hex ?? defaultTagColorHex;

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
    if (_submitting) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = _l10n.tagNameEmpty);
      return;
    }
    if (name == widget.tag.name && _color == widget.tag.color) {
      closeOverlay(context);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onSubmit(name, _color);
      if (!mounted) return;
      widget.onUpdated();
      closeOverlay(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = _l10n.updateFailed(describeError(e, _l10n));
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

  Widget _buildHeader(ThemeData theme, AppLocalizations l10n) {
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.editTag,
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
