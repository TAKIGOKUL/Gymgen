import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'notifications.dart';
import 'you.dart';

class CrewTab extends StatelessWidget {
  const CrewTab({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return TabPage(
      title: 'Crew',
      actions: [RoundIcon(Icons.group_add_outlined, tip: 'New crew', onTap: () => newCrewSheet(context))],
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Buddies(),
              Head(s.unread > 0 ? 'Gym announcements, ${s.unread} new' : 'Gym announcements', action: s.myNews.length > 1 ? 'See all' : null, onAction: () => push(context, const NewsPage())),
              if (s.myNews.isEmpty) Text('Nothing from your gym yet.', style: T.body(context.c.muted)) else NewsCard(s.myNews.first, onTap: () => push(context, const NewsPage())),
              const Head('League'),
              const LeagueCard(),
            ],
          ),
        ),
      ],
    );
  }
}

void newCrewSheet(BuildContext context) {
  final s = context.read<AppState>();
  final name = TextEditingController();
  final picked = <String>{};
  sheet(
    context,
    'New crew',
    (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: name,
            maxLength: 24,
            onChanged: (_) => set(() {}),
            decoration: const InputDecoration(labelText: 'Crew name', hintText: 'Evening crew'),
          ),
          const SizedBox(height: 6),
          Text('Pick up to five buddies', style: T.title(ctx.c.ink)),
          SizedBox(
            height: 260,
            child: ListView(
              children: [
                for (final p in s.roster.where((p) => p.id != s.meId))
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    activeColor: accentFill,
                    checkColor: Colors.white,
                    value: picked.contains(p.id),
                    title: Text(p.name, style: T.title(ctx.c.ink)),
                    onChanged: picked.length >= 5 && !picked.contains(p.id) ? null : (_) => set(() => picked.remove(p.id) || picked.add(p.id)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppButton(
            'Create crew',
            expand: true,
            onTap: name.text.trim().isEmpty || picked.isEmpty
                ? null
                : () {
                    s.addCrew(name.text, picked.toList());
                    Navigator.pop(ctx);
                  },
          ),
        ],
      ),
    ),
  );
}

class _Buddies extends StatelessWidget {
  const _Buddies();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    if (s.myCrews.isEmpty) {
      return const Empty('No crew yet', 'Tap the button at the top right and add one or two people you train with.');
    }
    return Column(
      children: [
        for (final crew in s.myCrews)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Panel(
              onTap: () => push(context, CrewPage(crew)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(crew.name, style: T.h2(c.ink, size: 20))),
                      Text('${s.crewPercent(crew)}%', style: T.h2(s.crewPercent(crew) >= HabitRules.crewTarget ? c.good : c.warm, size: 20)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  CrewBar(s.crewPercent(crew)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (final id in crew.members.take(6))
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Avatar(s.person(id), size: 36, dot: _dot(context, s, s.person(id))),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    crew.chat.isEmpty ? 'Say hello to your crew' : '${crew.chat.last.from == s.meId ? 'You' : s.person(crew.chat.last.from).first}: ${crew.chat.last.text}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.body(c.muted),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static Color? _dot(BuildContext context, AppState s, Person p) => s.visitedOn(p, s.today) || s.intentOf(p, s.today).$1 == Going.coming ? context.c.good : null;
}

class CrewBar extends StatelessWidget {
  final int percent;
  const CrewBar(this.percent, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      label: '$percent percent of planned visits done, target ${HabitRules.crewTarget}',
      child: LayoutBuilder(
        builder: (_, box) => SizedBox(
          height: 14,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 8,
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(4)),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 500),
                height: 8,
                width: box.maxWidth * percent.clamp(0, 100) / 100,
                decoration: BoxDecoration(
                  gradient: percent >= HabitRules.crewTarget ? limeGradient : const LinearGradient(colors: [Color(0xFFFFD48A), ember]),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Positioned(
                left: box.maxWidth * HabitRules.crewTarget / 100,
                child: Container(width: 2, height: 14, color: c.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One person's plan for a day, with a one-tap way to join them.
class PlanLine extends StatelessWidget {
  final Person p;
  final DateTime day;
  const PlanLine(this.p, this.day, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final (going, time) = s.intentOf(p, day);
    final here = day == s.today && s.visitedOn(p, day);
    final mine = s.intentOf(s.me, day);
    final canJoin = p.id != s.meId && !here && going == Going.coming && !s.timePassed(day, time) && mine != (Going.coming, time) && !(day == s.today && s.visitedOn(s.me, day));
    final (text, fg) = here
        ? (s.inNow(p) ? 'At the gym now' : 'Trained today', c.good)
        : switch (going) {
            Going.coming => (time.isEmpty ? 'Coming' : 'Coming at $time', c.good),
            Going.rest => ('Rest day, on plan', c.muted),
            Going.none => ('No plan yet', c.muted),
          };
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      child: Row(
        children: [
          Avatar(p, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [Text(p.id == s.meId ? 'You' : p.first, style: T.title(c.ink)), MiniBadges(p)]),
                Text(text, style: T.title(fg, size: 13)),
              ],
            ),
          ),
          if (day == s.today && s.nudged(p))
            Text('Asked', style: T.title(c.muted, size: 13))
          else if (day == s.today && s.canNudge(p))
            AppButton(
              'Ask',
              small: true,
              kind: Btn.outline,
              icon: Icons.waving_hand_outlined,
              onTap: () {
                buzz();
                s.nudge(p);
              },
            ),
          if (canJoin)
            AppButton(
              'Join',
              small: true,
              kind: Btn.outline,
              onTap: () {
                buzz();
                s.setIntent(day, Going.coming, time);
                if (!s.locked) s.say('You and ${p.first}${time.isEmpty ? '' : ' at $time'}');
              },
            ),
        ],
      ),
    );
  }
}

class MyPlan extends StatelessWidget {
  final DateTime day;
  const MyPlan({super.key, required this.day});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    if (s.visitedOn(s.me, day)) return Text('You have trained. Your crew can see it.', style: T.title(c.good));
    final (going, time) = s.intentOf(s.me, day);
    return Row(
      children: [
        Expanded(
          child: AppButton(
            going == Going.coming && time.isNotEmpty ? 'Coming $time' : "I'm coming",
            small: true,
            expand: true,
            kind: going == Going.coming ? Btn.dark : Btn.outline,
            icon: going == Going.coming ? Icons.check_rounded : null,
            onTap: () => pickTime(context, day),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: AppButton(
            'Rest day',
            small: true,
            expand: true,
            kind: going == Going.rest ? Btn.dark : Btn.outline,
            icon: going == Going.rest ? Icons.check_rounded : null,
            onTap: () => s.setIntent(day, going == Going.rest ? Going.none : Going.rest),
          ),
        ),
      ],
    );
  }
}

/// Lets you pick when you are coming on [day]. Times already gone are hidden.
void pickTime(BuildContext context, DateTime day) {
  final s = context.read<AppState>();
  sheet(context, 'What time?', (ctx) {
    final times = {s.usualTime, '6:00 AM', '7:00 AM', '5:00 PM', '6:30 PM', '7:30 PM', '8:30 PM'}.where((t) => !s.timePassed(day, t));
    void set(String t) {
      s.setIntent(day, Going.coming, t);
      Navigator.pop(ctx);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your crew sees this. Coming at another time still counts.', style: T.body(ctx.c.muted)),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in times) Choice(t == s.usualTime ? '$t, your usual' : t, on: s.intentOf(s.me, day).$2 == t, onTap: () => set(t)),
            Choice(
              'Other time',
              on: false,
              onTap: () async {
                final t = await showTimePicker(context: ctx, initialTime: day == s.today ? TimeOfDay.fromDateTime(s.now) : const TimeOfDay(hour: 18, minute: 0));
                if (t != null && ctx.mounted) set(clockText(DateTime(2026, 1, 1, t.hour, t.minute)));
              },
            ),
          ],
        ),
        if (s.intentOf(s.me, day).$1 == Going.coming) ...[
          const SizedBox(height: 16),
          AppButton(
            'Clear my plan',
            kind: Btn.outline,
            small: true,
            onTap: () {
              s.setIntent(day, Going.none);
              Navigator.pop(ctx);
            },
          ),
        ],
      ],
    );
  });
}

class CrewPage extends StatefulWidget {
  final Crew crew;
  const CrewPage(this.crew, {super.key});
  @override
  State<CrewPage> createState() => _CrewPageState();
}

class _CrewPageState extends State<CrewPage> {
  final _text = TextEditingController();
  int _day = 0;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _send(AppState s) {
    s.send(widget.crew, _text.text);
    if (!s.locked) _text.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final crew = widget.crew;
    final day = addDays(s.today, _day);
    final at = RegExp(r'@(\w*)$').firstMatch(_text.text);
    final people = crew.members.map(s.person).toList();
    final mentions = at == null ? <Person>[] : people.where((p) => p.id != s.meId && p.first.toLowerCase().startsWith(at[1]!.toLowerCase())).toList();
    final percent = s.crewPercent(crew);
    final pairs = people.where((p) => p.id != s.meId && s.together(p) > 0).toList();
    return SubPage(
      title: crew.name,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mentions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final p in mentions)
                      Choice(
                        '@${p.first}',
                        on: false,
                        onTap: () {
                          final t = '${_text.text.substring(0, at!.start)}@${p.first} ';
                          _text.value = TextEditingValue(
                            text: t,
                            selection: TextSelection.collapsed(offset: t.length),
                          );
                          setState(() {});
                        },
                      ),
                  ],
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Message, or @ to mention'),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _send(s),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Send',
                style: IconButton.styleFrom(backgroundColor: accentFill, foregroundColor: Colors.white, fixedSize: const Size(50, 50)),
                onPressed: () => _send(s),
                icon: const Icon(Icons.arrow_upward_rounded),
              ),
            ],
          ),
        ],
      ),
      children: [
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('$percent%', style: T.display(c.ink, size: 46)),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(percent >= HabitRules.crewTarget ? 'Crew week won together' : 'of planned visits done.\n${HabitRules.crewTarget}% wins the week.', style: T.body(c.muted)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        CrewBar(percent),
        if (pairs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text('You trained with ${pairs.map((p) => p.first).join(', ')} this week', style: T.title(c.good, size: 14)),
          ),
        const SizedBox(height: 20),
        Segments(options: const [(0, 'Today'), (1, 'Tomorrow')], value: _day, onChanged: (v) => setState(() => _day = v)),
        const SizedBox(height: 4),
        for (final p in people) PlanLine(p, day),
        const SizedBox(height: 14),
        MyPlan(day: day),
        const Head('Chat'),
        if (crew.chat.isEmpty) Text('No messages yet. Ask who is coming tomorrow.', style: T.body(c.muted)),
        for (final m in crew.chat) _Bubble(m),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  final Message m;
  const _Bubble(this.m);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final mine = m.from == s.meId;
    final fg = mine ? c.bg : c.ink;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.76),
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: mine ? c.ink : c.card, borderRadius: BorderRadius.circular(16), boxShadow: mine ? null : softShadow),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${mine ? 'You' : s.person(m.from).first}, ${agoText(m.at, s.now)}', style: T.label(fg.withValues(alpha: 0.7), size: 12)),
            const SizedBox(height: 3),
            Text.rich(
              TextSpan(
                children: [
                  for (final w in m.text.splitMapJoin(RegExp(r'@\w+'), onMatch: (x) => '\u0000${x[0]}\u0000', onNonMatch: (x) => x).split('\u0000'))
                    TextSpan(text: w, style: w.startsWith('@') ? T.title(mine ? fg : c.accent, size: 14.5) : T.body(fg, size: 14.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NewsCard extends StatelessWidget {
  final Announcement n;
  final Widget? footer;
  final VoidCallback? onTap;
  const NewsCard(this.n, {super.key, this.footer, this.onTap});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    return Panel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(n.title, style: T.title(c.ink, size: 16.5))),
              if (n.pinned) Icon(Icons.push_pin_rounded, size: 18, color: c.accent, semanticLabel: 'Pinned'),
            ],
          ),
          const SizedBox(height: 4),
          Text(n.body, style: T.body(c.ink)),
          const SizedBox(height: 8),
          Text(agoText(n.at, s.now), style: T.body(c.muted, size: 13)),
          ?footer,
        ],
      ),
    );
  }
}

