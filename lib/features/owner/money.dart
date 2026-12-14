import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/photo.dart';
import '../../services/share.dart';
import 'care.dart';
import 'people.dart';

enum _View { overview, overdue, soon, received }

/// Fees at a glance, then the three lists an owner works from.
class MoneyTab extends StatefulWidget {
  const MoneyTab({super.key});
  @override
  State<MoneyTab> createState() => _MoneyTabState();
}

class _MoneyTabState extends State<MoneyTab> {
  _View _view = _View.overview;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final late = s.members.where(s.overdue).toList()..sort((a, b) => a.due.compareTo(b.due));
    final soon = s.members.where((p) => !s.overdue(p) && s.dueIn(p) <= 14).toList()..sort((a, b) => a.due.compareTo(b.due));
    final paid = s.gymPayments;
    return TabPage(
      title: 'Money',
      below: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: FilterChips(
          options: [
            (_View.overview, 'Overview'),
            (_View.overdue, 'Overdue ${late.length}'),
            (_View.soon, 'Due soon ${soon.length}'),
            (_View.received, 'Received'),
          ],
          value: _view,
          onChanged: (v) => setState(() => _view = v),
        ),
      ),
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: switch (_view) {
              _View.overview => _overview(context, s, late, soon, paid),
              _View.overdue => [
                const SizedBox(height: 8),
                if (late.isEmpty) const Empty('Everyone has paid', 'Late fees show here.'),
                if (late.isNotEmpty) ...[
                  AppButton(
                    'Remind all ${late.length}',
                    icon: Icons.notifications_active_outlined,
                    lead: true,
                    kind: Btn.outline,
                    expand: true,
                    onTap: () => s.broadcast('Fee reminder', 'Your membership fee is due. Pay in the app or at the front desk.', 'Fee overdue', false),
                  ),
                  const SizedBox(height: 8),
                ],
                for (final p in late) _due(context, s, p, '${-s.dueIn(p)} days late', c.bad),
              ],
              _View.soon => [
                const SizedBox(height: 8),
                if (soon.isEmpty) const Empty('Nothing due soon', 'Fees due in the next two weeks show here.'),
                for (final p in soon)
                  _due(context, s, p, s.dueIn(p) == 0 ? 'Due today' : 'In ${s.dueIn(p)} days, ${dateText(p.due)}', s.dueIn(p) <= 3 ? c.warm : c.muted),
              ],
              _View.received => [
                const SizedBox(height: 8),
                if (paid.isEmpty) const Empty('No payments yet', 'Payments you record show here.'),
                for (final p in paid) _paidLine(context, s, p),
              ],
            },
          ),
        ),
      ],
    );
  }

  List<Widget> _overview(BuildContext context, AppState s, List<Person> late, List<Person> soon, List<Payment> paid) {
    final c = context.c;
    final month = paid.where((p) => p.at.year == s.now.year && p.at.month == s.now.month).toList();
    final upcoming = soon.where((p) => s.dueIn(p) <= 7).fold(0, (a, p) => a + s.amountDue(p));
    final expected = s.collected + s.pending + upcoming;
    final upi = month.where((p) => p.method == 'UPI').length;
    final members = s.members;
    final paidUp = members.where((p) => !s.overdue(p)).length;
    final plans = {for (final k in s.gym.plans.keys) k: members.where((p) => p.plan == k).length};
    Widget legend(Color color, String label, int amount) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 6),
        Text('$label ₹${money(amount)}', style: T.body(cream.withValues(alpha: 0.9), size: 13)),
      ],
    );
    Widget tile(String big, String small) => Expanded(
      child: Container(
        height: 76,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: sq(color: c.card, borderRadius: BorderRadius.circular(R.l), boxShadow: softShadow),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Fixed(child: Text(big, maxLines: 1, style: T.number(c.ink, size: 22))),
            Text(small, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(c.muted, size: 12)),
          ],
        ),
      ),
    );
    return [
      const SizedBox(height: 8),
      Hero2(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(monthNames[s.now.month - 1], style: T.title(cream, size: 15)),
            Fixed(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text('₹${money(s.collected)}', style: T.number(cream, size: 56)),
              ),
            ),
            Text('collected of ₹${money(expected)} expected', style: T.body(cream.withValues(alpha: 0.85), size: 14)),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(R.full),
              child: SizedBox(
                height: 10,
                child: Row(
                  children: [
                    for (final (n, col) in [(s.collected, lime), (s.pending, coral), (upcoming, cream.withValues(alpha: 0.35))])
                      if (n > 0)
                        Expanded(
                          flex: n,
                          child: Container(margin: const EdgeInsets.only(right: 2), color: col),
                        ),
                    if (expected == 0) Expanded(child: Container(color: cream.withValues(alpha: 0.2))),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                legend(lime, 'Paid', s.collected),
                legend(coral, 'Overdue', s.pending),
                legend(cream.withValues(alpha: 0.35), 'Next 7 days', upcoming),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: S.gutter),
      Row(
        children: [
          tile('$paidUp/${members.length}', 'paid up'),
          const SizedBox(width: 10),
          tile('${month.length}', 'payments'),
          const SizedBox(width: 10),
          tile(month.isEmpty ? '—' : '${(upi * 100 / month.length).round()}%', 'by UPI'),
        ],
      ),
      Head('Overdue', action: late.isEmpty ? null : 'See all', onAction: () => setState(() => _view = _View.overdue)),
      if (late.isEmpty) Text('Everyone has paid', style: T.body(c.muted)),
      for (final p in late.take(3)) _due(context, s, p, '${-s.dueIn(p)} days late', c.bad),
      Head('Due this week', action: soon.isEmpty ? null : 'See all', onAction: () => setState(() => _view = _View.soon)),
      if (soon.where((p) => s.dueIn(p) <= 7).isEmpty) Text('Nothing due this week', style: T.body(c.muted)),
      for (final p in soon.where((p) => s.dueIn(p) <= 7).take(3)) _due(context, s, p, s.dueIn(p) == 0 ? 'Due today' : 'In ${s.dueIn(p)} days', c.muted),
      const Head('Renewal forecast'),
      const RenewalsCard(),
      const Head('Members by plan'),
      Panel(
        child: Column(
          children: [
            for (final (i, e) in plans.entries.indexed) ...[
              if (i > 0) const SizedBox(height: 12),
              Row(
                children: [
                  SizedBox(width: 92, child: Text(e.key, style: T.title(c.ink, size: 14))),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(R.full),
                      child: LinearProgressIndicator(
                        value: members.isEmpty ? 0 : e.value / members.length,
                        minHeight: 8,
                        color: c.good,
                        backgroundColor: c.surface,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 36,
                    child: Text('${e.value}', textAlign: TextAlign.right, style: T.title(c.ink, size: 14)),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      Head('Received', action: paid.isEmpty ? null : 'See all', onAction: () => setState(() => _view = _View.received)),
      if (paid.isEmpty) Text('No payments yet', style: T.body(c.muted)),
      for (final p in paid.take(3)) _paidLine(context, s, p),
      const SizedBox(height: S.section),
    ];
  }

  Widget _due(BuildContext context, AppState s, Person p, String when, Color color) => Line(
    lead: Avatar(p, size: 40),
    title: p.name,
    sub: '₹${money(s.amountDue(p))} · $when',
    trail: AppButton('Received', small: true, kind: Btn.outline, onTap: () => recordSheet(context, p)),
    onTap: () => push(context, PersonPage(p)),
  );

  Widget _paidLine(BuildContext context, AppState s, Payment p) {
    final c = context.c;
    return Line(
      lead: Avatar(s.person(p.personId), size: 40),
      title: s.person(p.personId).name,
      sub: '${dateText(p.at)} · ${p.method}${p.ref.isEmpty ? '' : ' · ${p.ref}'}',
      trail: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('₹${money(p.amount)}', style: T.title(c.good, size: 15)),
          IconButton(
            tooltip: 'Share invoice',
            onPressed: () async {
              final who = s.person(p.personId);
              final f = await Outside.invoice(s.gymOf(who), who, p);
              await Outside.shareFile(f, text: 'Invoice from ${s.gymOf(who).name}');
            },
            icon: Icon(Icons.ios_share_rounded, size: 20, color: c.ink),
          ),
        ],
      ),
    );
  }
}

/// Write a post, add a photo, choose who gets it, see who read it.
class BroadcastTab extends StatefulWidget {
  const BroadcastTab({super.key});
  @override
  State<BroadcastTab> createState() => _BroadcastTabState();
}

class _BroadcastTabState extends State<BroadcastTab> {
  final _title = TextEditingController(), _body = TextEditingController();
  String _to = 'Everyone';
  bool _pin = false;
  String? _image;

  static String audienceName(AppState s, String a) => a.startsWith('tr:')
      ? '${s.person(a.substring(3)).first}\u2019s clients'
      : s.trainers.any((t) => t.name == a)
      ? '${a.split(' ').first}\u2019s clients'
      : a;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _send(AppState s, String target) {
    s.broadcast(_title.text, _body.text, target, _pin, image: _image);
    _title.clear();
    _body.clear();
    FocusScope.of(context).unfocus();
    setState(() {
      _to = target;
      _pin = false;
      _image = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final ready = _title.text.trim().isNotEmpty && _body.text.trim().isNotEmpty && !s.locked;
    final audiences = ['Everyone', 'Fee overdue', 'Trainers', ...s.trainers.map((t) => 'tr:${t.id}')];
    final target = audiences.contains(_to) ? _to : 'Everyone';
    final sent = s.gymNews.where((n) => !n.audience.startsWith('to:') && !s.trainers.any((t) => n.title.startsWith('${t.first},'))).toList();
    InputDecoration bare(String hint) => InputDecoration(
      hintText: hint,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      filled: false,
      counterText: '',
      contentPadding: EdgeInsets.zero,
      isDense: true,
    );
    return TabPage(
      title: 'Broadcast',
      children: [
        Padding(
          padding: pad,
          child: Container(
            decoration: sq(color: c.card, borderRadius: BorderRadius.circular(R.xl), boxShadow: softShadow),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_image != null)
                  Stack(
                    children: [
                      AspectRatio(aspectRatio: 16 / 9, child: LocalPhoto(_image!)),
                      Positioned(
                        right: 10,
                        top: 10,
                        child: IconButton.filled(
                          tooltip: 'Remove photo',
                          style: IconButton.styleFrom(backgroundColor: G.abyss.withValues(alpha: 0.54)),
                          onPressed: () => setState(() => _image = null),
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('New post', style: T.label(c.muted)),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _title,
                        maxLength: 60,
                        onChanged: (_) => setState(() {}),
                        textCapitalization: TextCapitalization.sentences,
                        style: T.title(c.ink, size: 20),
                        decoration: bare('Title'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _body,
                        maxLength: 400,
                        minLines: 3,
                        maxLines: 8,
                        onChanged: (_) => setState(() {}),
                        textCapitalization: TextCapitalization.sentences,
                        style: T.body(c.ink, size: 15),
                        decoration: bare('What do members need to know?'),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _ToolChip(
                            icon: _image == null ? Icons.add_photo_alternate_outlined : Icons.photo_outlined,
                            label: _image == null ? 'Photo' : 'Change photo',
                            on: _image != null,
                            onTap: () async {
                              final path = await pickPhoto(context, 'posts');
                              if (path != null && mounted) setState(() => _image = path);
                            },
                          ),
                          _ToolChip(
                            icon: _pin ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                            label: _pin ? 'Pinned' : 'Pin to top',
                            on: _pin,
                            onTap: () => setState(() => _pin = !_pin),
                          ),
                          if (_body.text.length > 340)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text('${400 - _body.text.length} left', style: T.body(c.warm, size: 12)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Divider(color: c.line, height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  child: Row(
                    children: [
                      Icon(Icons.groups_outlined, size: 20, color: c.muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: target,
                            isExpanded: true,
                            borderRadius: BorderRadius.circular(R.l),
                            style: T.title(c.ink, size: 14),
                            items: [
                              for (final a in audiences)
                                DropdownMenuItem(
                                  value: a,
                                  child: Text('${audienceName(s, a)} · ${s.reachOf(a)}', maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                            ],
                            onChanged: (v) => setState(() => _to = v ?? _to),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        button: true,
                        label: 'Send to ${s.reachOf(target)} people',
                        excludeSemantics: true,
                        child: GestureDetector(
                          onTap: ready ? () => _send(s, target) : null,
                          child: AnimatedOpacity(
                            duration: M.quick,
                            opacity: ready ? 1 : 0.4,
                            child: Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(horizontal: 18),
                              decoration: BoxDecoration(gradient: limeGradient, borderRadius: BorderRadius.circular(R.full)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Fixed(child: Text('Send', style: T.title(onLime, size: 15))),
                                  const SizedBox(width: 6),
                                  const Icon(Icons.send_rounded, size: 18, color: onLime),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Head('Sent, ${sent.length}'),
              if (sent.isEmpty) Text('Nothing sent yet', style: T.body(c.muted)),
              for (final n in sent) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Sent(n, audienceName(s, n.audience))),
              const SizedBox(height: S.section),
            ],
          ),
        ),
      ],
    );
  }
}

class _ToolChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _ToolChip({required this.icon, required this.label, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      toggled: on,
      child: Material(
        color: on ? c.goodBg : c.control,
        elevation: !on && c.isLight ? 1.5 : 0,
        shadowColor: shade(0.4),
        borderRadius: BorderRadius.circular(R.full),
        child: InkWell(
          borderRadius: BorderRadius.circular(R.full),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: on ? c.good : c.ink),
                const SizedBox(width: 6),
                Text(label, style: T.title(on ? c.good : c.ink, size: 13)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Sent extends StatelessWidget {
  final Announcement n;
  final String to;
  const _Sent(this.n, this.to);
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final reach = n.to?.length ?? s.reachOf(n.audience);
    final read = n.readBy.where((id) => s.roster.any((p) => p.id == id && s.gets(n, p))).length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: sq(color: c.card, borderRadius: BorderRadius.circular(R.l), boxShadow: softShadow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (n.pinned) ...[Icon(Icons.push_pin_rounded, size: 16, color: c.good), const SizedBox(width: 6)],
                        Expanded(
                          child: Text(n.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 16)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.body(c.muted, size: 14)),
                  ],
                ),
              ),
              if (n.image != null) ...[
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () => openPhoto(context, n.image!),
                  child: ClipRSuperellipse(
                    borderRadius: BorderRadius.circular(R.m),
                    child: SizedBox(width: 64, height: 64, child: LocalPhoto(n.image!)),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Tag(to),
              const SizedBox(width: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(R.full),
                  child: LinearProgressIndicator(value: reach == 0 ? 0 : read / reach, minHeight: 6, color: c.good, backgroundColor: c.surface),
                ),
              ),
              const SizedBox(width: 10),
              Text('Read $read/$reach', style: T.title(c.ink, size: 12)),
            ],
          ),
        ],
      ),
    );
  }
}
