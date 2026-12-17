import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../logic/achievements.dart';
import '../../logic/fit.dart';
import '../../logic/insights.dart';
import '../../logic/streak.dart';
import '../../data/onboarding_fields.dart' show weekdays;
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../services/share.dart';
import '../../widgets/common.dart';
import '../../widgets/deck.dart';
import '../../widgets/face.dart';
import '../auth/auth.dart';
import 'crew.dart';
import 'pay.dart';
import 'watch.dart';

class YouTab extends StatefulWidget {
  const YouTab({super.key});
  @override
  State<YouTab> createState() => _YouTabState();
}

class _YouTabState extends State<YouTab> {
  PageController? _deckOrNull;
  PageController get _deck => _deckOrNull ??= PageController(viewportFraction: Deck.fraction(MediaQuery.sizeOf(context).width), initialPage: Deck.start);
  int _page = 0;

  @override
  void dispose() {
    _deckOrNull?.dispose();
    super.dispose();
  }

  void _openActivity() {
    if (!_deck.hasClients) return;
    final at = _deck.page?.round() ?? Deck.start;
    if (at % 2 == 0) {
      _deck.animateToPage(at + 1, duration: M.base, curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final me = s.me, st = s.streak(me);
    final nextGoal = goalFor(addDays(weekOf(s.now), 7), me.goals);
    final visits = {for (final v in me.visits) dayOf(v)}.length;
    final cards = [
      _StreakHero(p: me, st: st, next: nextGoal, visits: visits, onOpenActivity: _openActivity),
      ActivityCard(me),
    ];
    return TabPage(
      title: '',
      script: me.name,
      over: me.isTrainer ? 'Trainer at ${s.gym.name}' : s.gym.name,
      leading: Semantics(
        button: true,
        label: 'Change profile photo',
        excludeSemantics: true,
        child: Tooltip(
          message: 'Change profile photo',
          child: GestureDetector(
            onTap: () async {
              final p = await takeFacePhoto(context);
              if (p != null) s.setPhoto(p);
            },
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Ringed(me, ring: c.good, size: 48),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: c.card,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.line),
                    ),
                    child: Icon(Icons.camera_alt_outlined, size: 12, color: c.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        const WatchButton(),
        const SizedBox(width: 8),
        RoundIcon(Icons.settings_outlined, tip: 'Settings', onTap: () => push(context, const SettingsPage())),
      ],
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: S.card),
              _StatRow([(visits, 'Visits'), (st.weeks, 'Week streak'), (s.badgeCount(me), 'Badges')]),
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
        RepaintBoundary(child: Deck(controller: _deck, onPage: (i) => setState(() => _page = i), children: cards)),
        const SizedBox(height: 12),
        Dots(count: cards.length, at: _page),
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (s.badgeCount(me) > 0)
                Head('Badges', action: 'All', onAction: () => BadgeShelf.showAll(context, badgesOf(s, me))),
              if (s.newBadge case final fresh?) MilestoneCard(fresh),
            ],
          ),
        ),
        if (s.badgeCount(me) > 0) RepaintBoundary(child: BadgeShelf(badgesOf(s, me))),
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Head('${me.level} league'),
              const LeagueBlock(),
              const SizedBox(height: S.section),
              Center(
                child: TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: c.muted),
                  onPressed: s.signOut,
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: Text('Log out', style: T.label(c.muted, size: 12)),
                ),
              ),
              const SizedBox(height: S.card),
            ],
          ),
        ),
      ],
    );
  }
}

