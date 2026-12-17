import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../logic/fit.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/deck.dart';
import '../member/crew.dart';
import '../member/instants.dart';
import '../member/notifications.dart';
import '../member/people.dart';
import '../member/today.dart';
import '../member/train.dart';

/// Semantic status label, text colour, and soft tint for what a client is doing today.
({String text, Color fg, Color bg, Color dot}) clientBadge(AppState s, Person p, Palette c) {
  if (s.inNow(p)) return (text: 'In gym', fg: c.good, bg: c.goodBg, dot: c.good);
  if (s.visitedOn(p, s.today)) return (text: 'Done', fg: c.good, bg: c.goodBg, dot: c.good);
  final (going, time) = s.intentOf(p, s.today);
  if (going == Going.coming) return (text: time.isEmpty ? 'Coming' : time, fg: c.good, bg: c.goodBg, dot: c.good);
  if (going == Going.rest) {
    return (text: 'Rest', fg: c.isLight ? c.ink : ice, bg: ice.withValues(alpha: c.isLight ? 0.24 : 0.16), dot: ice);
  }
  if (s.isSlipping(p)) return (text: 'Away ${s.daysAway(p)}d', fg: c.warm, bg: c.warmBg, dot: c.warm);
  return (text: 'No plan', fg: c.muted, bg: c.surface, dot: c.outline);
}

(String, Color) clientStatus(AppState s, Person p, Palette c) {
  final b = clientBadge(s, p, c);
  return (b.text, b.fg);
}

/// The trainer's home: their own check-in, today's clients, the client list
/// with quick messages, then their crew.
class TrainerToday extends StatefulWidget {
  const TrainerToday({super.key});
  @override
  State<TrainerToday> createState() => _TrainerTodayState();
}

