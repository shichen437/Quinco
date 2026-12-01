import 'dart:math' as math;

import 'package:flutter/widgets.dart';

class FilledStar extends StatelessWidget {
  const FilledStar({super.key, this.size = 16});

  static const Color starColor = Color(0xFFFFC107);

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _FilledStarPainter(starColor),
    );
  }
}

class _FilledStarPainter extends CustomPainter {
  _FilledStarPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 * 0.94;
    final innerRadius = radius * 0.382;
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -math.pi / 2 + i * math.pi / 5;
      final r = i.isEven ? radius : innerRadius;
      final point = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _FilledStarPainter oldDelegate) =>
      oldDelegate.color != color;
}
