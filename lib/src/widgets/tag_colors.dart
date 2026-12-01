import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';

const String defaultTagColorHex = '#9CA3AF';

class TagColorOption {
  const TagColorOption({required this.label, required this.hex});

  final String label;

  final String hex;
}

const List<TagColorOption> tagColorOptions = [
  TagColorOption(label: '灰', hex: '#9CA3AF'),
  TagColorOption(label: '红', hex: '#E5484D'),
  TagColorOption(label: '橙', hex: '#F76B15'),
  TagColorOption(label: '黄', hex: '#FFC53D'),
  TagColorOption(label: '绿', hex: '#30A46C'),
  TagColorOption(label: '青', hex: '#12A594'),
  TagColorOption(label: '蓝', hex: '#3E63DD'),
  TagColorOption(label: '紫', hex: '#8E4EC6'),
  TagColorOption(label: '粉', hex: '#D6409F'),
  TagColorOption(label: '棕', hex: '#AD7F58'),
];

TagColorOption? tagColorByHex(String? hex) {
  if (hex == null || hex.isEmpty) return null;
  for (final option in tagColorOptions) {
    if (option.hex.toLowerCase() == hex.toLowerCase()) return option;
  }
  return null;
}

Color? parseHexColor(String value) {
  final hex = value.replaceFirst('#', '').trim();
  if (hex.length != 6 && hex.length != 8) return null;
  final parsed = int.tryParse(hex, radix: 16);
  if (parsed == null) return null;
  return Color(hex.length == 6 ? 0xFF000000 | parsed : parsed);
}

String tagColorLabel(AppLocalizations l10n, TagColorOption option) {
  return switch (option.hex) {
    '#9CA3AF' => l10n.colorGray,
    '#E5484D' => l10n.colorRed,
    '#F76B15' => l10n.colorOrange,
    '#FFC53D' => l10n.colorYellow,
    '#30A46C' => l10n.colorGreen,
    '#12A594' => l10n.colorCyan,
    '#3E63DD' => l10n.colorBlue,
    '#8E4EC6' => l10n.colorPurple,
    '#D6409F' => l10n.colorPink,
    '#AD7F58' => l10n.colorBrown,
    _ => option.label,
  };
}
