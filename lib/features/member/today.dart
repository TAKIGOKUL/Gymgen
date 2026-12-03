import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'checkin.dart';
import 'crew.dart';
import 'train.dart';
import 'you.dart';

/// Next workout in a simple rotation, based on what was trained longest ago.
Workout suggested(AppState s) {
  if (s.me.visits.length < 6) return workouts.first;
  int age(String m) => s.muscleAge(s.meId!, m) ?? 99;
  final options = [('push', age('Chest')), ('pull', age('Back')), ('legs', age('Legs'))]..sort((a, b) => b.$2 - a.$2);
  return workouts.firstWhere((w) => w.id == options.first.$1);
}

class TodayTab extends StatelessWidget {
  const TodayTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final me = s.me;
    final w = suggested(s);
    final pinned = s.myNews.where((n) => n.pinned).firstOrNull;
    final tip = tips[s.today.difference(DateTime(2026)).inDays % tips.length];
    final due = s.dueIn(me);
    return TabPage(
      title: 'Hi ${me.first}',
      over: dateText(s.now),
      actions: [
        RoundIcon(Icons.notifications_none_rounded, tip: 'Announcements', badge: s.unread, onTap: () => push(context, const NewsPage())),
      ],
      children: [
        const SizedBox(height: 14),
        Padding(padding: pad, child: StreakPanel(me)),
        if (s.missedPlan(me) && !s.streak(me).paused)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Panel(
              color: c.goodBg,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Plans change. When is the next one?', style: T.title(c.good, size: 16)),
                const SizedBox(height: 2),
                Text('Come back soon and it counts as a bounce-back.', style: T.body(c.good)),
              ]),
            ),
          ),
        if (s.myCrews.isNotEmpty) Padding(padding: pad, child: _CrewToday(s.myCrews.first)) else Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Panel(
            onTap: () => s.go(1),
            child: const Line(last: true, lead: IconTile(Icons.group_add_outlined), title: 'Bring one gym buddy', sub: 'It is easier to turn up when someone is waiting.'),
          ),
        ),
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (s.role == Role.member) ...[
                const Head("Today's workout"),
                WorkoutCard(w, height: 210),
              ],
              if (!me.isTrainer && due <= 7) ...[
                const SizedBox(height: 14),
                Panel(
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(due < 0 ? 'Membership fee was due ${dateText(me.due)}' : due == 0 ? 'Membership fee is due today' : 'Membership fee due in $due ${due == 1 ? 'day' : 'days'}', style: T.title(c.ink)),
                        Text('₹${money(me.fee)}, ${me.plan.toLowerCase()} plan', style: T.body(c.muted, size: 13)),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    AppButton('Pay', small: true, kind: Btn.dark, onTap: () => paySheet(context)),
                  ]),
                ),
              ],
              if (pinned != null) ...[
                const Head('From your gym'),
                NewsCard(pinned),
              ],
              const Head('Tip of the day'),
              Text(tip.$1, style: T.title(c.ink, size: 17)),
              const SizedBox(height: 3),
              Text(tip.$2, style: T.body(c.muted)),
            ],
          ),
        ),
      ],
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
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: const Color(0xFF201E1D), borderRadius: BorderRadius.circular(24), border: Border.all(color: cream.withValues(alpha: 0.08))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Fixed(
            child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              TweenAnimationBuilder(
                tween: Tween(begin: 0.0, end: st.weeks.toDouble()),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => Text('${v.round()}', style: T.display(cream, size: 84)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Text('week\nstreak', style: T.h2(cream, size: 20)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  label: '${st.freezes} streak freezes',
                  excludeSemantics: true,
                  child: Row(children: [
                    const Icon(Icons.ac_unit_rounded, size: 18, color: Color(0xFF9CCBE0)),
                    const SizedBox(width: 4),
                    Text('${st.freezes}', style: T.title(cream)),
                  ]),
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
                  decoration: BoxDecoration(color: const Color(0xFF1F3A31), borderRadius: BorderRadius.circular(16)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.check_circle_rounded, color: Color(0xFF7CC9AC), size: 20),
                    const SizedBox(width: 8),
                    Text('Checked in today', style: T.title(const Color(0xFF7CC9AC))),
                  ]),
                )
              : AppButton('Check in', icon: Icons.qr_code_scanner_rounded, expand: true, onTap: () => push(context, const CheckInScreen())),
        ],
      ),
    );
  }
}

class _CrewToday extends StatelessWidget {
  final Crew crew;
  const _CrewToday(this.crew);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final others = crew.members.where((id) => id != s.meId).map(s.person).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Head('${crew.name} today', action: 'Open crew', onAction: () => s.go(s.role == Role.trainer ? 2 : 1)),
        for (final p in others.take(3)) PlanLine(p, s.today),
        const SizedBox(height: 14),
        MyPlan(day: s.today),
      ],
    );
  }
}
