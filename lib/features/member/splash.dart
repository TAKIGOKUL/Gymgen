import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Shown each time the app opens: the app and gym name first, then the tip of
/// the day appears below. It closes by itself after five seconds, or on a tap.
class SplashScreen extends StatefulWidget {
  final VoidCallback onDone;
  const SplashScreen({super.key, required this.onDone});
  static const length = Duration(seconds: 5);
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final _t = AnimationController(vsync: this, duration: SplashScreen.length)
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed) _done();
    })
    ..forward();
  bool _closed = false;

  void _done() {
    if (_closed) return;
    _closed = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  /// 0 to 1 over the part of the five seconds between [a] and [b].
  double _part(double a, double b) => Curves.easeOutCubic.transform(((_t.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final tip = tips[s.today.difference(DateTime(2026)).inDays % tips.length];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: night,
        body: Semantics(
          button: true,
          label: 'GymGen, ${s.gym.name}. Tip of the day: ${tip.$1}. ${tip.$2}',
          hint: 'Double tap to continue',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _done,
            child: Container(
              decoration: const BoxDecoration(gradient: fieldGradient),
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: RadialGradient(center: Alignment(0.8, -0.9), radius: 1.1, colors: [Color(0x6066FF44), Color(0x0066FF44)]),
                ),
                child: CustomPaint(
                  painter: _Plate(_t),
                  child: SafeArea(
                    child: AnimatedBuilder(
                      animation: _t,
                      builder: (context, _) {
                        final brand = _part(0, 0.18), tipIn = _part(0.34, 0.5);
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Spacer(flex: 3),
                              Opacity(
                                opacity: brand,
                                child: Transform.translate(
                                  offset: Offset(0, 24 * (1 - brand)),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 54,
                                        height: 54,
                                        decoration: const BoxDecoration(
                                          gradient: limeGradient,
                                          shape: BoxShape.circle,
                                          boxShadow: [BoxShadow(color: Color(0x6666FF44), blurRadius: 30)],
                                        ),
                                        child: const Icon(Icons.bolt_rounded, color: onLime, size: 32),
                                      ),
                                      const SizedBox(height: 18),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text('GymGen', style: T.number(cream, size: 64)),
                                      ),
                                      Theme(data: buildTheme(Brightness.dark), child: ScriptName(s.gym.name, size: 40)),
                                    ],
                                  ),
                                ),
                              ),
                              const Spacer(flex: 4),
                              Opacity(
                                opacity: tipIn,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Padding(
                                      padding: EdgeInsets.only(top: 1),
                                      child: Icon(Icons.lightbulb_outline_rounded, color: lime, size: 16),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text(tip.$1, style: T.body(cream.withValues(alpha: 0.85), size: 13.5))),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The barbell plate from the workout cards, large behind the brand: rings that settle in.
class _Plate extends CustomPainter {
  final Animation<double> t;
  _Plate(this.t) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final grow = Curves.easeOutCubic.transform((t.value / 0.3).clamp(0.0, 1.0));
    final o = Offset(size.width * 0.92, size.height * 0.2);
    final r = size.width * 0.95 * (0.85 + 0.15 * grow);
    canvas.drawCircle(o, r, Paint()..color = const Color(0xFF66E048).withValues(alpha: 0.10 * grow));
    for (final (k, a, w) in [(1.0, 0.30, 2.0), (0.86, 0.22, 10.0), (0.6, 0.26, 2.0), (0.45, 0.16, 8.0), (0.3, 0.34, 2.0)]) {
      canvas.drawCircle(
        o,
        r * k,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..color = const Color(0xFF66FF44).withValues(alpha: a * grow),
      );
    }
    canvas.drawCircle(o, r * 0.16, Paint()..color = const Color(0xFF66FF44).withValues(alpha: 0.35 * grow));
  }

  @override
  bool shouldRepaint(_Plate old) => false;
}
