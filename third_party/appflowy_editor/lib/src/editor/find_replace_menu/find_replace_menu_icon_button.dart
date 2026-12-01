import 'package:flutter/material.dart';

const double _iconButtonSize = 30;
const double _iconSize = 15;

class FindAndReplaceMenuIconButton extends StatelessWidget {
  const FindAndReplaceMenuIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.iconSize,
    this.tooltip,
    this.iconButtonKey,
  });

  final Widget icon;
  final VoidCallback? onPressed;
  final double? iconSize;
  final String? tooltip;
  final Key? iconButtonKey;

  @override
  Widget build(BuildContext context) {
    final iconButton = SizedBox(
      width: _iconButtonSize,
      height: _iconButtonSize,
      child: IconButton(
        key: iconButtonKey,
        onPressed: onPressed,
        icon: icon,
        iconSize: iconSize ?? _iconSize,
      ),
    );
    if (tooltip == null) {
      return iconButton;
    }
    return Tooltip(
      waitDuration: const Duration(seconds: 2),
      message: tooltip!,
      child: iconButton,
    );
  }
}
