import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/circle_add_icon.dart';
import '../member/crew.dart';
import '../member/pay.dart';
import '../member/you.dart';

class PeopleTab extends StatefulWidget {
  const PeopleTab({super.key});
  @override
  State<PeopleTab> createState() => _PeopleTabState();
}

enum _Show { all, present, members, trainers, keep}

class _PeopleTabState extends State<PeopleTab> {
  final _q = TextEditingController();
  _Show _show = _Show.all;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (s.peoplePresent) {
      s.peoplePresent = false;
      _show = _Show.present;
      _q.clear();
    }
    final c = context.c;
    final q = _q.text.trim().toLowerCase();
    final all = s.roster;
    final risk = {for (final p in s.atRisk) p.id};
    bool test(_Show f, Person p) => switch (f) {
      _Show.all => true,
      _Show.members => !p.isTrainer,
      _Show.trainers => p.isTrainer,
      _Show.present => s.inNow(p),
      _Show.keep => risk.contains(p.id),
    };
    int count(_Show f) => all.where((p) => test(f, p)).length;
    final list = all.where((p) => test(_show, p) && p.name.toLowerCase().contains(q)).toList();
    return TabPage(
      title: 'People',
      actions: [
        CircleAddButton(tip: 'New gym circle', onTap: () => newCrewSheet(context)),
        const SizedBox(width: 8),
        RoundIcon(Icons.person_add_alt_rounded, tip: 'Add member', onTap: () => _add(context)),
      ],
      below: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: FilterChips(
          options: [
            (_Show.all, 'All ${count(_Show.all)}'),
            (_Show.present, 'Present ${count(_Show.present)}'),
            (_Show.members, 'Members ${count(_Show.members)}'),
            (_Show.trainers, 'Trainers ${count(_Show.trainers)}'),
            (_Show.keep, 'Bunkers ${count(_Show.keep)}'),
          ],
          value: _show,
          onChanged: (v) => setState(() => _show = v),
        ),
      ),
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              SearchBox(hint: 'Search by name', controller: _q, onChanged: (_) => setState(() {})),
              const SizedBox(height: 8),
              if (list.isEmpty)
                Empty(q.isEmpty ? 'Nobody here' : 'Nobody by that name', q.isEmpty ? 'This list is empty for now.' : 'Check the spelling or add a new member.'),
              for (final p in list)
                Line(
                  lead: Avatar(p, dot: s.inNow(p) ? c.good : null),
                  title: p.name,
                  sub: p.isTrainer
                      ? '${s.clientsOf(p.id).length} clients'
                      : [
                          p.plan,
                          if (p.trainerId != null) 'with ${s.person(p.trainerId!).first}',
                          if (p.endsOn != null && p.leftOn == null) 'leaving ${dateText(p.endsOn!)}',
                          if (s.isSlipping(p)) 'away ${s.daysAway(p)} days',
                        ].join(' \u00b7 '),
                  trail: p.isTrainer
                      ? Tag('Trainer', bg: c.ink, fg: c.bg)
                      : s.overdue(p)
                      ? Tag('${-s.dueIn(p)}d overdue', bg: c.badBg, fg: c.bad)
                      : s.isSlipping(p)
                      ? Tag('Bunker', bg: c.warmBg, fg: c.warm)
                      : Tag('Paid', bg: c.goodBg, fg: c.good),
                  onTap: () => push(context, PersonPage(p)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _add(BuildContext context) {
    final s = context.read<AppState>();
    final name = TextEditingController(), phone = TextEditingController();
    final form = GlobalKey<FormState>();
    var plan = s.gym.planList.first.key;
    sheet(
      context,
      'Add member',
      (ctx) => StatefulBuilder(
        builder: (ctx, set) => Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: name,
                maxLength: 40,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Enter a name' : null,
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: phone,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  prefixText: '+91 ',
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                ),
                validator: (v) => !AppState.validPhone(v ?? '')
                    ? 'Enter a 10-digit phone number'
                    : s.byPhone(v ?? '') != null
                    ? 'This number already has an account'
                    : null,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final e in s.gym.planList) Choice('${e.key} ₹${money(e.value)}', on: plan == e.key, onTap: () => set(() => plan = e.key))],
              ),
              const SizedBox(height: 18),
              AppButton(
                'Add member',
                expand: true,
                onTap: () {
                  if (!form.currentState!.validate()) return;
                  s.addMember(name.text, phone.text, plan);
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    );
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
    final summary = p.isTrainer
        ? 'Trainer · ${p.workDays.length} ${p.workDays.length == 1 ? 'day' : 'days'} a week'
        : '${st.weeks} week streak, ${st.done} of ${st.goal} this week';
    return SubPage(
      title: p.name,
      children: [
        const SizedBox(height: 10),
        Row(
          children: [
            Avatar(p, size: 62),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.phone, style: T.title(c.ink)),
                  Text(p.lastVisit == null ? 'No visits yet' : 'Last visit ${agoText(p.lastVisit!, s.now)}', style: T.body(c.muted)),
                  Text(summary, style: T.body(c.muted)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (s.canMessage(p))
          AppButton('Message ${p.first}', icon: Icons.chat_bubble_outline_rounded, lead: true, expand: true, onTap: () => openChat(context, p)),
        const SizedBox(height: 18),
        if (s.instantBanned(p)) ...[
          Panel(
            color: c.warmBg,
            child: Row(
              children: [
                Icon(Icons.block_rounded, color: c.warm),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Instants paused until ${dateText(p.instantBanUntil!)}', style: T.title(c.warm, size: 14)),
                ),
                TextButton(
                  onPressed: () => s.unbanInstants(p),
                  child: Text('Lift ban', style: T.title(c.ink, size: 13)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        WeekStrip(p),
        const SizedBox(height: 16),
        AppButton(
          s.visitedOn(p, s.today) ? 'Checked in today' : 'Mark attendance for today',
          kind: Btn.dark,
          expand: true,
          icon: Icons.check_rounded,
          onTap: s.visitedOn(p, s.today)
              ? null
              : () {
                  if (s.checkIn(p)) s.say('${p.first} is checked in');
                },
        ),
        if (!p.isTrainer) ...[
          const Head('Membership'),
          Text(
            s.frozen(p)
                ? 'On hold until ${dateText(p.frozenUntil!)}. Paid until ${dateText(p.due)}'
                : s.lapsed(p)
                ? 'Lapsed. ₹${money(s.amountDue(p))} was due ${dateText(p.due)}'
                : s.overdue(p)
                ? '₹${money(s.amountDue(p))} late since ${dateText(p.due)}, in grace'
                : 'Paid until ${dateText(p.due)}',
            style: T.title(
              s.frozen(p)
                  ? c.ink
                  : s.overdue(p)
                  ? c.bad
                  : c.good,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final e in s.gym.planList) Choice('${e.key} ₹${money(e.value)}', on: p.plan == e.key, onTap: () => s.setPlan(p, e.key))],
          ),
          const SizedBox(height: 12),
          AppButton('Record payment', kind: Btn.outline, expand: true, onTap: () => recordSheet(context, p)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  'Put on hold',
                  small: true,
                  kind: Btn.outline,
                  icon: Icons.ac_unit_rounded,
                  lead: true,
                  expand: true,
                  onTap: s.frozen(p) ? null : () => _freezeSheet(context, p),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  'Payments',
                  small: true,
                  kind: Btn.outline,
                  icon: Icons.receipt_long_outlined,
                  lead: true,
                  expand: true,
                  onTap: () => push(context, MyPayments(who: p)),
                ),
              ),
            ],
          ),
          const Head('Trainer'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Choice('No trainer', on: p.trainerId == null, onTap: () => s.assign(p, null)),
              for (final t in s.trainers) Choice('${t.name}, ${s.clientsOf(t.id).length}', on: p.trainerId == t.id, onTap: () => s.assign(p, t.id)),
            ],
          ),
          if (p.trainerId == null && s.lightestTrainer != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('${s.lightestTrainer!.first} has the fewest clients right now.', style: T.body(c.muted)),
            ),
        ] else ...[
          const Head('Clients'),
          if (s.clientsOf(p.id).isEmpty) Text('No clients yet.', style: T.body(c.muted)),
          for (final m in s.clientsOf(p.id))
            Line(
              lead: Avatar(m),
              title: m.name,
              onTap: () => push(context, PersonPage(m)),
              trail: IconButton(
                tooltip: 'Remove client',
                icon: Icon(Icons.close, color: c.muted),
                onPressed: () => s.assign(m, null),
              ),
            ),
          const SizedBox(height: 8),
          AppButton('Add clients', small: true, kind: Btn.outline, onTap: () => _addClients(context, p)),
        ],
        const Head('Attendance'),
        VisitCalendar(p),
        if (s.role == Role.owner && !p.isOwner) ...[
          const SizedBox(height: 24),
          AppButton(
            p.isTrainer ? 'Remove trainer from gym' : 'Remove member from gym',
            kind: Btn.outline,
            icon: Icons.person_remove_outlined,
            lead: true,
            expand: true,
            onTap: () async {
              final ok = await confirmAction(
                context,
                title: 'Remove ${p.first}?',
                message: p.isTrainer
                    ? '${p.name} will be removed from ${s.gym.name}. Their ${s.clientsOf(p.id).length} clients will become unassigned.'
                    : '${p.name} will be removed from ${s.gym.name}. You can undo for 10 seconds.',
                confirm: p.isTrainer ? 'Remove trainer' : 'Remove member',
              );
              if (!ok || !context.mounted) return;
              Navigator.pop(context);
              s.removePerson(p);
            },
          ),
        ],
      ],
    );
  }
}

void recordSheet(BuildContext context, Person p) {
  final s = context.read<AppState>();
  sheet(
    context,
    '₹${money(s.amountDue(p))} from ${p.first}',
    (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${p.plan} plan. Record it only after you have the money.', style: T.body(ctx.c.muted)),
        const SizedBox(height: 16),
        Row(
          children: [
            for (final m in ['Cash', 'UPI'])
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: m == 'Cash' ? 8 : 0),
                  child: AppButton(
                    'Got $m',
                    kind: m == 'Cash' ? Btn.dark : Btn.primary,
                    expand: true,
                    onTap: () {
                      s.pay(p, m);
                      Navigator.pop(ctx);
                    },
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

/// Holds a membership for one to four weeks: travel, illness, exams. The due
/// date moves by the same time and the streak is kept safe.
void _freezeSheet(BuildContext context, Person p) {
  final s = context.read<AppState>();
  var weeks = 1;
  sheet(
    context,
    'Put ${p.first} on hold',
    (ctx) => StatefulBuilder(
      builder: (ctx, set) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('The due date moves to ${dateText(addDays(p.due, 7 * weeks))}. Their streak stays safe while away.', style: T.body(ctx.c.muted)),
          const SizedBox(height: 14),
          Segments<int>(options: const [(1, '1 week'), (2, '2 weeks'), (3, '3 weeks'), (4, '4 weeks')], value: weeks, onChanged: (w) => set(() => weeks = w)),
          const SizedBox(height: 16),
          AppButton(
            'Hold for $weeks ${weeks == 1 ? 'week' : 'weeks'}',
            expand: true,
            onTap: () {
              s.freeze(p, weeks);
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    ),
  );
}

void _addClients(BuildContext context, Person trainer) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  builder: (_) => Consumer<AppState>(
    builder: (context, s, _) {
      final c = context.c;
      final pool = s.roster.where((m) => !m.isTrainer && m.trainerId != trainer.id).toList();
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(20),
            children: [
              Text('Add clients to ${trainer.first}', style: T.title(c.ink)),
              const SizedBox(height: 12),
              if (pool.isEmpty) Text('Every member is already with ${trainer.first}.', style: T.body(c.muted)),
              for (final m in pool)
                Line(
                  lead: Avatar(m),
                  title: m.name,
                  sub: m.trainerId == null ? 'No trainer' : 'With ${s.personOrNull(m.trainerId!)?.first ?? 'another trainer'}',
                  trail: Icon(Icons.add, color: c.accent),
                  onTap: () {
                    buzz();
                    s.assign(m, trainer.id);
                  },
                ),
            ],
          ),
        ),
      );
    },
  ),
);
