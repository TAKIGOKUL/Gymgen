import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../logic/achievements.dart';
import '../../logic/insights.dart';
import '../../logic/streak.dart';
import '../../data/onboarding_fields.dart' show weekdays;
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../services/share.dart';
import '../../widgets/common.dart';
import '../../widgets/kit.dart';
import '../../widgets/deck.dart';
import '../../widgets/face.dart';
import '../auth/auth.dart';
import '../owner/more.dart' show GymGenCard;
import 'crew.dart';
import 'pay.dart';
import 'train.dart' show MusclesCard;
import 'watch.dart';

class YouTab extends StatefulWidget {
  const YouTab({super.key});
  @override
  State<YouTab> createState() => _YouTabState();
}

class _YouTabState extends State<YouTab> {
  int _view = 0;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final me = s.me, st = s.streak(me);
    final visits = {for (final v in me.visits) dayOf(v)}.length;
    Future<void> photo() async {
      final p = await takeFacePhoto(context);
      if (p != null) s.setPhoto(p);
    }

    final phone = me.phone.length >= 4 ? '•••• ${me.phone.substring(me.phone.length - 4)}' : '';
    return TabPage(
      title: '',
      leading: const WatchButton(),
      actions: [
        RoundIcon(Icons.settings_outlined, tip: 'Settings', onTap: () => push(context, const SettingsPage())),
        const SizedBox(width: 8),
        RoundIcon(Icons.logout_rounded, tip: 'Log out', onTap: s.signOut),
      ],
      children: [
        Padding(
          padding: pad,
          child: _ProfileHeader(
            me: me,
            sub: [me.isTrainer ? 'Trainer at ${s.gym.name}' : s.gym.name, if (phone.isNotEmpty) phone].join('  ·  '),
            onPhoto: photo,
            onSettings: () => push(context, const SettingsPage()),
          ),
        ),
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: S.card),
              if (s.myComeback case final back?) ...[
                Panel(
                  color: c.goodBg,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.wb_sunny_outlined, color: c.good),
                      const SizedBox(width: S.gutter),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(back.title, style: T.title(c.ink, size: 16)),
                            const SizedBox(height: 4),
                            Text(back.body, style: T.body(c.muted, size: 14)),
                            if (s.canEasyWeek) ...[
                              const SizedBox(height: 12),
                              AppButton('Take an easy week', icon: Icons.spa_outlined, small: true, onTap: s.easyWeek),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: S.gutter),
              ],
            ],
          ),
        ),
        Padding(
          padding: pad,
          child: Center(
            child: _Pills(
              labels: const ['Progress', 'League'],
              index: _view,
              onChanged: (i) => setState(() => _view = i),
            ),
          ),
        ),
        const SizedBox(height: S.card),
        AnimatedSwitcher(
          duration: M.base,
          child: _view == 0
              ? Column(
                  key: const ValueKey('progress'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: pad,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _StreakHero(st: st, stats: [(visits, 'Check-ins'), (s.buddies.length, 'Buddies')]),
                          const SizedBox(height: S.gutter),
                          ActivityCard(me),
                          const Head('Muscles you trained'),
                          const MusclesCard(),
                          if (s.newBadge case final fresh?) MilestoneCard(fresh),
                        ],
                      ),
                    ),
                  ],
                )
              : Padding(
                  key: const ValueKey('league'),
                  padding: pad,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [Head('${me.level} league'), const LeagueBlock()],
                  ),
                ),
        ),
        const SizedBox(height: S.section),
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: S.card),
            ],
          ),
        ),
      ],
    );
  }
}

/// Pill toggle: the picked option sits in a raised pill; the rest are plain text.
class _Pills extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  const _Pills({required this.labels, required this.index, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < labels.length; i++)
          Semantics(
            button: true,
            selected: i == index,
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: M.quick,
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 22),
                decoration: BoxDecoration(
                  color: i == index ? c.card : Colors.transparent,
                  borderRadius: BorderRadius.circular(R.full),
                  border: Border.all(color: i == index ? c.line : Colors.transparent),
                ),
                child: Text(labels[i], style: T.title(i == index ? c.ink : c.muted, size: 15)),
              ),
            ),
          ),
      ],
    );
  }
}

/// A plain icon row with no card around it, like a list of suggestions.
/// Name left, avatar right, settings and logout sit in the top bar.
class _ProfileHeader extends StatelessWidget {
  final Person me;
  final String sub;
  final VoidCallback onPhoto, onSettings;
  const _ProfileHeader({required this.me, required this.sub, required this.onPhoto, required this.onSettings});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final avatar = Semantics(
      button: true,
      label: 'Change profile photo',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onPhoto,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Ringed(me, ring: c.good, size: 84),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle, border: Border.all(color: c.bg, width: 3)),
                child: Icon(Icons.camera_alt_rounded, size: 14, color: onLime),
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: S.gutter),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const KitLabel('Profile'),
                  const SizedBox(height: 8),
                  Text(me.name, style: T.h1(c.ink, size: 30), maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(sub, style: T.body(c.muted, size: 14)),
                ],
              ),
            ),
            const SizedBox(width: S.card),
            avatar,
          ],
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Tile(this.icon, this.label, this.onTap);
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      color: c.card,
      borderRadius: BorderRadius.circular(R.l),
      child: InkWell(
        borderRadius: BorderRadius.circular(R.l),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            children: [
              Icon(icon, color: c.ink, size: 24),
              const SizedBox(height: 6),
              Text(label, style: T.label(c.ink, size: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}

/// One rounded card holding settings-style rows, divided by hairlines.
class _Group extends StatelessWidget {
  final List<Widget> rows;
  const _Group(this.rows);
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(R.xl), boxShadow: softShadow),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, indent: 68, color: c.line),
            rows[i],
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final String title, sub;
  final VoidCallback onTap;
  final bool danger;
  const _Row(this.icon, this.tint, this.title, this.sub, this.onTap, {this.danger = false});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: S.card, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(R.m)),
              child: Icon(icon, size: 20, color: tint == c.accent ? onLime : Colors.white),
            ),
            const SizedBox(width: S.card),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: T.body(danger ? c.bad : c.ink, size: 16)),
                  const SizedBox(height: 2),
                  Text(sub, style: T.label(c.muted, size: 13)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.muted),
          ],
        ),
      ),
    );
  }
}