class _TrainerTodayState extends State<TrainerToday> with StoryShelfMixin {
  /// Instants show by default for trainers; swipe up or tap Hide to tuck them into the header.
  @override
  bool get storiesStartOpen => true;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final mine = s.clientsOf(s.meId!)..sort((a, b) => _rank(s, a).compareTo(_rank(s, b)));
    return NotificationListener<ScrollNotification>(
      onNotification: onStoryScroll,
      child: TabPage(
        controller: storyList,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        title: 'Hi',
        script: s.me.first,
        actions: [
          if (!stories) StoryStack(onTap: showStories),
          bell(context),
        ],
        children: [
          PullHint(pull: pull, stories: stories, armed: pull >= (stories ? StoryShelfMixin.openAt : StoryShelfMixin.revealAt)),
          buildStoryShelf(topPad: 6, bottomPad: 8, collapsedHeight: 6),
          Padding(padding: pad, child: StreakPanel(s.me)),
          const SizedBox(height: S.gutter),
          Padding(padding: pad, child: ClientsToday(mine)),
          Padding(
            padding: pad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _TrainerClientsSection(mine),
                const _TrainerBuddiesSection(),
                const SizedBox(height: S.section),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// In the gym first, then coming, then the ones who need a nudge.
  static int _rank(AppState s, Person p) {
    if (s.inNow(p)) return 0;
    if (s.visitedOn(p, s.today)) return 1;
    final g = s.intentOf(p, s.today).$1;
    if (g == Going.coming) return 2;
    if (s.isSlipping(p)) return 3;
    return g == Going.rest ? 5 : 4;
  }
}

/// Trainer Home card: clients in today, split by coming / rest / slipping / unplanned.
class ClientsToday extends StatelessWidget {
  final List<Person> clients;
  const ClientsToday(this.clients, {super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final inToday = clients.where((p) => s.visitedOn(p, s.today) || s.inNow(p)).length;
    final coming = clients.where((p) => !s.visitedOn(p, s.today) && !s.inNow(p) && s.intentOf(p, s.today).$1 == Going.coming).length;
    final rest = clients.where((p) => !s.visitedOn(p, s.today) && !s.inNow(p) && s.intentOf(p, s.today).$1 == Going.rest).length;
    final slipping = clients.where((p) => !s.visitedOn(p, s.today) && !s.inNow(p) && s.intentOf(p, s.today).$1 == Going.none && s.isSlipping(p)).length;
    final none = clients.length - inToday - coming - rest - slipping;
    final parts = [
      (inToday, limeGradient, null),
      (coming, null, G.primary),
      (rest, null, ice),
      (slipping, null, c.warm),
      (none, null, c.surface),
    ];
    final word = clients.length == 1 ? 'client in today' : 'clients in today';

    Widget statChip(String label, Color dot, Color bg, Color fg) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: sq(color: bg, borderRadius: BorderRadius.circular(R.full)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label, style: T.label(fg, size: 12)),
        ],
      ),
    );

    return Semantics(
      label: '$inToday of ${clients.length} $word. $coming coming, $rest resting, $none with no plan',
      excludeSemantics: true,
      child: Panel(
        onTap: () => s.go(1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Today\u2019s roster', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label(c.muted)),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('View clients', style: T.label(c.good, size: 12)),
                    const SizedBox(width: 4),
                    Icon(Icons.arrow_forward_rounded, size: 14, color: c.good),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text('$inToday', style: T.number(c.ink, size: 46)),
                      Text(' of ${clients.length}', style: T.h2(c.muted, size: 22)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(word, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 14)),
                      ),
                    ],
                  ),
                ),
                if (clients.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (i, p) in clients.take(3).indexed)
                        Transform.translate(
                          offset: Offset(-6.0 * i, 0),
                          child: Ringed(p, ring: ringFor(s, p, c), size: 30),
                        ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: S.gutter),
            ClipRRect(
              borderRadius: BorderRadius.circular(R.full),
              child: SizedBox(
                height: S.gutter,
                child: Row(
                  children: [
                    if (clients.isEmpty) Expanded(child: ColoredBox(color: c.surface)),
                    for (final (n, g, col) in parts)
                      if (n > 0)
                        Expanded(
                          flex: n,
                          child: Container(
                            margin: const EdgeInsets.only(right: 2),
                            decoration: BoxDecoration(gradient: g, color: col),
                          ),
                        ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: S.gutter),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                statChip('$coming coming', c.good, c.goodBg, c.good),
                statChip('$rest rest', ice, ice.withValues(alpha: c.isLight ? 0.24 : 0.16), c.isLight ? c.ink : ice),
                if (slipping > 0) statChip('$slipping slipping', c.warm, c.warmBg, c.warm),
                statChip('$none no plan', c.outline, c.surface, c.muted),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TrainerClientsSection extends StatelessWidget {
  final List<Person> clients;
  const _TrainerClientsSection(this.clients);
  static const _preview = 5;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    final shown = clients.take(_preview).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Head('Clients', action: clients.isEmpty ? null : 'Message all', onAction: () => messageSheet(context)),
        if (clients.isEmpty)
          Panel(
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: sq(color: c.surface, borderRadius: BorderRadius.circular(R.m)),
                  child: Icon(Icons.people_outline_rounded, color: c.muted),
                ),
                const SizedBox(width: S.gutter),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('No clients assigned yet', style: T.title(c.ink)),
                      Text('Your gym owner assigns members to you', style: T.body(c.muted, size: 12)),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: S.card, vertical: 6),
            child: Column(
              children: [
                for (final (i, p) in shown.indexed) ...[
                  if (i > 0) Divider(height: 1, color: c.line),
                  ClientRow(p),
                ],
                if (clients.length > _preview) ...[
                  Divider(height: 1, color: c.line),
                  InkWell(
                    borderRadius: BorderRadius.circular(R.m),
                    onTap: () => s.go(1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: S.gutter),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Open all ${clients.length} clients', style: T.title(c.good)),
                          const SizedBox(width: 6),
                          Icon(Icons.arrow_forward_rounded, size: 16, color: c.good),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Redesigned buddies card on the trainer's home page (trainer-only; member's PeopleToday stays separate).
class _TrainerBuddiesSection extends StatelessWidget {
  const _TrainerBuddiesSection();
  static const _shown = 4;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final groups = s.myCrews;
    final groupMembers = {for (final cr in groups) ...cr.members};
    final people = s.buddies;
    final top = [...people.where((p) => groupMembers.contains(p.id)), ...people.where((p) => !groupMembers.contains(p.id))].take(_shown).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Head(
          'Your buddies',
          action: people.isEmpty ? 'Find buddies' : (people.length > top.length ? 'See all ${people.length}' : 'See all'),
          onAction: () => push(context, const FindMatesPage()),
        ),
        Panel(
          padding: const EdgeInsets.all(S.card),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Your gym plan', style: T.label(c.muted)),
                        const SizedBox(height: 2),
                        Text(
                          s.visitedOn(s.me, s.today) ? 'Checked in today' : 'Let your buddies know',
                          style: T.body(c.ink, size: 13),
                        ),
                      ],
                    ),
                  ),
                  const Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [RsvpToggle(), MyPlanLine()]),
                ],
              ),
              if (groups.isNotEmpty) ...[
                const SizedBox(height: S.gutter),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final g in groups)
                      InkWell(
                        borderRadius: BorderRadius.circular(R.full),
                        onTap: () => push(context, CrewPage(g)),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: sq(color: c.goodBg, borderRadius: BorderRadius.circular(R.full)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.forum_outlined, size: 14, color: c.good),
                              const SizedBox(width: 6),
                              Text('${g.name} · ${s.crewPercent(g)}%', style: T.label(c.good, size: 12)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: S.gutter),
              Divider(height: 1, color: c.line),
              if (top.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: S.gutter),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(R.m),
                    onTap: () => push(context, const FindMatesPage()),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          const IconTile(Icons.group_add_outlined),
                          const SizedBox(width: S.gutter),
                          Expanded(child: Text('Add buddies from your gym', style: T.title(c.ink))),
                          Icon(Icons.chevron_right_rounded, color: c.muted),
                        ],
                      ),
                    ),
                  ),
                )
              else ...[
                const SizedBox(height: 4),
                for (final p in top) BuddyRow(p),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// One client: face, name, aim and level, weekly progress, health flag, today's answer pill, and chat button.
class ClientRow extends StatelessWidget {
  final Person p;
  const ClientRow(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final st = s.streak(p);
    final badge = clientBadge(s, p, c);
    final notes = s.canSeeHealth(p) && p.health.isNotEmpty;
    final about = [
      if (p.aim.isNotEmpty) p.aim,
      p.level,
      '${st.done}/${st.goal} wk',
    ].join(' · ');
    return InkWell(
      borderRadius: BorderRadius.circular(R.l),
      onTap: () => push(context, ClientPage(p)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Ringed(p, ring: ringFor(s, p, c), size: 44),
            const SizedBox(width: S.gutter),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink)),
                      ),
                      if (notes) ...[
                        const SizedBox(width: 6),
                        Tooltip(
                          message: '${p.health.length} health ${p.health.length == 1 ? 'note' : 'notes'}',
                          child: Icon(Icons.medical_information_outlined, size: 15, color: c.warm),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(about, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(c.muted, size: 12)),
                  if (notes) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: sq(color: c.warmBg, borderRadius: BorderRadius.circular(R.full)),
                      child: Text(
                        p.health.length <= 2 ? p.health.join(' · ') : '${p.health.take(2).join(' · ')} +${p.health.length - 2}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.label(c.warm, size: 11),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: sq(color: badge.bg, borderRadius: BorderRadius.circular(R.full)),
              child: Text(badge.text, style: T.label(badge.fg, size: 12)),
            ),
            ChatButton(p),
          ],
        ),
      ),
    );
  }
}

