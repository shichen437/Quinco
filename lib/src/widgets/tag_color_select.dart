import 'package:flutter/widgets.dart';
import 'package:quinco/src/l10n/app_localizations.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart'
    hide Column, Expanded, LucideIcons, Row, Stack;

import 'tag_colors.dart';

class TagColorSelect extends StatelessWidget {
  const TagColorSelect({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String value;

  final ValueChanged<String> onChanged;

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Select<String>(
      key: const ValueKey('tag-color-select'),
      value: value,
      onChanged: (newValue) =>
          onChanged(newValue ?? defaultTagColorHex),
      enabled: enabled,
      placeholder: _buildColorValue(context, null),
      itemBuilder: (context, option) =>
          _buildColorValue(context, tagColorByHex(option)),
      popup: (context) => SelectPopup<String>(
        autoClose: true,
        items: SelectItemList(
          children: [
            for (final option in tagColorOptions)
              SelectItemButton<String>(
                value: option.hex,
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

  Widget _buildColorValue(BuildContext context, TagColorOption? option) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final resolved = option ?? tagColorByHex(value);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color:
                parseHexColor(option?.hex ?? '') ??
                theme.colorScheme.mutedForeground,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          resolved == null ? l10n.colorDefault : tagColorLabel(l10n, resolved),
          style: const TextStyle(fontSize: 13),
        ),
      ],
    );
  }
}
