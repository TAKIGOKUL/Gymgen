import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A one-shot burst of confetti falling over its child.
class Confetti extends StatefulWidget {
  final Widget child;
  const Confetti({super.key, required this.child});
  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..forward();
  final _bits = List.generate(90, (i) => _Bit(Random(i * 7919 + DateTime.now().millisecond)));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
    widget.child,
    Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(animation: _c, builder: (context, _) => CustomPaint(painter: _ConfettiPainter(_bits, _c.value))),
      ),
    ),
  ]);
}

class _Bit {
  final double x, speed, drift, spin, size, delay;
  final Color color;
  static const _colors = [G.signature, G.bright, Colors.white, Color(0xFFFFD54A), Color(0xFF7BD6C0), Color(0xFFFF8A5B)];
  _Bit(Random r)
    : x = r.nextDouble(),
      speed = .7 + r.nextDouble() * .6,
      drift = (r.nextDouble() - .5) * .3,
      spin = (r.nextDouble() - .5) * 14,
      size = 6 + r.nextDouble() * 7,
      delay = r.nextDouble() * .25,
      color = _colors[r.nextInt(_colors.length)];
}

class _ConfettiPainter extends CustomPainter {
  final List<_Bit> bits;
  final double t;
  _ConfettiPainter(this.bits, this.t);
  @override
  void paint(Canvas canvas, Size size) {
    for (final b in bits) {
      final p = ((t - b.delay) / (1 - b.delay)).clamp(0.0, 1.0);
      if (p <= 0) continue;
      final y = -20 + (size.height + 40) * p * b.speed;
      final x = size.width * (b.x + b.drift * sin(p * pi * 2));
      final paint = Paint()..color = b.color.withValues(alpha: p > .85 ? (1 - p) / .15 : 1);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(b.spin * p);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: b.size, height: b.size * .5), const Radius.circular(1.5)), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter o) => o.t != t;
}
