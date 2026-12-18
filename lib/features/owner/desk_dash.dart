/// The owner's Desk at a glance: who is in today, live, and the three lists
/// that need action, each with a one-tap reminder.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Today's check-ins, newest first, with how many are in right now.
class LiveCheckins extends StatelessWidget {
  const LiveCheckins({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    DateTime? lastToday(Person p) => p.visits.where((v) => dayOf0(v) == s.today).fold<DateTime?>(null, (a, v) => a == null || v.isAfter(a) ? v : a);
    final today = s.members.where((p) => s.visitedOn(p, s.today)).toList()..sort((a, b) => lastToday(b)!.compareTo(lastToday(a)!));
    final inNow = today.where(s.inNow).length;
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const _LiveDot(),
          const SizedBox(width: 8),
          Text('Today', style: T.title(c.ink, size: 15)),
          const Spacer(),
          Text('${today.length}', style: T.h2(c.ink, size: 20)),
          Text(' in · $inNow now', style: T.label(c.muted, size: 12)),
        ]),
        if (today.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 44 + MediaQuery.textScalerOf(context).scale(16),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: today.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final p = today[i];
                final t = lastToday(p)!;
                return Column(children: [
                  Avatar(p, size: 38, dot: s.inNow(p) ? c.good : null),
                  const SizedBox(height: 3),
                  Text('${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}', style: T.label(c.muted, size: 10.5)),
                ]);
              },
            ),
          ),
        ],
      ]),
    );
  }
}

DateTime dayOf0(DateTime d) => DateTime(d.year, d.month, d.day);

class _LiveDot extends StatefulWidget {
  const _LiveDot();
  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _a,
    builder: (_, _) => Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: lime,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: lime.withValues(alpha: (1 - _a.value) * .7), blurRadius: 0, spreadRadius: 6 * _a.value)],
      ),
    ),
  );
}

/// Overdue fees, renewals due this week, and members away 10+ days.
class ActionTiles extends StatelessWidget {
  const ActionTiles({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final overdue = s.members.where((p) => p.approved && p.leftOn == null && s.overdue(p)).toList();
    final soon = s.expiringSoon;
    final away = s.awayFor();
    final gym = s.gym.name;
    final tiles = [
      (Icons.currency_rupee_rounded, overdue, 'Overdue', c.bad, 'fee', 'Fee overdue', 'Your $gym fee is overdue. Pay in the app to keep training.'),
      (Icons.event_repeat_rounded, soon, 'Due in 7 days', c.warm, 'renew', 'Renewal coming up', 'Your $gym plan renews this week. Pay in the app in one tap.'),
      (Icons.directions_walk_rounded, away, 'Away 10+ days', c.muted, 'away', 'We miss you 💪', 'It has been a while. Come in this week, your streak is waiting.'),
    ];
    return Row(children: [
      for (final (i, (icon, list, label, fg, kind, title, body)) in tiles.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: Panel(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            onTap: list.isEmpty ? null : () => _listSheet(context, label, list),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, size: 20, color: list.isEmpty ? c.muted : fg),
              const SizedBox(height: 6),
              Text('${list.length}', style: T.h1(c.ink, size: 24)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label(c.muted, size: 11)),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 30,
                child: s.remindedToday(kind)
                    ? Center(child: Text('Sent ✓', style: T.label(c.good, size: 12)))
                    : OutlinedButton(
                        style: OutlinedButton.styleFrom(padding: EdgeInsets.zero, side: BorderSide(color: list.isEmpty ? c.line : lime), shape: const StadiumBorder()),
                        onPressed: list.isEmpty
                            ? null
                            : () {
                                buzz();
                                final n = s.remindPeople(list, kind, title, body);
                                s.say('Reminded $n');
                              },
                        child: Text('Remind', style: T.label(list.isEmpty ? c.muted : c.ink, size: 12)),
                      ),
              ),
            ]),
          ),
        ),
      ],
    ]);
  }

  static void _listSheet(BuildContext context, String title, List<Person> list) => sheet<void>(context, '$title · ${list.length}', (ctx) {
    final s = ctx.read<AppState>();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (final p in list.take(40))
        Line(
          lead: Avatar(p, size: 36),
          title: p.name,
          sub: s.overdue(p) ? '${-s.dueIn(p)} days late · ₹${p.fee}' : (s.daysAway(p) >= 10 ? 'Away ${s.daysAway(p)} days' : 'Due ${dateText(p.due)} · ₹${p.fee}'),
        ),
    ]);
  });
}

/// Fees falling due over the next 4 weeks, week by week.
class RenewalsPipeline extends StatelessWidget {
  const RenewalsPipeline({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final live = s.members.where((p) => p.approved && p.leftOn == null && !s.overdue(p)).toList();
    final weeks = [
      for (var w = 0; w < 4; w++) live.where((p) => s.dueIn(p) >= w * 7 && s.dueIn(p) < (w + 1) * 7 && p.endsOn == null).toList(),
    ];
    final leaving = s.leaving;
    final top = weeks.map((l) => l.fold(0, (a, p) => a + p.fee)).fold(1, (a, b) => a > b ? a : b);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, l) in weeks.indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          Row(children: [
            SizedBox(width: 74, child: Text(['This week', 'Next week', 'In 2 wks', 'In 3 wks'][i], style: T.label(c.muted, size: 12))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(R.full),
                child: LinearProgressIndicator(value: l.fold(0, (a, p) => a + p.fee) / top, minHeight: 8, color: lime, backgroundColor: c.line),
              ),
            ),
            SizedBox(width: 86, child: Text('₹${l.fold(0, (a, p) => a + p.fee)} · ${l.length}', textAlign: TextAlign.right, style: T.title(c.ink, size: 13))),
          ]),
        ],
        if (leaving.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('${leaving.length} leaving · ₹${leaving.fold(0, (a, p) => a + p.fee)}/mo', style: T.label(c.bad, size: 12)),
        ],
      ]),
    );
  }
}

/// The gym's UPI payment link, to share or copy.
class PayLinkCard extends StatelessWidget {
  const PayLinkCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final upi = s.gym.upi;
    if (upi.isEmpty) return const SizedBox.shrink();
    final link = Uri(scheme: 'upi', host: 'pay', queryParameters: {'pa': upi, 'pn': s.gym.name, 'cu': 'INR'}).toString();
    return Panel(
      child: Row(children: [
        const IconTile(Icons.link_rounded),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Payment link', style: T.title(c.ink, size: 15)),
            Text(upi, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label(c.muted, size: 12)),
          ]),
        ),
        RoundIcon(Icons.copy_rounded, tip: 'Copy', onTap: () {
          Clipboard.setData(ClipboardData(text: link));
          s.say('Link copied');
        }),
        const SizedBox(width: 8),
        RoundIcon(Icons.ios_share_rounded, tip: 'Share', onTap: () => SharePlus.instance.share(ShareParams(text: 'Pay ${s.gym.name}: $link'))),
      ]),
    );
  }
}
