import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../logic/levels.dart';
import '../../widgets/circle_add_icon.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/deck.dart';
import '../member/crew.dart';
import '../member/people.dart';
import 'trainer.dart';

/// Backward-compatible alias for the trainer's Clients tab.
typedef TrainerCrewTab = TrainerClientsTab;

/// Why a client needs the trainer this week, worst first.
enum Need { unread, away, atRisk, behind }

enum _ClientFilter { all, attention, inToday, onTrack }

typedef ClientWeek = ({Person p, int done, int goal, int daysLeft, bool paused, Need? need, String why});

ClientWeek weekOf(AppState s, Person p) {
  final st = s.streak(p);
  final chat = s.crews.where((x) => x.id == 'dm:${s.meId}:${p.id}').firstOrNull;
  final (Need?, String) need = switch (true) {
    _ when chat != null && s.unseen(chat) => (Need.unread, 'Sent you a message'),
    // Only a whole week away counts; a slow week is not an alarm.
    _ when !st.paused && s.daysAway(p) >= 7 => (Need.away, 'Away ${s.daysAway(p)} days'),
    _ => (null, ''),
  };
  return (p: p, done: st.done, goal: st.goal, daysLeft: st.daysLeft, paused: st.paused, need: need.$1, why: need.$2);
}

class TrainerClientsTab extends StatefulWidget {
  const TrainerClientsTab({super.key});
  @override
  State<TrainerClientsTab> createState() => _TrainerClientsTabState();
}

class _TrainerClientsTabState extends State<TrainerClientsTab> {
  final _q = TextEditingController();
  _ClientFilter _filter = _ClientFilter.all;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final weeks = [for (final p in s.clientsOf(s.meId!)) weekOf(s, p)]
      ..sort((a, b) => (a.done / (a.goal == 0 ? 1 : a.goal)).compareTo(b.done / (b.goal == 0 ? 1 : b.goal)));
    final needs = weeks.where((w) => w.need == Need.unread || (w.need != null && !nudgedToday.contains('${s.today}|${w.p.id}'))).toList()..sort((a, b) => a.need!.index - b.need!.index);
    final inToday = weeks.where((w) => s.inNow(w.p) || s.visitedOn(w.p, s.today)).toList();
    final onTrack = weeks.where((w) => w.done >= w.goal || w.paused).toList();

    final q = _q.text.trim().toLowerCase();
    final baseList = switch (_filter) {
      _ClientFilter.all => weeks,
      _ClientFilter.attention => needs,
      _ClientFilter.inToday => inToday,
      _ClientFilter.onTrack => onTrack,
    };
    final shown = q.isEmpty
        ? baseList
        : baseList.where((w) => '${w.p.name} ${w.p.aim} ${s.levelFor(w.p).level.label}'.toLowerCase().contains(q)).toList();

    // Unread chats first, then the latest conversation.
    Crew? dm(Person p) => s.crews.where((x) => x.id == 'dm:${s.meId}:${p.id}').firstOrNull;
    final visible = [...shown]..sort((a, b) {
        final ca = dm(a.p), cb = dm(b.p);
        final ua = ca == null ? 0 : s.unreadCount(ca), ub = cb == null ? 0 : s.unreadCount(cb);
        if ((ua > 0) != (ub > 0)) return ua > 0 ? -1 : 1;
        final ta = ca?.chat.lastOrNull?.at, tb = cb?.chat.lastOrNull?.at;
        if (ta == null || tb == null) return ta == null ? (tb == null ? 0 : 1) : -1;
        return tb.compareTo(ta);
      });

