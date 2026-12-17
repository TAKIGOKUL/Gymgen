import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/deck.dart';
import '../../widgets/photo.dart';
import '../../services/share.dart';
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
        if (_view == _View.overview) ...[
          const SizedBox(height: 8),
          Deck(
            controller: _deck,
            onPage: (i) => setState(() => _page = i),
            children: [_collectedCard(s, soon), _plansCard(s)],
          ),
          const SizedBox(height: 12),
          Dots(count: 2, at: _page),
        ],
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

  /// Card 1: what came in this month, a paid / overdue / upcoming bar, and
  /// the last six months as columns. Hero2 + T.number + lime/coral tokens.
  Widget _collectedCard(AppState s, List<Person> soon) {
    final upcoming = soon.where((p) => s.dueIn(p) <= 7).fold(0, (a, p) => a + s.amountDue(p));
    final expected = s.collected + s.pending + upcoming;
    final months = [
      for (var i = 5; i >= 0; i--) DateTime(s.now.year, s.now.month - i),
    ];
    final totals = [
      for (final m in months)
        s.gymPayments.where((p) => p.at.year == m.year && p.at.month == m.month).fold(0, (a, p) => a + p.amount),
    ];
    final top = totals.fold(1, (a, b) => b > a ? b : a);
    Widget legend(Color color, String label, int amount) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text('$label ₹${money(amount)}', style: T.body(cream.withValues(alpha: 0.9), size: 13)),
      ],
    );
    return Hero2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Collected in ${monthNames[s.now.month - 1]}', style: T.title(cream, size: 15)),
          Fixed(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text('₹${money(s.collected)}', style: T.number(cream, size: 52)),
            ),
          ),
          Text('of ₹${money(expected)} expected', style: T.body(cream.withValues(alpha: 0.85), size: 14)),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(R.full),
            child: SizedBox(
              height: 10,
              child: Row(
                children: [
                  for (final (n, col) in [(s.collected, lime), (s.pending, coral), (upcoming, cream.withValues(alpha: 0.35))])
                    if (n > 0) Expanded(flex: n, child: Container(margin: const EdgeInsets.only(right: 2), color: col)),
                  if (expected == 0) Expanded(child: Container(color: cream.withValues(alpha: 0.2))),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 14, runSpacing: 6, children: [
            legend(lime, 'Paid', s.collected),
            legend(coral, 'Due', s.pending),
            legend(cream.withValues(alpha: 0.35), 'Next 7 days', upcoming),
          ]),
          const SizedBox(height: 16),
          SizedBox(
            height: 72,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, m) in months.indexed)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          AnimatedContainer(
                            duration: M.base,
                            height: 4 + 40 * totals[i] / top,
                            decoration: BoxDecoration(
                              color: i == 5 ? lime : cream.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(R.m),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(monthNames[m.month - 1].substring(0, 3), style: T.label(cream.withValues(alpha: 0.8))),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Card 2: how many members sit on each plan, cheapest plan first.
  Widget _plansCard(AppState s) {
    final members = s.members;
    final plans = s.gym.plans.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    return Hero2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Members per plan', style: T.title(cream, size: 15)),
          Fixed(child: Text('${members.length}', style: T.number(cream, size: 52))),
          Text('${members.where((p) => !s.overdue(p)).length} paid up', style: T.body(cream.withValues(alpha: 0.85), size: 14)),
          const SizedBox(height: 14),
          for (final (i, e) in plans.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            Row(
              children: [
                SizedBox(
                  width: 88,
                  child: Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(cream, size: 14)),
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(R.full),
                    child: LinearProgressIndicator(
                      value: members.isEmpty ? 0 : members.where((p) => p.plan == e.key).length / members.length,
                      minHeight: 8,
                      color: lime,
                      backgroundColor: cream.withValues(alpha: 0.2),
                    ),
                  ),
                ),
                SizedBox(
                  width: 36,
                  child: Text('${members.where((p) => p.plan == e.key).length}', textAlign: TextAlign.right, style: T.title(cream, size: 14)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _overview(BuildContext context, AppState s, List<Person> late, List<Person> soon, List<Payment> paid) {
    final c = context.c;
    return [
      Head('Overdue', action: late.isEmpty ? null : 'See all', onAction: () => setState(() => _view = _View.overdue)),
      if (late.isEmpty) Text('Everyone has paid', style: T.body(c.muted)),
      for (final p in late.take(4)) _due(context, s, p, '${-s.dueIn(p)} days late', c.bad),
      Head('Received', action: paid.isEmpty ? null : 'See all', onAction: () => setState(() => _view = _View.received)),
      if (paid.isEmpty) Text('No payments yet', style: T.body(c.muted)),
      for (final p in paid.take(4)) _paidLine(context, s, p),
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
            padding: const EdgeInsets.all(S.card),
            decoration: sq(color: c.card, borderRadius: BorderRadius.circular(R.xl), boxShadow: softShadow),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(gradient: limeGradient, shape: BoxShape.circle),
                  child: Text(s.gym.name.isEmpty ? 'G' : s.gym.name[0].toUpperCase(), style: T.title(onLime, size: 22)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.gym.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 18)),
                      const SizedBox(height: 2),
                      Text('Channel · ${s.reachOf('Everyone')} followers', style: T.body(c.muted, size: 13)),
                    ],
                  ),
                ),
                Icon(Icons.campaign_rounded, color: c.good),
              ],
            ),
          ),
        ),
        if (sent.any((n) => n.pinned))
          Padding(
            padding: const EdgeInsets.fromLTRB(S.gutter, S.gutter, S.gutter, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: sq(color: c.goodBg, borderRadius: BorderRadius.circular(R.m)),
              child: Row(
                children: [
                  Icon(Icons.push_pin_rounded, size: 16, color: c.good),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(sent.firstWhere((n) => n.pinned).title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 14)),
                  ),
                ],
              ),
            ),
          ),
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: sq(color: c.surface, borderRadius: BorderRadius.circular(R.full)),
                  child: Text('Sent, ${sent.length}', style: T.label(c.muted)),
                ),
              ),
              const SizedBox(height: 12),
              if (sent.isEmpty) Center(child: Text('Nothing sent yet. Your first post shows here.', style: T.body(c.muted))),
              for (final n in sent.reversed) Padding(padding: const EdgeInsets.only(bottom: 10), child: _Sent(n, audienceName(s, n.audience))),
            ],
          ),
        ),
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
        const SizedBox(height: S.section),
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
    final all = reach > 0 && read >= reach;
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.86),
        child: Container(
          decoration: sq(
            color: c.card,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(4),
              topRight: Radius.circular(R.l),
              bottomLeft: Radius.circular(R.l),
              bottomRight: Radius.circular(R.l),
            ),
            boxShadow: softShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (n.image != null)
                GestureDetector(
                  onTap: () => openPhoto(context, n.image!),
                  child: AspectRatio(aspectRatio: 16 / 9, child: LocalPhoto(n.image!)),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (n.pinned) ...[Icon(Icons.push_pin_rounded, size: 14, color: c.good), const SizedBox(width: 6)],
                        Flexible(child: Text(n.title, style: T.title(c.ink, size: 15))),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(n.body, style: T.body(c.ink, size: 14)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Tag(to),
                        const SizedBox(width: 8),
                        Icon(Icons.visibility_outlined, size: 14, color: c.muted),
                        const SizedBox(width: 4),
                        Text('Read $read/$reach', style: T.body(c.muted, size: 12)),
                        const SizedBox(width: 8),
                        Text(agoText(n.at, s.now), style: T.body(c.muted, size: 12)),
                        const SizedBox(width: 4),
                        Icon(Icons.done_all_rounded, size: 16, color: all ? c.good : c.muted),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