/// A short message to one client, or the same one to all of them.
void messageSheet(BuildContext context, {Person? to}) {
  final s = context.read<AppState>();
  final text = TextEditingController();
  const quick = ['See you at the gym today', 'Great session today', 'Missed you this week. All good?', 'Log your sets after each workout'];
  sheet(context, to == null ? 'Message all clients' : 'Message ${to.first}', (ctx) {
    final c = ctx.c;
    return StatefulBuilder(
      builder: (ctx, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            to == null ? 'Goes to all ${s.clientsOf(s.meId!).length} of your clients' : 'Shows in ${to.first}\'s notifications',
            style: T.body(c.muted, size: 13),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final q in quick) Choice(q, on: text.text == q, onTap: () => set(() => text.text = q))],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: text,
            maxLength: 400,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Write a message'),
            onChanged: (_) => set(() {}),
          ),
          const SizedBox(height: 4),
          AppButton(
            'Send',
            icon: Icons.send_rounded,
            expand: true,
            lead: true,
            onTap: text.text.trim().isEmpty
                ? null
                : () {
                    s.messageClients(text.text, to: to);
                    Navigator.pop(ctx);
                  },
          ),
        ],
      ),
    );
  });
}

class ClientPage extends StatefulWidget {
  final Person p;
  const ClientPage(this.p, {super.key});
  @override
  State<ClientPage> createState() => _ClientPageState();
}

