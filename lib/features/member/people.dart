import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/deck.dart';
import 'crew.dart';
import 'you.dart';

/// Ring colour for where someone is today.
Color? ringFor(AppState s, Person p) {
  if (s.inNow(p)) return lime;
  if (s.visitedOn(p, s.today)) return const Color(0xFF2E961A);
  return switch (s.intentOf(p, s.today).$1) {
    Going.coming => ember,
    _ => null,
  };
}

(IconData, String) statusOf(AppState s, Person p) {
  if (s.inNow(p)) return (Icons.fitness_center_rounded, 'In gym');
  if (s.visitedOn(p, s.today)) return (Icons.check_circle_outline_rounded, 'Done');
  final (going, time) = s.intentOf(p, s.today);
  return switch (going) {
    Going.coming => (Icons.directions_run_rounded, time.isEmpty ? 'Coming' : time),
    Going.rest => (Icons.bedtime_outlined, 'Rest'),
    Going.none => (Icons.help_outline_rounded, ''),
  };
}

/// A few crew mates on the home page. Everything else is one tap away.
class PeopleToday extends StatelessWidget {
  const PeopleToday({super.key});
  static const shown = 4;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final crew = {for (final cr in s.myCrews) ...cr.members};
    final people = s.buddies;
    final top = [...people.where((p) => crew.contains(p.id)), ...people.where((p) => !crew.contains(p.id))].take(shown).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(child: Text('Your crew', style: T.h2(c.ink, size: 20))),
            const RsvpToggle(),
          ],
        ),
        const MyPlanLine(),
        const SizedBox(height: 4),
        if (top.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text('No crew yet', style: T.body(c.muted)),
          ),
        for (final p in top) BuddyRow(p),
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            onPressed: () => push(context, const FindMatesPage()),
            child: Text(people.length > top.length ? 'See all ${people.length}' : 'See all', style: T.title(c.good, size: 14)),
          ),
        ),
      ],
    );
  }
}

/// Rest or coming. Tap the lit one again to clear it.
class RsvpToggle extends StatelessWidget {
  const RsvpToggle({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    if (s.visitedOn(s.me, s.today)) return Icon(Icons.check_circle_rounded, color: c.good, semanticLabel: 'Trained today');
    final going = s.intentOf(s.me, s.today).$1;
    void set(Going g) {
      buzz();
      if (going == g) return s.setIntent(s.today, Going.none);
      s.setIntent(s.today, g, g == Going.coming && !s.timePassed(s.today, s.usualTime) ? s.usualTime : '');
    }

    Widget slot(Going g, IconData icon, String label, Color on) {
      final lit = going == g;
      return Semantics(
        button: true,
        selected: lit,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: () => set(g),
          onLongPress: g == Going.coming ? () => pickTime(context, s.today) : null,
          child: AnimatedContainer(
            duration: M.quick,
            curve: Curves.easeOut,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: lit ? on : null, borderRadius: BorderRadius.circular(R.full)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 18, color: lit ? Colors.white : c.muted),
              const SizedBox(width: 6),
              Fixed(child: Text(g == Going.rest ? 'Rest' : 'Coming', style: T.title(lit ? Colors.white : c.muted, size: 13))),
            ]),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(R.full)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [slot(Going.rest, Icons.bedtime_rounded, 'Rest day today', const Color(0xFF4F7C99)), slot(Going.coming, Icons.directions_run_rounded, "I'm coming today", accentFill)],
      ),
    );
  }
}

/// Your own plan for today, and whether the crew has it yet.
class MyPlanLine extends StatefulWidget {
  const MyPlanLine({super.key});
  @override
  State<MyPlanLine> createState() => _MyPlanLineState();
}

class _MyPlanLineState extends State<MyPlanLine> {
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    _tick?.cancel();
    if (s.sharePending) _tick = Timer(s.shareLeft, () => mounted ? setState(() {}) : null);
    if (s.visitedOn(s.me, s.today)) return const SizedBox.shrink();
    final (going, time) = s.intentOf(s.me, s.today);
    final text = switch (going) {
      Going.coming => 'Coming',
      Going.rest => 'Rest day',
      Going.none => '',
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: text.isEmpty
          ? const SizedBox(key: ValueKey('none'), height: 4)
          : Padding(
              key: ValueKey(text + s.sharePending.toString()),
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: Row(
                children: [
                  Text(text, style: T.body(c.ink, size: 13.5)),
                  if (going == Going.coming) ...[
                    const SizedBox(width: 6),
                    Material(
                      color: c.goodBg,
                      borderRadius: BorderRadius.circular(R.full),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(R.full),
                        onTap: () => pickTime(context, s.today),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text(time.isEmpty ? 'Pick a time' : time, style: T.title(c.good, size: 13)),
                            Icon(Icons.arrow_drop_down_rounded, size: 20, color: c.good),
                          ]),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Icon(
                    s.sharePending ? Icons.schedule_rounded : Icons.done_all_rounded,
                    size: 15,
                    color: s.sharePending ? c.muted : c.good,
                    semanticLabel: s.sharePending ? 'Sending to your crew soon' : 'Your crew can see this',
                  ),
                ],
              ),
            ),
    );
  }
}

