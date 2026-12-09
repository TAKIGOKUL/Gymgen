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
    final me = s.me, st = s.streak(me);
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
              const SizedBox(height: 14),
              Panel(
                child: Column(children: [
                  VisitCalendar(me),
                  const SizedBox(height: 6),
                  Align(alignment: Alignment.centerRight, child: _GoalButton(goal: st.goal, next: nextGoal, paused: st.paused)),
                ]),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: _Stat(Icons.local_fire_department_rounded, ember, '${st.weeks}', 'streak')),
                  const SizedBox(width: 8),
                  Expanded(child: _Stat(Icons.bolt_rounded, const Color(0xFF2E961A), '${{for (final v in me.visits) dayOf(v)}.length}', 'visits')),
                  const SizedBox(width: 8),
                  Expanded(child: _Stat(Icons.workspace_premium_rounded, const Color(0xFF3F7EC9), '${st.perfectWeeks}', 'perfect')),
                  const SizedBox(width: 8),
                  Expanded(
                    child: s.inLeague
                        ? _Stat(Icons.emoji_events_rounded, const Color(0xFFE0A100), '${s.score(me)}%', 'league')
                        : _Stat(Icons.emoji_events_outlined, const Color(0xFFE0A100), 'Join', 'league', onTap: () => s.setLeague(true)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              BadgeShelf(badgesOf(s, me)),
              if (!me.isTrainer) ...[const SizedBox(height: 16), const MembershipCard()],
              if (s.inLeague) ...[const Head('Gym league'), const LeagueCard()],
              const SizedBox(height: 30),
            ],
          ),
        ),
      ],
    );
  }
}

List<Achievement> badgesOf(AppState s, Person p) =>
    achievementsFor(visits: p.visits, st: s.streak(p), bounces: s.bounces(p), friends: s.friendships.where((f) => f.split('|').contains(p.id)).length);

/// Earned badges as tiny icons, for next to a name.
class MiniBadges extends StatelessWidget {
  final Person p;
  const MiniBadges(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final won = badgesOf(context.watch<AppState>(), p).where((a) => a.earned).toList();
    if (won.isEmpty) return const SizedBox.shrink();
    return Semantics(
      label: '${won.length} badges',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final a in won.take(4)) Padding(padding: const EdgeInsets.only(left: 3), child: Icon(Medal.icons[a.id], size: 14, color: Medal.tone(a.tier))),
      ]),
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
        color: Color.alphaBlend(tone.withValues(alpha: 0.09), c.card),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: Column(
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, color: tone, size: 16),
                  const SizedBox(width: 3),
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: T.number(c.ink, size: 18)))),
                ]),
                const SizedBox(height: 2),
                Fixed(child: Text(label, maxLines: 1, style: T.body(c.muted, size: 11.5))),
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
            GoalPicker(value: next, max: s.openDays(s.gymId), onChanged: s.setGoal),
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
/// Plan, fee status and Pay. Plans open only when asked.
class MembershipCard extends StatelessWidget {
  const MembershipCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final me = s.me, due = s.dueIn(me);
    final (tone, text) = due < 0
        ? (c.bad, 'Due ${dateText(me.due)}')
        : due <= 5
        ? (c.warm, due == 0 ? 'Due today' : 'Due in $due ${due == 1 ? 'day' : 'days'}')
        : (c.muted, 'Paid until ${dateText(me.due)}');
    Widget link(String text, Color col, VoidCallback onTap) => InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(text, style: T.title(col, size: 13.5))),
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: tone.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.card_membership_rounded, color: tone == c.muted ? c.good : tone, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${me.plan} · ₹${money(me.fee)}', style: T.title(c.ink, size: 16)),
                    const SizedBox(height: 2),
                    Text(text, style: T.body(tone, size: 13)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AppButton('Pay', small: true, kind: due <= 5 ? Btn.primary : Btn.outline, onTap: () => paySheet(context)),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 58, top: 6),
            child: Wrap(spacing: 20, children: [
              link('Change plan', c.good, () => _plans(context)),
              link('Receipts', c.muted, () => _receipts(context)),
            ]),
          ),
        ],
      ),
    );
  }

  void _plans(BuildContext context) => sheet(context, 'Change plan', (ctx) => Consumer<AppState>(
    builder: (ctx, s, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PlanPicker(plans: s.gym.plans, value: s.me.plan, onChanged: (p) => s.setPlan(s.me, p)),
        const SizedBox(height: 10),
        Text('Starts from your next payment', style: T.body(ctx.c.muted, size: 13)),
      ],
    ),
  ));

  void _receipts(BuildContext context) {
    final s = context.read<AppState>();
    final paid = s.payments.where((p) => p.personId == s.meId).toList()..sort((a, b) => b.at.compareTo(a.at));
    sheet(
      context,
      'Receipts',
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (paid.isEmpty) Text('No payments yet', style: T.body(ctx.c.muted)),
          for (final p in paid.take(12))
            Line(lead: const IconTile(Icons.receipt_outlined), title: '₹${money(p.amount)} · ${p.method}', sub: dateText(p.at), trail: Icon(Icons.check_rounded, color: ctx.c.good)),
        ],
      ),
    );
  }
}

