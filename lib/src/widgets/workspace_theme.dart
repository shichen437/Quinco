import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';

class WorkspaceColorOption {
  const WorkspaceColorOption({
    required this.id,
    required this.label,
    required this.hue,
    required this.saturation,
    this.saturationScale = 1.0,
  });

  final String? id;

  final String label;

  final double hue;

  final double saturation;

  final double saturationScale;

  double get effectiveSaturation => saturation * saturationScale;

  Color get swatch =>
      HSLColor.fromAHSL(1, hue, effectiveSaturation, 0.55).toColor();
}

const List<WorkspaceColorOption> workspaceColorOptions = [
  WorkspaceColorOption(id: null, label: '默认', hue: 0, saturation: 0),
  WorkspaceColorOption(id: 'red', label: '红', hue: 4, saturation: 0.85),
  WorkspaceColorOption(
    id: 'yellow',
    label: '黄',
    hue: 45,
    saturation: 0.9,
    saturationScale: 0.72,
  ),
  WorkspaceColorOption(id: 'blue', label: '蓝', hue: 217, saturation: 0.85),
  WorkspaceColorOption(id: 'green', label: '绿', hue: 142, saturation: 0.7),
  WorkspaceColorOption(id: 'orange', label: '橙', hue: 24, saturation: 0.95),
  WorkspaceColorOption(id: 'pink', label: '粉', hue: 330, saturation: 0.82),
  WorkspaceColorOption(id: 'purple', label: '紫', hue: 271, saturation: 0.8),
  WorkspaceColorOption(id: 'cyan', label: '青', hue: 187, saturation: 0.85),
];

WorkspaceColorOption? workspaceColorById(String? id) {
  if (id == null || id.isEmpty) return null;
  for (final option in workspaceColorOptions) {
    if (option.id == id) return option;
  }
  return null;
}

Color? workspaceAccentColorOf(String? colorId, Brightness brightness) {
  final option = workspaceColorById(colorId);
  if (option == null) return null;
  final h = option.hue;
  final s = option.effectiveSaturation;
  final lightness = brightness == Brightness.light ? 0.45 : 0.68;
  return _hsl(h, s, lightness);
}

class WorkspaceColorTheme {
  const WorkspaceColorTheme({required this.topBar, required this.sidebar});

  final Gradient topBar;

  final Gradient sidebar;
}

WorkspaceColorTheme? workspaceColorThemeOf(
  String? colorId,
  Brightness brightness,
) {
  final option = workspaceColorById(colorId);
  if (option == null) return null;
  final h = option.hue;
  final s = option.effectiveSaturation;
  final bool isLight = brightness == Brightness.light;

  late final Color topBegin;
  late final Color topEnd;
  late final Color sideBegin;
  late final Color sideEnd;
  if (isLight) {
    topBegin = _hsl(h, s * 0.55, 0.95);
    topEnd = _hsl(h, s * 0.50, 0.93);
    sideBegin = _hsl(h, s * 0.55, 0.945);
    sideEnd = _hsl(h, s * 0.62, 0.905);
  } else {
    topBegin = _hsl(h, s * 0.45, 0.15);
    topEnd = _hsl(h, s * 0.40, 0.125);
    sideBegin = _hsl(h, s * 0.45, 0.135);
    sideEnd = _hsl(h, s * 0.52, 0.105);
  }
  return WorkspaceColorTheme(
    topBar: LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [topBegin, topEnd],
    ),
    sidebar: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [sideBegin, sideEnd],
    ),
  );
}

Color _hsl(double hue, double saturation, double lightness) =>
    HSLColor.fromAHSL(1, hue, saturation.clamp(0.0, 1.0), lightness).toColor();

const LinearGradient _transparentGradient = LinearGradient(
  colors: [Color(0x00000000), Color(0x00000000)],
);

class WorkspaceColorBackground extends StatelessWidget {
  const WorkspaceColorBackground({
    super.key,
    required this.colorId,
    required this.brightness,
    this.vertical = false,
    this.child,
  });

  final String? colorId;

  final Brightness brightness;

  final bool vertical;

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colorTheme = workspaceColorThemeOf(colorId, brightness);
    final target = BoxDecoration(
      gradient: colorTheme == null
          ? _transparentGradient
          : (vertical ? colorTheme.sidebar : colorTheme.topBar),
    );
    return TweenAnimationBuilder<Decoration>(
      tween: DecorationTween(end: target),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      builder: (context, decoration, _) =>
          DecoratedBox(decoration: decoration, child: child),
    );
  }
}

String workspaceColorLabel(AppLocalizations l10n, WorkspaceColorOption option) {
  return switch (option.id) {
    null => l10n.colorDefault,
    'red' => l10n.colorRed,
    'orange' => l10n.colorOrange,
    'yellow' => l10n.colorYellow,
    'green' => l10n.colorGreen,
    'cyan' => l10n.colorCyan,
    'blue' => l10n.colorBlue,
    'purple' => l10n.colorPurple,
    'pink' => l10n.colorPink,
    _ => l10n.colorDefault,
  };
}
