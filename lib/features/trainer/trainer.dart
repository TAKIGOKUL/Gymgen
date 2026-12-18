import 'package:flutter/material.dart';
import '../../logic/levels.dart';
import '../../logic/streak.dart';
import '../../data/level_workouts.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../logic/fit.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/notify_banner.dart';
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
  PageController? _deckOrNull;
  PageController get _deck => _deckOrNull ??= PageController(viewportFraction: Deck.fraction(MediaQuery.sizeOf(context).width), initialPage: Deck.start);
  int _page = 0;

  @override
  void dispose() {
    _deckOrNull?.dispose();
    super.dispose();
  }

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
          Deck(controller: _deck, onPage: (i) => setState(() => _page = i), children: [StreakPanel(s.me), ClientsToday(mine)]),
          const SizedBox(height: 12),
          Dots(count: 2, at: _page),
          Padding(
            padding: pad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                const NotifyBanner(),
                if (mine.isNotEmpty) _TrainerClientsSection(mine),
                const PeopleToday(),
                const GymCirclesSection(),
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
    bool here(Person p) => s.visitedOn(p, s.today) || s.inNow(p);
    Going say(Person p) => s.intentOf(p, s.today).$1;
    final inGym = clients.where(here).toList();
    final coming = clients.where((p) => !here(p) && say(p) == Going.coming).toList()
      ..sort((a, b) => s.intentOf(a, s.today).$2.compareTo(s.intentOf(b, s.today).$2));
    final rest = clients.where((p) => !here(p) && say(p) == Going.rest).toList();
    final silent = clients.where((p) => !here(p) && say(p) == Going.none).toList();
    final slipping = silent.where(s.isSlipping).length;

    final soft = cream.withValues(alpha: 0.72);
    Widget box(IconData icon, int n, String label, Color fg, {bool alert = false}) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: alert ? c.warm.withValues(alpha: 0.22) : cream.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(R.m),
          border: Border.all(color: cream.withValues(alpha: 0.12)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 5),
                Text('$n', style: T.title(fg, size: 18)),
              ],
            ),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(soft, size: 11)),
          ],
        ),
      ),
    );

    // One face per client who answered, in the order the day will go.
    Widget face(Person p, String tag, Color tint) => Padding(
      padding: const EdgeInsets.only(right: 10),
      child: GestureDetector(
        onTap: () => push(context, ClientPage(p)),
        child: SizedBox(
          width: 54,
          child: Column(
            children: [
              Ringed(p, ring: tint, size: 46),
              const SizedBox(height: 5),
              Text(p.first, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label(cream, size: 11)),
              Text(tag, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label(tint, size: 10)),
            ],
          ),
        ),
      ),
    );
    final faces = [
      for (final p in inGym) face(p, s.inNow(p) ? 'In now' : 'Done', G.signature),
      for (final p in coming) face(p, s.intentOf(p, s.today).$2.isEmpty ? 'Coming' : s.intentOf(p, s.today).$2, cream),
      for (final p in rest) face(p, 'Rest', soft),
    ];

    return Semantics(
      label: '${inGym.length} in, ${coming.length} coming, ${rest.length} resting, ${silent.length} no reply',
      child: GestureDetector(
        onTap: () => s.go(1),
        child: Hero2(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Today', style: T.h1(cream, size: 24)),
                          Text(clients.length == 1 ? '1 client' : '${clients.length} clients', style: T.body(soft, size: 13)),
                        ],
                      ),
                    ),
                    Text('${inGym.length + coming.length}', style: T.number(G.signature, size: 36)),
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 6),
                      child: Text('/ ${clients.length}', style: T.title(soft, size: 14)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    box(Icons.fitness_center_rounded, inGym.length, 'In', G.signature),
                    const SizedBox(width: 6),
                    box(Icons.schedule_rounded, coming.length, 'Coming', cream),
                    const SizedBox(width: 6),
                    box(Icons.bedtime_outlined, rest.length, 'Rest', soft),
                    const SizedBox(width: 6),
                    box(Icons.help_outline_rounded, silent.length, slipping > 0 ? 'No reply · $slipping!' : 'No reply', slipping > 0 ? c.warm : soft, alert: slipping > 0),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  // Two text lines under the face grow with the text size.
                  height: 58 + MediaQuery.textScalerOf(context).scale(28),
                  child: faces.isEmpty
                      ? Center(child: Text('No RSVPs yet', style: T.label(soft, size: 12)))
                      : ListView(scrollDirection: Axis.horizontal, children: faces),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TrainerClientsSection extends StatelessWidget {
  final List<Person> clients;
  const _TrainerClientsSection(this.clients);
  static const _preview = 4;

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    final shown = clients.take(_preview).toList();
    final extra = clients.skip(_preview).take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: S.section),
        Row(
          children: [
            Text('Clients', style: T.h2(c.ink, size: 20)),
            const Spacer(),
            RoundIcon(Icons.campaign_outlined, tip: 'Message all', onTap: () => messageSheet(context)),
          ],
        ),
        const SizedBox(height: 8),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text('No clients yet', style: T.body(c.muted, size: 14)),
          ),
        if (shown.isNotEmpty)
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final (i, p) in shown.indexed) ...[
                  if (i > 0) Divider(height: 1, indent: 76, color: c.line),
                  ClientRow(p),
                ],
                if (extra.isNotEmpty) Divider(height: 1, indent: 76, color: c.line),
                if (extra.isNotEmpty)
                  InkWell(
                    onTap: () => s.go(1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          SizedBox(
                            width: (16 * extra.length + 12).toDouble(),
                            height: 28,
                            child: Stack(
                              children: [
                                for (final (i, p) in extra.indexed)
                                  Positioned(
                                    left: i * 16.0,
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(color: c.bg, shape: BoxShape.circle),
                                      child: Avatar(p, size: 24),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('+${clients.length - shown.length} more', style: T.body(c.muted, size: 14)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One client: face, name, today's answer pill, and chat button. Health and goals live on ClientPage.
class ClientRow extends StatelessWidget {
  final Person p;

  /// Second line; defaults to today's status.
  final String? sub;

  /// Shows the traffic light, last visit, adherence and next session line.
  final bool meta;
  const ClientRow(this.p, {super.key, this.sub, this.meta = false});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final badge = clientBadge(s, p, c);
    final chat = s.crews.where((x) => x.id == 'dm:${s.meId}:${p.id}').firstOrNull;
    final last = chat?.chat.lastOrNull;
    final unread = chat == null ? 0 : s.unreadCount(chat);
    final line = last == null ? (sub ?? badge.text) : '${last.from == s.meId ? 'You: ' : ''}${last.deleted ? 'Message deleted' : last.text}';
    return InkWell(
      onTap: () => openChat(context, p),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => push(context, ClientPage(p)),
              child: Tooltip(message: '${p.first}\'s profile', child: Ringed(p, ring: ringFor(s, p, c), size: 40)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 15)),
                  Text(
                    line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: unread > 0 ? T.title(c.ink, size: 13) : T.body(last == null ? badge.fg : c.muted, size: 13),
                  ),
                  if (meta) ClientMeta(p),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (last != null) Text(CircleChatRow.when(last.at, s.now), style: T.body(unread > 0 ? c.good : c.muted, size: 11)),
                if (unread > 0)
                  Container(
                    margin: const EdgeInsets.only(top: 3),
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.good, borderRadius: BorderRadius.circular(9)),
                    child: Text(unread > 99 ? '99+' : '$unread', style: T.title(Colors.white, size: 11)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Traffic light, last visit, 4-week adherence and the next planned session.
class ClientMeta extends StatelessWidget {
  final Person p;
  const ClientMeta(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final light = s.lightOf(p);
    final color = [c.good, c.warm, c.bad][light];
    final last = p.lastVisit;
    final next = s.nextSession(p);
    final away = s.daysAway(p);
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            [
              ['On track', 'Slipping', 'Missed 7d'][light],
              last == null ? 'no visits' : (away == 0 ? 'in today' : '${away}d ago'),
              '${s.adherence(p)}%',
              if (next != null) 'next ${next == s.today ? 'today' : dateText(next).split(' ').first}',
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.label(c.muted, size: 11.5),
          ),
        ),
      ]),
    );
  }
}

/// The one-tap check-in message for a client who is slipping.
const missedYou = 'Missed you this week 💪';

/// Sends [missedYou] to [p] in one tap.
void quickNudge(BuildContext context, Person p) {
  final s = context.read<AppState>();
  s.messageClients(missedYou, to: p);
  nudgedToday.add('${s.today}|${p.id}');
  s.say('Sent to ${p.first}');
}

/// A short message to one client, or the same one to all of them.
/// Clients nudged today from this device; hides them from Needs until tomorrow.
final nudgedToday = <String>{};

void messageSheet(BuildContext context, {Person? to}) {
  final s = context.read<AppState>();
  final text = TextEditingController();
  const quick = [missedYou, 'See you at the gym today', 'Great session today', 'Log your sets after each workout'];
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
                    if (to != null) nudgedToday.add('${s.today}|${to.id}');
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
    final (today, todayColor) = clientStatus(s, p, c);
    final bmi = bmiOf(p);
    // Suggestions use health only for the client's own trainer.
    final suited = s.canSeeHealth(p) ? suitedTo(p, s.levelFor(p).level) : <Workout>[];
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
      subtitle: [if (p.aim.isNotEmpty) '${p.aim}, ${aimWords[p.aim]!.toLowerCase()}', s.levelFor(p).level.label].join(' · '),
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: () {
            // Earned with level points, not set by hand.
            final lv = s.levelFor(p);
            return Row(children: [
              Expanded(child: Text(lv.level.label, style: T.title(c.ink, size: 16))),
              Text('${lv.points.round()} pts', style: T.title(c.good, size: 15)),
            ]);
          }(),
        ),
        Head('Program', action: p.program.isEmpty ? 'Build' : 'Edit', onAction: () => programSheet(context, p)),
        if (p.program.isEmpty)
          Text('No program yet', style: T.body(c.muted))
        else
          for (final (i, id) in p.program.indexed)
            if (workoutById(id, p.aim) case final w?)
              Line(
                lead: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: lime, shape: BoxShape.circle),
                  child: Text('${i + 1}', style: T.title(onLime, size: 14)),
                ),
                title: w.title.replaceAll('\n', ' '),
                sub: '${w.minutes} min · ${w.exercises.length} moves',
                onTap: () => push(context, WorkoutPage(w)),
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
        const Head('Timeline'),
        ClientTimeline(p),
      ],
    );
  }
}