/// Streak, weekly goal and this week at a glance.
class _StreakHero extends StatelessWidget {
  final StreakState st;
  final List<(int, String)> stats;
  const _StreakHero({required this.st, required this.stats});
  @override
  Widget build(BuildContext context) {
    return Hero2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(Icons.local_fire_department_rounded, color: ember, size: 24),
                          const SizedBox(width: 4),
                          Text('${st.weeks}', style: T.number(cream, size: 40)),
                          const SizedBox(width: 8),
                          Text(st.weeks == 1 ? 'week\nstreak' : 'weeks\nstreak', style: T.label(cream.withValues(alpha: 0.85), size: 12)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  for (final (n, label) in stats)
                    Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Semantics(
                        label: '$n $label',
                        excludeSemantics: true,
                        child: Column(
                          children: [
                            Text('$n', style: T.number(cream, size: 22)),
                            Text(label, style: T.label(cream.withValues(alpha: 0.82), size: 12)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text('This week', style: T.label(cream.withValues(alpha: 0.82), size: 12)),
                  const SizedBox(width: S.gutter),
                  Expanded(
                    child: Wrap(
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < st.goal; i++)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: AnimatedContainer(
                              duration: M.base,
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: i < st.done ? limeGradient : null,
                                border: i < st.done ? null : Border.all(color: cream.withValues(alpha: 0.5), width: 1.5),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text('${st.done.clamp(0, st.goal)} of ${st.goal}', style: T.title(cream, size: 14)),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}


/// Attendance as a compact month calendar, or as a twelve-week heat map, inside the carousel card.
class ActivityCard extends StatelessWidget {
  final Person p;
  const ActivityCard(this.p, {super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final heat = s.preferHeatmap;
    return RepaintBoundary(
      child: Panel(
        padding: const EdgeInsets.all(S.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: Text('Activity', style: T.h2(c.ink, size: 20))),
                if (p.id == s.me.id)
                  Flexible(
                    child: _GoalButton(
                      goal: s.streak(p).goal,
                      next: goalFor(addDays(weekOf(s.now), 7), p.goals),
                      paused: s.streak(p).paused,
                    ),
                  ),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => s.setPreferHeatmap(!heat),
                  child: Text(heat ? 'Calendar' : 'Heat map', style: T.title(c.good, size: 14)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            // Both stay laid out so the card keeps the taller one's height
            // and nothing below it jumps when switching views.
            IndexedStack(
              index: heat ? 1 : 0,
              alignment: Alignment.topCenter,
              sizing: StackFit.loose,
              children: [VisitCalendar(p), Heatmap(p)],
            ),
          ],
        ),
      ),
    );
  }
}

/// Six weeks as squares, on the same grid as the month calendar: a row a
/// week, a column a day, so switching between the two keeps every edge.
class Heatmap extends StatefulWidget {
  final Person p;
  const Heatmap(this.p, {super.key});
  @override
  State<Heatmap> createState() => _HeatmapState();
}

class _HeatmapState extends State<Heatmap> {
  int _back = 0; // six-week blocks before this one

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final st = s.streak(widget.p);
    final today = dayOf(s.now);
    final first = addDays(weekOf(s.now), -7 * (5 + 6 * _back));
    final weeks = [for (var i = 0; i < 6; i++) addDays(first, 7 * i)];
    final last = addDays(weeks.last, 6);
    final days = {for (final v in widget.p.visits) dayOf(v)};
    final count = days.where((d) => !d.isBefore(first) && !d.isAfter(last)).length;
    String label(DateTime d) => '${d.day} ${monthNames[d.month - 1].substring(0, 3)}';
    return Semantics(
      label: '$count visits from ${label(first)} to ${label(last)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_back == 0 ? 'Last 6 weeks' : '${label(first)} to ${label(last)}'} · $count',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.title(c.ink, size: 16),
                ),
              ),
              IconButton(
                tooltip: 'Earlier weeks',
                constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                padding: EdgeInsets.zero,
                onPressed: _back >= 7 ? null : () => setState(() => _back++),
                icon: const Icon(Icons.chevron_left_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Later weeks',
                constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                padding: EdgeInsets.zero,
                onPressed: _back == 0 ? null : () => setState(() => _back--),
                icon: const Icon(Icons.chevron_right_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final d in 'MTWTFSS'.split(''))
                Expanded(
                  child: Center(child: Text(d, style: T.label(c.muted, size: 12))),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (final w in weeks)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Center(
                        child: Builder(
                          builder: (_) {
                            final d = addDays(w, i);
                            final future = d.isAfter(today);
                            final hit = days.contains(d);
                            final streak = st.streakWeeks.contains(w);
                            return Container(
                              width: 28,
                              height: 20,
                              decoration: sq(
                                gradient: hit ? limeGradient : null,
                                color: hit ? null : (future ? Colors.transparent : (streak ? c.goodBg : c.surface)),
                                borderRadius: BorderRadius.circular(8),
                                border: d == today ? Border.all(color: c.ink, width: 2) : (future ? Border.all(color: c.line) : null),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final (fill, grad, text) in [(null, true, 'Visit'), (c.goodBg, false, 'Streak week'), (c.surface, false, 'Missed')])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: sq(color: fill, gradient: grad ? limeGradient : null, borderRadius: BorderRadius.circular(R.xs)),
                    ),
                    const SizedBox(width: 4),
                    Text(text, style: T.label(c.muted, size: 12)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

List<Achievement> badgesOf(AppState s, Person p) => s.badgesOf(p);

/// A badge tier reached this week, offered to the crew as a milestone.
class MilestoneCard extends StatelessWidget {
  final Achievement a;
  const MilestoneCard(this.a, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    final title = a.tier > 1 ? '${a.title} ×${a.tier}' : a.title;
    final reached = a.tiers[a.tier - 1];
    return Padding(
      padding: const EdgeInsets.only(bottom: S.gutter),
      child: Panel(
        color: c.goodBg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Medal(a, size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('New badge this week', style: T.title(c.good, size: 13)),
                      Text(title, style: T.title(c.ink, size: 17)),
                      Text('$reached · ${a.what.toLowerCase()}', style: T.body(c.muted, size: 13)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (s.myCrews.isNotEmpty) ...[
                  Expanded(child: AppButton('Share with circles', small: true, onTap: () => s.shareBadge(a))),
                  const SizedBox(width: 10),
                ],
                AppButton(s.myCrews.isEmpty ? 'Nice' : 'Not now', small: true, kind: Btn.outline, onTap: () => s.keepBadge(a)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final a in won.take(4))
            Padding(
              padding: const EdgeInsets.only(left: 3),
              child: Icon(Medal.icons[a.id], size: 14, color: Medal.tone(a.tier)),
            ),
        ],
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
        borderRadius: BorderRadius.circular(R.full),
        child: InkWell(
          borderRadius: BorderRadius.circular(R.full),
          onTap: () => goalSheet(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(paused ? Icons.pause_circle_outline_rounded : Icons.flag_rounded, size: 16, color: c.good),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      paused ? 'Paused' : 'Goal $goal/week${next == goal ? '' : ' · $next next'}',
                      maxLines: 1,
                      style: T.label(c.good, size: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.edit_outlined, size: 14, color: c.good),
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
            Text('Changes start Monday', style: T.body(c.muted)),
            const SizedBox(height: 14),
            GoalPicker(value: next, max: s.openDays(s.gymId), onChanged: s.setGoal),
            if (g != null && g != next) ...[
              const SizedBox(height: 12),
              Panel(
                color: c.goodBg,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        g > next
                            ? 'You have been beating your goal for weeks. Try $g days?'
                            : 'A goal of $g days fits your last month better.',
                        style: T.title(c.good, size: 14),
                      ),
                    ),
                    const SizedBox(width: 10),
                    AppButton('Set $g', small: true, onTap: () => s.setGoal(g)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 6),
            if (st.paused)
              Line(
                lead: IconTile(s.pausedFor == 'Illness' ? Icons.healing_rounded : Icons.pause_circle_outline_rounded),
                title: 'Paused for ${s.pausedFor!.toLowerCase()}',
                sub: s.pausedFor == 'Illness'
                    ? 'Get well soon. Your streak is safe and reminders are off'
                    : 'Your streak is safe and reminders are off this week',
                trail: AppButton('Resume', small: true, kind: Btn.outline, onTap: s.togglePause),
                last: true,
              )
            else ...[
              Text('Illness or travel freeze', style: T.title(c.ink, size: 15)),
              const SizedBox(height: 4),
              Text(
                'Pauses this week: the streak is safe and reminders stop. Once every ${AppState.pauseGap} weeks. Illness any day, the rest by Thursday.',
                style: T.body(c.muted, size: 13),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final r in AppState.pauseReasons) Choice(r, on: false, onTap: () => s.pauseFor(r))],
              ),
            ],
          ],
        );
      },
    ),
  );
}

/// Plan, due date, pay, and switching to another plan.
/// Plan, fee status and Pay. Plans open only when asked.
/// A trainer's weekdays at the gym, editable later.
class WorkDaysCard extends StatelessWidget {
  const WorkDaysCard({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final days = s.me.workDays.toList()..sort();
    return Panel(
      child: Line(
        lead: const IconTile(Icons.event_available_outlined),
        title: days.isEmpty ? 'Pick your days' : days.map((d) => weekdays[d - 1]).join(', '),
        sub: days.isEmpty ? 'Members see when you are in' : '${days.length} days a week',
        trail: AppButton('Edit', small: true, kind: Btn.outline, onTap: () => _edit(context, s)),
        last: true,
      ),
    );
  }

  void _edit(BuildContext context, AppState s) {
    var pick = {...s.me.workDays};
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Head('Days you come in'),
                WeekdayPicker(value: pick, closed: s.offDaysOf(s.me.gymId), onChanged: (d) => set(() => pick = d)),
                const SizedBox(height: 16),
                AppButton(
                  'Save',
                  expand: true,
                  onTap: pick.isEmpty
                      ? null
                      : () {
                          s.setWorkDays(pick);
                          Navigator.pop(ctx);
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class MembershipCard extends StatelessWidget {
  const MembershipCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final me = s.me, due = s.dueIn(me), bill = s.billOf(me);
    final (tone, text) = due < 0
        ? (c.bad, 'Due ${dateText(me.due)}')
        : due <= 5
        ? (c.warm, due == 0 ? 'Due today' : 'Due in $due ${due == 1 ? 'day' : 'days'}')
        : (c.muted, 'Paid until ${dateText(me.due)}');

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: sq(color: tone.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(R.m)),
                child: Icon(Icons.card_membership_rounded, color: tone == c.muted ? c.good : tone, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${me.plan} · ₹${money(bill.amount)}', style: T.title(c.ink, size: 16)),
                    const SizedBox(height: 2),
                    Text(text, style: T.body(tone, size: 13)),
                    if (bill.amount < s.feeOf(me))
                      Text(
                        [
                          if (bill.off > 0) '₹${money(bill.off)} friend discount',
                          if (bill.free > 0) '${bill.free} free ${bill.free == 1 ? 'month' : 'months'} for referring',
                        ].join(' · '),
                        style: T.body(c.good, size: 12),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AppButton('Pay', small: true, kind: due <= 5 ? Btn.primary : Btn.outline, onTap: () => paySheet(context)),
            ],
          ),
          const SizedBox(height: S.gutter),
          Divider(height: 1, color: c.line),
          Line(
            lead: const IconTile(Icons.card_giftcard_rounded),
            title: 'Invite a friend',
            sub: '${s.gymOf(me).referPct}% off a month for them, a free month for you',
            onTap: () => sheet(context, 'Invite a friend', (_) => const ReferForm()),
          ),
          Line(lead: const IconTile(Icons.swap_horiz_rounded), title: 'Change plan', onTap: () => _plans(context)),
          Line(
            lead: const IconTile(Icons.receipt_long_outlined),
            title: 'Payments and invoices',
            last: true,
            onTap: () => push(context, const MyPayments()),
          ),
        ],
      ),
    );
  }

  void _plans(BuildContext context) {
    final s = context.read<AppState>();
    if (s.overdue(s.me) && s.amountDue(s.me) > 0) {
      sheet(
        context,
        'Clear pending dues first',
        (ctx) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'You have an overdue payment of ₹${money(s.amountDue(s.me))}. Clear your due before switching plans.',
              style: T.body(ctx.c.muted),
            ),
            const SizedBox(height: 16),
            AppButton(
              'Pay ₹${money(s.amountDue(s.me))} now',
              expand: true,
              onTap: () {
                Navigator.pop(ctx);
                paySheet(context);
              },
            ),
          ],
        ),
      );
      return;
    }
    var pick = s.me.plan;
    sheet(
      context,
      'Change plan',
      (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final same = pick == s.me.plan;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PlanPicker(
                plans: s.gym.plans,
                perks: s.gym.perks,
                months: s.gym.months,
                value: pick,
                current: s.me.plan,
                onChanged: (p) => set(() => pick = p),
              ),
              const SizedBox(height: S.card),
              AppButton(
                same ? 'Your current plan' : 'Switch to $pick · ₹${money(s.gym.plans[pick]!)}',
                expand: true,
                onTap: same
                    ? null
                    : () {
                        s.setPlan(s.me, pick);
                        Navigator.pop(ctx);
                      },
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Invite a friend by number, and see how earlier invites are going.
class ReferForm extends StatefulWidget {
  const ReferForm({super.key});
  @override
  State<ReferForm> createState() => _ReferFormState();
}

class _ReferFormState extends State<ReferForm> {
  final _name = TextEditingController(), _phone = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _send(AppState s) {
    final name = _name.text.trim(), phone = _phone.text;
    final why = s.refer(name, phone);
    setState(() => _error = why);
    if (why != null) return;
    final g = s.gymOf(s.me);
    Outside.whatsapp(
      phone,
      'Hi $name, join me at ${g.name}! Get the GymGen app and use gym code ${g.code} with this number. '
      'You get ${g.referPct}% off your first month once the gym approves.',
    );
    _name.clear();
    _phone.clear();
    s.say('Invite sent to $name');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final g = s.gymOf(s.me);
    (String, Color, Color) status(Referral r) => switch (r.state) {
      ReferState.invited => ('Invited', c.surface, c.muted),
      ReferState.joined => ('Joined, gym to approve', c.warmBg, c.warm),
      ReferState.approved => (r.referrerUsed ? 'Free month used' : 'Free month earned', c.goodBg, c.good),
      ReferState.declined => ('Not approved', c.surface, c.muted),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Bring a friend to ${g.name}. They get ${g.referPct}% off one month and you get a month free, once the gym approves.',
          style: T.body(c.muted),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Friend\'s name'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: 'Their phone number', prefixText: '+91 ', errorText: _error, errorMaxLines: 2),
        ),
        const SizedBox(height: 14),
        AppButton('Send invite on WhatsApp', expand: true, onTap: () => _send(s)),
        if (s.myReferrals.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('Your invites', style: T.title(c.ink)),
          for (final (i, r) in s.myReferrals.indexed)
            Line(
              lead: const IconTile(Icons.person_add_alt_rounded),
              title: r.name,
              sub: 'Invited ${dateText(r.at)}',
              last: i == s.myReferrals.length - 1,
              trail: Tag.raw(status(r).$1, status(r).$2, status(r).$3),
            ),
        ],
      ],
    );
  }
}

/// Settings organized as a clean folder tree. Each row navigates to its own sub-page.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final linked = [if (s.watchApp.isNotEmpty) s.watchLabel, if (s.musicApp.isNotEmpty) s.musicLabel];
    Widget more(String v) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(v, style: T.label(c.muted, size: 12)),
        Icon(Icons.chevron_right_rounded, color: c.muted),
      ],
    );
    return SubPage(
      title: 'Settings',
      children: [
        const SizedBox(height: 8),
        _TgGroup(rows: [
          _TgRow(
            lead: Avatar(s.me, size: 44),
            title: s.me.name,
            sub: s.me.phone.isEmpty ? s.gym.name : '+91 ${s.me.phone}',
            trail: more('Account'),
            onTap: () => push(context, const _AccountPage()),
          ),
        ]),
        if (s.role == Role.member) ...[
          const _TgLabel('Your plan'),
          _TgGroup(rows: [
            _TgRow(
              lead: const _TgTile(Icons.card_membership_rounded, Color(0xFF34C759)),
              title: 'Membership',
              sub: '${s.me.plan} · ₹${money(s.billOf(s.me).amount)}',
              trail: more(''),
              onTap: () => push(context, const _MembershipPage()),
            ),
          ]),
        ],
        const _TgLabel('App'),
        _TgGroup(rows: [
          _TgRow(
            lead: const _TgTile(Icons.notifications_rounded, Color(0xFFFF3B30)),
            title: 'Notifications',
            trail: more(''),
            onTap: () => push(context, const _NotifyPage()),
          ),
          const _TgRow(lead: _TgTile(Icons.contrast_rounded, Color(0xFF0A84FF)), title: 'Theme', trail: ThemePicker()),
          _TgRow(
            lead: const _TgTile(Icons.apps_rounded, Color(0xFFFF9500)),
            title: 'Linked apps',
            sub: linked.isEmpty ? 'Not linked' : linked.join(' · '),
            trail: more(''),
            onTap: () => push(context, const _LinkedAppsPage()),
          ),
          _TgRow(
            lead: const _TgTile(Icons.lock_rounded, Color(0xFFAF52DE)),
            title: 'Privacy',
            trail: more(''),
            onTap: () => push(context, const _PrivacyPage()),
          ),
        ]),
        const _TgNote('Choose what your gym and friends can see.'),
        if (s.role == Role.owner) const GymGenCard(),
        if (s.me.isTrainer) ...[const Head('My days'), const WorkDaysCard()],
        const Head('Customization'),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text('App size', style: T.title(c.ink, size: 14)),
        ),
        Segments<double>(options: [for (final e in AppState.zooms.entries) (e.value, e.key)], value: s.zoom, onChanged: s.setZoom),
        const SizedBox(height: 12),
        _Switch('Matte background', 'A fine grain behind each page, for depth', s.grain, s.setGrain),
      ],
    );
  }
}

class _AccountPage extends StatelessWidget {
  const _AccountPage();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return SubPage(
      title: 'Account',
      children: [
        Line(lead: Avatar(s.me, size: 40), title: s.me.name, sub: s.gym.name),
        Line(
          lead: const IconTile(Icons.phone_iphone_rounded),
          title: s.me.phone.isEmpty ? 'No phone number' : '+91 ${s.me.phone}',
          sub: 'Sign-in number',
        ),
        Line(
          lead: const IconTile(Icons.photo_camera_outlined),
          title: 'Update profile photo',
          sub: 'Captured on You page',
          onTap: () async {
            final p = await takeFacePhoto(context);
            if (p != null) s.setPhoto(p);
          },
        ),
        Line(
          lead: const IconTile(Icons.delete_outline_rounded),
          title: 'Delete account',
          sub: 'Permanently removes your account and all data',
          last: true,
          onTap: () => _confirmDeleteAccount(context, s),
        ),
      ],
    );
  }
}

class _MembershipPage extends StatelessWidget {
  const _MembershipPage();
  @override
  Widget build(BuildContext context) => const SubPage(title: 'Membership', children: [SizedBox(height: 8), MembershipCard()]);
}

class _LinkedAppsPage extends StatelessWidget {
  const _LinkedAppsPage();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    Widget pick(String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: T.label(c.muted, size: 12)),
        Icon(Icons.chevron_right_rounded, color: c.muted),
      ],
    );
    return SubPage(
      title: 'Linked apps',
      children: [
        Line(
          lead: const IconTile(Icons.watch_outlined),
          title: 'Watch / fitness app',
          sub: s.watchApp.isEmpty ? 'Not linked' : s.watchLabel,
          trail: s.watchApp.isEmpty
              ? pick('Pick')
              : TextButton(
                  onPressed: s.clearWatchApp,
                  child: Text('Delink', style: T.title(c.bad, size: 14)),
                ),
          onTap: () => pickWatchApp(context),
        ),
        Line(
          lead: const IconTile(Icons.music_note_rounded),
          title: 'Music app',
          sub: s.musicApp.isEmpty ? 'Not linked' : s.musicLabel,
          trail: s.musicApp.isEmpty
              ? pick('Pick')
              : TextButton(
                  onPressed: s.clearMusicApp,
                  child: Text('Delink', style: T.title(c.bad, size: 14)),
                ),
          onTap: () => pickApp(context, music: true),
        ),
        Line(
          lead: const IconTile(Icons.emoji_events_rounded),
          title: 'Badges',
          sub: '${s.badgeCount(s.me)} earned',
          trail: pick('All'),
          onTap: () => BadgeShelf.showAll(context, badgesOf(s, s.me)),
          last: true,
        ),
      ],
    );
  }
}

class _NotifyPage extends StatelessWidget {
  const _NotifyPage();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return SubPage(
      title: 'Notifications',
      children: [
        _Switch('Workout reminder', 'Around ${s.usualTime}', s.streakAlerts, (v) => s.setAlerts(streak: v)),
        _Switch('Friends', 'Plans and requests', s.buddyAlerts, (v) => s.setAlerts(buddy: v)),
        _Switch('Gym', 'Closures and changes', s.gymAlerts, (v) => s.setAlerts(gym: v)),
      ],
    );
  }
}

class _PrivacyPage extends StatelessWidget {
  const _PrivacyPage();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final blocked = s.blocked.map(s.person).toList();
    return SubPage(
      title: 'Privacy',
      children: [
        const Line(lead: IconTile(Icons.storefront_outlined), title: 'Your gym sees', sub: 'Visits, fees, goal'),
        const Line(lead: IconTile(Icons.group_outlined), title: 'Friends see', sub: 'Plans, check-ins, badges'),
        const Line(lead: IconTile(Icons.photo_camera_outlined), title: 'Instants', sub: 'Your gym only, 48 hours'),
        const Line(lead: IconTile(Icons.forum_outlined), title: 'Buddy chats', sub: 'Members only', last: true),
        const Head('What you agreed to'),
        _Switch(
          'Face photo',
          s.me.consent.contains('face') ? 'Your gym sees it at the desk' : 'Off. Your photo is removed',
          s.me.consent.contains('face'),
          (v) => s.setConsent('face', v),
        ),
        _Switch(
          'Health details for my trainer',
          s.me.health.isEmpty ? 'You have not added any' : 'Only your own trainer, to plan around them',
          s.me.consent.contains('health'),
          (v) => s.setConsent('health', v),
        ),
        if (blocked.isNotEmpty) ...[
          const Head('Blocked'),
          for (final p in blocked)
            Line(
              lead: Avatar(p, size: 40),
              title: p.name,
              trail: TextButton(
                onPressed: () => s.setBlocked(p.id, false),
                child: Text('Unblock', style: T.title(c.good, size: 14)),
              ),
            ),
        ],
        const Head('Your data'),
        Line(
          lead: const IconTile(Icons.download_rounded),
          title: 'Download my data',
          sub: 'Profile, visits, payments and messages, as a file',
          onTap: () async {
            final dir = await getTemporaryDirectory();
            final f = File('${dir.path}/gymgen-my-data.json');
            await f.writeAsString(s.myData());
            await Outside.shareFile(f, text: 'My GymGen data');
          },
        ),
        Line(
          lead: const IconTile(Icons.delete_outline_rounded),
          title: 'Delete my account',
          sub: 'Removes your account and all data from the database',
          last: true,
          onTap: () => _confirmDeleteAccount(context, s),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

Future<void> _confirmDeleteAccount(BuildContext context, AppState s) async {
  final ok = await confirmAction(
    context,
    title: 'Delete your account?',
    message: s.role == Role.owner
        ? 'This permanently removes your owner account and gym records. This cannot be undone.'
        : 'This permanently deletes your profile, photo, visits, posts, messages and data. This cannot be undone.',
    confirm: 'Delete account',
  );
  if (!ok || !context.mounted) return;
  Navigator.of(context).popUntil((r) => r.isFirst);
  s.deleteMe();
}

/// Sun, moon and auto as one small switch.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    const modes = [
      (ThemeMode.light, Icons.light_mode_rounded, 'Light'),
      (ThemeMode.dark, Icons.dark_mode_rounded, 'Dark'),
      (ThemeMode.system, Icons.brightness_auto_rounded, 'Phone setting'),
    ];
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: sq(color: c.surface, borderRadius: BorderRadius.circular(R.l)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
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
                  decoration: sq(color: s.themeMode == m ? c.card : null, borderRadius: BorderRadius.circular(R.l)),
                  child: Icon(icon, size: 17, color: s.themeMode == m ? c.ink : c.muted),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Badges in a row you can swipe, earned ones first.
/// Milestones shown as round badges: visits and weeks in a row.
const visitMarks = [1, 3, 6, 10, 25, 50, 100], weekMarks = [4, 12, 26, 52];

typedef Mark = ({int n, String label, bool won});

List<Mark> marksOf(List<Achievement> all) {
  int v(String id) => all.where((a) => a.id == id).firstOrNull?.value ?? 0;
  final visits = v('visits'), weeks = v('streak');
  return [
    for (final n in visitMarks) (n: n, label: n == 1 ? 'VISIT' : 'VISITS', won: visits >= n),
    for (final n in weekMarks) (n: n, label: 'WEEKS', won: weeks >= n),
  ];
}

/// A round badge: brushed-silver rim, deep green face, big number and a
/// small spaced label. Earned ones light up lime.
class RingBadge extends StatelessWidget {
  final String? number, label;
  final IconData? icon;
  final bool won;
  final double size;
  const RingBadge({super.key, this.number, this.label, this.icon, required this.won, this.size = 76});

  static const _silver = SweepGradient(
    colors: [
      Color(0xFFF4F6F4),
      Color(0xFF9AA39C),
      Color(0xFFE2E6E2),
      Color(0xFF6F7871),
      Color(0xFFDCE1DC),
      Color(0xFF8C958E),
      Color(0xFFF4F6F4),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final rim = size * 0.075;
    final ink = won ? const Color(0xFF0D2A0B) : const Color(0xFFE9F2E6);
    return Opacity(
      opacity: won ? 1 : 0.55,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(rim),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: _silver,
          boxShadow: [
            BoxShadow(color: won ? lime.withValues(alpha: 0.35) : shade(0.25), blurRadius: size * 0.18, offset: Offset(0, size * 0.05)),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x55000000), width: 1),
            gradient: RadialGradient(
              center: const Alignment(-0.3, -0.4),
              radius: 1.0,
              colors: won
                  ? const [Color(0xFFE4FF9A), Color(0xFFB8FF5C), Color(0xFF6FCB2A)]
                  : const [Color(0xFF2F5A2B), Color(0xFF173315), Color(0xFF0A1A09)],
            ),
          ),
          alignment: Alignment.center,
          child: Fixed(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) Icon(icon, size: size * 0.36, color: ink),
                if (number != null) Text(number!, style: T.number(ink, size: size * (number!.length > 2 ? 0.3 : 0.36)).copyWith(height: 1)),
                if (label != null) ...[
                  SizedBox(height: size * 0.02),
                  Text(
                    label!,
                    style: T.label(ink.withValues(alpha: 0.85), size: size * 0.105).copyWith(letterSpacing: size * 0.02, height: 1),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class BadgeShelf extends StatelessWidget {
  final List<Achievement> all;
  const BadgeShelf(this.all, {super.key});
  @override
  Widget build(BuildContext context) {
    // Only what they have earned, newest first. The rest live on the
    // full badges page.
    final marks = marksOf(all).where((m) => m.won).toList().reversed.toList();
    if (marks.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: S.edge),
        child: Text('Your first visit earns your first badge', style: T.body(context.c.muted)),
      );
    }
    return SizedBox(
      height: 62,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: S.edge, vertical: 6),
        children: [
          for (final m in marks)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: Semantics(
                button: true,
                label: '${m.n} ${m.label.toLowerCase()}${m.won ? ', earned' : ', not yet'}',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: () => showAll(context, all),
                  child: RingBadge(number: '${m.n}', label: m.label, won: m.won, size: 50),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static void showAll(BuildContext context, List<Achievement> all) => push(context, BadgesPage(all));
}

/// Every badge on one full page: milestones first, then the rest.
class BadgesPage extends StatelessWidget {
  final List<Achievement> all;
  const BadgesPage(this.all, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final marks = marksOf(all);
    final earned = marks.where((m) => m.won).length + all.where((a) => a.earned).length;
    Widget grid(Iterable<Mark> ms) => Wrap(
      spacing: 14,
      runSpacing: 18,
      children: [
        for (final m in ms)
          Semantics(
            label: '${m.n} ${m.label.toLowerCase()}${m.won ? ', earned' : ', not yet'}',
            excludeSemantics: true,
            child: RingBadge(number: '${m.n}', label: m.label, won: m.won, size: 64),
          ),
      ],
    );
    Widget row(Achievement a) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Medal(a, size: 48),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(a.tier > 1 ? '${a.title} ×${a.tier}' : a.title, style: T.title(a.earned ? c.ink : c.muted, size: 16)),
                    ),
                    Text(a.next == null ? 'Max' : '${a.value}/${a.next}', style: T.label(c.muted, size: 12)),
                  ],
                ),
                const SizedBox(height: 2),
                Text(a.earned ? a.what : 'How: ${a.what.toLowerCase()}, ${a.next ?? 1} to unlock', style: T.body(c.muted, size: 13)),
                if (a.next != null) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(R.xs),
                    child: LinearProgressIndicator(value: a.value / a.next!, minHeight: 5, color: c.good, backgroundColor: c.surface),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    return SubPage(
      title: 'Badges',
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: S.edge),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$earned earned', style: T.body(c.muted)),
              const Head('Visits'),
              grid(marks.where((m) => m.label != 'WEEKS')),
              const Head('Weeks in a row'),
              grid(marks.where((m) => m.label == 'WEEKS')),
              const Head('More badges'),
              for (final a in all.where((a) => a.id != 'visits' && a.id != 'streak')) row(a),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ],
    );
  }
}

/// A badge in the same round, silver-rimmed style, with its icon. A small
/// count shows ×2 and up.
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
  static const _tones = [Color(0xFF9A5420), Color(0xFF6E7B85), Color(0xFF9A6A00), G.fill];
  static Color tone(int tier) => _tones[(tier.clamp(1, 4)) - 1];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = a.tier;
    return Semantics(
      label: t == 0 ? '${a.title}, not earned yet' : '${a.title}, tier $t',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            RingBadge(icon: icons[a.id], won: t > 0, size: size),
            if (t > 1)
              Positioned(
                right: -3,
                bottom: -3,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                  padding: const EdgeInsets.all(2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D2A0B),
                    shape: BoxShape.circle,
                    border: Border.all(color: c.bg, width: 1.5),
                  ),
                  child: Fixed(
                    child: Text('$t', style: T.label(lime, size: size > 40 ? 11 : 8.5)),
                  ),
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
  final ValueChanged<bool>? onChanged;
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
    // Always six rows, so the card never changes height between months.
    final weeks = [for (var i = 0; i < 6; i++) addDays(weekOf(month), 7 * i)];
    final days = {for (final v in widget.p.visits) dayOf(v)};
    final count = days.where((d) => d.year == month.year && d.month == month.month).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${monthNames[month.month - 1]} · $count',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.title(c.ink, size: 16),
              ),
            ),
            IconButton(
              tooltip: 'Earlier month',
              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
              padding: EdgeInsets.zero,
              onPressed: _back >= 11 ? null : () => setState(() => _back++),
              icon: const Icon(Icons.chevron_left_rounded, size: 20),
            ),
            IconButton(
              tooltip: 'Later month',
              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
              padding: EdgeInsets.zero,
              onPressed: _back == 0 ? null : () => setState(() => _back--),
              icon: const Icon(Icons.chevron_right_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (final d in 'MTWTFSS'.split(''))
              Expanded(
                child: Center(child: Text(d, style: T.label(c.muted, size: 12))),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (final w in weeks) _week(context, s, st, w, month, days),
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _key(context, accentFill, 'Visit'),
            _key(context, _band(c), 'Week in your streak'),
            if (st.frozenWeeks.isNotEmpty) _key(context, _ice(c), 'Saved by a freeze'),
          ],
        ),
      ],
    );
  }

  static Color _band(Palette c) => lime.withValues(alpha: 0.16);
  static Color _ice(Palette c) => ice.withValues(alpha: 0.32);

  Widget _key(BuildContext context, Color color, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: sq(color: color, borderRadius: BorderRadius.circular(R.xs)),
      ),
      const SizedBox(width: 4),
      Text(text, style: T.label(context.c.muted, size: 12)),
    ],
  );

  /// Days from the neighbouring months stay visible so a streak week is whole.
  Widget _week(BuildContext context, AppState s, StreakState st, DateTime w, DateTime month, Set<DateTime> days) {
    final c = context.c;
    final inStreak = st.streakWeeks.contains(w);
    return Semantics(
      label: inStreak ? 'Week in your streak' : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(vertical: 2),
        decoration: sq(
          color: st.frozenWeeks.contains(w) ? _ice(c) : (inStreak ? _band(c) : null),
          borderRadius: BorderRadius.circular(R.l),
        ),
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
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: hit
                              ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [G.primary, G.forest])
                              : null,
                          shape: BoxShape.circle,
                          border: d == s.today ? Border.all(color: c.ink, width: 2) : null,
                        ),
                        child: Fixed(
                          max: 1.2,
                          child: Text('${d.day}', style: T.label(hit ? cream : (d.month == month.month ? c.ink : c.muted), size: 12)),
                        ),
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

/// League ranking board: your standing up top, then one plain ranked list.
/// Top 3 move up a level, bottom 3 move down (only when 8+ are in the league).
class LeagueBlock extends StatelessWidget {
  const LeagueBlock({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (!s.inLeague) return const LeagueCard();
    final c = context.c;
    final rows = s.leagueRows(s.me);
    int rank(int score) => 1 + rows.where((r) => r.$2 > score).length;
    final mine = rows.firstWhere((r) => r.$1.id == s.meId);
    final myRank = rank(mine.$2);
    final zones = rows.length >= 8;
    final up = rows.length > 2 ? rows[2].$2 : mine.$2;
    final gap = (up - mine.$2).clamp(0, 1 << 30);

    Widget row((Person, int) r, bool last) {
      final n = rank(r.$2), me = r.$1.id == s.meId;
      final edge = n <= 3 ? c.good : (zones && n > rows.length - 3 ? c.bad : Colors.transparent);
      return Container(
        decoration: BoxDecoration(
          color: me ? c.accent.withValues(alpha: .14) : null,
          border: last ? null : Border(bottom: BorderSide(color: c.line)),
        ),
        child: IntrinsicHeight(
          child: Row(children: [
            Container(width: 3, color: edge),
            const SizedBox(width: S.gutter),
            SizedBox(width: 28, child: Text('$n', style: T.h2(n <= 3 ? c.ink : c.muted, size: 18))),
            Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Avatar(r.$1, size: 36)),
            const SizedBox(width: S.gutter),
            Expanded(child: Text(me ? 'You' : r.$1.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 15))),
            Text('${r.$2}', style: T.title(c.ink, size: 15)),
            const SizedBox(width: 4),
            Text('pts', style: T.label(c.muted, size: 12)),
            const SizedBox(width: S.card),
          ]),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      KitCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const KitLabel('Your rank'),
          const SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text('#$myRank', style: T.h1(c.ink, size: 44)),
            const SizedBox(width: 8),
            Text('of ${rows.length}', style: T.body(c.muted, size: 15)),
            const Spacer(),
            Text('${mine.$2}', style: T.h2(c.ink, size: 24)),
            const SizedBox(width: 4),
            Text('pts', style: T.label(c.muted, size: 12)),
          ]),
          const SizedBox(height: S.gutter),
          KitSegments(filled: (rows.length - myRank + 1).clamp(0, rows.length), total: rows.length, color: myRank <= 3 ? c.good : c.accent),
          const SizedBox(height: 8),
          Text(myRank <= 3 ? 'In the top 3. You move up a level this week.' : '$gap pts to reach the top 3.',
              style: T.body(c.muted, size: 13)),
        ]),
      ),
      const SizedBox(height: S.gutter),
      KitCard(
        padding: EdgeInsets.zero,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(children: [for (var i = 0; i < rows.length; i++) row(rows[i], i == rows.length - 1)]),
        ),
      ),
      const SizedBox(height: 8),
      Row(children: [
        Container(width: 8, height: 8, color: c.good),
        const SizedBox(width: 6),
        Text('Moves up', style: T.label(c.muted, size: 12)),
        if (zones) ...[
          const SizedBox(width: S.card),
          Container(width: 8, height: 8, color: c.bad),
          const SizedBox(width: 6),
          Text('Moves down', style: T.label(c.muted, size: 12)),
        ],
      ]),
    ]);
  }
}