class NewsList extends StatelessWidget {
  const NewsList({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (s.myNews.isEmpty) return const Empty('Nothing new', 'Announcements from your gym appear here.');
    return Column(
      children: [for (final n in s.myNews) Padding(padding: const EdgeInsets.only(top: 12), child: NewsCard(n))],
    );
  }
}

class LeagueCard extends StatelessWidget {
  const LeagueCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    if (!s.inLeague) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('You are scored on your own goal, not on how much you lift. Three visits out of three beats four out of five. Nobody is ever moved down.', style: T.body(c.muted)),
          const SizedBox(height: 12),
          AppButton('Join the league', onTap: () => s.setLeague(true)),
        ],
      );
    }
    final rows = s.members.where((p) => p.id == s.meId || p.visits.length > 5).map((p) => (p, s.score(p))).toList();
    if (!rows.any((r) => r.$1.id == s.meId)) rows.add((s.me, s.score(s.me)));
    rows.sort((a, b) => b.$2 == a.$2 ? a.$1.name.compareTo(b.$1.name) : b.$2 - a.$2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Share of your own goal reached in the last four weeks. Ties share a place.', style: T.body(c.muted)),
        const SizedBox(height: 8),
        for (final (p, score) in rows)
          Container(
            decoration: BoxDecoration(color: p.id == s.meId ? c.surface : null, borderRadius: BorderRadius.circular(14)),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                SizedBox(width: 30, child: Text('${1 + rows.where((r) => r.$2 > score).length}', style: T.h2(c.ink, size: 18))),
                Avatar(p, size: 36),
                const SizedBox(width: 12),
                Expanded(child: Text(p.id == s.meId ? 'You' : p.name, style: T.title(c.ink))),
                Text('$score%', style: T.title(c.ink)),
              ],
            ),
          ),
        const SizedBox(height: 16),
        AppButton('Leave the league', kind: Btn.outline, small: true, onTap: () => s.setLeague(false)),
      ],
    );
  }
}
