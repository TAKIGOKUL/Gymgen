import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/deck.dart';
import 'crew.dart';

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

/// Crew mates and friends on the home page, with your own RSVP on top.
class PeopleToday extends StatelessWidget {
  const PeopleToday({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final people = s.buddies;
    final coming = people.where((p) => s.inNow(p) || s.intentOf(p, s.today).$1 == Going.coming).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 26),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your people today', style: T.h2(c.ink, size: 21)),
                  if (people.isNotEmpty) Text(coming == 0 ? 'Nobody has said yet' : '$coming coming or already in', style: T.body(c.muted, size: 13)),
                ],
              ),
            ),
            _Small(Icons.forum_outlined, 'Crew chat', () => _openChat(context)),
            _Small(Icons.person_add_alt_1_rounded, 'Find gym mates', () => push(context, const FindMatesPage()), badge: s.askedMe.isNotEmpty),
          ],
        ),
        const SizedBox(height: 12),
        const RsvpBar(),
        const SizedBox(height: 6),
        if (people.isEmpty)
          Panel(
            onTap: () => push(context, const FindMatesPage()),
            child: const Line(last: true, lead: IconTile(Icons.group_add_outlined), title: 'Add a gym friend', sub: 'It is easier to turn up when someone is waiting.'),
          ),
        for (final p in people.take(6)) BuddyRow(p),
        if (people.length > 6)
          TextButton(
            onPressed: () => push(context, const FindMatesPage()),
            child: Text('See all ${people.length}', style: T.title(c.good, size: 13)),
          ),
      ],
    );
  }

  void _openChat(BuildContext context) {
    final s = context.read<AppState>();
    final crews = s.myCrews;
    if (crews.length == 1) {
      push(context, CrewPage(crews.first));
      return;
    }
    sheet(
      context,
      'Your crews',
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final cr in crews)
            Line(
              lead: const IconTile(Icons.groups_outlined),
              title: cr.name,
              sub: '${cr.members.length} people, ${s.crewPercent(cr)}% of plans done',
              onTap: () {
                Navigator.pop(ctx);
                push(context, CrewPage(cr));
              },
            ),
          const SizedBox(height: 12),
          AppButton(
            'New crew',
            kind: Btn.outline,
            small: true,
            icon: Icons.add_rounded,
            onTap: () {
              Navigator.pop(ctx);
              newCrewSheet(context);
            },
          ),
        ],
      ),
    );
  }
}

class _Small extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  final bool badge;
  const _Small(this.icon, this.tip, this.onTap, {this.badge = false});
  @override
  Widget build(BuildContext context) => Badge(
    isLabelVisible: badge,
    smallSize: 9,
    backgroundColor: const Color(0xFFE5321B),
    child: IconButton(
      tooltip: tip,
      onPressed: onTap,
      style: IconButton.styleFrom(backgroundColor: context.c.surface, fixedSize: const Size(44, 44)),
      icon: Icon(icon, size: 21, color: context.c.ink),
    ),
  );
}

