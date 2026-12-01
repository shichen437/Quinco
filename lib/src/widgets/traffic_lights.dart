import 'package:flutter/widgets.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:quinco/src/window/window_channel.dart';

class TrafficLights extends StatefulWidget {
  const TrafficLights({super.key, this.diameter = 12, this.spacing = 8});

  final double diameter;

  final double spacing;

  @override
  State<TrafficLights> createState() => _TrafficLightsState();
}

class _TrafficLightsState extends State<TrafficLights> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TrafficLight(
            color: const Color(0xFFFF5F57),
            symbol: LucideIcons.x,
            hovered: _hovered,
            diameter: widget.diameter,
            onTap: WindowControls.close,
          ),
          SizedBox(width: widget.spacing),
          _TrafficLight(
            color: const Color(0xFFFEBC2E),
            symbol: LucideIcons.minus,
            hovered: _hovered,
            diameter: widget.diameter,
            onTap: WindowControls.minimize,
          ),
          SizedBox(width: widget.spacing),
          _TrafficLight(
            color: const Color(0xFF28C840),
            symbol: LucideIcons.plus,
            hovered: _hovered,
            diameter: widget.diameter,
            onTap: WindowControls.maximize,
          ),
        ],
      ),
    );
  }
}

class _TrafficLight extends StatelessWidget {
  const _TrafficLight({
    required this.color,
    required this.symbol,
    required this.hovered,
    required this.diameter,
    required this.onTap,
  });

  final Color color;
  final IconData symbol;
  final bool hovered;
  final double diameter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0x33000000)),
        ),
        alignment: Alignment.center,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: hovered ? 1 : 0,
          child: Icon(
            symbol,
            size: diameter * 0.75,
            color: const Color(0x8A000000),
          ),
        ),
      ),
    );
  }
}