/// Streak, weekly goal, BMI overview (plus trend graph when recorded), and quick personal navigation.
class _StreakHero extends StatelessWidget {
  final Person p;
  final StreakState st;
  final int next, visits;
  final VoidCallback onOpenActivity;
  const _StreakHero({required this.p, required this.st, required this.next, required this.visits, required this.onOpenActivity});
  @override
  Widget build(BuildContext context) {
    final bmi = bmiOf(p);
    final history = bmiHistoryOf(p);
    final hasTrend = history.length >= 2;
    return Hero2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                          Text(
                            st.weeks == 1 ? 'week\nstreak' : 'weeks\nstreak',
                            style: T.label(cream.withValues(alpha: 0.85), size: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(child: _GoalButton(goal: st.goal, next: next, paused: st.paused)),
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
              const SizedBox(height: 12),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(R.m),
                  onTap: () => _bodySheet(context),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: sq(color: G.abyss.withValues(alpha: 0.36), borderRadius: BorderRadius.circular(R.m)),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                bmi == null ? 'Body & BMI' : 'BMI ${bmi.toStringAsFixed(1)} · ${bmiCategory(bmi)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.title(bmi == null ? cream : lime, size: 14),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                bmi == null ? 'Add height & weight' : '${p.weightKg} kg · ${p.heightCm} cm',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.label(cream.withValues(alpha: 0.76), size: 12),
                              ),
                            ],
                          ),
                        ),
                        if (hasTrend) ...[
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 64,
                            height: 24,
                            child: CustomPaint(painter: _BmiChartPainter(history, line: lime, compact: true)),
                          ),
                        ],
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right_rounded, size: 18, color: cream.withValues(alpha: 0.78)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Divider(height: 1, color: cream.withValues(alpha: 0.16)),
              const SizedBox(height: 12),
              Row(
                children: [
                  _HeroMetric(Icons.ac_unit_rounded, ice, '${st.freezes}', 'freezes', onTap: () => goalSheet(context)),
                  _HeroMetric(Icons.check_circle_outline_rounded, lime, '$visits', 'total visits', onTap: onOpenActivity),
                  _HeroMetric(Icons.local_fire_department_outlined, ember, '${st.best}', 'best streak'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

void _bodySheet(BuildContext context) {
  final s = context.read<AppState>();
  final p = s.me;
  var cm = p.heightCm ?? 170;
  var kg = p.weightKg ?? 70;
  sheet(
    context,
    'Body & BMI',
    (ctx) => Consumer<AppState>(
      builder: (ctx, st, _) {
        final c = ctx.c;
        final hist = bmiHistoryOf(st.me);
        final curBmi = bmiOf(st.me);
        return StatefulBuilder(
          builder: (ctx, set) {
            final preview = (kg / ((cm / 100) * (cm / 100)) * 10).round() / 10;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hist.length >= 2) ...[
                  Panel(
                    padding: const EdgeInsets.all(S.card),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('BMI trend', style: T.title(c.ink, size: 16)),
                            const Spacer(),
                            if (curBmi != null) Text('${curBmi.toStringAsFixed(1)} · ${bmiCategory(curBmi)}', style: T.label(c.good, size: 12)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 96,
                          width: double.infinity,
                          child: CustomPaint(painter: _BmiChartPainter(hist, line: c.good)),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('${hist.first.bmi.toStringAsFixed(1)} (${hist.first.weightKg} kg)', style: T.label(c.muted, size: 12)),
                            Text('${hist.last.bmi.toStringAsFixed(1)} (${hist.last.weightKg} kg)', style: T.label(c.good, size: 12)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Panel(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Text('Height', style: T.label(c.muted, size: 12)),
                            const SizedBox(height: 4),
                            Text('$cm cm', style: T.title(c.ink, size: 16)),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  tooltip: 'Shorter',
                                  onPressed: cm <= 100 ? null : () => set(() => cm--),
                                  icon: const Icon(Icons.remove_rounded, size: 18),
                                ),
                                IconButton(
                                  tooltip: 'Taller',
                                  onPressed: cm >= 250 ? null : () => set(() => cm++),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Panel(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Text('Weight', style: T.label(c.muted, size: 12)),
                            const SizedBox(height: 4),
                            Text('$kg kg', style: T.title(c.ink, size: 16)),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  tooltip: 'Lighter',
                                  onPressed: kg <= 25 ? null : () => set(() => kg--),
                                  icon: const Icon(Icons.remove_rounded, size: 18),
                                ),
                                IconButton(
                                  tooltip: 'Heavier',
                                  onPressed: kg >= 300 ? null : () => set(() => kg++),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('New BMI: ${preview.toStringAsFixed(1)} · ${bmiCategory(preview)}', style: T.label(c.muted, size: 12)),
                const SizedBox(height: 12),
                AppButton(
                  'Save body check-in',
                  expand: true,
                  onTap: () {
                    st.logBody(heightCm: cm, weightKg: kg);
                    Navigator.pop(ctx);
                  },
                ),
              ],
            );
          },
        );
      },
    ),
  );
}

class _BmiChartPainter extends CustomPainter {
  final List<BodyLog> logs;
  final Color line;
  final bool compact;
  const _BmiChartPainter(this.logs, {required this.line, this.compact = false});

  @override
  void paint(Canvas canvas, Size size) {
    if (logs.length < 2) return;
    final bmis = [for (final l in logs) l.bmi];
    final minV = bmis.reduce(math.min);
    final maxV = bmis.reduce(math.max);
    final span = math.max(1.0, maxV - minV);
    final padY = compact ? 4.0 : 8.0;
    final usableH = math.max(4.0, size.height - padY * 2);

    Offset pt(int i) {
      final x = logs.length == 1 ? size.width / 2 : (i / (logs.length - 1)) * size.width;
      final norm = (bmis[i] - minV) / span;
      final y = size.height - padY - norm * usableH;
      return Offset(x, y);
    }

    final pts = [for (var i = 0; i < logs.length; i++) pt(i)];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    if (!compact) {
      final fill = Path.from(path)
        ..lineTo(pts.last.dx, size.height)
        ..lineTo(pts.first.dx, size.height)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [line.withValues(alpha: 0.28), line.withValues(alpha: 0.0)],
          ).createShader(Offset.zero & size),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 2.0 : 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final dotPaint = Paint()..color = line;
    if (compact) {
      canvas.drawCircle(pts.last, 3.0, dotPaint);
    } else {
      for (final p in pts) {
        canvas.drawCircle(p, 3.5, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(_BmiChartPainter old) => old.logs.length != logs.length || old.line != line || old.compact != compact;
}

class _HeroMetric extends StatelessWidget {
  final IconData icon;
  final Color tint;
  final String value, label;
  final VoidCallback? onTap;
  const _HeroMetric(this.icon, this.tint, this.value, this.label, {this.onTap});

  @override
  Widget build(BuildContext context) {
    final child = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: tint),
            const SizedBox(width: 4),
            Flexible(
              child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(cream, size: 16)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label(cream.withValues(alpha: 0.72), size: 12)),
      ],
    );
    return Expanded(
      child: onTap == null ? child : InkWell(borderRadius: BorderRadius.circular(R.s), onTap: onTap, child: child),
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
            AnimatedSwitcher(
              duration: M.quick,
              child: heat ? Heatmap(p, key: const ValueKey('heat')) : VisitCalendar(p, key: const ValueKey('cal')),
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
                        g > next ? 'You have been beating your goal for weeks. Try $g days?' : 'A goal of $g days fits your last month better.',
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
              Wrap(spacing: 8, runSpacing: 8, children: [for (final r in AppState.pauseReasons) Choice(r, on: false, onTap: () => s.pauseFor(r))]),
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
          Line(lead: const IconTile(Icons.receipt_long_outlined), title: 'Payments and invoices', last: true, onTap: () => push(context, const MyPayments())),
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
              PlanPicker(plans: s.gym.plans, perks: s.gym.perks, months: s.gym.months, value: pick, current: s.me.plan, onChanged: (p) => set(() => pick = p)),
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
        Text('Bring a friend to ${g.name}. They get ${g.referPct}% off one month and you get a month free, once the gym approves.', style: T.body(c.muted)),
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
    final linked = [
      if (s.watchApp.isNotEmpty) s.watchLabel,
      if (s.musicApp.isNotEmpty) s.musicLabel,
    ];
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
        Line(
          lead: Avatar(s.me, size: 40),
          title: s.me.name,
          sub: s.me.phone.isEmpty ? s.gym.name : '+91 ${s.me.phone}',
          trail: more('Account'),
          onTap: () => push(context, const _AccountPage()),
        ),
        if (s.role == Role.member)
          Line(
            lead: const IconTile(Icons.card_membership_rounded),
            title: 'Membership',
            sub: '${s.me.plan} · ₹${money(s.billOf(s.me).amount)}',
            trail: more(''),
            onTap: () => push(context, const _MembershipPage()),
          ),
        Line(
          lead: const IconTile(Icons.notifications_none_rounded),
          title: 'Notifications',
          trail: more(''),
          onTap: () => push(context, const _NotifyPage()),
        ),
        Line(lead: const IconTile(Icons.contrast_rounded), title: 'Theme', trail: const ThemePicker()),
        Line(
          lead: const IconTile(Icons.apps_rounded),
          title: 'Linked apps',
          sub: linked.isEmpty ? 'Not linked' : linked.join(' · '),
          trail: more(''),
          onTap: () => push(context, const _LinkedAppsPage()),
        ),
        Line(
          lead: const IconTile(Icons.lock_outline_rounded),
          title: 'Privacy',
          trail: more(''),
          onTap: () => push(context, const _PrivacyPage()),
          last: true,
        ),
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
        Line(lead: const IconTile(Icons.phone_iphone_rounded), title: s.me.phone.isEmpty ? 'No phone number' : '+91 ${s.me.phone}', sub: 'Sign-in number'),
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
  Widget build(BuildContext context) => const SubPage(
    title: 'Membership',
    children: [
      SizedBox(height: 8),
      MembershipCard(),
    ],
  );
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
              : TextButton(onPressed: s.clearWatchApp, child: Text('Delink', style: T.title(c.bad, size: 14))),
          onTap: () => pickWatchApp(context),
        ),
        Line(
          lead: const IconTile(Icons.music_note_rounded),
          title: 'Music app',
          sub: s.musicApp.isEmpty ? 'Not linked' : s.musicLabel,
          trail: s.musicApp.isEmpty
              ? pick('Pick')
              : TextButton(onPressed: s.clearMusicApp, child: Text('Delink', style: T.title(c.bad, size: 14))),
          onTap: () => pickApp(context, music: true),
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
    colors: [Color(0xFFF4F6F4), Color(0xFF9AA39C), Color(0xFFE2E6E2), Color(0xFF6F7871), Color(0xFFDCE1DC), Color(0xFF8C958E), Color(0xFFF4F6F4)],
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
            BoxShadow(
              color: won ? lime.withValues(alpha: 0.35) : shade(0.25),
              blurRadius: size * 0.18,
              offset: Offset(0, size * 0.05),
            ),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x55000000), width: 1),
            gradient: RadialGradient(
              center: const Alignment(-0.3, -0.4),
              radius: 1.0,
              colors: won ? const [Color(0xFFE4FF9A), Color(0xFFB8FF5C), Color(0xFF6FCB2A)] : const [Color(0xFF2F5A2B), Color(0xFF173315), Color(0xFF0A1A09)],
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
                    Expanded(child: Text(a.tier > 1 ? '${a.title} ×${a.tier}' : a.title, style: T.title(a.earned ? c.ink : c.muted, size: 16))),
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
        decoration: sq(color: st.frozenWeeks.contains(w) ? _ice(c) : (inStreak ? _band(c) : null), borderRadius: BorderRadius.circular(R.l)),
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
                          gradient: hit ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [G.primary, G.forest]) : null,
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

/// The gym league: unified card for joining or viewing the level leaderboard.
/// Instagram-style counts: number over label, three across.
class _StatRow extends StatelessWidget {
  final List<(int, String)> stats;
  const _StatRow(this.stats);
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        for (final (n, label) in stats)
          Expanded(
            child: Semantics(
              label: '$n $label',
              excludeSemantics: true,
              child: Column(
                children: [
                  Text('$n', style: T.h2(c.ink, size: 20)),
                  Text(label, style: T.label(c.muted, size: 12)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Contest-style leaderboard: podium for the top three, ranked rows below,
/// your own row always shown and highlighted.
class LeagueBlock extends StatelessWidget {
  const LeagueBlock({super.key});
  static const shown = 5;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (!s.inLeague) return const LeagueCard();
    final c = context.c;
    final rows = s.leagueRows(s.me);
    int rank(int score) => 1 + rows.where((r) => r.$2 > score).length;
    final podium = rows.take(3).toList();
    final rest = rows.skip(3).take(shown - 3).toList();
    final mine = rows.firstWhere((r) => r.$1.id == s.meId);
    if (!podium.contains(mine) && !rest.contains(mine)) rest.add(mine);

    Widget step((Person, int) r, double h) {
      final n = rank(r.$2), me = r.$1.id == s.meId;
      final medal = [const Color(0xFFE8B931), const Color(0xFFB8BEC6), const Color(0xFFCD8A55)][(n - 1).clamp(0, 2)];
      return Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Ringed(r.$1, ring: medal, size: n == 1 ? 56 : 44),
            const SizedBox(height: 4),
            Text(me ? 'You' : r.$1.first, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 14)),
            Text('${r.$2}', style: T.label(c.muted, size: 12)),
            const SizedBox(height: 4),
            Container(
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: me ? c.goodBg : c.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(R.m)),
              ),
              child: Text('$n', style: T.h2(me ? c.good : c.ink, size: 20)),
            ),
          ],
        ),
      );
    }

    Widget line((Person, int) r) {
      final me = r.$1.id == s.meId;
      return Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: S.gutter),
        decoration: BoxDecoration(color: me ? c.goodBg : null, borderRadius: BorderRadius.circular(R.m)),
        child: Row(
          children: [
            SizedBox(width: 28, child: Text('${rank(r.$2)}', style: T.title(c.muted, size: 16))),
            Avatar(r.$1, size: 36),
            const SizedBox(width: S.gutter),
            Expanded(child: Text(me ? 'You' : r.$1.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 14))),
            Text('${r.$2}', style: T.title(me ? c.good : c.ink, size: 14)),
          ],
        ),
      );
    }

    const heights = [88.0, 64.0, 48.0];
    final order = [if (podium.length > 1) 1, 0, if (podium.length > 2) 2];
    return Panel(
      padding: const EdgeInsets.all(S.card),
      child: Column(
        children: [
          SizedBox(
            height: 200,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [for (final i in order) step(podium[i], heights[i])]),
          ),
          if (rest.isNotEmpty) ...[const SizedBox(height: S.gutter), for (final r in rest) line(r)],
        ],
      ),
    );
  }
}
