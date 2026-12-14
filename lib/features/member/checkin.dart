import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/scan_frame.dart';
import 'pay.dart';
import 'today.dart';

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
    final after = s.streak(s.me), n = s.me.visits.length;
    setState(() {
      _busy = false;
      _last = r;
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
    final ctl = TextEditingController();
    sheet(
      context,
      'Front desk code',
      (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final ok = RegExp(r'^\d{6}$').hasMatch(ctl.text.trim());
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Enter the 6-digit code shown under the QR at the front desk.', style: T.body(ctx.c.muted, size: 13)),
              const SizedBox(height: 12),
              TextField(
                controller: ctl,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                decoration: const InputDecoration(labelText: '6-digit desk code', hintText: '123456'),
                onChanged: (_) => set(() {}),
              ),
              const SizedBox(height: 14),
              AppButton(
                'Check in',
                expand: true,
                onTap: ok
                    ? () {
                        final code = ctl.text.trim();
                        Navigator.pop(ctx);
                        setState(() => _busy = false);
                        _scan(code);
                      }
                    : null,
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  void dispose() {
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
                                ScanFrame(onCode: _scan, paused: _busy || wins != null),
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
