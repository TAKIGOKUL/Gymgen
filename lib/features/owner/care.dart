import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../logic/reminders.dart';
import '../../models/models.dart';
import '../../services/share.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/photo.dart';

/// UPI payments members say they made. The owner checks the bank app for
/// the reference, then confirms. Only then is the fee marked paid.
class ClaimsPanel extends StatelessWidget {
  const ClaimsPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final list = s.gymClaims;
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Head('Payments to confirm, ${list.length}'),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              for (final (i, cl) in list.indexed)
                Line(
                  lead: Avatar(s.person(cl.personId), size: 40),
                  title: '₹${money(cl.amount)} · ${s.person(cl.personId).name}',
                  sub: 'UPI ref ${cl.ref}. Check it in your bank app',
                  last: i == list.length - 1,
                  trail: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Not received',
                        onPressed: () => s.settleClaim(cl, false),
                        icon: Icon(Icons.close_rounded, color: c.muted),
                      ),
                      AppButton('Received', small: true, onTap: () => s.settleClaim(cl, true)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Friends who joined on a member's invite. Nothing is discounted until the
/// owner approves: the friend gets the gym's % off one month, the member
/// who invited them a free month.
class ReferralsPanel extends StatelessWidget {
  const ReferralsPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final list = s.referralAsks;
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Head('Referral offers, ${list.length}'),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              for (final (i, r) in list.indexed)
                Line(
                  lead: Avatar(s.person(r.joinedId!), size: 40),
                  title: '${r.name}, invited by ${s.person(r.from).first}',
                  sub: '${r.pct}% off ${r.name.split(' ').first}\'s first month, a free month for ${s.person(r.from).first}',
                  last: i == list.length - 1,
                  trail: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Decline the offer',
                        onPressed: () => s.decideReferral(r, false),
                        icon: Icon(Icons.close_rounded, color: c.muted),
                      ),
                      AppButton('Approve', small: true, onTap: () => s.decideReferral(r, true)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Which reminder wordings bring people in, and which controls get used.
/// Counted on this phone; with a server these add up across every member.
class WhatWorksPanel extends StatelessWidget {
  const WhatWorksPanel({super.key});

  static String _label(String id) {
    final parts = id.split(':');
    return switch (parts.first) {
      'tab' => 'Tab ${(int.tryParse(parts.last) ?? 0) + 1}',
      'notification' => 'Opened a reminder',
      _ => '${parts.skip(1).join(':')} (${parts.first})',
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final sent = [
      for (final t in nudgeTemplates)
        if ((s.nudgeStats[t.id]?.sent ?? 0) > 0) (t, s.nudgeStats[t.id]!),
    ]..sort((a, b) => b.$2.rate.compareTo(a.$2.rate));
    final used = s.usage.entries.where((e) => !e.key.startsWith('notification:')).toList()..sort((a, b) => b.value - a.value);
    final most = used.take(5).toList();
    final least = used.length > 5 ? used.reversed.take(5).toList() : <MapEntry<String, int>>[];
    Widget sub(String t) => Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 4),
      child: Text(t, style: T.title(c.ink, size: 14)),
    );
    Widget row(String a, String b) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(a, style: T.body(c.ink, size: 13), maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: 10),
          Text(b, style: T.body(c.muted, size: 12)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Head('What works'),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Counted on this phone. Reminders that bring people in are sent more often.', style: T.body(c.muted, size: 13)),
              sub('Reminders'),
              if (sent.isEmpty) Text('None sent yet', style: T.body(c.muted, size: 13)),
              for (final (t, st) in sent)
                row(t.title.replaceAll(RegExp(r'\{\w+\}'), '…'), '${st.sent} sent · ${st.opened} opened · ${(st.won / st.sent * 100).round()}% came'),
              sub('Most used'),
              if (most.isEmpty) Text('Nothing tapped yet', style: T.body(c.muted, size: 13)),
              for (final e in most) row(_label(e.key), '${e.value}'),
              if (least.isNotEmpty) ...[sub('Least used'), for (final e in least) row(_label(e.key), '${e.value}')],
            ],
          ),
        ),
      ],
    );
  }
}

