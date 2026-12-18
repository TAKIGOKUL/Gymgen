import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import 'watch.dart';

/// Play, pause and skip whatever music is playing on the phone, and open the
/// member's own music app. Works with any player that takes media keys.
class Music {
  static const _ch = WatchButton.channel;
  static const _stateCh = MethodChannel('gymgen/music');

  /// Optional test hook overriding live device playback/volume polling.
  @visibleForTesting
  static Future<({bool playing, double volume})> Function()? testState;

  static Future<void> key(String which) async {
    try {
      await _ch.invokeMethod('media', which);
    } on Object {
      // No player to talk to.
    }
  }

  static Future<bool> playing() async => (await state()).playing;

  /// Returns live playback active flag and normalized media stream volume (0..1).
  static Future<({bool playing, double volume})> state() async {
    final override = testState;
    if (override != null) return override();
    try {
      final res = await _stateCh.invokeMethod<Map<Object?, Object?>>('musicState');
      if (res != null) {
        return (playing: res['playing'] == true, volume: ((res['volume'] as num?)?.toDouble() ?? 0.75).clamp(0.0, 1.0));
      }
      return (playing: false, volume: 0.0);
    } on Object {
      return (playing: false, volume: 0.0);
    }
  }
}

/// Compact round music disc button for Train and its workout pages.
/// Spins clockwise with an NCS-style digital volume ring while music plays.
/// Single-tap plays or pauses music; long-press opens the member's music app.
class MusicButton extends StatefulWidget {
  final bool showHint;
  final bool active;
  const MusicButton({super.key, this.showHint = false, this.active = true});

  @override
  State<MusicButton> createState() => _MusicButtonState();
}

