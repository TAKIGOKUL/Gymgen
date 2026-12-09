import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../logic/achievements.dart';
import '../../logic/insights.dart';
import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../auth/auth.dart';
import 'crew.dart';

void paySheet(BuildContext context) {
  final s = context.read<AppState>();
  sheet(
    context,
    'Pay ₹${money(s.me.fee)}',
    (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${s.me.plan} plan at ${s.gym.name}. Your fee goes straight to your gym.', style: T.body(ctx.c.muted)),
        const SizedBox(height: 16),
        AppButton(
          'Demo: pay by UPI',
          expand: true,
          icon: Icons.arrow_forward_rounded,
          onTap: () {
            s.pay(s.me, 'UPI');
            Navigator.pop(ctx);
          },
        ),
        const SizedBox(height: 10),
        Text('No money moves in the demo. To pay cash, see the front desk.', style: T.body(ctx.c.muted, size: 13)),
      ],
    ),
  );
}

class YouTab extends StatelessWidget {
  const YouTab({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final me = s.me, st = s.streak(me);
    final ach = achievementsFor(visits: me.visits, st: st, bounces: s.bounces(me), friends: s.friends.length);
    final nextGoal = goalFor(addDays(weekOf(s.now), 7), me.goals);
    return TabPage(
      title: '',
      script: me.name,
      over: me.isTrainer ? 'Trainer at ${s.gym.name}' : s.gym.name,
      actions: [RoundIcon(Icons.settings_outlined, tip: 'Settings', onTap: () => push(context, const SettingsPage()))],
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              BadgeShelf(ach),
              if (!me.isTrainer) ...[const SizedBox(height: 18), const MembershipCard()],
              const Head('Statistics'),
              Row(
                children: [
                  Expanded(child: _Stat(Icons.local_fire_department_rounded, ember, '${st.weeks}', st.weeks == 1 ? 'week streak' : 'week streak')),
                  const SizedBox(width: 10),
                  Expanded(child: _Stat(Icons.bolt_rounded, const Color(0xFF2E961A), '${{for (final v in me.visits) dayOf(v)}.length}', 'total visits')),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _Stat(Icons.workspace_premium_rounded, const Color(0xFF3F7EC9), '${st.perfectWeeks}', 'perfect weeks')),
                  const SizedBox(width: 10),
                  Expanded(
                    child: s.inLeague
                        ? _Stat(Icons.emoji_events_rounded, const Color(0xFFE0A100), '${s.score(me)}%', 'league score')
                        : _Stat(Icons.emoji_events_outlined, const Color(0xFFE0A100), 'Join', 'the gym league', onTap: () => s.setLeague(true)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text('Best streak ${st.best} ${st.best == 1 ? 'week' : 'weeks'}, ${s.bounces(me)} bounce-${s.bounces(me) == 1 ? 'back' : 'backs'}', style: T.body(c.muted, size: 13)),
              const SizedBox(height: 26),
              Row(
                children: [
                  Expanded(child: Text('Attendance', style: T.h2(c.ink, size: 21))),
                  _GoalButton(goal: st.goal, next: nextGoal, paused: st.paused),
                ],
              ),
              const SizedBox(height: 10),
              Panel(child: VisitCalendar(me)),
              if (s.inLeague) ...[const Head('Gym league'), const LeagueCard()],
              const SizedBox(height: 30),
            ],
          ),
        ),
      ],
    );
  }
}