/// Settings as a short menu. Each row opens its own small page.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    Widget more(String v) => Row(mainAxisSize: MainAxisSize.min, children: [Text(v, style: T.body(c.muted, size: 13.5)), Icon(Icons.chevron_right_rounded, color: c.muted)]);
    return SubPage(
      title: 'Settings',
      children: [
        const SizedBox(height: 6),
        Line(lead: const IconTile(Icons.person_outline_rounded), title: 'Account', trail: more(s.me.phone.isEmpty ? '' : '+91 ${s.me.phone}'), onTap: () => push(context, const _AccountPage())),
        Line(lead: const IconTile(Icons.notifications_none_rounded), title: 'Notifications', trail: more(''), onTap: () => push(context, const _NotifyPage())),
        Line(lead: const IconTile(Icons.contrast_rounded), title: 'Theme', trail: const ThemePicker()),
        Line(lead: const IconTile(Icons.lock_outline_rounded), title: 'Privacy', trail: more(''), onTap: () => push(context, const _PrivacyPage()), last: true),
        const SizedBox(height: 24),
        const SessionButtons(),
      ],
    );
  }
}

class _AccountPage extends StatelessWidget {
  const _AccountPage();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return SubPage(title: 'Account', children: [
      Line(lead: const IconTile(Icons.phone_iphone_rounded), title: s.me.phone.isEmpty ? 'No phone number' : '+91 ${s.me.phone}', sub: 'Sign-in number'),
      Line(lead: const IconTile(Icons.storefront_outlined), title: s.gym.name, sub: 'Gym', last: true),
    ]);
  }
}

class _NotifyPage extends StatelessWidget {
  const _NotifyPage();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return SubPage(title: 'Notifications', children: [
      _Switch('Workout reminder', 'Around ${s.usualTime}', s.streakAlerts, (v) => s.setAlerts(streak: v)),
      _Switch('Friends', 'Plans and requests', s.buddyAlerts, (v) => s.setAlerts(buddy: v)),
      _Switch('Gym', 'Closures and changes', s.gymAlerts, (v) => s.setAlerts(gym: v)),
    ]);
  }
}

class _PrivacyPage extends StatelessWidget {
  const _PrivacyPage();
  @override
  Widget build(BuildContext context) => SubPage(title: 'Privacy', children: [
    const Line(lead: IconTile(Icons.storefront_outlined), title: 'Your gym sees', sub: 'Visits, fees, goal'),
    const Line(lead: IconTile(Icons.group_outlined), title: 'Friends see', sub: 'Plans, check-ins, badges'),
    const Line(lead: IconTile(Icons.photo_camera_outlined), title: 'Instants', sub: 'Your gym only, 48 hours'),
    const Line(lead: IconTile(Icons.forum_outlined), title: 'Crew chats', sub: 'Members only', last: true),
  ]);
}