/// Photos and messages people flagged. The owner takes them down or keeps them.
class ReportsPanel extends StatelessWidget {
  const ReportsPanel({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final list = s.openReports;
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Head('Reported, ${list.length}'),
        for (final r in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(r.kind == 'instant' ? Icons.photo_outlined : Icons.chat_bubble_outline_rounded, size: 18, color: c.bad),
                      const SizedBox(width: 8),
                      Expanded(child: Text('${r.kind == 'instant' ? 'Photo' : 'Message'} by ${s.person(r.about).name}', style: T.title(c.ink))),
                      Text(agoText(r.at, s.now), style: T.body(c.muted, size: 12)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (r.kind == 'instant')
                    for (final i in s.instants.where((i) => i.id == r.target && !i.removed && i.path != null))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SizedBox(height: 140, child: PhotoPreview(i.path!)),
                      ),
                  if (r.text.isNotEmpty) Text('“${r.text}”', style: T.body(c.ink)),
                  Text('Reported by ${s.person(r.by).first}', style: T.body(c.muted, size: 12)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton('Keep', small: true, kind: Btn.outline, expand: true, onTap: () => s.closeReport(r, remove: false)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppButton('Take down', small: true, kind: Btn.dark, expand: true, onTap: () => s.closeReport(r, remove: true)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// A row on the desk that opens the at-risk list.
class AtRiskLine extends StatelessWidget {
  const AtRiskLine({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final n = s.atRisk.length;
    return Panel(
      onTap: () => push(context, const AtRiskPage()),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: sq(color: n == 0 ? c.goodBg : c.warmBg, borderRadius: BorderRadius.circular(R.m)),
            child: Icon(n == 0 ? Icons.favorite_border_rounded : Icons.trending_down_rounded, size: 20, color: n == 0 ? c.good : c.warm),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(n == 0 ? 'Nobody at risk right now' : '$n ${n == 1 ? 'member' : 'members'} may stop coming', style: T.title(c.ink)),
                Text('A friendly message now brings most of them back', style: T.body(c.muted, size: 13)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.muted),
        ],
      ),
    );
  }
}

/// Members most likely to leave, with the reasons and a one-tap message.
class AtRiskPage extends StatelessWidget {
  const AtRiskPage({super.key});

  static String note(AppState s, Person p) {
    final away = s.daysAway(p);
    return p.lastVisit == null
        ? 'Hi ${p.first}, this is ${s.gym.name}. Welcome again! Come by this week and we will set you up with a plan.'
        : 'Hi ${p.first}, we have missed you at ${s.gym.name} the last $away days. Your spot is waiting. Shall we see you this week?';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final list = s.atRisk;
    return SubPage(
      title: 'At risk',
      subtitle: 'Visits, fees and company, scored',
      children: [
        const SizedBox(height: 8),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 40),
            child: Center(child: Text('Everyone is coming. Nice.', style: T.body(c.muted))),
          ),
        for (final p in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Avatar(p, size: 40),
                      const SizedBox(width: 12),
                      Expanded(child: Text(p.name, style: T.title(c.ink, size: 16))),
                      _Score(s.churnRisk(p).score),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final w in s.churnRisk(p).why) Tag(w)]),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          'WhatsApp',
                          small: true,
                          icon: Icons.chat_rounded,
                          lead: true,
                          expand: true,
                          onTap: () async {
                            if (!await Outside.whatsapp(p.phone, note(s, p))) await Outside.shareText(note(s, p));
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppButton(
                          'Share',
                          small: true,
                          kind: Btn.outline,
                          icon: Icons.ios_share_rounded,
                          lead: true,
                          expand: true,
                          onTap: () => Outside.shareText(note(s, p)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Score extends StatelessWidget {
  final int score;
  const _Score(this.score);
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final high = score >= 70;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: high ? c.badBg : c.warmBg, borderRadius: BorderRadius.circular(R.full)),
      child: Text('Risk $score', style: T.title(high ? c.bad : c.warm, size: 12)),
    );
  }
}

/// Money expected from renewals in the coming weeks, at today's prices.
class RenewalsCard extends StatelessWidget {
  const RenewalsCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final soon = s.renewals(30);
    final total = soon.fold(0, (a, r) => a + r.$2);
    final week = soon.where((r) => s.dueIn(r.$1) <= 7).fold(0, (a, r) => a + r.$2);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Next 30 days', style: T.label(c.muted)),
          const SizedBox(height: 4),
          Text('₹${money(total)}', style: T.h1(c.ink, size: 28)),
          Text('${soon.length} renewals · ₹${money(week)} this week', style: T.body(c.muted, size: 13)),
          if (soon.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final (p, fee) in soon.take(4))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(c.ink, size: 14)),
                    ),
                    Text('${dateText(p.due)} · ₹${money(fee)}', style: T.body(c.muted, size: 13)),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