/// Your answer for today, as two icons: coming, or resting.
class RsvpBar extends StatelessWidget {
  const RsvpBar({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final me = s.me;
    final (going, time) = s.intentOf(me, s.today);
    final done = s.visitedOn(me, s.today);
    final (icon, text) = statusOf(s, me);
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Row(
        children: [
          Ringed(me, ring: ringFor(s, me), size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('You', style: T.title(c.ink)),
                Row(
                  children: [
                    Icon(icon, size: 15, color: going == Going.none && !done ? c.muted : c.good),
                    const SizedBox(width: 4),
                    Flexible(child: Text(text, style: T.body(going == Going.none && !done ? c.muted : c.good, size: 13))),
                  ],
                ),
              ],
            ),
          ),
          if (done)
            Icon(Icons.verified_rounded, color: c.good, size: 30, semanticLabel: 'Checked in')
          else ...[
            _Rsvp(
              icon: Icons.check_rounded,
              label: going == Going.coming && time.isNotEmpty ? time : 'In',
              tip: going == Going.coming ? 'Change your time' : "I'm coming today",
              on: going == Going.coming,
              onTap: () {
                buzz();
                if (going == Going.coming) {
                  pickTime(context, s.today);
                } else {
                  s.setIntent(s.today, Going.coming, s.timePassed(s.today, s.usualTime) ? '' : s.usualTime);
                }
              },
            ),
            const SizedBox(width: 8),
            _Rsvp(
              icon: Icons.bedtime_rounded,
              label: 'Rest',
              tip: going == Going.rest ? 'Clear rest day' : 'Rest day today',
              on: going == Going.rest,
              onTap: () {
                buzz();
                s.setIntent(s.today, going == Going.rest ? Going.none : Going.rest);
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _Rsvp extends StatelessWidget {
  final IconData icon;
  final String label, tip;
  final bool on;
  final VoidCallback onTap;
  const _Rsvp({required this.icon, required this.label, required this.tip, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      selected: on,
      label: tip,
      excludeSemantics: true,
      child: Tooltip(
        message: tip,
        child: GestureDetector(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                width: on ? 50 : 46,
                height: on ? 50 : 46,
                decoration: BoxDecoration(
                  gradient: on ? limeGradient : null,
                  color: on ? null : c.surface,
                  shape: BoxShape.circle,
                  boxShadow: on ? [const BoxShadow(color: Color(0x552E961A), blurRadius: 14, offset: Offset(0, 4))] : null,
                ),
                child: Icon(icon, size: 24, color: on ? onLime : c.muted),
              ),
              const SizedBox(height: 3),
              Fixed(child: Text(label, style: T.label(on ? c.good : c.muted, size: 11))),
            ],
          ),
        ),
      ),
    );
  }
}

/// One crew mate or friend: ring, status and a single icon action.
class BuddyRow extends StatelessWidget {
  final Person p;
  const BuddyRow(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final (icon, text) = statusOf(s, p);
    final (going, time) = s.intentOf(p, s.today);
    final mine = s.intentOf(s.me, s.today);
    final canJoin = going == Going.coming && time.isNotEmpty && !s.timePassed(s.today, time) && mine != (Going.coming, time) && !s.visitedOn(s.me, s.today) && !s.inNow(p);
    final ring = ringFor(s, p);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Ringed(p, ring: ring, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink)),
                    ),
                    if (s.isFriend(p))
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Icon(Icons.favorite_rounded, size: 13, color: c.warm, semanticLabel: 'Friend'),
                      ),
                  ],
                ),
                Row(
                  children: [
                    Icon(icon, size: 14, color: ring == null ? c.muted : c.good),
                    const SizedBox(width: 4),
                    Flexible(child: Text(text, style: T.body(ring == null ? c.muted : c.good, size: 13))),
                  ],
                ),
              ],
            ),
          ),
          if (canJoin)
            _Action(Icons.group_add_rounded, 'Join ${p.first} at $time', on: false, () {
              buzz();
              s.setIntent(s.today, Going.coming, time);
            })
          else if (s.nudged(p))
            _Action(Icons.waving_hand_rounded, 'Asked ${p.first}', on: true, null)
          else if (s.canNudge(p))
            _Action(Icons.waving_hand_outlined, 'Ask ${p.first} to come', on: false, () {
              buzz();
              s.nudge(p);
            }),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String tip;
  final bool on;
  final VoidCallback? onTap;
  const _Action(this.icon, this.tip, this.onTap, {required this.on});
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tip,
    onPressed: onTap,
    style: IconButton.styleFrom(backgroundColor: on ? context.c.goodBg : context.c.surface, disabledBackgroundColor: context.c.goodBg, fixedSize: const Size(44, 44)),
    icon: Icon(icon, size: 21, color: on ? context.c.good : context.c.ink),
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
    final friends = s.friends;
    return SubPage(
      title: 'Gym mates',
      children: [
        const SizedBox(height: 6),
        Text('Friends see your plan for the day and when you are at the gym. Nothing else.', style: T.body(c.muted)),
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
        if (friends.isNotEmpty) ...[
          Head('Friends, ${friends.length}'),
          for (final p in friends)
            _Mate(
              p,
              trail: IconButton(
                tooltip: 'Remove ${p.first} as a friend',
                onPressed: () => sheet(
                  context,
                  'Remove ${p.first}?',
                  (ctx) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${p.first} will stop seeing your plans. They are not told.', style: T.body(ctx.c.muted)),
                      const SizedBox(height: 16),
                      AppButton(
                        'Remove',
                        kind: Btn.dark,
                        expand: true,
                        onTap: () {
                          s.unfriend(p);
                          Navigator.pop(ctx);
                        },
                      ),
                    ],
                  ),
                ),
                icon: Icon(Icons.more_horiz_rounded, color: c.muted),
              ),
            ),
        ],
        Head('Everyone at ${s.gym.name}'),
        SearchBox(hint: 'Search by name', controller: _q, onChanged: (_) => setState(() {})),
        const SizedBox(height: 6),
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
