import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../member/crew.dart';
import 'people.dart';

class MoneyTab extends StatelessWidget {
  const MoneyTab({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final late = s.members.where(s.overdue).toList()..sort((a, b) => a.due.compareTo(b.due));
    final soon = s.members.where((p) => !s.overdue(p) && s.dueIn(p) <= 7).toList()..sort((a, b) => a.due.compareTo(b.due));
    final total = s.collected + s.pending;
    return TabPage(
      title: 'Money',
      over: monthNames[s.now.month - 1],
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 18),
              Fixed(child: FittedBox(fit: BoxFit.scaleDown, child: Text('₹${money(s.collected)}', style: T.display(c.ink, size: 56)))),
              Text('collected this month', style: T.body(c.muted, size: 15)),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(value: total == 0 ? 0 : s.collected / total, minHeight: 12, color: c.good, backgroundColor: c.badBg, semanticsLabel: 'Share collected'),
              ),
              const SizedBox(height: 8),
              Text('₹${money(s.pending)} still overdue', style: T.title(s.pending == 0 ? c.good : c.accent)),
              Head('Overdue', action: late.isEmpty ? null : 'Remind all', onAction: () => s.broadcast('Fee reminder', 'Your membership fee is due. Pay in the app or at the front desk.', 'Fee overdue', false)),
              if (late.isEmpty) Text('Everyone has paid.', style: T.body(c.muted)),
              for (final p in late)
                Line(lead: Avatar(p), title: p.name, sub: '₹${money(p.fee)}, ${-s.dueIn(p)} days late', trail: AppButton('Received', small: true, onTap: () => recordSheet(context, p)), onTap: () => push(context, PersonPage(p))),
              if (soon.isNotEmpty) ...[
                const Head('Due in the next 7 days'),
                for (final p in soon)
                  Line(lead: Avatar(p), title: p.name, sub: '₹${money(p.fee)}, ${s.dueIn(p) == 0 ? 'today' : 'in ${s.dueIn(p)} days'}', trail: AppButton('Received', small: true, kind: Btn.outline, onTap: () => recordSheet(context, p))),
              ],
              const Head('Received'),
              for (final p in s.gymPayments.take(12))
                Line(title: s.person(p.personId).name, sub: '${p.method}, ${agoText(p.at, s.now)}', trail: Text('₹${money(p.amount)}', style: T.title(c.good))),
            ],
          ),
        ),
      ],
    );
  }
}

class BroadcastTab extends StatefulWidget {
  const BroadcastTab({super.key});
  @override
  State<BroadcastTab> createState() => _BroadcastTabState();
}

class _BroadcastTabState extends State<BroadcastTab> {
  final _title = TextEditingController(), _body = TextEditingController();
  String _to = 'Everyone';
  bool _pin = false;

  static String _audience(AppState s, String a) => s.trainers.any((t) => t.name == a) ? '${a.split(' ').first}\u2019s clients' : a;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final ready = _title.text.trim().isNotEmpty && _body.text.trim().isNotEmpty && !s.locked;
    return TabPage(
      title: 'Broadcast',
      children: [
        const SizedBox(height: 14),
        Padding(padding: pad, child: TextField(controller: _title, maxLength: 60, onChanged: (_) => setState(() {}), textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Title'))),
        const SizedBox(height: 4),
        Padding(padding: pad, child: TextField(controller: _body, maxLength: 400, minLines: 3, maxLines: 6, onChanged: (_) => setState(() {}), textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Message', alignLabelWithHint: true))),
        const SizedBox(height: 4),
Padding(
          padding: pad,
          child: Line(
            lead: const IconTile(Icons.groups_outlined),
            title: 'Send to',
            sub: _audience(s, _to),
            onTap: () => sheet(context, 'Send to', (ctx) => Column(children: [
              for (final a in ['Everyone', 'Fee overdue', 'Trainers', ...s.trainers.map((t) => t.name)])
                Line(
                  title: _audience(s, a),
                  sub: '${s.reachOf(a)} people',
                  trail: Icon(a == _to ? Icons.check_circle_rounded : Icons.circle_outlined, color: a == _to ? c.accent : c.muted),
                  onTap: () {
                    setState(() => _to = a);
                    Navigator.pop(ctx);
                  },
                ),
            ])),
          ),
        ),
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(contentPadding: EdgeInsets.zero, activeThumbColor: Colors.white, activeTrackColor: accentFill, title: Text('Pin on the home page', style: T.title(c.ink)), value: _pin, onChanged: (v) => setState(() => _pin = v)),
              AppButton('Send to ${s.reachOf(_to)} people', expand: true, icon: Icons.campaign_rounded, onTap: ready ? () {
                s.broadcast(_title.text, _body.text, _to, _pin);
                _title.clear();
                _body.clear();
                FocusScope.of(context).unfocus();
                setState(() => _pin = false);
              } : null),
              const Head('Sent'),
              for (final n in s.gymNews)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: NewsCard(n, footer: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Read by ${n.readBy.length} of ${s.reachOf(n.audience)}', style: T.title(c.ink, size: 13)),
                  )),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