    return TabPage(
      title: 'Clients',
      actions: [
        if (weeks.isNotEmpty) RoundIcon(Icons.campaign_outlined, tip: 'Message all clients', onTap: () => messageSheet(context)),
        RoundIcon(Icons.person_add_alt_1_outlined, tip: 'Add from members', onTap: () => addClientSheet(context)),
        CircleAddButton(tip: 'New buddies', onTap: () => newCrewSheet(context)),
      ],
      below: weeks.isEmpty
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FilterChips<_ClientFilter>(
                options: [
                  (_ClientFilter.all, 'All ${weeks.length}'),
                  (_ClientFilter.attention, 'Needs you ${needs.length}'),
                  (_ClientFilter.inToday, 'In today ${inToday.length}'),
                  (_ClientFilter.onTrack, 'On track ${onTrack.length}'),
                ],
                value: _filter,
                onChanged: (v) => setState(() => _filter = v),
              ),
            ),
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              if (weeks.isEmpty)
                ...[
                  const Empty('No clients yet', 'Add gym members who have no trainer. They show up here with their week.'),
                  AppButton('Add from members', icon: Icons.person_add_alt_1_outlined, expand: true, onTap: () => addClientSheet(context)),
                ]
              else ...[
                // Keeping clients from quitting comes first.
                if (_filter == _ClientFilter.all && needs.isNotEmpty) ...[
                  Head('Needs attention · ${needs.length}', top: 4),
                  for (final w in needs) _NeedCard(w),
                ],
                _CoachingHero(weeks, needsCount: needs.length),
                if (weeks.length > 3) ...[
                  const SizedBox(height: S.card),
                  SearchBox(hint: 'Search clients', controller: _q, onChanged: (_) => setState(() {})),
                ],
                Head(_sectionTitle(_filter, visible.length)),
                if (visible.isEmpty)
                  Panel(
                    child: Text(
                      q.isNotEmpty ? 'No clients match "$q".' : 'No clients in this filter right now.',
                      style: T.body(c.muted),
                    ),
                  )
                else
                  Panel(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (final (i, w) in visible.indexed) ...[
                          if (i > 0) Divider(height: 1, indent: 76, color: c.line),
                          ClientRow(
                            w.p,
                            meta: true,
                            sub: [
                              clientBadge(s, w.p, c).text,
                              w.paused ? 'Paused' : '${w.done}/${w.goal} this week',
                            ].join(' · '),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: S.section),
            ],
          ),
        ),
      ],
    );
  }

  static String _sectionTitle(_ClientFilter f, int count) => switch (f) {
    _ClientFilter.all => 'All clients · $count',
    _ClientFilter.attention => 'Needs attention · $count',
    _ClientFilter.inToday => 'In today · $count',
    _ClientFilter.onTrack => 'On track · $count',
  };
}

