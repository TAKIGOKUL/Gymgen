import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../logic/insights.dart';
import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'checkin.dart';
import 'train.dart';
import 'instants.dart';
import 'notifications.dart';
import 'people.dart';
import 'you.dart';
import '../../widgets/deck.dart';

/// Next workout in a simple rotation, based on what was trained longest ago.
Workout suggested(AppState s) {
  if (s.me.visits.length < 6) return workouts.first;
  int age(String m) => s.muscleAge(s.meId!, m) ?? 99;
  final options = [('push', age('Chest')), ('pull', age('Back')), ('legs', age('Legs'))]..sort((a, b) => b.$2 - a.$2);
  return workouts.firstWhere((w) => w.id == options.first.$1);
}

/// Says why this workout was picked, so the choice can be trusted.
String? reason(AppState s, Workout w) {
  final muscle = const {'push': 'Chest', 'pull': 'Back', 'legs': 'Legs'}[w.id];
  if (muscle == null) return null;
  final age = s.muscleAge(s.meId!, muscle);
  final verb = muscle == 'Legs' ? 'have' : 'has';
  return age == null ? 'You have not logged ${muscle.toLowerCase()} yet.' : 'Picked because your ${muscle.toLowerCase()} $verb rested $age ${age == 1 ? 'day' : 'days'}.';
}

/// The one suggestion that matters now, with one button to act on it.
class NextMove extends StatelessWidget {
  const NextMove({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final a = s.advice;
    final tomorrow = addDays(s.today, 1);
    final (label, act) = switch (a.move) {
      Move.join => ('Join ${a.time}', () => s.setIntent(s.today, Going.coming, a.time!)),
      Move.plan => (a.time!.isEmpty ? "I'm coming" : 'Coming ${a.time}', () => s.setIntent(s.today, Going.coming, a.time!)),
      Move.rest => ('Rest today', () => s.setIntent(s.today, Going.rest)),
      Move.planTomorrow => ('Tomorrow ${a.time}', () => s.setIntent(tomorrow, Going.coming, a.time!)),
      Move.restTomorrow => ('Rest tomorrow', () => s.setIntent(tomorrow, Going.rest)),
      Move.none => ('', () {}),
    };
    final setAlready = (a.move == Move.planTomorrow || a.move == Move.restTomorrow) && s.intentOf(s.me, tomorrow).$1 != Going.none;
    final (plan, time) = s.intentOf(s.me, tomorrow);
    final title = setAlready ? (plan == Going.rest ? 'Tomorrow is a rest day' : 'See you tomorrow${time.isEmpty ? '' : ' at $time'}') : a.title;
    final resting = a.move == Move.rest || a.move == Move.restTomorrow;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (a.buddyId != null)
                Avatar(s.person(a.buddyId!), size: 42)
              else
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: c.goodBg, borderRadius: BorderRadius.circular(14)),
                  child: Icon(resting ? Icons.bedtime_outlined : Icons.bolt_rounded, color: c.good),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: T.title(c.ink, size: 16.5)),
                    const SizedBox(height: 2),
                    Text(setAlready ? 'You can change it under Your people today.' : a.body, style: T.body(c.muted)),
                  ],
                ),
              ),
            ],
          ),
          if (a.move != Move.none && !setAlready) ...[
            const SizedBox(height: 12),
            AppButton(
              label,
              small: true,
              expand: true,
              onTap: () {
                buzz();
                act();
              },
            ),
          ],
        ],
      ),
    );
  }
}

class TodayTab extends StatefulWidget {
  const TodayTab({super.key});
  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  final _deck = PageController(viewportFraction: 0.93);
  int _page = 0;
  bool? _wasDone;

  @override
  void dispose() {
    _deck.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final me = s.me;
    final w = suggested(s);
    final done = s.visitedOn(me, s.today);
    // Right after checking in, slide over to today's workout.
    if (_wasDone == false && done) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_deck.hasClients) _deck.animateToPage(1, duration: const Duration(milliseconds: 650), curve: Curves.easeOutCubic);
      });
    }
    _wasDone = done;
    final cards = [StreakPanel(me), _WorkoutCard(w), const NextMove()];
    return Stack(
      children: [
        Positioned.fill(
          child: TabPage(
            title: 'Hi',
            script: me.first,
            over: dateText(s.now),
            actions: [bell(context)],
            children: [
              if (!me.isTrainer) const FeeBanner(),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20 - Deck.gap - 6),
                child: Deck(controller: _deck, onPage: (i) => setState(() => _page = i), children: cards),
              ),
              const SizedBox(height: 12),
              Dots(count: cards.length, at: _page),
              Padding(padding: pad, child: const PeopleToday()),
              const SizedBox(height: 96),
            ],
          ),
        ),
        if (me.approved) const Positioned.fill(child: InstantsBubble()),
      ],
    );
  }
}

