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

/// Compact 75% round music disc button for Train and its workout pages.
/// Spins clockwise with an NCS-style digital volume ring while music plays.
/// Tap opens the member's music app; touch and hold pauses or resumes music.
class MusicButton extends StatefulWidget {
  final bool showHint;
  final bool active;
  const MusicButton({super.key, this.showHint = false, this.active = true});

  @override
  State<MusicButton> createState() => _MusicButtonState();
}

class _MusicButtonState extends State<MusicButton> with TickerProviderStateMixin, WidgetsBindingObserver {
  /// 75% of the previous 46dp button and 24dp icon.
  static const _discSize = 34.5;
  static const _iconSize = 18.0;
  static const _haloSize = 50.0;

  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  late final AnimationController _viz = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  final LayerLink _hintLink = LayerLink();
  OverlayEntry? _hintEntry;
  Timer? _hintFade;
  Timer? _hintDone;
  bool _hintVisible = false;
  bool _hintShownForVisit = false;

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
      _maybeShowHint();
    } else if (!canRun) {
      // Dismiss any active overlay when pushed behind another route or inactive,
      // without resetting visit state on off-screen tabs during back navigation.
      _clearHint();
    }
    _wasTicking = canRun;
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant MusicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active || oldWidget.showHint != widget.showHint) {
      final canRun = _ticking && widget.active;
      if (!widget.active || !widget.showHint) {
        _hintShownForVisit = false;
        _clearHint();
      }
      if (canRun && (!oldWidget.active || (!oldWidget.showHint && widget.showHint))) {
        _refresh();
        _maybeShowHint();
      }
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
    _clearHint();
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _spin.dispose();
    _viz.dispose();
    super.dispose();
  }

  void _clearHint() {
    _hintFade?.cancel();
    _hintFade = null;
    _hintDone?.cancel();
    _hintDone = null;
    _hintEntry?.remove();
    _hintEntry = null;
    _hintVisible = false;
  }

  void _maybeShowHint() {
    if (!widget.showHint || !widget.active || !_ticking || _hintShownForVisit || !mounted) return;
    final set = context.read<AppState>().musicApp.isNotEmpty;
    if (!set) return;
    _hintShownForVisit = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_ticking ||
          !widget.active ||
          !widget.showHint ||
          ModalRoute.of(context)?.isCurrent == false ||
          context.read<AppState>().musicApp.isEmpty) {
        _hintShownForVisit = false;
        return;
      }
      final overlay = Overlay.maybeOf(context);
      if (overlay == null) return;
      _hintVisible = true;
      _hintEntry?.remove();
      _hintEntry = OverlayEntry(
        builder: (ctx) {
          final c = context.c;
          final bg = c.isLight ? G.abyss : c.card;
          final fg = c.isLight ? cream : c.ink;
          return Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                child: IgnorePointer(
                  child: CompositedTransformFollower(
                    link: _hintLink,
                    targetAnchor: Alignment.bottomRight,
                    followerAnchor: Alignment.topRight,
                    offset: const Offset(0, 6),
                    child: Material(
                      type: MaterialType.transparency,
                      child: AnimatedOpacity(
                        opacity: _hintVisible ? 1 : 0,
                        duration: M.slow,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: sq(
                            color: bg,
                            borderRadius: BorderRadius.circular(R.m),
                            border: Border.all(color: c.line),
                            boxShadow: [BoxShadow(color: shade(0.24), blurRadius: 12, offset: const Offset(0, 4))],
                          ),
                          child: Text('Hold to play or pause', style: T.label(fg, size: 12)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
      overlay.insert(_hintEntry!);
      _hintFade = Timer(const Duration(milliseconds: 2650), () {
        if (!mounted) return;
        _hintVisible = false;
        _hintEntry?.markNeedsBuild();
      });
      _hintDone = Timer(const Duration(seconds: 3), _clearHint);
    });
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
    if (set && widget.showHint && widget.active && _ticking && !_hintShownForVisit) _maybeShowHint();

    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 8),
      child: CompositedTransformTarget(
        link: _hintLink,
        child: Semantics(
          button: true,
          label: set
              ? 'Open ${s.musicLabel}. $stateNote. Hold to pause or play'
              : 'Choose your music app. $stateNote. Hold to pause or play',
          excludeSemantics: true,
          child: RawGestureDetector(
            gestures: {
              // A shorter hold than the usual half second, so pause feels instant.
              LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 300)),
                (g) => g.onLongPress = _toggle,
              ),
              TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                TapGestureRecognizer.new,
                (g) => g.onTap = open,
              ),
            },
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
    final maxSpan = (maxOut - baseR).clamp(2.0, 8.0);
    final energy = (0.28 + volume * 0.72).clamp(0.28, 1.0);

    // Subtle soft equalizer halo ring around the disc.
    canvas.drawCircle(
      center,
      baseR + maxSpan * 0.35 * energy,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = color.withValues(alpha: 0.25),
    );

    final barPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.0;

    for (var i = 0; i < _bars; i++) {
      final a = (i / _bars) * 2 * math.pi + phase * 0.25;
      // Multi-band digital spectrum wave oscillating back and forth radially.
      final w1 = math.sin(i * 0.85 + phase * 2.0);
      final w2 = math.cos(i * 1.4 - phase * 3.0);
      final level = (0.22 + 0.78 * (0.5 + 0.28 * w1 + 0.22 * w2).clamp(0.0, 1.0)) * energy;
      final r1 = baseR;
      final r2 = baseR + maxSpan * level;
      barPaint.color = color.withValues(alpha: 0.45 + 0.55 * level);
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