/// Sun, moon and auto as one small switch.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    const modes = [(ThemeMode.light, Icons.light_mode_rounded, 'Light'), (ThemeMode.dark, Icons.dark_mode_rounded, 'Dark'), (ThemeMode.system, Icons.brightness_auto_rounded, 'Phone setting')];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(18)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final (m, icon, label) in modes)
          Semantics(
            button: true,
            selected: s.themeMode == m,
            label: label,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: () => s.setTheme(m),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 36,
                height: 30,
                decoration: BoxDecoration(color: s.themeMode == m ? c.card : null, borderRadius: BorderRadius.circular(15)),
                child: Icon(icon, size: 17, color: s.themeMode == m ? c.ink : c.muted),
              ),
            ),
          ),
      ]),
    );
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
          child: AppButton(
            'Switch role',
            kind: Btn.outline,
            small: true,
            expand: true,
            onTap: () {
              Navigator.of(context).popUntil((r) => r.isFirst);
              s.signOut();
            },
          ),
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
                      Navigator.of(context).popUntil((r) => r.isFirst);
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

/// Earned badges in one quiet row. Tap for all of them.
class BadgeShelf extends StatelessWidget {
  final List<Achievement> all;
  const BadgeShelf(this.all, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final won = all.where((a) => a.earned).toList();
    return Semantics(
      button: true,
      label: 'Badges, ${won.length} of ${all.length}',
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _all(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Text('Badges', style: T.title(c.ink, size: 15)),
              const SizedBox(width: 12),
              Expanded(child: Wrap(spacing: 6, runSpacing: 6, children: [for (final a in won) Medal(a, size: 30)])),
              Text('${won.length}/${all.length}', style: T.body(c.muted, size: 13)),
              Icon(Icons.chevron_right_rounded, color: c.muted, size: 20),
            ],
          ),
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
                Medal(a, size: 40),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.tier > 1 ? '${a.title} ×${a.tier}' : a.title, style: T.title(a.earned ? c.ink : c.muted, size: 15)),
                      Text(a.what, style: T.body(c.muted, size: 12.5)),
                      if (a.next != null) ...[
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(value: a.value / a.next!, minHeight: 4, color: Medal.tone(a.tier + 1), backgroundColor: c.surface),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(a.next == null ? 'Max' : '${a.value}/${a.next}', style: T.body(c.muted, size: 12.5)),
              ],
            ),
          ),
      ],
    );
  });
}

/// A flat, tinted badge. Colour shows the tier, a small number shows ×2 and up.
class Medal extends StatelessWidget {
  final Achievement a;
  final double size;
  const Medal(this.a, {super.key, this.size = 30});

  static const icons = {
    'visits': Icons.directions_run_rounded,
    'streak': Icons.local_fire_department_rounded,
    'perfect': Icons.star_rounded,
    'bounce': Icons.replay_rounded,
    'early': Icons.wb_twilight_rounded,
    'friends': Icons.diversity_3_rounded,
  };
  static const _tones = [Color(0xFFB8662B), Color(0xFF7D8A94), Color(0xFFD39400), Color(0xFF2E961A)];
  static Color tone(int tier) => _tones[(tier.clamp(1, 4)) - 1];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = a.tier;
    final col = t == 0 ? c.muted : tone(t);
    return Semantics(
      label: t == 0 ? '${a.title}, not earned yet' : '${a.title}, tier $t',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(color: t == 0 ? c.surface : col.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(size * 0.32)),
              child: Icon(t == 0 ? Icons.lock_outline_rounded : icons[a.id], size: size * 0.56, color: col),
            ),
            if (t > 1)
              Positioned(
                right: -3,
                bottom: -3,
                child: Container(
                  width: 14,
                  height: 14,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: col, shape: BoxShape.circle, border: Border.all(color: c.bg, width: 1.5)),
                  child: Fixed(child: Text('$t', style: T.label(Colors.white, size: 8.5))),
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
