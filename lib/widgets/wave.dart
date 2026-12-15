import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../data.dart';

/// Green gradient header with two animated waves.
class WaveHeader extends StatefulWidget {
  final double height;
  final Widget? child;
  const WaveHeader({super.key, this.height = 220, this.child});

  @override
  State<WaveHeader> createState() => _WaveHeaderState();
}

class _WaveHeaderState extends State<WaveHeader> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [kGreen, Color(0xFF1B5E20)],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => CustomPaint(
                painter: WavePainter(_c.value, kLightGreen.withOpacity(.55), 14, .72),
              ),
            ),
          ),
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => CustomPaint(
                painter: WavePainter(_c.value + .5, Colors.white.withOpacity(.85), 10, .86),
              ),
            ),
          ),
          if (widget.child != null) Center(child: widget.child),
        ],
      ),
    );
  }
}

class WavePainter extends CustomPainter {
  final double t;
  final Color color;
  final double amp;
  final double level;

  WavePainter(this.t, this.color, this.amp, this.level);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, size.height);
    for (double x = 0; x <= size.width; x += 4) {
      final y = size.height * level +
          amp * math.sin((x / size.width) * 2 * math.pi + t * 2 * math.pi) +
          amp * .5 * math.sin((x / size.width) * 4 * math.pi - t * 2 * math.pi);
      path.lineTo(x, y);
    }
    path
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(WavePainter old) => old.t != t || old.color != color;
}
