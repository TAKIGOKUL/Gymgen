import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../member/crew.dart';
import '../member/notifications.dart';
import '../member/today.dart';

class TrainerToday extends StatelessWidget {
  const TrainerToday({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final mine = s.clientsOf(s.meId!);
    final coming = mine.where((p) => s.visitedOn(p, s.today) || s.intentOf(p, s.today).$1 == Going.coming).toList();
    final away = mine.where(s.isSlipping).toList();
    return TabPage(
      title: 'Hi',
      script: s.me.first,
      over: dateText(s.now),
      actions: [bell(context)],
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Head(coming.isEmpty ? 'No clients planned today' : '${coming.length} of ${mine.length} clients today'),
              for (final p in coming) InkWell(onTap: () => push(context, ClientPage(p)), child: PlanLine(p, s.today)),
              if (away.isNotEmpty) ...[
                const Head('Needs a nudge from you'),
                for (final p in away) Line(lead: Avatar(p), title: p.name, sub: 'Away ${s.daysAway(p)} days', onTap: () => push(context, ClientPage(p))),
              ],
              const Head('Your own training'),
              StreakPanel(s.me),
              const SizedBox(height: 10),
              Text('Clients notice when their trainer turns up too.', style: T.body(c.muted)),
            ],
          ),
        ),
      ],
    );
  }
}

class ClientsTab extends StatelessWidget {
  const ClientsTab({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final mine = s.clientsOf(s.meId!);
    return TabPage(
      title: 'Clients',
      children: [
        Padding(
          padding: pad,
          child: Column(
            children: [
              if (mine.isEmpty) const Empty('No clients yet', 'Your gym owner assigns members to you.'),
              for (final p in mine)
                Line(
                  lead: Avatar(p, size: 46, dot: s.inNow(p) ? context.c.good : null),
                  title: p.name,
                  sub: '${s.streak(p).done} of ${s.streak(p).goal} visits this week, ${s.streak(p).weeks} week streak',
                  onTap: () => push(context, ClientPage(p)),
                ),
            ],
          ),
        ),
      ],
    );
  }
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
    return SubPage(
      title: p.name,
      children: [
        const SizedBox(height: 12),
        Text('${st.done} of ${st.goal} visits this week', style: T.h2(c.ink)),
        Text('${st.weeks} week streak, best ${st.best}', style: T.body(c.muted)),
        const SizedBox(height: 16),
        WeekStrip(p),
        const Head('Note to your client'),
        TextField(
          controller: _note,
          maxLength: 160,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Example: keep squats light until your knee feels better'),
        ),
        AppButton(
          'Save note',
          small: true,
          onTap: () {
            s.setNote(p, _note.text.trim());
            FocusScope.of(context).unfocus();
            if (!s.locked) s.say('${p.first} sees this in Train');
          },
        ),
        const Head('Muscles trained'),
        BodyMap({for (final m in muscles) m: s.muscleAge(p.id, m)}),
        const Head('Recent sets'),
        if (logs.isEmpty) Text('${p.first} has not logged any sets yet.', style: T.body(c.muted)),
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
