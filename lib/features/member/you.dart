import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../logic/insights.dart';
import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../auth/auth.dart';
import 'shop.dart';

void paySheet(BuildContext context) {
  final s = context.read<AppState>();
  sheet(context, 'Pay ₹${money(s.me.fee)}', (ctx) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('${s.me.plan} plan at ${s.gym.name}. Your fee goes straight to your gym.', style: T.body(ctx.c.muted)),
      const SizedBox(height: 16),
      AppButton('Demo: pay by UPI', expand: true, icon: Icons.arrow_forward_rounded, onTap: () {
        s.pay(s.me, 'UPI');
        Navigator.pop(ctx);
      }),
      const SizedBox(height: 10),
      Text('No money moves in the demo. To pay cash, see the front desk.', style: T.body(ctx.c.muted, size: 13)),
    ],
  ));
}

class YouTab extends StatelessWidget {
  const YouTab({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final me = s.me, st = s.streak(me);
    final paid = s.payments.where((p) => p.personId == me.id).toList()..sort((a, b) => b.at.compareTo(a.at));
    final nextGoal = goalFor(addDays(weekOf(s.now), 7), me.goals);
    Widget stat(String v, String l) => Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(v, style: T.h1(c.ink, size: 30)), Text(l, style: T.body(c.muted, size: 13))]),
    );
    return TabPage(
      title: '',
      script: me.name,
      over: me.isTrainer ? 'Trainer at ${s.gym.name}' : s.gym.name,
      actions: [Avatar(me, size: 50)],
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                stat('${me.visits.length}', 'visits, ever'),
                stat('${st.best}', 'best streak'),
                stat('${st.perfectWeeks}', 'perfect weeks'),
                stat('${s.bounces(me)}', 'bounce-backs'),
              ]),
              const Head('Attendance'),
              VisitCalendar(me),
              const Head('Badges'),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final n in HabitRules.visitBadges) _Badge(n == 1 ? 'First visit' : '$n visits', me.visits.length >= n),
                for (final n in HabitRules.weekBadges) _Badge('$n weeks', st.best >= n),
              ]),
              const Head('Weekly goal'),
              Text('${st.goal} days this week${nextGoal == st.goal ? '' : ', $nextGoal from Monday'}. Two visits always keep your streak.', style: T.body(c.muted)),
              const SizedBox(height: 10),
              GoalPicker(value: nextGoal, onChanged: s.setGoal),
              if (suggestedGoal(me.visits, me.goals, s.now) case final g?) ...[
                const SizedBox(height: 12),
                Panel(
                  color: c.goodBg,
                  child: Row(children: [
                    Expanded(child: Text(g > nextGoal ? 'You have been beating your goal for weeks. Try $g days?' : 'A goal of $g days fits your last month better. You can always raise it.', style: T.title(c.good, size: 14))),
                    const SizedBox(width: 10),
                    AppButton('Set $g', small: true, onTap: () => s.setGoal(g)),
                  ]),
                ),
              ],
              const SizedBox(height: 8),
              _Switch('Pause this week', 'For illness, travel or exams. No freeze is used.', st.paused, (_) => s.togglePause()),
              if (!me.isTrainer) ...[
                const Head('Membership'),
                Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${me.plan}, ₹${money(me.fee)}', style: T.title(c.ink, size: 17)),
                          Text('${s.overdue(me) ? 'Was due' : 'Paid until'} ${dateText(me.due)}', style: T.body(s.overdue(me) ? c.bad : c.muted)),
                        ]),
                      ),
                      AppButton('Pay', small: true, onTap: () => paySheet(context)),
                    ]),
                  ]),
                ),
                for (final p in paid.take(4))
                  Line(lead: const IconTile(Icons.receipt_outlined), title: '₹${money(p.amount)} by ${p.method}', sub: 'Receipt, ${dateText(p.at)}', trail: Icon(Icons.check_rounded, color: c.good)),
              ],
              const Head('Reminders'),
              Text('At most one a day, only on days you planned, never after you check in. Sending starts with the live version.', style: T.body(c.muted)),
              _Switch('Before my usual time', 'Around ${s.usualTime}', s.streakAlerts, (v) => s.setAlerts(streak: v)),
              _Switch('Buddies', 'Mentions and plans from your crew', s.buddyAlerts, (v) => s.setAlerts(buddy: v)),
              _Switch('Gym announcements', 'Closures and changes', s.gymAlerts, (v) => s.setAlerts(gym: v)),
              const Head('Appearance'),
              const ThemePicker(),
              const Head('More'),
              Line(title: 'My orders', onTap: () => push(context, const OrdersPage())),
              const Line(title: 'What your gym can see', sub: 'Your visits, fee status, weekly goal and days away. Crew chats stay inside the crew.'),
              const SizedBox(height: 18),
              const SessionButtons(),
            ],
          ),
        ),
      ],
    );
  }
}

class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Segments(options: const [(ThemeMode.light, 'Light'), (ThemeMode.dark, 'Dark'), (ThemeMode.system, 'Phone setting')], value: s.themeMode, onChanged: s.setTheme);
  }
}

