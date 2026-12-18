import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'desk_dash.dart';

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
            if (late.isNotEmpty) (_View.overdue, 'Overdue ${late.length}'),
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
          Deck(controller: _deck, onPage: (i) => setState(() => _page = i), children: [_collectedCard(s, soon), _plansCard(s)]),
          const SizedBox(height: 12),
          Dots(count: 2, at: _page),
        ],
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: switch (_view) {
              _View.overview => [
                const SizedBox(height: S.gutter),
                const ActionTiles(),
                ..._overview(context, s, late, soon, paid),
              ],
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
    final months = [for (var i = 5; i >= 0; i--) DateTime(s.now.year, s.now.month - i)];
    final totals = [for (final m in months) s.gymPayments.where((p) => p.at.year == m.year && p.at.month == m.month).fold(0, (a, p) => a + p.amount)];
    final top = totals.fold(1, (a, b) => b > a ? b : a);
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
            children: [legend(lime, 'Paid', s.collected), legend(coral, 'Due', s.pending), legend(cream.withValues(alpha: 0.35), 'Next 7 days', upcoming)],
          ),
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
                            decoration: BoxDecoration(color: i == 5 ? lime : cream.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(R.m)),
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
      const Head('Renewals'),
      const RenewalsPipeline(),
      const SizedBox(height: S.gutter),
      const PayLinkCard(),
      if (late.isNotEmpty) Head('Overdue', action: 'See all', onAction: () => setState(() => _view = _View.overdue)),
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
  final _body = TextEditingController();
  String? _image;
  bool _railOpen = true;
  String _rail = 'Everyone';
  String _query = '';

  /// Make a real new circle: name, optional picture, and the people in it.
  void _newCircle(AppState s, void Function(String) pick) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.c.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.xxl))),
      builder: (ctx) => _CircleEditor(
        people: s.roster.where((p) => !p.isOwner).toList(),
        onSave: (name, ids, photo) {
          final key = s.createCircle(name, ids, photo: photo);
          if (key != null) pick(key);
        },
      ),
    );
  }

  /// Long press on a channel: change its picture or name, or delete a circle.
  void _editChannel(AppState s, String key) {
    final c = context.c;
    final custom = key.startsWith('c:');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.xxl))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(S.edge, S.edge, S.edge, S.gutter),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(audienceName(s, key), style: T.title(c.ink, size: 20)),
              const SizedBox(height: S.gutter),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.add_a_photo_outlined, color: c.ink),
                title: const Text('Change picture'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final path = await pickPhoto(context, 'channels');
                  if (path != null) s.setChannelPhoto(key, path);
                },
              ),
              if (s.gym.channelPhotos.containsKey(key))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.hide_image_outlined, color: c.ink),
                  title: const Text('Remove picture'),
                  onTap: () {
                    Navigator.pop(ctx);
                    s.setChannelPhoto(key, null);
                  },
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.edit_outlined, color: c.ink),
                title: const Text('Rename'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final name = await _askName(audienceName(s, key));
                  if (name != null) s.renameChannel(key, name);
                },
              ),
              if (custom)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.delete_outline_rounded, color: c.bad),
                  title: Text('Delete circle', style: TextStyle(color: c.bad)),
                  onTap: () {
                    Navigator.pop(ctx);
                    if (_rail == key) setState(() => _rail = 'Everyone');
                    s.deleteCircle(key);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String?> _askName(String current) {
    final ctl = TextEditingController(text: current);
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Rename'),
        content: TextField(controller: ctl, autofocus: true, maxLength: 30, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, ctl.text.trim().isEmpty ? null : ctl.text.trim()), child: const Text('Save')),
        ],
      ),
    ).whenComplete(ctl.dispose);
  }

  static String audienceName(AppState s, String a) => (s.gym.circleNames[a] ?? '').isNotEmpty
      ? s.gym.circleNames[a]!
      : a.startsWith('tr:')
      ? '${s.person(a.substring(3)).first}\u2019s clients'
      : s.trainers.any((t) => t.name == a)
      ? '${a.split(' ').first}\u2019s clients'
      : a;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _confirm(AppState s) async {
    final text = _body.text.trim();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Send post?'),
        content: Text('To ${audienceName(s, _rail)} \u00b7 ${s.reachOf(_rail)} people'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Send')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final first = text.split('\n').first.trim();
    final title = first.length > 60 ? '${first.substring(0, 57)}...' : first;
    s.broadcast(title, text, _rail, false, image: _image);
    _body.clear();
    FocusScope.of(context).unfocus();
    setState(() => _image = null);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final ready = _body.text.trim().isNotEmpty && !s.locked;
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
    final circles = ['Fee overdue', ...s.trainers.map((t) => 'tr:${t.id}'), ...s.gym.circleNames.keys.where((k) => k.startsWith('c:'))];
    final q = _query.trim().toLowerCase();
    final shown = sent
        .where((n) => _rail == 'Everyone' || n.audience == _rail)
        .where((n) => q.isEmpty || n.title.toLowerCase().contains(q) || n.body.toLowerCase().contains(q))
        .toList();
    void pick(String a) => setState(() => _rail = a);
    Widget item(String key, {IconData? icon}) => _RailItem(
      icon: icon,
      photo: s.gym.channelPhotos[key],
      letter: audienceName(s, key)[0].toUpperCase(),
      label: audienceName(s, key),
      on: _rail == key,
      onTap: () => pick(key),
      onLongPress: () => _editChannel(s, key),
    );
    // Keyboard up: sit right on it. Down: sit just above the bottom tabs.
    final keyboard = View.of(context).viewInsets.bottom > 0;
    // Keyboard down: end 8 above the floating tab bar, the same gap the rail
    // keeps below the collapse button. The bar is 12 margin + 6 padding
    // + a 59 tall item + 6 padding over the system inset (see shell.dart).
    final pb = MediaQuery.paddingOf(context).bottom;
    final bottom = keyboard ? 8.0 : pb + 83 + 8;
    return Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(S.gutter, MediaQuery.paddingOf(context).top + 8, S.edge, 8),
            child: Row(
              children: [
                // Same size and spot as the rail below it, so the two line up.
                SizedBox(
                  width: 56,
                  child: Center(
                    child: Material(
                      color: _railOpen ? c.goodBg : c.card,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => setState(() => _railOpen = !_railOpen),
                        child: Tooltip(
                          message: _railOpen ? 'Hide circles' : 'Show circles',
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: AnimatedRotation(
                              turns: _railOpen ? 0 : 0.5,
                              duration: M.base,
                              child: Icon(Icons.keyboard_double_arrow_left_rounded, color: _railOpen ? c.good : c.ink),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Broadcast', style: T.h1(c.ink, size: 26)),
                      Text(
                        '${s.gym.name} · ${s.reachOf('Everyone')} followers',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.body(c.muted, size: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: bottom),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Fixed-height column: opening or closing it never moves the feed's scroll.
                  AnimatedContainer(
                    duration: M.base,
                    curve: Curves.easeOutCubic,
                    width: _railOpen ? 56 : 0,
                    margin: EdgeInsets.only(left: _railOpen ? S.gutter : 0, right: S.gutter),
                    decoration: sq(color: c.card, borderRadius: BorderRadius.circular(R.xl), boxShadow: _railOpen ? softShadow : null),
                    clipBehavior: Clip.antiAlias,
                    child: OverflowBox(
                      alignment: Alignment.topLeft,
                      minWidth: 56,
                      maxWidth: 56,
                      child: ListView(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        children: [
                          _RailItem(icon: Icons.add_rounded, label: 'New circle', on: false, accent: true, onTap: () => _newCircle(s, pick)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            child: Divider(color: c.line, height: 1),
                          ),
                          item('Everyone', icon: Icons.all_inbox_rounded),
                          item('Trainers', icon: Icons.sports_rounded),
                          for (final a in circles) item(a, icon: a == 'Fee overdue' ? Icons.schedule_rounded : null),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: S.gutter),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            clipBehavior: Clip.antiAlias,
                            decoration: sq(color: chatPanel(context), borderRadius: BorderRadius.circular(R.xl)),
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                              children: [
                                Container(
                                  height: 44,
                                  padding: const EdgeInsets.symmetric(horizontal: 14),
                                  decoration: sq(color: c.surface, borderRadius: BorderRadius.circular(R.full)),
                                  child: Row(
                                    children: [
                                      Icon(Icons.search_rounded, size: 20, color: c.muted),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextField(
                                          onChanged: (v) => setState(() => _query = v),
                                          style: T.body(c.ink, size: 15),
                                          decoration: bare('Search posts'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (sent.any((n) => n.pinned))
                                  Padding(
                                    padding: const EdgeInsets.only(top: S.gutter),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      decoration: sq(color: c.goodBg, borderRadius: BorderRadius.circular(R.m)),
                                      child: Row(
                                        children: [
                                          Icon(Icons.push_pin_rounded, size: 16, color: c.good),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              sent.firstWhere((n) => n.pinned).title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: T.title(c.ink, size: 14),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: S.gutter),
                                Text('${_rail == 'Everyone' ? 'All broadcasts' : audienceName(s, _rail)} · ${shown.length}', style: T.label(c.muted)),
                                const SizedBox(height: 10),
                                if (shown.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: S.card),
                                    child: Text(q.isEmpty ? 'Nothing sent here yet. Your first post shows here.' : 'No posts match.', style: T.body(c.muted)),
                                  ),
                                for (final n in shown.reversed)
                                  Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Center(child: _Sent(n, audienceName(s, n.audience))),
                                ),
                              ],
                            ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_image != null)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Stack(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(R.l),
                                          child: SizedBox(width: 120, height: 90, child: LocalPhoto(_image!)),
                                        ),
                                        Positioned(
                                          right: 4,
                                          top: 4,
                                          child: GestureDetector(
                                            onTap: () => setState(() => _image = null),
                                            child: CircleAvatar(
                                              radius: 12,
                                              backgroundColor: G.abyss.withValues(alpha: 0.6),
                                              child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.fromLTRB(4, 4, 6, 6),
                                        decoration: BoxDecoration(
                                          color: c.card,
                                          borderRadius: BorderRadius.circular(R.xl),
                                          border: Border.all(color: c.outline),
                                        ),
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            IconButton(
                                              tooltip: 'Attach photo',
                                              visualDensity: VisualDensity.compact,
                                              onPressed: () async {
                                                final path = await pickPhoto(context, 'posts');
                                                if (path != null && mounted) setState(() => _image = path);
                                              },
                                              icon: Icon(Icons.add_circle_outline_rounded, color: c.muted, size: 24),
                                            ),
                                            Expanded(
                                              child: Padding(
                                                padding: const EdgeInsets.only(bottom: 10),
                                                child: TextField(
                                                  controller: _body,
                                                  maxLength: 400,
                                                  minLines: 1,
                                                  maxLines: 5,
                                                  onChanged: (_) => setState(() {}),
                                                  textCapitalization: TextCapitalization.sentences,
                                                  style: T.body(c.ink, size: 15),
                                                  decoration: bare('Message ${audienceName(s, _rail)}'),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Semantics(
                                              button: true,
                                              label: 'Send',
                                              excludeSemantics: true,
                                              child: GestureDetector(
                                                onTap: ready ? () => _confirm(s) : null,
                                                child: AnimatedOpacity(
                                                  duration: M.quick,
                                                  opacity: ready ? 1 : 0.35,
                                                  child: Container(
                                                    width: 32,
                                                    height: 32,
                                                    decoration: BoxDecoration(color: c.good, shape: BoxShape.circle),
                                                    child: const Icon(Icons.arrow_upward_rounded, size: 20, color: Colors.white),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  final IconData? icon;
  final String? letter, photo;
  final String label;
  final bool on, accent;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  const _RailItem({this.icon, this.letter, this.photo, required this.label, required this.on, required this.onTap, this.onLongPress, this.accent = false});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      selected: on,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: onLongPress == null ? label : '$label · hold to edit',
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(R.l),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
            child: Column(
              children: [
                AnimatedContainer(
                  duration: M.quick,
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    gradient: accent ? limeGradient : null,
                    color: accent ? null : (on ? c.goodBg : c.surface),
                    shape: BoxShape.circle,
                    border: Border.all(color: on ? c.good : Colors.transparent, width: 2),
                  ),
                  child: photo != null
                      ? SizedBox.expand(child: LocalPhoto(photo!))
                      : icon != null
                      ? Icon(icon, size: 20, color: accent ? onLime : (on ? c.good : c.ink))
                      : Text(letter ?? '?', style: T.title(on ? c.good : c.ink, size: 16)),
                ),
                const SizedBox(height: 3),
                Text(label, maxLines: 1, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: T.body(on ? c.ink : c.muted, size: 9)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// New circle: a name, an optional picture, and who is in it.
class _CircleEditor extends StatefulWidget {
  final List<Person> people;
  final void Function(String name, Set<String> ids, String? photo) onSave;
  const _CircleEditor({required this.people, required this.onSave});
  @override
  State<_CircleEditor> createState() => _CircleEditorState();
}

class _CircleEditorState extends State<_CircleEditor> {
  final _name = TextEditingController();
  final _ids = <String>{};
  String? _photo;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ok = _name.text.trim().isNotEmpty && _ids.isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(S.edge, S.edge, S.edge, S.gutter),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('New circle', style: T.title(c.ink, size: 20)),
                const SizedBox(height: S.gutter),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () async {
                        final p = await pickPhoto(context, 'channels');
                        if (p != null && mounted) setState(() => _photo = p);
                      },
                      child: Container(
                        width: 56,
                        height: 56,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
                        child: _photo == null ? Icon(Icons.add_a_photo_outlined, color: c.muted) : LocalPhoto(_photo!),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _name,
                        maxLength: 30,
                        autofocus: true,
                        textCapitalization: TextCapitalization.words,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(labelText: 'Circle name', hintText: 'Morning batch', counterText: ''),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: S.gutter),
                Text('Who is in it · ${_ids.length}', style: T.label(c.muted)),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final p in widget.people)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _ids.contains(p.id),
                          secondary: Avatar(p, size: 36),
                          title: Text(p.name),
                          subtitle: p.isTrainer ? const Text('Trainer') : null,
                          onChanged: (v) => setState(() => v == true ? _ids.add(p.id) : _ids.remove(p.id)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: S.gutter),
                AppButton(
                  'Create circle',
                  kind: ok ? Btn.dark : Btn.outline,
                  expand: true,
                  onTap: ok
                      ? () {
                          Navigator.pop(context);
                          widget.onSave(_name.text, _ids, _photo);
                        }
                      : null,
                ),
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
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 560),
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
              if (n.image != null) FeedPhoto(n.image!, title: n.title),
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