/// One person: ring and status. Tap for what you can do.
class BuddyRow extends StatelessWidget {
  final Person p;
  const BuddyRow(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final (_, text) = statusOf(s, p);
    final ring = ringFor(s, p);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => personSheet(context, p),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Ringed(p, ring: ring, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(p.first, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink)),
                  ),
                  MiniBadges(p),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(text, textAlign: TextAlign.right, style: T.title(ring == null ? c.muted : ring == ember ? c.warm : c.good, size: 13)),
          ],
        ),
      ),
    );
  }
}

void personSheet(BuildContext context, Person p) {
  sheet(
    context,
    p.name,
    (ctx) => Consumer<AppState>(
      builder: (ctx, s, _) {
        final c = ctx.c;
        final (going, time) = s.intentOf(p, s.today);
        final canJoin = going == Going.coming && time.isNotEmpty && !s.timePassed(s.today, time) && s.intentOf(s.me, s.today) != (Going.coming, time) && !s.visitedOn(s.me, s.today);
        final crew = s.myCrews.where((cr) => cr.members.contains(p.id)).firstOrNull;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(statusOf(s, p).$2, style: T.body(c.muted)),
            const SizedBox(height: 14),
            if (canJoin)
              Line(
                lead: const IconTile(Icons.group_add_outlined),
                title: 'Join at $time',
                onTap: () {
                  s.setIntent(s.today, Going.coming, time);
                  Navigator.pop(ctx);
                },
              ),
            if (s.canNudge(p))
              Line(
                lead: const IconTile(Icons.waving_hand_outlined),
                title: 'Ask ${p.first} to come',
                onTap: () {
                  s.nudge(p);
                  Navigator.pop(ctx);
                },
              ),
            if (crew != null)
              Line(
                lead: const IconTile(Icons.forum_outlined),
                title: crew.name,
                onTap: () {
                  Navigator.pop(ctx);
                  push(context, CrewPage(crew));
                },
              ),
            if (s.isFriend(p))
              Line(
                lead: const IconTile(Icons.person_remove_outlined),
                title: 'Remove friend',
                last: true,
                onTap: () {
                  s.unfriend(p);
                  Navigator.pop(ctx);
                },
              )
            else if (s.canAskFriend(p))
              Line(
                lead: const IconTile(Icons.person_add_alt_1_outlined),
                title: 'Add friend',
                last: true,
                onTap: () {
                  s.askFriend(p);
                  Navigator.pop(ctx);
                },
              ),
          ],
        );
      },
    ),
  );
}

/// Make friends with anyone at your gym, even outside your crews.
class FindMatesPage extends StatefulWidget {
  const FindMatesPage({super.key});
  @override
  State<FindMatesPage> createState() => _FindMatesPageState();
}

class _FindMatesPageState extends State<FindMatesPage> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final q = _q.text.trim().toLowerCase();
    final others = s.roster.where((p) => p.id != s.meId && !s.isFriend(p) && (q.isEmpty || p.name.toLowerCase().contains(q))).toList();
    return SubPage(
      title: 'People',
      actions: [RoundIcon(Icons.group_add_outlined, tip: 'New group', onTap: () => newCrewSheet(context))],
      children: [
        SearchBox(hint: 'Search ${s.gym.name}', controller: _q, onChanged: (_) => setState(() {})),
        const SizedBox(height: 6),
        if (q.isEmpty) ...[
          for (final p in s.buddies) BuddyRow(p),
          if (s.myCrews.isNotEmpty) ...[
            const Head('Crews'),
            for (final cr in s.myCrews) Line(lead: const IconTile(Icons.forum_outlined), title: cr.name, onTap: () => push(context, CrewPage(cr))),
            Line(lead: const IconTile(Icons.add_rounded), title: 'New crew', last: true, onTap: () => newCrewSheet(context)),
          ],
          if (s.askedMe.isNotEmpty) ...[
            const Head('Asked to be friends'),
            for (final p in s.askedMe)
              _Mate(
                p,
                trail: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Decline ${p.first}',
                      onPressed: () => s.answerFriend(p, false),
                      icon: Icon(Icons.close_rounded, color: c.muted),
                    ),
                    IconButton.filled(
                      tooltip: 'Accept ${p.first}',
                      style: IconButton.styleFrom(backgroundColor: accentFill),
                      onPressed: () => s.answerFriend(p, true),
                      icon: const Icon(Icons.check_rounded, color: Colors.white),
                    ),
                  ],
                ),
              ),
          ],
        ],
        if (q.isEmpty) Head('Everyone at ${s.gym.name}'),
        if (others.isEmpty) const Empty('Nobody by that name', 'Only members of your own gym appear here.'),
        for (final p in others)
          _Mate(
            p,
            trail: s.askedThem(p)
                ? const Tag('Requested')
                : IconButton.filledTonal(
                    tooltip: 'Add ${p.first} as a friend',
                    onPressed: () {
                      buzz();
                      s.askFriend(p);
                    },
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                  ),
          ),
      ],
    );
  }
}

class _Mate extends StatelessWidget {
  final Person p;
  final Widget trail;
  const _Mate(this.p, {required this.trail});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Ringed(p, ring: s.isFriend(p) ? ringFor(s, p) : null, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name, style: T.title(c.ink)),
                Text(p.isTrainer ? 'Trainer' : '${s.streak(p).weeks} week streak', style: T.body(c.muted, size: 13)),
              ],
            ),
          ),
          trail,
        ],
      ),
    );
  }
}