/// The single hero card on Clients: weekly coaching totals + horizontal ring strip.
class _CoachingHero extends StatelessWidget {
  final List<ClientWeek> weeks;
  final int needsCount;
  const _CoachingHero(this.weeks, {required this.needsCount});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final done = weeks.fold(0, (n, w) => n + w.done.clamp(0, w.goal));
    final goal = weeks.fold(0, (n, w) => n + w.goal);
    final onTrack = weeks.where((w) => w.done >= w.goal || w.paused).length;
    final inNow = weeks.where((w) => s.inNow(w.p)).length;
    final pct = goal == 0 ? 0 : (done * 100 / goal).round();
    final hitting = pct >= HabitRules.crewTarget;
    return Hero2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('THIS WEEK\u2019S COACHING', style: T.label(cream.withValues(alpha: 0.78))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: sq(
                    color: hitting ? lime : cream.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(R.full),
                  ),
                  child: Text('$onTrack of ${weeks.length} on track', style: T.label(hitting ? onLime : cream, size: 12)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('$done', style: T.number(cream, size: 50)),
              const SizedBox(width: 6),
              Expanded(
                child: Text('/ $goal visits', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(cream.withValues(alpha: 0.8))),
              ),
              Text('$pct%', style: T.h2(lime)),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _HeroPill('$inNow in gym now', dot: lime),
              if (needsCount > 0) _HeroPill('$needsCount need attention', dot: ember),
            ],
          ),
          const SizedBox(height: S.card),
          SizedBox(
            height: 64 + 22 * MediaQuery.textScalerOf(context).scale(1),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: weeks.length,
              separatorBuilder: (_, _) => const SizedBox(width: S.gutter + 2),
              itemBuilder: (_, i) => _ClientRing(weeks[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  final String text;
  final Color dot;
  const _HeroPill(this.text, {required this.dot});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: sq(color: G.abyss.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(R.full)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(text, style: T.label(cream, size: 11)),
      ],
    ),
  );
}

class _ClientRing extends StatelessWidget {
  final ClientWeek w;
  const _ClientRing(this.w);
  @override
  Widget build(BuildContext context) {
    final full = w.done >= w.goal;
    final arc = w.paused
        ? ice
        : full
        ? lime
        : (w.need != null ? ember : G.bright);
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
                      backgroundColor: cream.withValues(alpha: 0.18),
                      color: arc,
                    ),
                  ),
                  Avatar(w.p, size: 40),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text('${w.p.first} ${w.done}/${w.goal}', style: T.label(full ? cream : cream.withValues(alpha: 0.8), size: 11)),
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
    final s = context.watch<AppState>();
    final c = context.c;
    final (icon, fg, bg) = switch (w.need!) {
      Need.unread => (Icons.mark_chat_unread_outlined, c.good, c.goodBg),
      Need.away => (Icons.hourglass_bottom_rounded, c.warm, c.warmBg),
      Need.atRisk => (Icons.trending_down_rounded, c.warm, c.warmBg),
      Need.behind => (Icons.event_busy_outlined, c.muted, c.surface),
    };
    final reply = w.need == Need.unread;
    return Padding(
      padding: const EdgeInsets.only(bottom: S.gutter),
      child: Panel(
        onTap: () => push(context, ClientPage(w.p)),
        padding: const EdgeInsets.fromLTRB(S.card, S.gutter, S.card, S.gutter),
        child: Row(
          children: [
            Ringed(w.p, ring: ringFor(s, w.p, c), size: 44),
            const SizedBox(width: S.gutter),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(w.p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink)),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: sq(color: bg, borderRadius: BorderRadius.circular(R.full)),
                        child: Text('${w.done}/${w.goal}', style: T.label(fg, size: 11)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(icon, size: 14, color: fg),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(w.why, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(fg, size: 13)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              // Hold to write your own message instead.
              onLongPress: reply ? null : () => messageSheet(context, to: w.p),
              child: AppButton(
                reply ? 'Reply' : '💪 Nudge',
                small: true,
                kind: reply ? Btn.primary : Btn.outline,
                onTap: () {
                  HapticFeedback.selectionClick();
                  reply ? openChat(context, w.p) : quickNudge(context, w.p);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sheet listing gym members; ones without a trainer can be taken on.
void addClientSheet(BuildContext context) => sheet<void>(context, 'Add from members', (ctx) {
      final s = ctx.watch<AppState>();
      final free = s.members.where((p) => p.trainerId == null).toList();
      final taken = s.members.where((p) => p.trainerId != null && p.trainerId != s.meId).toList();
      if (free.isEmpty && taken.isEmpty) return const Empty('No members yet', 'Members who join your gym appear here.');
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (free.isEmpty) const Empty('Everyone has a trainer', 'New members without a trainer appear here.'),
        for (final p in free)
          SizedBox(
            height: 64,
            child: Row(children: [
              Avatar(p, size: 40),
              const SizedBox(width: S.gutter),
              Expanded(child: Text(p.name, style: T.title(ctx.c.ink), overflow: TextOverflow.ellipsis)),
              AppButton('Add', small: true, onTap: () => s.takeClient(p)),
            ]),
          ),
        if (taken.isNotEmpty) ...[
          const SizedBox(height: S.gutter),
          Text('Already with a trainer', style: T.label(ctx.c.muted)),
          for (final p in taken)
            SizedBox(
              height: 56,
              child: Row(children: [
                Opacity(opacity: .5, child: Avatar(p, size: 40)),
                const SizedBox(width: S.gutter),
                Expanded(child: Text(p.name, style: T.body(ctx.c.muted), overflow: TextOverflow.ellipsis)),
              ]),
            ),
        ],
      ]);
    });