class SessionButtons extends StatelessWidget {
  const SessionButtons({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    return Row(children: [
      Expanded(child: AppButton('Switch role', kind: Btn.outline, small: true, expand: true, onTap: s.signOut)),
      const SizedBox(width: 8),
      Expanded(
        child: AppButton('Reset demo', kind: Btn.outline, small: true, expand: true, onTap: () => sheet(context, 'Reset the demo?', (ctx) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Everything you added on this phone is replaced with fresh sample data.', style: T.body(ctx.c.muted)),
            const SizedBox(height: 16),
            AppButton('Reset demo', expand: true, onTap: () {
              Navigator.pop(ctx);
              s.resetDemo();
            }),
          ],
        ))),
      ),
    ]);
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final bool won;
  const _Badge(this.text, this.won);
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      label: '$text, ${won ? 'earned' : 'not yet'}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: won ? c.ink : null, borderRadius: BorderRadius.circular(12), border: won ? null : Border.all(color: c.line)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(won ? Icons.star_rounded : Icons.star_outline_rounded, size: 17, color: won ? ember : c.muted),
          const SizedBox(width: 6),
          Text(text, style: T.title(won ? c.bg : c.muted, size: 13)),
        ]),
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  final String title, sub;
  final bool on;
  final ValueChanged<bool> onChanged;
  const _Switch(this.title, this.sub, this.on, this.onChanged);
  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    activeThumbColor: Colors.white,
    activeTrackColor: accentFill,
    title: Text(title, style: T.title(context.c.ink)),
    subtitle: Text(sub, style: T.body(context.c.muted, size: 13)),
    value: on,
    onChanged: onChanged,
  );
}

class VisitCalendar extends StatefulWidget {
  final Person p;
  const VisitCalendar(this.p, {super.key});
  @override
  State<VisitCalendar> createState() => _VisitCalendarState();
}

class _VisitCalendarState extends State<VisitCalendar> {
  int _back = 0;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final month = DateTime(s.today.year, s.today.month - _back);
    final st = s.streak(widget.p);
    final lastDay = DateTime(month.year, month.month + 1, 0);
    final weeks = [for (var w = weekOf(month); !w.isAfter(lastDay); w = addDays(w, 7)) w];
    final days = {for (final v in widget.p.visits) dayOf(v)};
    final count = days.where((d) => d.year == month.year && d.month == month.month).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('${monthNames[month.month - 1]}, $count ${count == 1 ? 'visit' : 'visits'}', style: T.title(c.ink))),
        IconButton(tooltip: 'Earlier month', onPressed: _back >= 11 ? null : () => setState(() => _back++), icon: const Icon(Icons.chevron_left_rounded)),
        IconButton(tooltip: 'Later month', onPressed: _back == 0 ? null : () => setState(() => _back--), icon: const Icon(Icons.chevron_right_rounded)),
      ]),
      Row(children: [for (final d in 'MTWTFSS'.split('')) Expanded(child: Center(child: Text(d, style: T.label(c.muted, size: 12))))]),
      const SizedBox(height: 6),
      for (final w in weeks) _week(context, s, st, w, month, days),
      const SizedBox(height: 8),
      Wrap(spacing: 16, runSpacing: 6, children: [
        _key(context, accentFill, 'Visit'),
        _key(context, _band(c), 'Week in your streak'),
        if (st.frozenWeeks.isNotEmpty) _key(context, _ice(c), 'Saved by a freeze'),
      ]),
    ]);
  }

  static Color _band(Palette c) => c.accent.withValues(alpha: 0.2);
  static Color _ice(Palette c) => const Color(0xFF5B98B0).withValues(alpha: 0.32);

  Widget _key(BuildContext context, Color color, String text) => Row(mainAxisSize: MainAxisSize.min, children: [
    Container(width: 14, height: 14, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(5))),
    const SizedBox(width: 6),
    Text(text, style: T.body(context.c.muted, size: 13)),
  ]);

  /// Days from the neighbouring months stay visible so a streak week is whole.
  Widget _week(BuildContext context, AppState s, StreakState st, DateTime w, DateTime month, Set<DateTime> days) {
    final c = context.c;
    final inStreak = st.streakWeeks.contains(w);
    return Semantics(
      label: inStreak ? 'Week in your streak' : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 5),
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(color: st.frozenWeeks.contains(w) ? _ice(c) : (inStreak ? _band(c) : null), borderRadius: BorderRadius.circular(15)),
        child: Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Builder(builder: (_) {
                final d = addDays(w, i);
                final hit = days.contains(d);
                return Center(
                  child: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: hit ? accentFill : null,
                      borderRadius: BorderRadius.circular(12),
                      border: d == s.today ? Border.all(color: c.ink, width: 2) : null,
                    ),
                    child: Fixed(max: 1.2, child: Text('${d.day}', style: T.title(hit ? Colors.white : (d.month == month.month ? c.ink : c.muted), size: 13))),
                  ),
                );
              }),
            ),
        ]),
      ),
    );
  }
}
