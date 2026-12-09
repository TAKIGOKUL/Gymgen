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
  if (s.inNow(p)) return (Icons.fitness_center_rounded, 'At the gym now');
  if (s.visitedOn(p, s.today)) return (Icons.check_circle_outline_rounded, 'Trained today');
  final (going, time) = s.intentOf(p, s.today);
  return switch (going) {
    Going.coming => (Icons.directions_run_rounded, time.isEmpty ? 'Coming today' : 'Coming $time'),
    Going.rest => (Icons.bedtime_outlined, 'Rest day'),
    Going.none => (Icons.help_outline_rounded, 'No plan yet'),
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
        Row(children: [
          Expanded(child: Text('Your crew', style: T.h2(c.ink, size: 21))),
          const RsvpToggle(),
        ]),
        const SizedBox(height: 8),
        if (top.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text('Add a gym friend and see when they are coming.', style: T.body(c.muted)),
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

/// Rest, not set, or coming: one sliding switch.
class RsvpToggle extends StatelessWidget {
  const RsvpToggle({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    if (s.visitedOn(s.me, s.today)) return Icon(Icons.check_circle_rounded, color: c.good, semanticLabel: 'Trained today');
    final going = s.intentOf(s.me, s.today).$1;
    final at = switch (going) { Going.rest => 0, Going.none => 1, Going.coming => 2 };
    const w = 40.0;
    void set(int i) {
      buzz();
      switch (i) {
        case 0:
          s.setIntent(s.today, Going.rest);
        case 2:
          s.setIntent(s.today, Going.coming, s.timePassed(s.today, s.usualTime) ? '' : s.usualTime);
        default:
          s.setIntent(s.today, Going.none);
      }
    }

    Widget slot(int i, IconData icon, String label) => Semantics(
      button: true,
      selected: at == i,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => set(i),
        child: SizedBox(width: w, height: 34, child: Icon(icon, size: 19, color: at == i ? (i == 1 ? c.ink : onLime) : c.muted)),
      ),
    );

    return GestureDetector(
      onHorizontalDragEnd: (d) => set((at + ((d.primaryVelocity ?? 0) > 0 ? 1 : -1)).clamp(0, 2)),
      onLongPress: going == Going.coming ? () => pickTime(context, s.today) : null,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(20)),
        child: Stack(children: [
          AnimatedPositioned(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            left: at * w,
            top: 0,
            bottom: 0,
            width: w,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              decoration: BoxDecoration(
                color: at == 0 ? const Color(0xFF9CCBE0) : at == 1 ? c.card : null,
                gradient: at == 2 ? limeGradient : null,
                borderRadius: BorderRadius.circular(17),
              ),
            ),
          ),
          Row(mainAxisSize: MainAxisSize.min, children: [
            slot(0, Icons.bedtime_rounded, 'Rest day today'),
            slot(1, Icons.remove_rounded, 'Not decided'),
            slot(2, Icons.directions_run_rounded, "I'm coming today"),
          ]),
        ]),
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
        child: Row(children: [
          Ringed(p, ring: ring, size: 40),
          const SizedBox(width: 12),
          Flexible(child: Text(p.first, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink))),
          MiniBadges(p),
          const Spacer(),
          Text(text, style: T.body(ring == null ? c.muted : c.good, size: 13)),
        ]),
      ),
    );
  }
}

void personSheet(BuildContext context, Person p) {
  sheet(context, p.name, (ctx) => Consumer<AppState>(builder: (ctx, s, _) {
    final c = ctx.c;
    final (going, time) = s.intentOf(p, s.today);
    final canJoin = going == Going.coming && time.isNotEmpty && !s.timePassed(s.today, time) && s.intentOf(s.me, s.today) != (Going.coming, time) && !s.visitedOn(s.me, s.today);
    final crew = s.myCrews.where((cr) => cr.members.contains(p.id)).firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(statusOf(s, p).$2, style: T.body(c.muted)),
      const SizedBox(height: 14),
      if (canJoin)
        Line(lead: const IconTile(Icons.group_add_outlined), title: 'Join at $time', onTap: () {
          s.setIntent(s.today, Going.coming, time);
          Navigator.pop(ctx);
        }),
      if (s.canNudge(p))
        Line(lead: const IconTile(Icons.waving_hand_outlined), title: 'Ask ${p.first} to come', onTap: () {
          s.nudge(p);
          Navigator.pop(ctx);
        }),
      if (crew != null)
        Line(lead: const IconTile(Icons.forum_outlined), title: crew.name, onTap: () {
          Navigator.pop(ctx);
          push(context, CrewPage(crew));
        }),
      if (s.isFriend(p))
        Line(lead: const IconTile(Icons.person_remove_outlined), title: 'Remove friend', last: true, onTap: () {
          s.unfriend(p);
          Navigator.pop(ctx);
        })
      else if (s.canAskFriend(p))
        Line(lead: const IconTile(Icons.person_add_alt_1_outlined), title: 'Add friend', last: true, onTap: () {
          s.askFriend(p);
          Navigator.pop(ctx);
        }),
    ]);
  }));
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
