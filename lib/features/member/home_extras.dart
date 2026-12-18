/// Home cards under the main deck: your progress, buddies' workouts with
/// kudos, the latest gym post and this week's challenge.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../logic/levels.dart';
import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'you.dart';
import 'notifications.dart';

DateTime _weekStart(DateTime today) => today.subtract(Duration(days: today.weekday - 1));

/// Your climb: a ring for the level, the six-level ladder, and the numbers
/// that move it (this week against last, sessions, boost, unlock date).
class Stat {
  final String value, label;
  final String? suffix;
  final Color? color;
  final IconData? icon;
  final VoidCallback? onTap;
  const Stat(this.value, this.label, {this.suffix, this.color, this.icon, this.onTap});
}

class NumberStrip extends StatelessWidget {
  final List<Stat> stats;
  final bool dark;
  const NumberStrip(this.stats, {super.key, this.dark = false});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ink = dark ? Colors.white : c.ink;
    final muted = dark ? Colors.white.withValues(alpha: 0.7) : c.muted;
    final line = dark ? Colors.white.withValues(alpha: 0.14) : c.line;
    return IntrinsicHeight(
      child: Row(
        children: [
          for (final (i, st) in stats.indexed) ...[
            if (i > 0) VerticalDivider(width: 1, thickness: 1, indent: 6, endIndent: 6, color: line),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: st.onTap,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (st.icon != null) ...[
                          Icon(st.icon, size: 15, color: st.color ?? ink),
                          const SizedBox(width: 4),
                        ],
                        Text(st.value, style: T.number(st.color ?? ink, size: 18)),
                        if (st.suffix != null) Text(st.suffix!, style: T.label(muted, size: 12)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(st.label, style: T.label(muted, size: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ProgressCard extends StatelessWidget {
  /// Optional top part: on You it is your face, name, streak and week.
  final Widget? header;
  const ProgressCard({super.key, this.header});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final me = s.me;
    final st = s.myLevel;
    final n = st.next;
    final (rank, of) = s.leagueRank(me);
    final from = _weekStart(s.today);
    final mine = s.logs.where((l) => l.person == me.id).toList();
    final week = mine.where((l) => !dayOf(l.at).isBefore(from)).toList();
    final muscles = <String, int>{};
    for (final l in week) {
      muscles[l.muscle] = (muscles[l.muscle] ?? 0) + 1;
    }
    final top = (muscles.entries.toList()..sort((a, b) => b.value - a.value)).firstOrNull?.key;
    final unlock = st.earliestUnlock;
    final soft = cream.withValues(alpha: 0.72);

    String n0(num v) => v.round().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
    final pct = (st.progress * 100).round();
    Widget chip(String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(R.s)),
      child: Text(t, style: T.label(cream, size: 11.5).copyWith(fontWeight: FontWeight.w700)),
    );

    return Hero2(
      child: InkWell(
        onTap: () => push(context, const LeaguePage()),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (header != null) ...[
            header!,
            const SizedBox(height: 16),
            Divider(height: 1, color: Colors.black.withValues(alpha: 0.25)),
            const SizedBox(height: 16),
          ],
          Row(children: [
            Expanded(child: Text('YOUR CLIMB', style: T.label(soft, size: 10.5).copyWith(letterSpacing: 1.4, fontWeight: FontWeight.w800))),
            if (rank > 0)
              Container(
                padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(R.s)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text('#$rank', style: T.title(cream, size: 13)),
                  Text(' of $of', style: T.label(soft, size: 11.5)),
                  Icon(Icons.chevron_right_rounded, size: 16, color: cream),
                ]),
              ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            // Progress ring with the level number inside.
            SizedBox.square(
              dimension: 88,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: n == null ? 1 : st.progress),
                duration: const Duration(milliseconds: 1100),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => CustomPaint(
                  painter: _Ring(v),
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('LEVEL', style: T.label(soft, size: 9).copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w800)),
                      Text('${st.level.index + 1}', style: T.number(cream, size: 30).copyWith(height: 1, fontStyle: FontStyle.italic)),
                    ]),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(st.level.label, style: T.h1(cream, size: 32).copyWith(fontStyle: FontStyle.italic, height: 1.05)),
                ),
                const SizedBox(height: 4),
                Text.rich(TextSpan(children: [
                  TextSpan(text: n0(st.points), style: T.title(cream, size: 14)),
                  TextSpan(text: n == null ? ' pts · top level' : ' / ${n0(n.threshold)} pts', style: T.label(soft, size: 12.5)),
                ])),
                const SizedBox(height: 2),
                Text(n == null ? 'Hold the crown' : '${n0(st.toNext)} to ${n.label} · $pct%', style: T.title(G.bright, size: 12.5)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          // The six levels: reached ones lit, the current one outlined.
          Row(children: [
            for (final l in Level.values) ...[
              if (l.index > 0) const SizedBox(width: 4),
              Expanded(
                child: Column(children: [
                  Container(
                    height: 6,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      gradient: l.index < st.level.index ? limeGradient : null,
                      color: l == st.level ? G.signature.withValues(alpha: 0.55) : (l.index < st.level.index ? null : Colors.black.withValues(alpha: 0.25)),
                      border: l == st.level ? Border.all(color: G.bright, width: 1) : null,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    l.label,
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: T.label(l.index <= st.level.index ? cream : soft.withValues(alpha: 0.6), size: 10).copyWith(fontWeight: l.index <= st.level.index ? FontWeight.w800 : null),
                  ),
                ]),
              ),
            ],
          ]),
          const SizedBox(height: 14),
          NumberStrip(dark: true, [
            Stat('${st.weekPoints.round()}', 'Week pts'),
            Stat('${st.weekSessions}', 'Sessions', suffix: '/${LevelRules.sessionsPerWeek}'),
            Stat('+${(st.boost * 100).round()}%', 'Boost', color: ember),
            Stat('${s.kudosThisWeek(me)}', 'Kudos', icon: Icons.favorite_rounded, color: null),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            chip('Min ${st.level.minExercises} moves a session'),
            if (top != null) chip('Most trained: $top'),
            if (n != null && unlock != null && unlock.isAfter(s.today)) chip('${n.label} opens ${dateText(unlock)}'),
          ]),
        ]),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  final double v;
  _Ring(this.v);
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 5;
    final c = size.center(Offset.zero);
    canvas.drawCircle(c, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = cream.withValues(alpha: 0.15));
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(
      rect,
      -1.5708,
      6.2832 * v,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..shader = const SweepGradient(colors: [G.signature, G.bright, G.signature]).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_Ring o) => o.v != v;
}

/// Buddies' recent workouts, each with a one-tap kudos.
class BuddyActivity extends StatelessWidget {
  const BuddyActivity({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final items = s.buddyActivity().take(5).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    String when(DateTime d) {
      final ago = s.today.difference(d).inDays;
      return ago == 0 ? 'Today' : (ago == 1 ? 'Yesterday' : '$ago days ago');
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Head('Buddies'),
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: Column(children: [
          for (final (i, a) in items.indexed) ...[
            if (i > 0) Divider(height: 1, color: c.line),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                Avatar(a.p, size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${a.p.first} trained', style: T.title(c.ink, size: 14.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${when(a.day)} · ${a.sets} sets · ${a.muscles.take(2).join(', ')}', style: T.label(c.muted, size: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                _KudosButton(p: a.p, day: a.day),
              ]),
            ),
          ],
        ]),
      ),
    ]);
  }
}

class _KudosButton extends StatelessWidget {
  final Person p;
  final DateTime day;
  const _KudosButton({required this.p, required this.day});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final on = s.kudoed(p, day);
    final n = s.kudosOn(p, day);
    return GestureDetector(
      onTap: on
          ? null
          : () {
              buzz();
              s.giveKudos(p, day);
            },
      child: AnimatedContainer(
        duration: M.base,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: ShapeDecoration(
          color: on ? lime : Colors.transparent,
          shape: StadiumBorder(side: BorderSide(color: on ? lime : c.line, width: 1.4)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          AnimatedScale(
            scale: on ? 1.15 : 1,
            duration: M.base,
            curve: Curves.elasticOut,
            child: Text('💪', style: TextStyle(fontSize: on ? 15 : 14)),
          ),
          if (n > 0) ...[const SizedBox(width: 5), Text('$n', style: T.title(on ? onLime : c.ink, size: 13))],
        ]),
      ),
    );
  }
}

/// The newest gym post: pinned first.
class GymPost extends StatelessWidget {
  const GymPost({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final all = s.inbox.toList()..sort((a, b) => a.pinned != b.pinned ? (a.pinned ? -1 : 1) : b.at.compareTo(a.at));
    final n = all.where((x) => !x.audience.startsWith('tr:') && !x.audience.startsWith('to:')).firstOrNull;
    if (n == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Head('From the gym'),
      Panel(
        onTap: () => push(context, const NewsPage()),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(n.pinned ? Icons.push_pin_rounded : Icons.campaign_rounded, color: c.good, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n.title, style: T.title(c.ink, size: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 3),
              Text(n.body, style: T.body(c.muted, size: 13), maxLines: 2, overflow: TextOverflow.ellipsis),
            ]),
          ),
          if (!n.readBy.contains(s.meId)) Container(width: 8, height: 8, margin: const EdgeInsets.only(top: 6, left: 8), decoration: const BoxDecoration(color: lime, shape: BoxShape.circle)),
        ]),
      ),
    ]);
  }
}