/// The client's days, newest first: sets grouped by exercise, weigh-ins and the trainer's note.
class ClientTimeline extends StatelessWidget {
  final Person p;
  const ClientTimeline(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final from = s.today.subtract(const Duration(days: 20));
    final byDay = <DateTime, List<SetLog>>{};
    for (final l in s.logs.where((l) => l.person == p.id && !dayOf(l.at).isBefore(from))) {
      byDay.putIfAbsent(dayOf(l.at), () => []).add(l);
    }
    final weighs = {for (final b in p.bodyLogs.where((b) => !dayOf(b.at).isBefore(from))) dayOf(b.at): b};
    final visits = {for (final v in p.visits.where((v) => !dayOf(v).isBefore(from))) dayOf(v)};
    final days = {...byDay.keys, ...weighs.keys, ...visits}.toList()..sort((a, b) => b.compareTo(a));
    if (days.isEmpty && p.note.isEmpty) return Text('Nothing in the last 3 weeks', style: T.body(c.muted));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (p.note.isNotEmpty)
        Panel(
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.sticky_note_2_outlined, size: 18, color: c.good),
            const SizedBox(width: 8),
            Expanded(child: Text(p.note, style: T.body(c.ink, size: 13))),
          ]),
        ),
      for (final (i, d) in days.take(10).indexed)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              width: 22,
              child: Column(children: [
                const SizedBox(height: 16),
                Container(width: 10, height: 10, decoration: BoxDecoration(color: byDay.containsKey(d) ? lime : c.line, shape: BoxShape.circle)),
                if (i < days.take(10).length - 1) Expanded(child: Container(width: 2, color: c.line)),
              ]),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(d == s.today ? 'Today' : dateText(d), style: T.title(c.ink, size: 14)),
                  const SizedBox(height: 3),
                  if (byDay[d] case final ls?)
                    for (final e in _group(ls).entries)
                      Text('${e.key}  ${e.value.length} × ${(e.value.fold(0, (a, l) => a + l.reps) / e.value.length).round()}', style: T.body(c.muted, size: 12.5))
                  else if (visits.contains(d))
                    Text('Checked in, no sets logged', style: T.body(c.muted, size: 12.5)),
                  if (weighs[d] case final b?) Text('Weighed ${b.weightKg} kg', style: T.body(c.good, size: 12.5)),
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }

  static Map<String, List<SetLog>> _group(List<SetLog> ls) {
    final m = <String, List<SetLog>>{};
    for (final l in ls) {
      m.putIfAbsent(l.exercise, () => []).add(l);
    }
    return m;
  }
}