/// Second card: what to train today and why.
class _WorkoutCard extends StatelessWidget {
  final Workout w;
  const _WorkoutCard(this.w);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final why = reason(s, w);
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.fitness_center_rounded, size: 18, color: c.good),
              const SizedBox(width: 6),
              Expanded(child: Text("Today's workout", style: T.title(c.good, size: 14))),
              if (s.visitedOn(s.me, s.today)) Tag.raw('Checked in', c.goodBg, c.good),
            ],
          ),
          const SizedBox(height: 10),
          WorkoutCard(w, height: 210),
          if (why != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(why, style: T.body(c.muted)),
            ),
        ],
      ),
    );
  }
}

/// Fee reminder that slides in from five days before the due date.
class FeeBanner extends StatelessWidget {
  const FeeBanner({super.key});
  static const from = 5;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final me = s.me, due = s.dueIn(me);
    if (due > from) return const SizedBox.shrink();
    final late = due < 0;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      builder: (_, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, -16 * (1 - t)), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Panel(
          color: late ? c.badBg : c.warmBg,
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            children: [
              Icon(late ? Icons.error_outline_rounded : Icons.event_rounded, color: late ? c.bad : c.warm),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      late
                          ? 'Fee was due ${dateText(me.due)}'
                          : due == 0
                          ? 'Fee due today'
                          : 'Fee due in $due ${due == 1 ? 'day' : 'days'}',
                      style: T.title(c.ink),
                    ),
                    Text('₹${money(me.fee)}, ${me.plan.toLowerCase()} plan', style: T.body(c.muted, size: 13)),
                  ],
                ),
              ),
              AppButton('Pay', small: true, kind: Btn.dark, onTap: () => paySheet(context)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The biggest thing on screen: streak, week and check-in.
class StreakPanel extends StatelessWidget {
  final Person p;
  const StreakPanel(this.p, {super.key});

  static String message(StreakState st) {
    if (st.paused) return 'This week is paused. Rest well.';
    if (st.perfect) return 'Perfect week. Anything more is a bonus.';
    if (st.secured) return 'Streak kept. ${st.toGoal} more for a perfect week.';
    if (st.done == 0 && st.weeks == 0) return 'Your first visit starts everything.';
    return '${st.toKeep} more ${st.toKeep == 1 ? 'visit keeps' : 'visits keep'} your streak this week.';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final st = s.streak(p);
    final done = s.visitedOn(p, s.now);
    return Hero2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Fixed(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (st.weeks > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12, right: 4),
                    child: Icon(Icons.local_fire_department_rounded, size: 44, color: st.paused ? const Color(0xFF9CCBE0) : ember),
                  ),
                TweenAnimationBuilder(
                  tween: Tween(begin: 0.0, end: st.weeks.toDouble()),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => Text('${v.round()}', style: T.number(cream, size: 78)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomLeft,
                      child: Text('week\nstreak', style: T.h2(cream, size: 20)),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Semantics(
                    label: '${st.freezes} streak freezes',
                    excludeSemantics: true,
                    child: Row(
                      children: [
                        const Icon(Icons.ac_unit_rounded, size: 18, color: Color(0xFF9CCBE0)),
                        const SizedBox(width: 4),
                        Text('${st.freezes}', style: T.title(cream)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(message(st), style: T.body(cream.withValues(alpha: 0.85), size: 15)),
          const SizedBox(height: 18),
          WeekStrip(p, onDark: true),
          const SizedBox(height: 18),
          done
              ? Container(
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded, color: lime, size: 20),
                      const SizedBox(width: 8),
                      Text('Checked in today', style: T.title(cream)),
                    ],
                  ),
                )
              : AppButton('Check in', icon: Icons.qr_code_scanner_rounded, expand: true, onTap: () => push(context, const CheckInScreen())),
        ],
      ),
    );
  }
}
