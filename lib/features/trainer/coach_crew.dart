import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../member/crew.dart';
import '../member/notifications.dart';
import 'trainer.dart';

/// Why a client needs the trainer this week, worst first. Home covers today;
/// this tab is about the week and the relationship.
enum Need { unread, away, atRisk, behind }

typedef ClientWeek = ({Person p, int done, int goal, int daysLeft, Need? need, String why});

ClientWeek weekOf(AppState s, Person p) {
  final st = s.streak(p);
  final left = (st.goal - st.done).clamp(0, 99);
  final chat = s.crews.where((x) => x.id == 'dm:${s.meId}:${p.id}').firstOrNull;
  final (Need?, String) need = switch (true) {
    _ when chat != null && s.unseen(chat) => (Need.unread, 'Sent you a message'),
    _ when s.isSlipping(p) => (Need.away, 'Away ${s.daysAway(p)} days'),
    // More visits to go than days left: the week is slipping away.
    _ when left > 0 && left > st.daysLeft => (Need.atRisk, '$left to go, ${st.daysLeft} ${st.daysLeft == 1 ? 'day' : 'days'} left'),
    _ when left > 0 && st.done == 0 && st.daysLeft <= 4 => (Need.behind, 'No visit yet this week'),
    _ => (null, ''),
  };
  return (p: p, done: st.done, goal: st.goal, daysLeft: st.daysLeft, need: need.$1, why: need.$2);
}

class TrainerCrewTab extends StatelessWidget {
  const TrainerCrewTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final weeks = [for (final p in s.clientsOf(s.meId!)) weekOf(s, p)]
      ..sort((a, b) => (a.done / (a.goal == 0 ? 1 : a.goal)).compareTo(b.done / (b.goal == 0 ? 1 : b.goal)));
    final needs = weeks.where((w) => w.need != null).toList()..sort((a, b) => a.need!.index - b.need!.index);
    final chats = [
      for (final w in weeks)
        if (s.crews.where((x) => x.id == 'dm:${s.meId}:${w.p.id}' && x.chat.isNotEmpty).firstOrNull case final Crew ch) (p: w.p, chat: ch),
    ]..sort((a, b) => b.chat.chat.last.at.compareTo(a.chat.chat.last.at));

    return TabPage(
      title: 'Crew',
      actions: [
        if (weeks.isNotEmpty) RoundIcon(Icons.campaign_outlined, tip: 'Message all clients', onTap: () => messageSheet(context)),
        RoundIcon(Icons.group_add_outlined, tip: 'New crew', onTap: () => newCrewSheet(context)),
      ],
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (weeks.isEmpty)
                const Empty('No clients yet', 'Your gym owner assigns members to you. They show up here with their week.')
              else ...[
                _Pulse(weeks),
                const SizedBox(height: S.gutter),
                Head(needs.isEmpty ? 'Needs you' : 'Needs you · ${needs.length}'),
                if (needs.isEmpty) _AllGood() else for (final w in needs) _NeedCard(w),
                if (chats.isNotEmpty) ...[
                  Head('Chats'),
                  Panel(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: Column(
                      children: [
                        for (final (i, x) in chats.indexed) ...[if (i > 0) Divider(height: 1, color: c.line), _ChatRow(x.p, x.chat)],
                      ],
                    ),
                  ),
                ],
              ],
              if (s.myCrews.isNotEmpty) ...[Head('Your crews'), for (final crew in s.myCrews) _CrewRow(crew)],
              if (s.myNews.isNotEmpty) ...[
                Head(
                  s.unread > 0 ? 'Gym news · ${s.unread} new' : 'Gym news',
                  action: s.myNews.length > 1 ? 'See all' : null,
                  onAction: () => push(context, const NewsPage()),
                ),
                NewsCard(s.myNews.first, onTap: () => push(context, const NewsPage())),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ],
    );
  }
}

