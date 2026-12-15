import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/deck.dart';
import 'crew.dart';
import 'you.dart';

/// Ring colour for whether someone is at the gym right now: deep green when
/// they are in, grey when they are not. Their status text says the rest.
Color ringFor(AppState s, Person p, Palette c) => s.inNow(p) ? (c.isLight ? G.leaf : G.signature) : c.outline;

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

/// Individual gym buddies on the home page, with a clean social header and inline RSVP.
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
    final activeNow = people.where(s.inNow).length;
    final extra = people.length > top.length ? people.skip(top.length).take(3).toList() : const <Person>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text('Gym buddies', style: T.h2(c.ink, size: 20)),
                  if (activeNow > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: c.goodBg, borderRadius: BorderRadius.circular(R.full)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(width: 6, height: 6, decoration: BoxDecoration(color: c.good, shape: BoxShape.circle)),
                          const SizedBox(width: 5),
                          Text('$activeNow in', style: T.label(c.good, size: 11)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Semantics(
              button: true,
              label: 'Find and manage buddies',
              excludeSemantics: true,
              child: Tooltip(
                message: 'Find and manage buddies',
                child: InkWell(
                  borderRadius: BorderRadius.circular(R.full),
                  onTap: () => push(context, const FindMatesPage()),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(R.full),
                      border: Border.all(color: c.line),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.person_add_alt_1_outlined, size: 17, color: c.ink),
                        if (people.isNotEmpty) ...[
                          const SizedBox(width: 5),
                          Text('${people.length}', style: T.title(c.ink, size: 13)),
                        ],
                        const SizedBox(width: 2),
                        Icon(Icons.chevron_right_rounded, size: 16, color: c.muted),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Panel(
          padding: const EdgeInsets.all(S.card),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Ringed(s.me, ring: ringFor(s, s.me, c), size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Your gym RSVP', style: T.title(c.ink, size: 14)),
                        Text(
                          s.visitedOn(s.me, s.today)
                              ? (s.inNow(s.me) ? 'At the gym right now' : 'Trained today')
                              : 'Shared with your buddies',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.body(c.muted, size: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [RsvpToggle(), MyPlanLine()]),
                ],
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: c.line),
              if (top.isEmpty) ...[
                const SizedBox(height: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(R.m),
                  onTap: () => push(context, const FindMatesPage()),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        const IconTile(Icons.group_add_outlined),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Add your gym buddies', style: T.title(c.ink)),
                              Text('Send coming alerts & train together', style: T.body(c.muted, size: 12)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: c.muted),
                      ],
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 6),
                for (final p in top) BuddyRow(p),
                if (extra.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Divider(height: 1, color: c.line),
                  InkWell(
                    borderRadius: BorderRadius.circular(R.m),
                    onTap: () => push(context, const FindMatesPage()),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 2),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 18.0 * extra.length + 10,
                            height: 26,
                            child: Stack(
                              children: [
                                for (final (i, p) in extra.indexed)
                                  Positioned(
                                    left: i * 16.0,
                                    child: Container(
                                      padding: const EdgeInsets.all(1.5),
                                      decoration: BoxDecoration(color: c.card, shape: BoxShape.circle),
                                      child: Avatar(p, size: 22),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${people.length - top.length} more ${people.length - top.length == 1 ? 'buddy' : 'buddies'}',
                              style: T.title(c.good, size: 13),
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, size: 18, color: c.good),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Member home section for Gym circles (subgroups) and WhatsApp-style join-request approvals.
class GymCirclesSection extends StatelessWidget {
  const GymCirclesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final invites = s.myCircleInvites;
    final circles = s.myCrews;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text('Gym circles', style: T.h2(c.ink, size: 20)),
                  if (invites.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: c.goodBg, borderRadius: BorderRadius.circular(R.full)),
                      child: Text(
                        '${invites.length} ${invites.length == 1 ? 'request' : 'requests'}',
                        style: T.label(c.good, size: 11),
                      ),
                    ),
                ],
              ),
            ),
            Semantics(
              button: true,
              label: 'New gym circle',
              excludeSemantics: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(R.full),
                onTap: () => newCrewSheet(context),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: c.goodBg, borderRadius: BorderRadius.circular(R.full)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 17, color: c.good),
                      const SizedBox(width: 4),
                      Text('New circle', style: T.title(c.good, size: 13)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final cr in invites)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              padding: const EdgeInsets.all(S.card),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: sq(color: c.goodBg, borderRadius: BorderRadius.circular(R.m)),
                        child: Icon(Icons.group_add_outlined, size: 20, color: c.good),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(cr.name, style: T.title(c.ink, size: 16)),
                            Text(
                              'Invited to join · ${cr.members.length} ${cr.members.length == 1 ? 'member' : 'members'}',
                              style: T.body(c.muted, size: 12),
                            ),
                          ],
                        ),
                      ),
                      const Tag('Request'),
                    ],
                  ),
                  if (cr.members.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final id in cr.members.take(5))
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Avatar(s.person(id), size: 28),
                          ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            cr.members.map((id) => s.person(id).first).take(3).join(', '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.body(c.muted, size: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          'Decline',
                          small: true,
                          kind: Btn.outline,
                          onTap: () => s.answerCircleInvite(cr, false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AppButton(
                          'Accept & join',
                          small: true,
                          onTap: () => s.answerCircleInvite(cr, true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (circles.isEmpty && invites.isEmpty)
          Panel(
            padding: const EdgeInsets.all(S.card),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Create a gym circle', style: T.title(c.ink, size: 16)),
                const SizedBox(height: 4),
                Text(
                  'Group close friends inside ${s.gym.name}. Invited members approve before joining.',
                  style: T.body(c.muted, size: 13),
                ),
                const SizedBox(height: 12),
                AppButton(
                  'Start a circle',
                  icon: Icons.add_rounded,
                  small: true,
                  expand: true,
                  onTap: () => newCrewSheet(context),
                ),
              ],
            ),
          )
        else
          for (final cr in circles)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                padding: const EdgeInsets.all(S.card),
                onTap: () => push(context, CrewPage(cr)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const IconTile(Icons.groups_rounded),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(cr.name, style: T.title(c.ink, size: 16)),
                              Text(
                                '${cr.members.length} ${cr.members.length == 1 ? 'member' : 'members'}${cr.invited.isEmpty ? '' : ' · ${cr.invited.length} pending'}',
                                style: T.body(c.muted, size: 12),
                              ),
                            ],
                          ),
                        ),
                        if (cr.members.length + cr.invited.length < 6)
                          IconButton(
                            tooltip: 'Invite to ${cr.name}',
                            onPressed: () => inviteCircleSheet(context, cr),
                            icon: Icon(Icons.person_add_outlined, size: 19, color: c.ink),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: s.crewPercent(cr) >= HabitRules.crewTarget ? c.goodBg : c.warmBg,
                            borderRadius: BorderRadius.circular(R.full),
                          ),
                          child: Text(
                            '${s.crewPercent(cr)}%',
                            style: T.title(s.crewPercent(cr) >= HabitRules.crewTarget ? c.good : c.warm, size: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    CrewBar(s.crewPercent(cr)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (final id in cr.members.take(4))
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Avatar(
                              s.person(id),
                              size: 28,
                              dot: s.visitedOn(s.person(id), s.today) || s.intentOf(s.person(id), s.today).$1 == Going.coming ? c.good : null,
                            ),
                          ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            cr.chat.isEmpty
                                ? 'Tap to view circle plans'
                                : '${cr.chat.last.from == s.meId ? 'You' : s.person(cr.chat.last.from).first}: ${cr.chat.last.text}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.body(c.muted, size: 13),
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, size: 18, color: c.muted),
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
      s.setIntent(s.today, g, g == Going.coming && !s.timePassed(s.today, s.myTime) ? s.myTime : '');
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: lit ? Colors.white : c.muted),
                const SizedBox(width: 6),
                Fixed(child: Text(g == Going.rest ? 'Rest' : 'Coming', style: T.title(lit ? Colors.white : c.muted, size: 13))),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: c.control, borderRadius: BorderRadius.circular(R.full), boxShadow: c.lift),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          slot(Going.rest, Icons.bedtime_rounded, 'Rest day today', ice),
          slot(Going.coming, Icons.directions_run_rounded, "I'm coming today", accentFill),
        ],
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
    return AnimatedSize(
      duration: M.base,
      alignment: Alignment.topRight,
      child: going != Going.coming
          ? const SizedBox(height: 0, width: 0)
          : Padding(
              padding: const EdgeInsets.only(top: 4, right: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(R.s),
                onTap: () => pickTime(context, s.today),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(time.isEmpty ? 'Pick time' : time, style: T.title(time.isEmpty ? c.good : c.muted, size: 13)),
                      const SizedBox(width: 4),
                      Icon(
                        s.sharePending ? Icons.schedule_rounded : Icons.done_all_rounded,
                        size: 14,
                        color: s.sharePending ? c.muted : c.good,
                        semanticLabel: s.sharePending ? 'Sending to your buddies soon' : 'Your buddies can see this',
                      ),
                    ],
                  ),
                ),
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
    final ring = ringFor(s, p, c);
    return InkWell(
      borderRadius: BorderRadius.circular(R.l),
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
            Text(
              text,
              textAlign: TextAlign.right,
              style: T.title(s.inNow(p) ? c.good : (s.intentOf(p, s.today).$1 == Going.coming && !s.visitedOn(p, s.today) ? c.warm : c.muted), size: 13),
            ),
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
        final canJoin =
            going == Going.coming &&
            time.isNotEmpty &&
            !s.timePassed(s.today, time) &&
            s.intentOf(s.me, s.today) != (Going.coming, time) &&
            !s.visitedOn(s.me, s.today);
        final crew = s.myCrews.where((cr) => cr.members.contains(p.id)).firstOrNull;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(statusOf(s, p).$2, style: T.body(c.muted)),
            const SizedBox(height: 14),
            if (s.canMessage(p))
              Line(
                lead: const IconTile(Icons.chat_bubble_outline_rounded),
                title: 'Message ${p.first}',
                sub: s.isFriend(p) ? 'Accepted buddy' : null,
                onTap: () {
                  Navigator.pop(ctx);
                  openChat(context, p);
                },
              ),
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
            if (s.askedMe.contains(p)) ...[
              Line(
                lead: const IconTile(Icons.check_rounded),
                title: 'Accept buddy request',
                sub: 'Allows messaging and adding to circles',
                onTap: () => s.answerFriend(p, true),
              ),
              Line(
                lead: const IconTile(Icons.close_rounded),
                title: 'Decline request',
                last: true,
                onTap: () {
                  s.answerFriend(p, false);
                  Navigator.pop(ctx);
                },
              ),
            ] else if (s.askedThem(p))
              Line(
                lead: const IconTile(Icons.schedule_rounded),
                title: 'Request sent',
                sub: 'Waiting for ${p.first} to accept before messaging',
                last: true,
              )
            else if (s.isFriend(p))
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
                sub: 'Connect to message and add to circles',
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
    final matchedFriends = q.isEmpty ? const <Person>[] : s.friends.where((p) => p.name.toLowerCase().contains(q)).toList();
    final others = s.roster.where((p) => p.id != s.meId && !s.isFriend(p) && (q.isEmpty || p.name.toLowerCase().contains(q))).toList();
    Widget acceptPair(Person p) => Row(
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
          icon: const Icon(Icons.check_rounded, color: cream),
        ),
      ],
    );
    return SubPage(
      title: 'Gym buddies',
      actions: [RoundIcon(Icons.group_add_outlined, tip: 'New gym circle', onTap: () => newCrewSheet(context))],
      children: [
        SearchBox(hint: 'Search ${s.gym.name}', controller: _q, onChanged: (_) => setState(() {})),
        const SizedBox(height: 6),
        if (q.isEmpty) ...[
          for (final p in s.buddies) BuddyRow(p),
          if (s.myCircleInvites.isNotEmpty) ...[
            const Head('Circle invites'),
            for (final cr in s.myCircleInvites)
              Line(
                lead: const IconTile(Icons.group_add_outlined),
                title: cr.name,
                sub: '${cr.members.length} members · Tap Accept to join',
                trail: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Decline ${cr.name}',
                      onPressed: () => s.answerCircleInvite(cr, false),
                      icon: Icon(Icons.close_rounded, color: c.muted),
                    ),
                    IconButton.filled(
                      tooltip: 'Accept ${cr.name}',
                      style: IconButton.styleFrom(backgroundColor: accentFill),
                      onPressed: () => s.answerCircleInvite(cr, true),
                      icon: const Icon(Icons.check_rounded, color: cream),
                    ),
                  ],
                ),
              ),
          ],
          if (s.myCrews.isNotEmpty) ...[
            const Head('Gym circles'),
            for (final cr in s.myCrews) Line(lead: const IconTile(Icons.groups_rounded), title: cr.name, onTap: () => push(context, CrewPage(cr))),
            Line(lead: const IconTile(Icons.add_rounded), title: 'New gym circle', last: true, onTap: () => newCrewSheet(context)),
          ],
          if (s.askedMe.isNotEmpty) ...[
            const Head('Asked to be friends'),
            for (final p in s.askedMe) _Mate(p, trail: acceptPair(p)),
          ],
        ] else if (matchedFriends.isNotEmpty) ...[
          const Head('Accepted buddies'),
          for (final p in matchedFriends)
            _Mate(
              p,
              trail: IconButton.filledTonal(
                tooltip: 'Message ${p.first}',
                onPressed: () => openChat(context, p),
                icon: const Icon(Icons.chat_bubble_outline_rounded),
              ),
            ),
        ],
        if (q.isEmpty) Head('Everyone at ${s.gym.name}'),
        if (others.isEmpty && matchedFriends.isEmpty) const Empty('Nobody by that name', 'Only members of your own gym appear here.'),
        for (final p in others)
          _Mate(
            p,
            trail: s.askedMe.contains(p)
                ? acceptPair(p)
                : s.askedThem(p)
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
          Ringed(p, ring: s.isFriend(p) ? ringFor(s, p, context.c) : null, size: 40),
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