/// The trainer picks workouts at the client's level, in order, for their program.
void programSheet(BuildContext context, Person p) {
  final s = context.read<AppState>();
  final all = [
    for (final l in Level.values.where((l) => (l.index - s.levelFor(p).level.index).abs() <= 1)) ...levelWorkouts(l, p.aim),
  ];
  final picked = List.of(p.program);
  sheet(context, 'Program for ${p.first}', (ctx) {
    final c = ctx.c;
    return StatefulBuilder(
      builder: (ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Tap in the order to do them', style: T.body(c.muted, size: 13)),
        const SizedBox(height: 10),
        for (final w in all)
          Line(
            lead: Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: picked.contains(w.id) ? lime : c.surface, shape: BoxShape.circle),
              child: Text(picked.contains(w.id) ? '${picked.indexOf(w.id) + 1}' : '', style: T.title(onLime, size: 13)),
            ),
            title: '${w.level} · ${w.title.replaceAll('\n', ' ')}',
            sub: '${w.minutes} min · ${w.exercises.length} moves',
            onTap: () => set(() => picked.contains(w.id) ? picked.remove(w.id) : (picked.length < 7 ? picked.add(w.id) : null)),
          ),
        const SizedBox(height: 10),
        AppButton(
          picked.isEmpty ? 'Clear program' : 'Assign ${picked.length}',
          expand: true,
          onTap: () {
            s.assignProgram(p, picked);
            Navigator.pop(ctx);
          },
        ),
      ]),
    );
  });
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
