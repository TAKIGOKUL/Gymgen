import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'today.dart';

/// Scans the signed code on the front desk screen. A photo of an old code,
/// another gym's code or a made-up one is turned away.
class CheckInScreen extends StatefulWidget {
  const CheckInScreen({super.key});
  @override
  State<CheckInScreen> createState() => _CheckInScreenState();
}

class _CheckInScreenState extends State<CheckInScreen> with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);
  List<String>? _wins;
  String? _problem;
  bool _busy = false;
  static final _inTest = Platform.environment.containsKey('FLUTTER_TEST');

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
    _busy = true;
    final s = context.read<AppState>();
    final before = s.streak(s.me), bounces = s.bounces(s.me);
    final r = s.checkInWith(code);
    if (r != CheckIn.done) {
      setState(() => _problem = explain(r, s));
      // Final answers stay; a bad scan lets the camera try again shortly.
      if (r != CheckIn.already && r != CheckIn.closed && r != CheckIn.lapsed) {
        Future.delayed(const Duration(milliseconds: 1500), () => _busy = false);
      }
      return;
    }
    buzz();
    _sweep.stop();
    final after = s.streak(s.me), n = s.me.visits.length;
    setState(
      () => _wins = [
        if (s.bounces(s.me) > bounces) 'Bounce-back. You missed a plan and still returned',
        if (after.weeks > before.weeks) 'Week ${after.weeks} is safe',
        if (after.perfect && !before.perfect) 'Perfect week, goal reached',
        if (after.freezes > before.freezes) 'You earned a streak freeze',
        if (HabitRules.visitBadges.contains(n)) n == 1 ? 'Badge: first visit' : 'Badge: $n visits',
        if (after.weeks > before.weeks && HabitRules.weekBadges.contains(after.weeks)) 'Badge: ${after.weeks} weeks in a row',
      ],
    );
  }

  @override
  void dispose() {
    _sweep.dispose();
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
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox.square(
                            dimension: 250,
                            child: AnimatedBuilder(
                              animation: _sweep,
                              builder: (_, _) => Stack(
                                children: [
                                  Container(
                                    decoration: sq(
                                      borderRadius: BorderRadius.circular(R.xxl),
                                      border: Border.all(color: cream.withValues(alpha: 0.7), width: 3),
                                    ),
                                  ),
                                  Positioned.fill(
                                    child: ClipRSuperellipse(
                                      borderRadius: BorderRadius.circular(R.xxl - 3),
                                      child: _inTest
                                          ? Center(child: Icon(Icons.qr_code_2_rounded, size: 150, color: cream.withValues(alpha: 0.16)))
                                          : MobileScanner(
                                              onDetect: (capture) {
                                                for (final b in capture.barcodes) {
                                                  if (b.rawValue != null) _scan(b.rawValue!);
                                                }
                                              },
                                              errorBuilder: (_, _) => Center(
                                                child: Padding(
                                                  padding: const EdgeInsets.all(20),
                                                  child: Text('Camera is off. Allow it in settings.', textAlign: TextAlign.center, style: T.body(cream)),
                                                ),
                                              ),
                                            ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 18,
                                    right: 18,
                                    top: 24 + 200 * _sweep.value,
                                    child: Container(
                                      height: 3,
                                      decoration: BoxDecoration(color: Palette.dark.accent, borderRadius: BorderRadius.circular(2)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 30),
                          Text('Scan the code at the front desk', textAlign: TextAlign.center, style: T.h2(cream, size: 24)),
                          const SizedBox(height: 8),
                          Text('${s.gym.name} shows a code that changes every 30 seconds.', textAlign: TextAlign.center, style: T.body(cream.withValues(alpha: 0.75))),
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
                                      child: Text(_problem!, textAlign: TextAlign.center, style: T.title(cream, size: 14)),
                                    ),
                                  ),
                          ),
                        ],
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
                                  decoration: const BoxDecoration(
                                    gradient: limeGradient,
                                    shape: BoxShape.circle,
                                    boxShadow: [BoxShadow(color: Color(0x6666FF44), blurRadius: 40)],
                                  ),
                                  child: const Icon(Icons.check_rounded, size: 56, color: onLime),
                                ),
                              ),
                              const SizedBox(height: 24),
                              Text('You turned up,', style: T.display(cream, size: 42)),
                              ScriptNameOnDark('${s.me.first}!'),
                              const SizedBox(height: 10),
                              Text('Visit ${s.me.visits.length}. ${StreakPanel.message(s.streak(s.me))}', style: T.body(cream.withValues(alpha: 0.85), size: 16)),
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
                  ? (s.demo ? AppButton('Demo: scan the desk', icon: Icons.qr_code_scanner_rounded, expand: true, onTap: () => _scan(s.deskCode())) : const SizedBox.shrink())
                  : AppButton('Start training', kind: Btn.light, icon: Icons.arrow_forward_rounded, expand: true, onTap: () => Navigator.pop(context)),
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
