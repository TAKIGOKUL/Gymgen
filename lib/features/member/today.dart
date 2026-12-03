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
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (a.buddyId != null)
              Avatar(s.person(a.buddyId!), size: 42)
            else
              Container(width: 42, height: 42, decoration: BoxDecoration(color: c.goodBg, borderRadius: BorderRadius.circular(14)), child: Icon(resting ? Icons.bedtime_outlined : Icons.bolt_rounded, color: c.good)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: T.title(c.ink, size: 16.5)),
                const SizedBox(height: 2),
                Text(setAlready ? 'You can change it in your crew.' : a.body, style: T.body(c.muted)),
              ]),
            ),
          ]),
          if (a.move != Move.none && !setAlready) ...[
            const SizedBox(height: 12),
            AppButton(label, small: true, expand: true, onTap: () {
              buzz();
              act();
            }),
          ],
        ],
      ),
    );
  }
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
      title: 'Hi',
      script: me.first,
      over: dateText(s.now),
      actions: [
        RoundIcon(Icons.notifications_none_rounded, tip: 'Announcements', badge: s.unread, onTap: () => push(context, const NewsPage())),
      ],
      children: [
        const SizedBox(height: 14),
        Padding(padding: pad, child: StreakPanel(me)),
        const Padding(padding: EdgeInsets.fromLTRB(20, 14, 20, 0), child: NextMove()),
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
                if (reason(s, w) case final why?) Padding(padding: const EdgeInsets.only(top: 8), child: Text(why, style: T.body(c.muted))),
              ],
              if (!me.isTrainer && due <= 7) ...[
                const SizedBox(height: 14),
                Panel(
                  color: due < 0 ? c.badBg : c.warmBg,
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
    return Hero2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Fixed(
            child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (st.weeks > 0) Padding(padding: const EdgeInsets.only(bottom: 12, right: 4), child: Icon(Icons.local_fire_department_rounded, size: 44, color: st.paused ? const Color(0xFF9CCBE0) : ember)),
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
                  child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomLeft, child: Text('week\nstreak', style: T.h2(cream, size: 20))),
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
                  decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(16)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.check_circle_rounded, color: lime, size: 20),
                    const SizedBox(width: 8),
                    Text('Checked in today', style: T.title(cream)),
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