/// A weekly challenge that changes every week, with how many in the gym finished it.
class WeeklyChallenge extends StatelessWidget {
  const WeeklyChallenge({super.key});

  static const _list = [
    ('Show up 3 times', 'visits', 3),
    ('Log 40 sets', 'sets', 40),
    ('Train 4 different muscles', 'muscles', 4),
    ('Log 500 reps', 'reps', 500),
  ];

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final from = _weekStart(s.today);
    final weekNo = from.difference(DateTime(2026)).inDays ~/ 7;
    final (name, kind, base) = _list[weekNo % _list.length];
    // Each league gets its own target: higher levels are asked for more.
    final lv = s.myLevel.level.index;
    final goal = kind == 'visits' || kind == 'muscles' ? base + lv ~/ 2 : (base * (1 + lv * .25)).round();
    final title = name.replaceFirst(RegExp(r'\d+'), '$goal');
    int score(Person p) {
      final logs = s.logs.where((l) => l.person == p.id && !dayOf(l.at).isBefore(from));
      return switch (kind) {
        'visits' => p.visits.where((v) => !dayOf(v).isBefore(from)).map(dayOf).toSet().length,
        'sets' => logs.length,
        'muscles' => {for (final l in logs) l.muscle}.length,
        _ => logs.fold(0, (a, l) => a + l.reps),
      };
    }

    final mine = score(s.me);
    // Counted among your league only.
    final league = s.leagueRows(s.me).map((r) => r.$1).toList();
    final done = league.where((p) => score(p) >= goal).length;
    final left = 7 - s.today.difference(from).inDays;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Head('Weekly challenge'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(mine >= goal ? Icons.emoji_events_rounded : Icons.flag_rounded, color: mine >= goal ? const Color(0xFFFFC233) : c.good, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: T.title(c.ink, size: 15))),
            Text('${mine.clamp(0, goal)}/$goal', style: T.title(c.ink, size: 15)),
          ]),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(R.full),
            child: LinearProgressIndicator(value: (mine / goal).clamp(0, 1).toDouble(), minHeight: 6, color: lime, backgroundColor: c.line),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Text('$done of ${league.length} in your league done', style: T.label(c.muted, size: 11)),
            const Spacer(),
            Text('$left ${left == 1 ? 'day' : 'days'} left', style: T.label(c.muted, size: 11)),
          ]),
        ]),
      ),
    ]);
  }
}
