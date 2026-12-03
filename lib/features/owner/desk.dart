import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../logic/insights.dart';
import '../../logic/streak.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'more.dart';
import 'people.dart';

class DeskTab extends StatelessWidget {
  const DeskTab({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final inNow = s.roster.where(s.inNow).toList();
    final todayVisits = s.roster.where((p) => s.visitedOn(p, s.today)).length;
    final early = s.members.where((p) => s.isNew(p) && !s.isSlipping(p)).toList();
    final overdue = s.members.where(s.overdue).length;
    final rush = s.rush, needs = s.needsYou;
    return TabPage(
      title: s.gym.name,
      over: dateText(s.now),
      actions: [RoundIcon(Icons.qr_code_2_rounded, tip: 'Front desk code', onTap: () => push(context, const DeskCodePage()))],
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 14),
              Hero2(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Fixed(child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('${inNow.length}', style: T.number(cream, size: 78)),
                    const SizedBox(width: 10),
                    Padding(padding: const EdgeInsets.only(bottom: 9), child: Text('in the\ngym now', style: T.h2(cream, size: 20))),
                  ])),
                  const SizedBox(height: 6),
                  Text('$todayVisits ${todayVisits == 1 ? 'check-in' : 'check-ins'} today${_compare(todayVisits, rush)}', style: T.body(cream.withValues(alpha: 0.85), size: 15)),
                  const SizedBox(height: 16),
                  RushChart(rush, s.now.hour),
                  const SizedBox(height: 8),
                  Text(rush.peak == null ? 'Busy hours appear after a few weeks.' : 'Usually busiest ${hourText(rush.peak!)} to ${hourText(rush.peak! + 1)} on this day', style: T.body(cream.withValues(alpha: 0.85))),
                  if (inNow.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Row(children: [for (final p in inNow.take(7)) Padding(padding: const EdgeInsets.only(right: 8), child: Avatar(p, size: 36))]),
                  ],
                ]),
              ),
              Head(needs.isEmpty ? 'Nothing needs you' : 'Needs you', action: needs.length > 4 ? 'See all ${needs.length}' : null, onAction: () => s.go(1)),
              if (needs.isEmpty) Text('Everyone has paid and nobody is slipping away.', style: T.body(c.muted)),
              for (final n in needs.take(4))
                Line(
                  lead: Avatar(n.person),
                  title: n.person.name,
                  sub: n.why,
                  onTap: n.kind == Need.join ? null : () => push(context, PersonPage(n.person)),
                  trail: switch (n.kind) {
                    Need.join => Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(tooltip: 'Decline ${n.person.name}', onPressed: () => s.approve(n.person, false), icon: Icon(Icons.close_rounded, color: c.muted)),
                      AppButton('Accept', small: true, onTap: () => s.approve(n.person, true)),
                    ]),
                    Need.away => AppButton('Say hello', small: true, kind: Btn.outline, onTap: () => s.say('In the live app this opens a message to ${n.person.first}')),
                    Need.fee => AppButton('Received', small: true, kind: Btn.outline, onTap: () => recordSheet(context, n.person)),
                  },
                ),
              const Head('Money this month'),
              Panel(
                onTap: () => s.go(2),
                child: Row(children: [
                  Expanded(child: _money(context, 'Collected', s.collected, c.good)),
                  Expanded(child: _money(context, 'Overdue, $overdue ${overdue == 1 ? 'person' : 'people'}', s.pending, s.pending == 0 ? c.good : c.bad)),
                ]),
              ),
              if (early.isNotEmpty) ...[
                const Head('First six weeks'),
                Text('Most people who quit do it early. Greet them by name.', style: T.body(c.muted)),
                for (final p in early)
                  Line(lead: Avatar(p), title: p.name, sub: '${p.visits.length} visits so far, ${s.streak(p).done} this week', onTap: () => push(context, PersonPage(p))),
              ],
              const SizedBox(height: 8),
              Text('New members show after 5 days away. Others depend on their goal, for example ${HabitRules.slippingAfter(3, isNew: false)} days at 3 a week.', style: T.body(c.muted, size: 13)),
            ],
          ),
        ),
      ],
    );
  }

  /// Compares with the same time on the last four of this weekday.
  String _compare(int today, Rush r) {
    if (r.peak == null) return '';
    final d = today - r.usualByNow.round();
    return d == 0 ? ', as usual for now' : ', ${d.abs()} ${d > 0 ? 'more' : 'fewer'} than usual by now';
  }

  Widget _money(BuildContext context, String label, int n, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [Text('₹${money(n)}', style: T.h1(color, size: 26)), const SizedBox(height: 2), Text(label, style: T.body(context.c.muted, size: 13))],
  );
}

class RushChart extends StatelessWidget {
  final Rush rush;
  final int hour;
  const RushChart(this.rush, this.hour, {super.key});
  @override
  Widget build(BuildContext context) {
    final top = rush.hours.fold(0.0, (a, b) => a > b ? a : b);
    return Semantics(
      label: rush.peak == null ? 'No busy hours yet' : 'Busy hours, highest at ${hourText(rush.peak!)}',
      excludeSemantics: true,
      child: Column(children: [
        SizedBox(
          height: 52,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (i, n) in rush.hours.indexed)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  height: top == 0 ? 4 : 4 + 48 * n / top,
                  decoration: BoxDecoration(color: i + Rush.from == hour ? lime : cream.withValues(alpha: 0.32), borderRadius: BorderRadius.circular(4)),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        Fixed(
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final h in [5, 11, 17, 22]) Text(hourText(h), style: T.label(cream.withValues(alpha: 0.75))),
          ]),
        ),
      ]),
    );
  }
}
