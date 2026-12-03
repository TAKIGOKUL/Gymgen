import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
      title: me.name,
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
                          Text('${s.overdue(me) ? 'Was due' : 'Paid until'} ${dateText(me.due)}', style: T.body(s.overdue(me) ? c.accent : c.muted)),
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
        decoration: BoxDecoration(color: won ? c.ink : null, borderRadius: BorderRadius.circular(12), border: Border.all(color: won ? c.ink : c.line)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(won ? Icons.star_rounded : Icons.star_outline_rounded, size: 17, color: won ? const Color(0xFFE0A050) : c.muted),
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
    final count = DateTime(month.year, month.month + 1, 0).day;
    final lead = month.weekday - 1;
    final visits = widget.p.visits.where((v) => v.year == month.year && v.month == month.month).map((v) => v.day).toSet();
    return Column(children: [
      Row(children: [
        Expanded(child: Text('${monthNames[month.month - 1]}, ${visits.length} ${visits.length == 1 ? 'visit' : 'visits'}', style: T.title(c.ink))),
        IconButton(tooltip: 'Earlier month', onPressed: _back >= 11 ? null : () => setState(() => _back++), icon: const Icon(Icons.chevron_left_rounded)),
        IconButton(tooltip: 'Later month', onPressed: _back == 0 ? null : () => setState(() => _back--), icon: const Icon(Icons.chevron_right_rounded)),
      ]),
      for (var r = 0; r * 7 < lead + count; r++)
        Row(children: [
          for (var i = r * 7; i < r * 7 + 7; i++)
            Expanded(
              child: i < lead || i >= lead + count
                  ? const SizedBox(height: 42)
                  : Container(
                      height: 36,
                      margin: const EdgeInsets.all(3),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: visits.contains(i - lead + 1) ? accentFill : null,
                        borderRadius: BorderRadius.circular(11),
                        border: DateTime(month.year, month.month, i - lead + 1) == s.today ? Border.all(color: c.ink, width: 1.6) : null,
                      ),
                      child: Text('${i - lead + 1}', style: T.title(visits.contains(i - lead + 1) ? Colors.white : c.muted, size: 13)),
                    ),
            ),
        ]),
    ]);
  }
}