class _MusicButtonState extends State<MusicButton> with TickerProviderStateMixin, WidgetsBindingObserver {
  /// Compact 34.5dp disc inside a >=48dp touch target.
  static const _discSize = 34.5;
  static const _iconSize = 18.0;
  static const _haloSize = 58.0;

  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  late final AnimationController _viz = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  Timer? _poll;
  bool _playing = false;
  bool _ticking = true;
  bool _wasTicking = false;
  double _volume = 0.7;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _poll = Timer.periodic(const Duration(milliseconds: 650), (_) => _refresh());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ticking = TickerMode.valuesOf(context).enabled;
    final canRun = _ticking && widget.active;
    if (canRun && !_wasTicking) {
      _refresh();
    }
    _wasTicking = canRun;
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant MusicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      final canRun = _ticking && widget.active;
      if (canRun && !oldWidget.active) _refresh();
      _wasTicking = canRun;
      _syncAnimation();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _spin.dispose();
    _viz.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted || !_ticking || !widget.active) return;
    final st = await Music.state();
    if (!mounted) return;
    if (st.playing != _playing || (st.volume - _volume).abs() > 0.02) {
      setState(() {
        _playing = st.playing;
        _volume = st.volume;
      });
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final quiet = MediaQuery.disableAnimationsOf(context);
    if (_playing && widget.active && !quiet) {
      if (!_spin.isAnimating) _spin.repeat();
      if (!_viz.isAnimating) _viz.repeat();
    } else {
      _spin.stop();
      _viz.stop();
      if (!_playing) _viz.value = 0;
    }
  }

  /// Sends toggle key immediately, then reads updated playback state.
  void _toggle() {
    HapticFeedback.mediumImpact();
    final s = context.read<AppState>();
    Music.key('toggle');
    Future<void>.delayed(const Duration(milliseconds: 350), () async {
      final st = await Music.state();
      if (!mounted) return;
      setState(() {
        _playing = st.playing;
        _volume = st.volume;
      });
      _syncAnimation();
      s.say(st.playing ? 'Music playing' : 'Music paused');
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final set = s.musicApp.isNotEmpty;

    Future<void> open() async {
      if (!set) return pickApp(context, music: true);
      if (!await WatchButton.open(s.musicApp) && context.mounted) {
        s.say('${s.musicLabel} is not on this phone any more');
        pickApp(context, music: true);
      }
    }

    final ringColor = c.isLight ? c.good : lime;
    final stateNote = _playing ? 'Playing' : 'Paused';

    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 8),
      child: Semantics(
        button: true,
        label: set
            ? 'Play or pause music. $stateNote. Hold to open ${s.musicLabel}'
            : 'Play or pause music. $stateNote. Hold to choose your music app',
        excludeSemantics: true,
        child: RawGestureDetector(
          gestures: {
            LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 350)),
              (g) => g.onLongPress = open,
            ),
            TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (g) => g.onTap = () {
                if (!set) {
                  open();
                } else {
                  _toggle();
                }
              },
            ),
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: SizedBox(
              width: _haloSize,
              height: _haloSize,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (_playing)
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _viz,
                        builder: (_, _) => CustomPaint(
                          painter: _NcsVisualizerPainter(
                            phase: _viz.value * 2 * math.pi,
                            volume: _volume,
                            color: ringColor,
                            discRadius: _discSize / 2,
                          ),
                        ),
                      ),
                    ),
                  RotationTransition(
                    turns: _spin,
                    child: Container(
                      width: _discSize,
                      height: _discSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: limeGradient,
                        boxShadow: [
                          BoxShadow(
                            color: lime.withValues(alpha: _playing ? 0.42 : 0.28),
                            blurRadius: _playing ? 12 : 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: CustomPaint(
                        painter: _playing ? const _DiscGroovesPainter() : null,
                        child: const Center(
                          child: Icon(Icons.music_note_rounded, color: onLime, size: _iconSize),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: c.isLight ? G.abyss : c.card,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.bg, width: 1.5),
                      ),
                      child: Icon(
                        _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        size: 10,
                        color: c.isLight ? cream : c.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Subtle rotating vinyl arcs inside the spinning lime disc while playing.
class _DiscGroovesPainter extends CustomPainter {
  const _DiscGroovesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round
      ..color = onLime.withValues(alpha: 0.20);
    canvas.drawArc(Rect.fromCircle(center: center, radius: size.width * 0.38), -0.4, 1.35, false, p);
    canvas.drawArc(Rect.fromCircle(center: center, radius: size.width * 0.38), math.pi - 0.4, 1.35, false, p);
  }

  @override
  bool shouldRepaint(_DiscGroovesPainter old) => false;
}

/// NCS-style radial digital volume bars bouncing around the spinning disc.
class _NcsVisualizerPainter extends CustomPainter {
  final double phase, volume, discRadius;
  final Color color;
  const _NcsVisualizerPainter({
    required this.phase,
    required this.volume,
    required this.color,
    required this.discRadius,
  });

  static const _bars = 24;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxOut = (size.width / 2) - 1.5;
    final baseR = discRadius + 1.5;
    final maxSpan = (maxOut - baseR).clamp(2.0, 10.0);
    final energy = (0.55 + volume * 0.45).clamp(0.55, 1.0);

    // A glow behind the bars, and two rings rippling outward on the beat.
    canvas.drawCircle(
      center,
      baseR + maxSpan * 0.5,
      Paint()
        ..color = color.withValues(alpha: 0.22 * energy)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    for (final off in [0.0, 0.5]) {
      final t = ((phase / (2 * math.pi)) * 2 + off) % 1.0;
      canvas.drawCircle(
        center,
        baseR + (maxOut - baseR + 1) * t,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * (1 - t) + 0.6
          ..color = color.withValues(alpha: 0.7 * (1 - t) * energy),
      );
    }

    final barPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.8;

    for (var i = 0; i < _bars; i++) {
      final a = (i / _bars) * 2 * math.pi + phase * 0.25;
      // Multi-band digital spectrum wave oscillating back and forth radially.
      final w1 = math.sin(i * 0.85 + phase * 2.0);
      final w2 = math.cos(i * 1.4 - phase * 3.0);
      final level = (0.22 + 0.78 * (0.5 + 0.28 * w1 + 0.22 * w2).clamp(0.0, 1.0)) * energy;
      final r1 = baseR;
      final r2 = baseR + maxSpan * level;
      barPaint.color = color.withValues(alpha: (0.7 + 0.3 * level).clamp(0.0, 1.0));
      canvas.drawLine(
        Offset(center.dx + math.cos(a) * r1, center.dy + math.sin(a) * r1),
        Offset(center.dx + math.cos(a) * r2, center.dy + math.sin(a) * r2),
        barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_NcsVisualizerPainter old) => old.phase != phase || old.volume != volume || old.color != color;
}