/// Duolingo-style number tile.
class _Stat extends StatelessWidget {
  final IconData icon;
  final Color tone;
  final String value, label;
  final VoidCallback? onTap;
  const _Stat(this.icon, this.tone, this.value, this.label, {this.onTap});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      label: '$value $label',
      button: onTap != null,
      excludeSemantics: true,
      child: Material(
        color: Color.alphaBlend(tone.withValues(alpha: 0.10), c.card),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: tone.withValues(alpha: 0.28), width: 1.5),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: tone.withValues(alpha: 0.18), shape: BoxShape.circle),
                  child: Icon(icon, color: tone, size: 24),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(value, style: T.number(c.ink, size: 26)),
                      ),
                      Text(label, maxLines: 2, style: T.body(c.muted, size: 12.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GoalButton extends StatelessWidget {
  final int goal, next;
  final bool paused;
  const _GoalButton({required this.goal, required this.next, required this.paused});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      label: paused ? 'Weekly goal, paused this week' : 'Weekly goal, $goal days',
      excludeSemantics: true,
      child: Material(
        color: c.goodBg,
        borderRadius: BorderRadius.circular(99),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: () => goalSheet(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(paused ? Icons.pause_circle_outline_rounded : Icons.flag_rounded, size: 18, color: c.good),
                const SizedBox(width: 6),
                Text(paused ? 'Paused' : 'Goal $goal/week${next == goal ? '' : ', $next next'}', style: T.title(c.good, size: 13.5)),
                const SizedBox(width: 4),
                Icon(Icons.edit_outlined, size: 15, color: c.good),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void goalSheet(BuildContext context) {
  sheet(
    context,
    'Weekly goal',
    (ctx) => Consumer<AppState>(
      builder: (ctx, s, _) {
        final c = ctx.c;
        final me = s.me, st = s.streak(me);
        final next = goalFor(addDays(weekOf(s.now), 7), me.goals);
        final g = suggestedGoal(me.visits, me.goals, s.now);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${st.goal} days this week. A change starts on Monday. Two visits always keep your streak.', style: T.body(c.muted)),
            const SizedBox(height: 14),
            GoalPicker(value: next, onChanged: s.setGoal),
            if (g != null && g != next) ...[
              const SizedBox(height: 12),
              Panel(
                color: c.goodBg,
                child: Row(
                  children: [
                    Expanded(child: Text(g > next ? 'You have been beating your goal for weeks. Try $g days?' : 'A goal of $g days fits your last month better.', style: T.title(c.good, size: 14))),
                    const SizedBox(width: 10),
                    AppButton('Set $g', small: true, onTap: () => s.setGoal(g)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 6),
            _Switch('Pause this week', 'For illness, travel or exams. No freeze is used.', st.paused, (_) => s.togglePause()),
          ],
        );
      },
    ),
  );
}

/// Plan, due date, pay, and switching to another plan.
class MembershipCard extends StatelessWidget {
  const MembershipCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final me = s.me, due = s.dueIn(me);
    final (tone, bg, text) = due < 0
        ? (c.bad, c.badBg, 'Fee was due ${dateText(me.due)}')
        : due <= 5
        ? (c.warm, c.warmBg, due == 0 ? 'Fee due today' : 'Fee due in $due ${due == 1 ? 'day' : 'days'}')
        : (c.muted, c.card, 'Paid until ${dateText(me.due)}');
    return Panel(
      color: bg == c.card ? null : bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(gradient: fieldGradient, borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.card_membership_rounded, color: cream, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${me.plan} plan, ₹${money(me.fee)}', style: T.title(c.ink, size: 16.5)),
                    Text(text, style: T.body(tone, size: 13.5)),
                  ],
                ),
              ),
              AppButton('Pay', small: true, kind: due <= 5 ? Btn.primary : Btn.outline, onTap: () => paySheet(context)),
            ],
          ),
          const SizedBox(height: 14),
          Text('Change plan', style: T.title(c.ink, size: 14)),
          const SizedBox(height: 8),
          PlanPicker(plans: s.gym.plans, value: me.plan, onChanged: (p) => s.setPlan(me, p)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text('A new plan starts from your next payment.', style: T.body(c.muted, size: 12.5))),
              TextButton(
                onPressed: () => _receipts(context),
                child: Text('Receipts', style: T.title(c.good, size: 13)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _receipts(BuildContext context) {
    final s = context.read<AppState>();
    final paid = s.payments.where((p) => p.personId == s.meId).toList()..sort((a, b) => b.at.compareTo(a.at));
    sheet(
      context,
      'Receipts',
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (paid.isEmpty) Text('No payments yet.', style: T.body(ctx.c.muted)),
          for (final p in paid.take(12))
            Line(
              lead: const IconTile(Icons.receipt_outlined),
              title: '₹${money(p.amount)} by ${p.method}',
              sub: dateText(p.at),
              trail: Icon(Icons.check_rounded, color: ctx.c.good),
            ),
        ],
      ),
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    return SubPage(
      title: 'Settings',
      children: [
        const Head('Account'),
        Line(lead: const IconTile(Icons.phone_iphone_rounded), title: s.me.phone.isEmpty ? 'No phone number' : '+91 ${s.me.phone}', sub: 'Your phone number is how you sign in'),
        const Head('Reminders'),
        Text('At most one a day, only on days you planned, never after you check in. Sending starts with the live version.', style: T.body(c.muted)),
        _Switch('Before my usual time', 'Around ${s.usualTime}', s.streakAlerts, (v) => s.setAlerts(streak: v)),
        _Switch('Buddies', 'Mentions, plans and friend requests', s.buddyAlerts, (v) => s.setAlerts(buddy: v)),
        _Switch('Gym announcements', 'Closures and changes', s.gymAlerts, (v) => s.setAlerts(gym: v)),
        if (!s.me.isTrainer) const Line(title: 'Fee reminders', sub: 'Shown on your home page from 5 days before the due date. Always on.'),
        const Head('Appearance'),
        const ThemePicker(),
        const Head('Privacy'),
        const Line(title: 'What your gym can see', sub: 'Your visits, fee status, weekly goal and days away. Crew chats stay inside the crew.'),
        const Line(title: 'Instants', sub: 'Photos are seen only by your gym, cannot be screenshotted in the app, and are deleted after 48 hours.', last: true),
        const SizedBox(height: 18),
        const SessionButtons(),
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
    return Row(
      children: [
        Expanded(
          child: AppButton('Switch role', kind: Btn.outline, small: true, expand: true, onTap: s.signOut),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: AppButton(
            'Reset demo',
            kind: Btn.outline,
            small: true,
            expand: true,
            onTap: () => sheet(
              context,
              'Reset the demo?',
              (ctx) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Everything you added on this phone is replaced with fresh sample data.', style: T.body(ctx.c.muted)),
                  const SizedBox(height: 16),
                  AppButton(
                    'Reset demo',
                    expand: true,
                    onTap: () {
                      Navigator.pop(ctx);
                      s.resetDemo();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Profile badges, shown the way GitHub shows achievements.
class BadgeShelf extends StatelessWidget {
  final List<Achievement> all;
  const BadgeShelf(this.all, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final won = all.where((a) => a.earned).toList();
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _all(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            if (won.isEmpty)
              Expanded(child: Text('Check in once to earn your first badge', style: T.body(c.muted)))
            else
              Expanded(child: Wrap(spacing: 10, runSpacing: 10, children: [for (final a in won) Medal(a, size: 46)])),
            Text('${won.length}/${all.length}', style: T.title(c.muted, size: 13)),
            Icon(Icons.chevron_right_rounded, color: c.muted),
          ],
        ),
      ),
    );
  }

  void _all(BuildContext context) => sheet(context, 'Badges', (ctx) {
    final c = ctx.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final a in all)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Medal(a, size: 54),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.tier > 1 ? '${a.title} x${a.tier}' : a.title, style: T.title(a.earned ? c.ink : c.muted, size: 16)),
                      Text(a.what, style: T.body(c.muted, size: 13)),
                      if (a.next != null) ...[
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(value: a.value / a.next!, minHeight: 6, color: const Color(0xFF2E961A), backgroundColor: c.surface),
                        ),
                        const SizedBox(height: 3),
                        Text('${a.value} of ${a.next} for ${a.earned ? 'the next tier' : 'this badge'}', style: T.body(c.muted, size: 12)),
                      ] else
                        Text('Highest tier', style: T.title(c.good, size: 12.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  });
}

class Medal extends StatelessWidget {
  final Achievement a;
  final double size;
  const Medal(this.a, {super.key, this.size = 46});

  static const _icons = {
    'visits': Icons.directions_run_rounded,
    'streak': Icons.local_fire_department_rounded,
    'perfect': Icons.star_rounded,
    'bounce': Icons.replay_rounded,
    'early': Icons.wb_twilight_rounded,
    'friends': Icons.diversity_3_rounded,
  };
  static const _tiers = [
    [Color(0xFFF2B98A), Color(0xFFB8662B)],
    [Color(0xFFF1F4F6), Color(0xFF8E9AA3)],
    [Color(0xFFFFE892), Color(0xFFD89A00)],
    [Color(0xFF9DFF85), Color(0xFF1F7A14)],
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = a.tier;
    return Semantics(
      label: t == 0 ? '${a.title}, not earned yet' : '${a.title}, tier $t',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size + 6,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: t == 0 ? null : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: _tiers[t - 1]),
                color: t == 0 ? c.surface : null,
                border: Border.all(color: c.card, width: 2.5),
                boxShadow: t == 0 ? null : [BoxShadow(color: _tiers[t - 1][1].withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Icon(t == 0 ? Icons.lock_outline_rounded : _icons[a.id], size: size * 0.5, color: t == 0 ? c.muted : Colors.white),
            ),
            if (t > 1)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: c.ink,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: c.card, width: 1.5),
                  ),
                  child: Fixed(child: Text('x$t', style: T.label(c.bg, size: 10))),
                ),
              ),
          ],
        ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(monthNames[month.month - 1], style: T.h2(c.ink, size: 18)),
                  Text('$count ${count == 1 ? 'visit' : 'visits'}', style: T.body(c.muted, size: 13)),
                ],
              ),
            ),
            IconButton(tooltip: 'Earlier month', onPressed: _back >= 11 ? null : () => setState(() => _back++), icon: const Icon(Icons.chevron_left_rounded)),
            IconButton(tooltip: 'Later month', onPressed: _back == 0 ? null : () => setState(() => _back--), icon: const Icon(Icons.chevron_right_rounded)),
          ],
        ),
        Row(
          children: [
            for (final d in 'MTWTFSS'.split(''))
              Expanded(
                child: Center(child: Text(d, style: T.label(c.muted, size: 12))),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (final w in weeks) _week(context, s, st, w, month, days),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [_key(context, accentFill, 'Visit'), _key(context, _band(c), 'Week in your streak'), if (st.frozenWeeks.isNotEmpty) _key(context, _ice(c), 'Saved by a freeze')],
        ),
      ],
    );
  }

  static Color _band(Palette c) => const Color(0xFF66FF44).withValues(alpha: 0.16);
  static Color _ice(Palette c) => const Color(0xFF5B98B0).withValues(alpha: 0.32);

  Widget _key(BuildContext context, Color color, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(5)),
      ),
      const SizedBox(width: 6),
      Text(text, style: T.body(context.c.muted, size: 13)),
    ],
  );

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
        child: Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Builder(
                  builder: (_) {
                    final d = addDays(w, i);
                    final hit = days.contains(d);
                    return Center(
                      child: Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: hit ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3DB025), Color(0xFF105008)]) : null,
                          shape: BoxShape.circle,
                          boxShadow: hit ? const [BoxShadow(color: Color(0x332E961A), blurRadius: 6, offset: Offset(0, 2))] : null,
                          border: d == s.today ? Border.all(color: c.ink, width: 2) : null,
                        ),
                        child: Fixed(max: 1.2, child: Text('${d.day}', style: T.title(hit ? Colors.white : (d.month == month.month ? c.ink : c.muted), size: 13))),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