/// The week across every client: one big number, then a ring per client that
/// fills as they get their visits in.
class _Pulse extends StatelessWidget {
  final List<ClientWeek> weeks;
  const _Pulse(this.weeks);
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final done = weeks.fold(0, (n, w) => n + w.done.clamp(0, w.goal));
    final goal = weeks.fold(0, (n, w) => n + w.goal);
    final onTrack = weeks.where((w) => w.done >= w.goal).length;
    final pct = goal == 0 ? 0 : (done * 100 / goal).round();
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('THIS WEEK', style: T.label(c.muted, size: 11).copyWith(letterSpacing: 1.4)),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('$done', style: T.number(c.ink, size: 44).copyWith(height: 1)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 4),
                  child: Text('/ $goal visits', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.muted, size: 15)),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: pct >= HabitRules.crewTarget ? c.goodBg : c.surface, borderRadius: BorderRadius.circular(R.full)),
                child: Text('$onTrack of ${weeks.length} done', style: T.title(pct >= HabitRules.crewTarget ? c.good : c.ink, size: 12)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 64 + 22 * MediaQuery.textScalerOf(context).scale(1),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: weeks.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (_, i) => _ClientRing(weeks[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClientRing extends StatelessWidget {
  final ClientWeek w;
  const _ClientRing(this.w);
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final full = w.done >= w.goal;
    return Semantics(
      button: true,
      label: '${w.p.name}, ${w.done} of ${w.goal} visits this week',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => push(context, ClientPage(w.p)),
        child: Column(
          children: [
            SizedBox(
              width: 52,
              height: 52,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: w.goal == 0 ? 0 : (w.done / w.goal).clamp(0.0, 1.0),
                      strokeWidth: 3.5,
                      strokeCap: StrokeCap.round,
                      backgroundColor: c.line,
                      color: full ? lime : (w.need != null ? c.warm : c.good),
                    ),
                  ),
                  Avatar(w.p, size: 40),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text('${w.p.first} ${w.done}/${w.goal}', style: T.body(full ? c.ink : c.muted, size: 11)),
          ],
        ),
      ),
    );
  }
}

class _NeedCard extends StatelessWidget {
  final ClientWeek w;
  const _NeedCard(this.w);
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (icon, tone) = switch (w.need!) {
      Need.unread => (Icons.mark_chat_unread_outlined, c.good),
      Need.away => (Icons.hourglass_bottom_rounded, c.warm),
      Need.atRisk => (Icons.trending_down_rounded, c.warm),
      Need.behind => (Icons.event_busy_outlined, c.muted),
    };
    final reply = w.need == Need.unread;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        onTap: () => push(context, ClientPage(w.p)),
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            Avatar(w.p, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(w.p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 15)),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(icon, size: 14, color: tone),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(w.why, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(tone, size: 13)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _Pill(
              reply ? 'Reply' : 'Nudge',
              filled: true,
              onTap: () {
                HapticFeedback.selectionClick();
                reply ? openChat(context, w.p) : messageSheet(context, to: w.p);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final bool filled;
  final VoidCallback onTap;
  const _Pill(this.text, {required this.onTap, this.filled = false});
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(R.full),
      onTap: onTap,
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(gradient: filled ? limeGradient : null, borderRadius: BorderRadius.circular(R.full)),
        child: Text(text, style: T.title(onLime, size: 13)),
      ),
    ),
  );
}

class _AllGood extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Panel(
      child: Row(
        children: [
          Icon(Icons.verified_rounded, color: c.good),
          const SizedBox(width: 12),
          Expanded(child: Text('Everyone is on track this week', style: T.title(c.ink, size: 14))),
        ],
      ),
    );
  }
}

class _ChatRow extends StatelessWidget {
  final Person p;
  final Crew chat;
  const _ChatRow(this.p, this.chat);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final last = chat.chat.last;
    final fresh = s.unseen(chat);
    return InkWell(
      onTap: () => openChat(context, p),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Avatar(p, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.first, style: T.title(c.ink, size: 14)),
                  Text(
                    '${last.from == s.meId ? 'You: ' : ''}${last.text}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.body(fresh ? c.ink : c.muted, size: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(agoText(last.at, s.now), style: T.body(c.muted, size: 11)),
                const SizedBox(height: 4),
                if (fresh)
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: c.good, shape: BoxShape.circle),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CrewRow extends StatelessWidget {
  final Crew crew;
  const _CrewRow(this.crew);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final pct = s.crewPercent(crew);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        onTap: () => push(context, CrewPage(crew)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(crew.name, style: T.title(c.ink, size: 15))),
                Text('${crew.members.length} · $pct%', style: T.title(pct >= HabitRules.crewTarget ? c.good : c.warm, size: 13)),
              ],
            ),
            const SizedBox(height: 10),
            CrewBar(pct),
          ],
        ),
      ),
    );
  }
}