/// Telegram-style settings group: one rounded card, rows split by inset hairlines.
class _TgGroup extends StatelessWidget {
  final List<Widget> rows;
  const _TgGroup({required this.rows});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(R.l)),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, indent: 64, color: c.line),
          rows[i],
        ],
      ]),
    );
  }
}

class _TgRow extends StatelessWidget {
  final Widget lead;
  final String title;
  final String? sub;
  final Widget? trail;
  final VoidCallback? onTap;
  const _TgRow({required this.lead, required this.title, this.sub, this.trail, this.onTap});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          lead,
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: T.body(c.ink, size: 16), maxLines: 1, overflow: TextOverflow.ellipsis),
              if (sub != null) Text(sub!, style: T.label(c.muted, size: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          if (trail != null) trail!,
        ]),
      ),
    );
  }
}

/// Coloured rounded-square icon, like Telegram's settings glyphs.
class _TgTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _TgTile(this.icon, this.color);
  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 34,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(R.s + 2)),
    child: Icon(icon, size: 20, color: Colors.white),
  );
}

class _TgLabel extends StatelessWidget {
  final String text;
  const _TgLabel(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 20, 14, 8),
    child: Text(text, style: T.title(context.c.accent, size: 14)),
  );
}

class _TgNote extends StatelessWidget {
  final String text;
  const _TgNote(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
    child: Text(text, style: T.label(context.c.muted, size: 12)),
  );
}
