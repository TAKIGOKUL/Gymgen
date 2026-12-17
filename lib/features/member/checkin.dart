import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/scan_frame.dart';
import 'pay.dart';
import 'today.dart';
import 'train.dart';

/// Scans the signed code on the front desk screen. A photo of an old code,
/// another gym's code or a made-up one is turned away.
class CheckInScreen extends StatefulWidget {
  const CheckInScreen({super.key});
  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> {
  List<String>? _wins;
  String? _problem;
  CheckIn? _last;
  bool _busy = false;
  bool _torchOn = false;
  int _wrongAttempts = 0;
  DateTime? _cooldownUntil;
  Timer? _timeoutPrompt;
  MobileScannerController? _cam;

  @override
  void initState() {
    super.initState();
    _timeoutPrompt = Timer(const Duration(seconds: 25), () {
      if (mounted && _wins == null && ModalRoute.of(context)?.isCurrent == true) {
        _typeCode();
      }
    });
  }

  Future<void> _toggleTorch() async {
    setState(() => _torchOn = !_torchOn);
    try {
      await _cam?.toggleTorch();
    } catch (_) {
      // Ignored in test or unavailable hardware.
    }
  }

  static String? explain(CheckIn r, AppState s) => switch (r) {
    CheckIn.done => null,
    CheckIn.already => 'You are already checked in today',
    CheckIn.closed => '${s.gym.name} is closed today',
    CheckIn.lapsed => 'Your membership ended on ${dateText(addDays(s.me.due, s.gymOf(s.me).grace))}. Pay to check in',
    CheckIn.old => 'That code has changed. Scan the screen again',
    CheckIn.otherGym => 'That code is for another gym',
    CheckIn.notOurs => 'That is not a GymGen desk code',
    CheckIn.notMember => 'Only members check in here',
  };

  void _scan(String code) {
    if (_busy || _wins != null) return;
    setState(() => _busy = true);
    final s = context.read<AppState>();
    final before = s.streak(s.me), bounces = s.bounces(s.me);
    final r = s.checkInWith(code);
    if (r != CheckIn.done) {
      setState(() {
        _last = r;
        _problem = explain(r, s);
      });
      // Final answers stay; a bad scan lets the camera try again shortly.
      if (r != CheckIn.already && r != CheckIn.closed && r != CheckIn.lapsed) {
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (mounted) setState(() => _busy = false);
        });
      }
      return;
    }
    buzz();
    _recordWin(s, before, bounces);
  }

  void _recordWin(AppState s, StreakState before, int bounces) {
    final after = s.streak(s.me), n = s.me.visits.length;
    setState(() {
      _busy = false;
      _last = CheckIn.done;
      _wins = [
        if (s.bounces(s.me) > bounces) 'Bounce-back. You missed a plan and still returned',
        if (after.weeks > before.weeks) 'Week ${after.weeks} is safe',
        if (after.perfect && !before.perfect) 'Perfect week, goal reached',
        if (after.freezes > before.freezes) 'You earned a streak freeze',
        if (HabitRules.visitBadges.contains(n)) n == 1 ? 'Badge: first visit' : 'Badge: $n visits',
        if (after.weeks > before.weeks && HabitRules.weekBadges.contains(after.weeks)) 'Badge: ${after.weeks} weeks in a row',
      ];
    });
  }

  void _typeCode() {
    sheet(
      context,
      'Front desk code',
      (ctx) => _OtpCodeSheet(
        cooldownUntil: _cooldownUntil,
        onSubmit: (code) {
          final s = context.read<AppState>();
          final before = s.streak(s.me), bounces = s.bounces(s.me);
          final r = s.checkInWith(code);
          if (r == CheckIn.done) {
            Navigator.pop(ctx);
            _wrongAttempts = 0;
            _cooldownUntil = null;
            buzz();
            _recordWin(s, before, bounces);
            return null;
          }
          if (r == CheckIn.already || r == CheckIn.closed || r == CheckIn.lapsed) {
            Navigator.pop(ctx);
            setState(() {
              _last = r;
              _problem = explain(r, s);
            });
            return null;
          }
          _wrongAttempts++;
          if (_wrongAttempts >= 3) {
            _cooldownUntil = DateTime.now().add(const Duration(seconds: 15));
          }
          return explain(r, s) ?? 'Invalid or expired code';
        },
      ),
    );
  }

  @override
  void dispose() {
    _timeoutPrompt?.cancel();
    _cam?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final wins = _wins;
    return Scaffold(
      backgroundColor: night,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: cream, size: 28),
                ),
              ),
              Expanded(
                child: wins == null
                    ? LayoutBuilder(
                        builder: (context, box) => SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: box.maxHeight),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                ScanFrame(
                                  controller: _cam ??= MobileScannerController(),
                                  onCode: _scan,
                                  paused: _busy || wins != null,
                                  onTorch: _toggleTorch,
                                  torchOn: _torchOn,
                                  onManualCode: _typeCode,
                                  fallbackAction: AppButton('Enter 6-digit desk code', kind: Btn.light, small: true, onTap: _typeCode),
                                ),
                                const SizedBox(height: 30),
                                Text('Scan the code at the front desk', textAlign: TextAlign.center, style: T.h2(cream, size: 24)),
                                const SizedBox(height: 8),
                                Text(
                                  '${s.gym.name} shows a live check-in code at the front desk.',
                                  textAlign: TextAlign.center,
                                  style: T.body(cream.withValues(alpha: 0.75)),
                                ),
                                AnimatedSwitcher(
                                  duration: M.base,
                                  child: _problem == null
                                      ? const SizedBox(height: 56)
                                      : Padding(
                                          key: ValueKey(_problem),
                                          padding: const EdgeInsets.only(top: 16),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                            decoration: sq(color: ember.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(R.m)),
                                            child: Column(
                                              children: [
                                                Text(_problem!, textAlign: TextAlign.center, style: T.title(cream, size: 14)),
                                                if (_last == CheckIn.lapsed) ...[
                                                  const SizedBox(height: 10),
                                                  AppButton('Pay now', small: true, onTap: () => paySheet(context)),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : Center(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TweenAnimationBuilder(
                                tween: Tween(begin: 0.3, end: 1.0),
                                duration: const Duration(milliseconds: 600),
                                curve: Curves.elasticOut,
                                builder: (_, v, child) => Transform.scale(scale: v, alignment: Alignment.centerLeft, child: child),
                                child: Container(
                                  width: 92,
                                  height: 92,
                                  decoration: BoxDecoration(
                                    gradient: limeGradient,
                                    shape: BoxShape.circle,
                                    boxShadow: [BoxShadow(color: G.signature.withValues(alpha: 0.4), blurRadius: 40)],
                                  ),
                                  child: const Icon(Icons.check_rounded, size: 56, color: onLime),
                                ),
                              ),
                              const SizedBox(height: 24),
                              Text('You turned up,', style: T.display(cream, size: 42)),
                              ScriptNameOnDark('${s.me.first}!'),
                              const SizedBox(height: 10),
                              Text(
                                'Visit ${s.me.visits.length}. ${StreakPanel.message(s.streak(s.me))}',
                                style: T.body(cream.withValues(alpha: 0.85), size: 16),
                              ),
                              const SizedBox(height: 22),
                              WeekStrip(s.me, onDark: true),
                              const SizedBox(height: 16),
                              for (final w in wins)
                                Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.star_rounded, color: ember),
                                      const SizedBox(width: 8),
                                      Expanded(child: Text(w, style: T.title(cream, size: 16))),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
              ),
              wins == null
                  ? AppButton('Type the 6-digit code instead', kind: Btn.light, icon: Icons.keyboard_rounded, lead: true, expand: true, onTap: _typeCode)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppButton(
                          "Start Today's Workout",
                          icon: Icons.play_arrow_rounded,
                          expand: true,
                          onTap: () {
                            final w = suggested(s);
                            Navigator.pushReplacement(context, FastPageRoute(builder: (_) => WorkoutPage(w)));
                          },
                        ),
                        const SizedBox(height: 10),
                        AppButton('Done', kind: Btn.light, expand: true, onTap: () => Navigator.pop(context)),
                      ],
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class ScriptNameOnDark extends StatelessWidget {
  final String text;
  const ScriptNameOnDark(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Theme(data: buildTheme(Brightness.dark), child: ScriptName(text, size: 60));
}

class _OtpCodeSheet extends StatefulWidget {
  final DateTime? cooldownUntil;
  final String? Function(String code) onSubmit;
  const _OtpCodeSheet({required this.cooldownUntil, required this.onSubmit});

  @override
  State<_OtpCodeSheet> createState() => _OtpCodeSheetState();
}

class _OtpCodeSheetState extends State<_OtpCodeSheet> {
  final List<TextEditingController> _ctls = List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _nodes = List.generate(6, (_) => FocusNode());
  String? _error;
  Timer? _coolTimer;
  int _coolLeft = 0;

  @override
  void initState() {
    super.initState();
    _syncCooldown(widget.cooldownUntil);
  }

  void _syncCooldown(DateTime? until) {
    _coolTimer?.cancel();
    if (until == null) return;
    final rem = until.difference(DateTime.now()).inSeconds;
    if (rem <= 0) return;
    _coolLeft = rem;
    _coolTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final left = until.difference(DateTime.now()).inSeconds;
      if (left <= 0) {
        t.cancel();
        setState(() => _coolLeft = 0);
      } else {
        setState(() => _coolLeft = left);
      }
    });
  }

  @override
  void dispose() {
    _coolTimer?.cancel();
    for (final c in _ctls) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  String get _code => _ctls.map((c) => c.text.trim()).join();

  void _fillFrom(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    for (var i = 0; i < 6; i++) {
      _ctls[i].text = i < digits.length ? digits[i] : '';
    }
    final next = digits.length.clamp(0, 5);
    _nodes[next].requestFocus();
    setState(() => _error = null);
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) _fillFrom(data!.text!);
  }

  void _submit() {
    if (_coolLeft > 0) return;
    final err = widget.onSubmit(_code);
    if (err != null && mounted) {
      setState(() => _error = err);
      if (err.contains('changed') || err.contains('Invalid')) {
        _syncCooldown(DateTime.now().add(const Duration(seconds: 1)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ready = RegExp(r'^\d{6}$').hasMatch(_code) && _coolLeft == 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Enter the 6-digit code shown under the QR at the front desk.', style: T.body(c.muted, size: 13)),
            ),
            TextButton.icon(
              onPressed: _paste,
              icon: const Icon(Icons.content_paste_rounded, size: 16),
              label: Text('Paste', style: T.title(c.good, size: 12)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < 6; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i == 5 ? 0 : 6),
                  child: TextField(
                    controller: _ctls[i],
                    focusNode: _nodes[i],
                    autofocus: i == 0,
                    textAlign: TextAlign.center,
                    keyboardType: TextInputType.number,
                    style: T.h2(c.ink, size: 20),
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(counterText: '', contentPadding: EdgeInsets.symmetric(vertical: 12)),
                    onChanged: (v) {
                      if (v.length > 1) {
                        _fillFrom(v);
                        return;
                      }
                      if (v.isNotEmpty && i < 5) {
                        _nodes[i + 1].requestFocus();
                      } else if (v.isEmpty && i > 0) {
                        _nodes[i - 1].requestFocus();
                      }
                      setState(() => _error = null);
                    },
                  ),
                ),
              ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: T.body(c.bad, size: 12)),
        ],
        if (_coolLeft > 0) ...[
          const SizedBox(height: 6),
          Text('Too many attempts · wait ${_coolLeft}s', style: T.body(c.warm, size: 12)),
        ],
        const SizedBox(height: 14),
        AppButton('Check in', expand: true, onTap: ready ? _submit : null),
      ],
    );
  }
}
