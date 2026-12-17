import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'auth/auth.dart';

/// The opening moment, every time the app opens or someone signs in: the
/// app's name and the gym's name over the plate, its rings grow and then
/// ripple out, and the home page underneath fades through. One screen.
class LaunchOverlay extends StatefulWidget {
  final VoidCallback onDone;
  const LaunchOverlay({super.key, required this.onDone});
  static const length = Duration(milliseconds: 1600);
  @override
  State<LaunchOverlay> createState() => _LaunchOverlayState();
}

class _LaunchOverlayState extends State<LaunchOverlay> with SingleTickerProviderStateMixin {
  late final _t = AnimationController(vsync: this, duration: LaunchOverlay.length);
  // Coming from the welcome screen the plate is already there, so it carries on from it.
  final _grown = WelcomeScreen.takeHandoff();
  bool _closed = false;
  static final _dark = buildTheme(Brightness.dark);
  Timer? _guard;

  @override
  void initState() {
    super.initState();
    _t.addStatusListener((st) {
      if (st == AnimationStatus.completed) _done();
    });
    // Start after the first frame: home builds underneath in that frame, so
    // starting then keeps the heavy build out of the animation's frames.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _t.forward();
    });
    // Whatever happens to the animation, this screen never stays up.
    _guard = Timer(LaunchOverlay.length + const Duration(seconds: 1), _done);
  }

  void _done() {
    if (_closed || !mounted) return;
    _closed = true;
    widget.onDone();
  }

  /// A tap hurries the end along: it keeps playing, just from the fade.
  void _skip() {
    if (_t.value < 0.86) _t.forward(from: 0.86);
  }

  @override
  void dispose() {
    _guard?.cancel();
    _t.dispose();
    super.dispose();
  }

  static double _span(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final gym = context.select((AppState s) => s.gym.name);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Semantics(
        button: true,
        label: 'GymGen, $gym',
        hint: 'Double tap to continue',
        excludeSemantics: true,
        // Gives the text its proper styling (without it, Flutter underlines it in yellow).
        child: Material(
          type: MaterialType.transparency,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _skip,
            child: RepaintBoundary(child: AnimatedBuilder(
              animation: _t,
              builder: (context, _) {
                final t = _t.value;
                final grow = _grown ? 1.0 : _span(t, 0, 0.32);
                final burst = _span(t, 0.36, 0.9);
                final brand = Curves.easeOutCubic.transform(_span(t, 0, 0.18)) * (1 - Curves.easeIn.transform(_span(t, 0.74, 0.86)));
                return Opacity(
                  opacity: 1 - Curves.easeInOut.transform(_span(t, 0.86, 1)),
                  child: Art(
                    0,
                    radius: 0,
                    height: double.infinity,
                    grow: grow,
                    burst: burst,
                    child: SizedBox.expand(
                      child: SafeArea(
                        child: Padding(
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
                                      // The brand ring, 1.75 times the old 54 dp mark.
                                      Image.asset(
                                        'assets/brand/logo.png',
                                        width: 95,
                                        height: 95,
                                        filterQuality: FilterQuality.medium,
                                        excludeFromSemantics: true,
                                      ),
                                      const SizedBox(height: 18),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text('GymGen', style: T.number(cream, size: 64)),
                                      ),
                                      Theme(data: _dark, child: ScriptName(gym, size: 40)),
                                    ],
                                  ),
                                ),
                              ),
                              const Spacer(flex: 4),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            )),
          ),
        ),
      ),
    );
  }
}