class _ClientPageState extends State<ClientPage> {
  late final _note = TextEditingController(text: widget.p.note);
  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final p = widget.p, st = s.streak(p);
    final logs = s.logs.where((l) => l.person == p.id).toList().reversed.take(6).toList();
    final (today, todayColor) = clientStatus(s, p, c);
    final bmi = bmiOf(p);
    // Suggestions use health only for the client's own trainer.
    final suited = s.canSeeHealth(p) ? suitedTo(p) : <Workout>[];
    Widget fact(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.number(c.ink, size: 20)),
          Text(label, style: T.body(c.muted, size: 12)),
        ],
      ),
    );
    return SubPage(
      title: p.name,
      subtitle: [if (p.aim.isNotEmpty) '${p.aim}, ${aimWords[p.aim]!.toLowerCase()}', p.level].join(' · '),
      actions: [ChatButton(p, round: true)],
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            Ringed(p, ring: ringFor(s, p, context.c), size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Today', style: T.body(c.muted, size: 12)),
                  Text(today, style: T.title(todayColor, size: 17)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${st.done} of ${st.goal}', style: T.number(c.ink, size: 20)),
                Text('this week', style: T.body(c.muted, size: 12)),
              ],
            ),
          ],
        ),
        if (s.canSeeHealth(p)) ...[
          const Head('About'),
          Panel(
            child: Column(
              children: [
                Row(
                  children: [
                    fact('Age', p.age?.toString() ?? '—'),
                    fact('Gender', p.gender.isEmpty ? '—' : p.gender),
                    fact('Aim', p.aim.isEmpty ? '—' : p.aim),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    fact('Height', p.heightCm == null ? '—' : '${p.heightCm} cm'),
                    fact('Weight', p.weightKg == null ? '—' : '${p.weightKg} kg'),
                    fact('BMI', bmi?.toString() ?? '—'),
                  ],
                ),
              ],
            ),
          ),
          const Head('Health'),
          if (p.health.isEmpty)
            Text('Nothing reported', style: T.body(c.muted))
          else
            Wrap(spacing: 8, runSpacing: 8, children: [for (final h in p.health) Tag.raw(h, c.warmBg, c.warm)]),
        ],
        const Head('Level'),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              Expanded(child: Text('Gets ${levelsOpenTo(p.level).map((l) => l.toLowerCase()).join(' and ')} workouts', style: T.body(c.muted, size: 13))),
              DropdownButton<String>(
                value: levels.contains(p.level) ? p.level : levels.first,
                underline: const SizedBox.shrink(),
                borderRadius: BorderRadius.circular(R.l),
                style: T.title(c.ink, size: 15),
                items: [for (final l in levels) DropdownMenuItem(value: l, child: Text(l))],
                onChanged: (l) {
                  if (l == null || l == p.level) return;
                  s.setLevel(p, l);
                  s.say('${p.first} moved to $l');
                },
              ),
            ],
          ),
        ),
        Head('Suited workouts', action: suited.isEmpty ? null : '${suited.length}'),
        if (suited.isEmpty) Text('Nothing in the library fits yet', style: T.body(c.muted)),
        for (final w in suited)
          Line(
            lead: IconTile(Icons.fitness_center_rounded),
            title: w.title.replaceAll('\n', ' '),
            sub: [
              w.level,
              '${w.minutes} min',
              if (w.helps.intersection(p.health).isNotEmpty) 'good for ${w.helps.intersection(p.health).join(', ').toLowerCase()}',
            ].join(' · '),
            onTap: () => push(context, WorkoutPage(w)),
          ),
        const Head('This week'),
        WeekStrip(p),
        const SizedBox(height: 6),
        Text('${st.weeks} week streak, best ${st.best}', style: T.body(c.muted, size: 13)),
        const Head('Muscles trained'),
        BodyMap({for (final m in muscles) m: s.muscleAge(p.id, m)}),
        const Head('Recent sets'),
        if (logs.isEmpty) Text('No sets logged yet', style: T.body(c.muted)),
        for (final l in logs)
          Line(
            title: l.exercise,
            sub: agoText(l.at, s.now),
            trail: Text('${l.reps} reps', style: T.title(c.ink)),
          ),
      ],
    );
  }
}

/// Opens the private chat with a client. A dot shows an unread message.
class ChatButton extends StatelessWidget {
  final Person p;
  final bool round;
  const ChatButton(this.p, {super.key, this.round = false});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final chat = s.crews.where((x) => x.id == 'dm:${s.meId}:${p.id}').firstOrNull;
    final dot = chat != null && s.unseen(chat);
    final icon = Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(Icons.chat_bubble_outline_rounded, size: 20, color: c.ink),
        if (dot)
          Positioned(
            right: -3,
            top: -3,
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: c.good,
                shape: BoxShape.circle,
                border: Border.all(color: c.bg, width: 1.5),
              ),
            ),
          ),
      ],
    );
    if (round) return RoundIcon(Icons.chat_bubble_outline_rounded, tip: 'Chat with ${p.first}', badge: dot ? 1 : 0, onTap: () => openChat(context, p));
    return IconButton(
      tooltip: 'Chat with ${p.first}${dot ? ', new message' : ''}',
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      onPressed: () => openChat(context, p),
      icon: icon,
    );
  }
}
