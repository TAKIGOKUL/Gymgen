import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: const Color(0xFF201E1D), borderRadius: BorderRadius.circular(24), border: Border.all(color: cream.withValues(alpha: 0.08))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Fixed(child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('${inNow.length}', style: T.display(cream, size: 84)),
                    const SizedBox(width: 10),
                    Padding(padding: const EdgeInsets.only(bottom: 9), child: Text('in the\ngym now', style: T.h2(cream, size: 20))),
                  ])),
                  const SizedBox(height: 6),
                  Text('$todayVisits ${todayVisits == 1 ? 'check-in' : 'check-ins'} today, ${s.members.length} members', style: T.body(cream.withValues(alpha: 0.85), size: 15)),
                  if (inNow.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Row(children: [for (final p in inNow.take(7)) Padding(padding: const EdgeInsets.only(right: 8), child: Avatar(p, size: 36))]),
                  ],
                ]),
              ),
              if (s.requests.isNotEmpty) ...[
                const Head('Wants to join'),
                for (final p in s.requests)
                  Line(
                    lead: Avatar(p),
                    title: p.name,
                    sub: p.phone,
                    trail: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(tooltip: 'Decline ${p.name}', onPressed: () => s.approve(p, false), icon: Icon(Icons.close_rounded, color: c.muted)),
                      AppButton('Accept', small: true, onTap: () => s.approve(p, true)),
                    ]),
                  ),
              ],
              const Head('Money this month'),
              Panel(
                onTap: () => s.go(2),
                child: Row(children: [
                  Expanded(child: _money(context, 'Collected', s.collected, c.good)),
                  Expanded(child: _money(context, 'Overdue, $overdue ${overdue == 1 ? 'person' : 'people'}', s.pending, c.accent)),
                ]),
              ),
              const Head('Slipping away'),
              Text('A short hello now works better than a discount later.', style: T.body(c.muted)),
              if (s.slipping.isEmpty) const Empty('Nobody is slipping', 'People who stay away longer than usual appear here.'),
              for (final p in s.slipping)
                Line(
                  lead: Avatar(p),
                  title: p.name,
                  sub: 'Away ${s.daysAway(p)} days, goal ${s.streak(p).goal} a week${s.isNew(p) ? ', new member' : ''}',
                  trail: AppButton('Say hello', small: true, kind: Btn.outline, onTap: () => s.say('In the live app this opens a message to ${p.first}')),
                  onTap: () => push(context, PersonPage(p)),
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

  Widget _money(BuildContext context, String label, int n, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [Text('₹${money(n)}', style: T.h1(color, size: 26)), const SizedBox(height: 2), Text(label, style: T.body(context.c.muted, size: 13))],
  );
}
