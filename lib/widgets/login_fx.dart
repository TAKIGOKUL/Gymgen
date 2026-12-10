import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../platform/system.dart';
import '../theme/app_theme.dart';

/// The sign-in moment. Rings grow out from where you tapped while a dotted
/// line runs from the bottom centre up both screen edges, meets at the top,
/// then fills back down to where it started. The app loads underneath.
class LoginFx {
  static final _run = ValueNotifier<_Run?>(null);

  /// Off in widget tests so they need not wait; a test can turn it on.
  static bool enabled = !Platform.environment.containsKey('FLUTTER_TEST');
  static double? _corner;

  /// Plays the effect from [from] (screen point) and calls [during] once the
  /// screen is covered, so the heavy first frame of the app is hidden.
  static void play(BuildContext context, {Offset? from, required VoidCallback during}) {
    if (!enabled || MediaQuery.of(context).disableAnimations || _run.value != null) {
      during();
      return;
    }
    _run.value = _Run(from, during, (_corner ?? 0) > 0 ? _corner! : 28);
  }

  /// Reads the phone's real corner radius once, before anyone signs in.
  static Future<void> warm(double pixelRatio) async => _corner ??= (await System.corner()) / pixelRatio;

  /// Sits above every screen. Put once in MaterialApp.builder.
  static Widget host(Widget child) => Stack(
    children: [
      child,
      ValueListenableBuilder<_Run?>(
        valueListenable: _run,
        builder: (_, run, _) => run == null ? const SizedBox.shrink() : Positioned.fill(child: _Fx(key: ObjectKey(run), run: run, onEnd: () => _run.value = null)),
      ),
    ],
  );
}

class _Run {
  final Offset? from;
  final VoidCallback during;
  final double corner;
  _Run(this.from, this.during, this.corner);
}

class _Fx extends StatefulWidget {
  final _Run run;
  final VoidCallback onEnd;
  const _Fx({super.key, required this.run, required this.onEnd});
  @override
  State<_Fx> createState() => _FxState();
}

class _FxState extends State<_Fx> with SingleTickerProviderStateMixin {
  late final _t = AnimationController(vsync: this, duration: const Duration(milliseconds: 2100));
  bool _called = false;

  @override
  void initState() {
    super.initState();
    _t.addListener(() {
      if (!_called && _t.value >= 0.3) {
        _called = true;
        widget.run.during();
      }
    });
    _t.forward().whenComplete(widget.onEnd);
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _t,
      builder: (_, _) => CustomPaint(painter: _FxPainter(_t.value, widget.run.from, widget.run.corner), size: Size.infinite),
    ),
  );
}

class _FxPainter extends CustomPainter {
  final double t, corner;
  final Offset? from;
  _FxPainter(this.t, this.from, this.corner);

  static double _span(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final fade = 1 - Curves.easeIn.transform(_span(t, 0.8, 1));

    // Backdrop: covers the switch underneath, then lifts away.
    canvas.drawRect(Offset.zero & size, Paint()..color = night.withValues(alpha: 0.94 * Curves.easeOut.transform(_span(t, 0, 0.14)) * fade));

    // Concentric rings, each growing from the tap point to its own size.
    final o = from ?? Offset(w / 2, h * 0.72);
    final far = [Offset.zero, Offset(w, 0), Offset(0, h), Offset(w, h)].map((p) => (p - o).distance).reduce(math.max);
    const rings = 5;
    for (var i = 0; i < rings; i++) {
      final g = Curves.easeOutCubic.transform(_span(t, 0.03 + 0.07 * i, 0.5 + 0.07 * i));
      if (g == 0) continue;
      final r = far * (i + 1) / rings * g;
      canvas.drawCircle(
        o,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 - i * 0.25
          ..color = lime.withValues(alpha: (0.75 - i * 0.11) * fade),
      );
    }
    // A soft core where you tapped.
    canvas.drawCircle(o, 46 * Curves.easeOutBack.transform(_span(t, 0, 0.25)), Paint()
      ..color = lime.withValues(alpha: 0.16 * fade)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));

    // The screen edge: bottom centre to top centre, both sides.
    const inset = 3.0;
    final c = math.max(corner - inset, 4.0);
    final l = Rect.fromLTRB(inset, inset, w - inset, h - inset);
    final left = Path()
      ..moveTo(w / 2, l.bottom)
      ..lineTo(l.left + c, l.bottom)
      ..arcToPoint(Offset(l.left, l.bottom - c), radius: Radius.circular(c))
      ..lineTo(l.left, l.top + c)
      ..arcToPoint(Offset(l.left + c, l.top), radius: Radius.circular(c))
      ..lineTo(w / 2, l.top);
    final right = Path()
      ..moveTo(w / 2, l.bottom)
      ..lineTo(l.right - c, l.bottom)
      ..arcToPoint(Offset(l.right, l.bottom - c), radius: Radius.circular(c), clockwise: false)
      ..lineTo(l.right, l.top + c)
      ..arcToPoint(Offset(l.right - c, l.top), radius: Radius.circular(c), clockwise: false)
      ..lineTo(w / 2, l.top);

    final up = Curves.easeInOutCubic.transform(_span(t, 0.04, 0.42));
    final down = Curves.easeInOutCubic.transform(_span(t, 0.42, 0.74));
    final dot = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = lime.withValues(alpha: fade);
    for (final side in [left, right]) {
      for (final m in side.computeMetrics()) {
        _dashes(canvas, m, dot, from: 0, to: m.length * up, offset: 0);
        // The second row of dots lands in the gaps, from the top back down.
        _dashes(canvas, m, dot, from: m.length * (1 - down), to: m.length, offset: _dash);
      }
    }
  }

  static const _dash = 7.0;

  void _dashes(Canvas canvas, PathMetric m, Paint p, {required double from, required double to, required double offset}) {
    if (to <= from) return;
    for (var d = offset; d < m.length; d += _dash * 2) {
      final a = d, b = math.min(d + _dash * 0.5, m.length);
      if (b < from || a > to) continue;
      canvas.drawPath(m.extractPath(math.max(a, from), math.min(b, to)), p);
    }
  }

  @override
  bool shouldRepaint(_FxPainter old) => old.t != t;
}
