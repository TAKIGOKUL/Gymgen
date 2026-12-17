import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common.dart';

/// "New circle" glyph: an open ring with a plus in its bottom-right quadrant.
/// Distinct from person_add (adding a member).
class CircleAddIcon extends StatelessWidget {
  final double size;
  final Color? color;
  const CircleAddIcon({super.key, this.size = 21, this.color});
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _CircleAddPainter(color ?? context.c.ink),
  );
}

class _CircleAddPainter extends CustomPainter {
  final Color color;
  _CircleAddPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final stroke = w * 0.1;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final c = Offset(w * 0.44, w * 0.44);
    final r = w * 0.36;
    // Ring with a gap in the bottom-right quadrant, where the plus sits.
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), 0.55, 6.28 - 1.65, false, p);
    final pc = Offset(w * 0.78, w * 0.78);
    final h = w * 0.18;
    canvas.drawLine(pc - Offset(h, 0), pc + Offset(h, 0), p);
    canvas.drawLine(pc - Offset(0, h), pc + Offset(0, h), p);
  }

  @override
  bool shouldRepaint(_CircleAddPainter old) => old.color != color;
}

/// Header action matching RoundIcon, using the circle-add glyph.
class CircleAddButton extends StatelessWidget {
  final String tip;
  final VoidCallback onTap;
  const CircleAddButton({super.key, required this.tip, required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8),
    child: IconButton(
      tooltip: tip,
      onPressed: Taps.wrap('icon:$tip', onTap),
      style: IconButton.styleFrom(
        backgroundColor: context.c.control,
        elevation: context.c.isLight ? 3 : 0,
        shadowColor: const Color(0x8822601F),
        fixedSize: const Size(48, 48),
        shape: squircle(R.l),
      ),
      icon: const CircleAddIcon(),
    ),
  );
}

/// IconTile counterpart for list rows.
class CircleAddTile extends StatelessWidget {
  const CircleAddTile({super.key});
  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: sq(color: context.c.surface, borderRadius: BorderRadius.circular(R.m)),
    child: const CircleAddIcon(size: 20),
  );
}
