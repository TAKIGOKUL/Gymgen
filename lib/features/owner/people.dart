import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../member/you.dart';

class PeopleTab extends StatefulWidget {
  const PeopleTab({super.key});
  @override
  State<PeopleTab> createState() => _PeopleTabState();
}

class _PeopleTabState extends State<PeopleTab> {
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
    final left = s.roster.where((p) => p.name.toLowerCase().contains(_q.text.trim().toLowerCase())).toList();
    // Each person appears once, under the first thing that needs attention.
    List<Person> take(bool Function(Person) test) {
      final hit = left.where(test).toList();
      left.removeWhere(test);
      return hit;
    }

    final groups = [
      ('Fee overdue', take(s.overdue)),
      ('Slipping away', take((p) => !p.isTrainer && s.isSlipping(p))),
      ('Trainers', take((p) => p.isTrainer)),
      ('Without a trainer', take((p) => p.trainerId == null)),
      ('With a trainer', take((_) => true)),
    ].where((g) => g.$2.isNotEmpty).toList();
    return TabPage(
      title: 'People',
      actions: [RoundIcon(Icons.person_add_alt_rounded, tip: 'Add member', onTap: () => _add(context))],
      children: [
        Padding(
          padding: pad,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 12),
            SearchBox(hint: 'Search by name', controller: _q, onChanged: (_) => setState(() {})),
            if (_q.text.isEmpty && s.requests.isNotEmpty) ...[
              const Head('Wants to join'),
              for (final p in s.requests) Line(lead: Avatar(p), title: p.name, sub: p.phone, trail: AppButton('Accept', small: true, onTap: () => s.approve(p, true))),
            ],
            if (groups.isEmpty) const Empty('Nobody by that name', 'Check the spelling or add a new member.'),
            for (final (title, list) in groups) ...[
              Head('$title, ${list.length}'),
              for (final p in list)
                Line(
                  lead: Avatar(p, dot: s.inNow(p) ? c.good : null),
                  title: p.name,
                  sub: p.isTrainer ? '${s.clientsOf(p.id).length} clients' : (p.trainerId == null ? 'No trainer' : 'With ${s.person(p.trainerId!).first}'),
                  trail: p.isTrainer
                      ? Tag('Trainer', bg: c.ink, fg: c.bg)
                      : s.overdue(p)
                      ? Tag('Fee overdue', bg: c.badBg, fg: c.bad)
                      : Tag('Paid', bg: c.goodBg, fg: c.good),
                  onTap: () => push(context, PersonPage(p)),
                ),
            ],
          ]),
        ),
      ],
    );
  }

  void _add(BuildContext context) {
    final s = context.read<AppState>();
    final name = TextEditingController(), phone = TextEditingController();
    final form = GlobalKey<FormState>();
    var plan = s.gym.plans.keys.first;
    sheet(context, 'Add member', (ctx) => StatefulBuilder(
      builder: (ctx, set) => Form(
        key: form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextFormField(controller: name, maxLength: 40, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Name'), validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a name' : null),
          const SizedBox(height: 6),
          TextFormField(controller: phone, maxLength: 16, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number'), validator: (v) => (v ?? '').replaceAll(RegExp(r'\D'), '').length < 10 ? 'Enter a 10-digit phone number' : null),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final e in s.gym.plans.entries) Choice('${e.key} ₹${money(e.value)}', on: plan == e.key, onTap: () => set(() => plan = e.key))]),
          const SizedBox(height: 18),
          AppButton('Add member', expand: true, onTap: () {
            if (!form.currentState!.validate()) return;
            s.addMember(name.text, phone.text, plan);
            Navigator.pop(ctx);
          }),
        ]),
      ),
    ));
  }
}

class PersonPage extends StatelessWidget {
  final Person p;
  const PersonPage(this.p, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final st = s.streak(p);
    return SubPage(
      title: p.name,
      children: [
        const SizedBox(height: 10),
        Row(children: [
          Avatar(p, size: 62),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.phone, style: T.title(c.ink)),
              Text(p.lastVisit == null ? 'No visits yet' : 'Last visit ${agoText(p.lastVisit!, s.now)}', style: T.body(c.muted)),
              Text('${st.weeks} week streak, ${st.done} of ${st.goal} this week', style: T.body(c.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        WeekStrip(p),
        const SizedBox(height: 16),
        AppButton(s.visitedOn(p, s.today) ? 'Checked in today' : 'Mark attendance for today', kind: Btn.dark, expand: true, icon: Icons.check_rounded, onTap: s.visitedOn(p, s.today) ? null : () {
          if (s.checkIn(p)) s.say('${p.first} is checked in');
        }),
        if (!p.isTrainer) ...[
          const Head('Membership'),
          Text(s.overdue(p) ? '₹${money(p.fee)} overdue since ${dateText(p.due)}' : 'Paid until ${dateText(p.due)}', style: T.title(s.overdue(p) ? c.bad : c.good)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final e in s.gym.plans.entries) Choice('${e.key} ₹${money(e.value)}', on: p.plan == e.key, onTap: () => s.setPlan(p, e.key))]),
          const SizedBox(height: 12),
          AppButton('Record payment', kind: Btn.outline, expand: true, onTap: () => recordSheet(context, p)),
          const Head('Trainer'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            Choice('No trainer', on: p.trainerId == null, onTap: () => s.assign(p, null)),
            for (final t in s.trainers) Choice('${t.name}, ${s.clientsOf(t.id).length}', on: p.trainerId == t.id, onTap: () => s.assign(p, t.id)),
          ]),
          if (p.trainerId == null && s.lightestTrainer != null)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('${s.lightestTrainer!.first} has the fewest clients right now.', style: T.body(c.muted))),
        ] else ...[
          const Head('Clients'),
          if (s.clientsOf(p.id).isEmpty) Text('No clients yet. Assign them from a member profile.', style: T.body(c.muted)),
          for (final m in s.clientsOf(p.id)) Line(lead: Avatar(m), title: m.name, onTap: () => push(context, PersonPage(m))),
        ],
        const Head('Role'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: Colors.white,
          activeTrackColor: accentFill,
          title: Text('Trainer tag', style: T.title(c.ink)),
          subtitle: Text(p.isTrainer ? 'Removing it frees their clients' : 'Lets them see and guide assigned members', style: T.body(c.muted, size: 13)),
          value: p.isTrainer,
          onChanged: (v) => s.setTrainer(p, v),
        ),
        const Head('Attendance'),
        VisitCalendar(p),
      ],
    );
  }
}

void recordSheet(BuildContext context, Person p) {
  final s = context.read<AppState>();
  sheet(context, '₹${money(p.fee)} from ${p.first}', (ctx) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('${p.plan} plan. Record it only after you have the money.', style: T.body(ctx.c.muted)),
      const SizedBox(height: 16),
      Row(children: [
        for (final m in ['Cash', 'UPI'])
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: m == 'Cash' ? 8 : 0),
              child: AppButton('Got $m', kind: m == 'Cash' ? Btn.dark : Btn.primary, expand: true, onTap: () {
                s.pay(p, m);
                Navigator.pop(ctx);
              }),
            ),
          ),
      ]),
    ],
  ));
}
