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
  static const length = Duration(seconds: 5);
  @override
  State<LaunchOverlay> createState() => _LaunchOverlayState();
}

class _LaunchOverlayState extends State<LaunchOverlay> with SingleTickerProviderStateMixin {
  late final _t = AnimationController(vsync: this, duration: LaunchOverlay.length);
  // Coming from the welcome screen the plate is already there, so it carries on from it.
  final _grown = WelcomeScreen.takeHandoff();
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _t.forward().whenComplete(_done);
  }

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

  static double _span(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final gym = context.select((AppState s) => s.gym.name);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // A tap skips to the end.
        onTap: () {
          if (_t.value < 0.86) _t.value = 0.86;
        },
        child: AnimatedBuilder(
          animation: _t,
          builder: (context, _) {
            final t = _t.value;
            final grow = _grown ? 1.0 : _span(t, 0, 0.32);
            final burst = _span(t, 0.36, 0.9);
            final words = Curves.easeOutCubic.transform(_span(t, 0.04, 0.24)) * (1 - Curves.easeIn.transform(_span(t, 0.74, 0.86)));
            return Opacity(
              opacity: 1 - Curves.easeInOut.transform(_span(t, 0.86, 1)),
              child: Art(
                0,
                radius: 0,
                height: double.infinity,
                grow: grow,
                burst: burst,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 0, 28, 56),
                    child: Opacity(
                      opacity: words,
                      child: Transform.translate(
                        offset: Offset(0, 18 * (1 - words)),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('GymGen', style: T.display(cream, size: 56)),
                            if (gym.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(gym, style: T.title(cream.withValues(alpha: 0.85), size: 20)),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
