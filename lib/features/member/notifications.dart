import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import '../../widgets/circle_add_icon.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/deck.dart';
import '../../widgets/photo.dart';
import '../owner/care.dart';

/// Gym announcements and friend requests.
/// Swipe right to mark as read, left to archive.
class NewsPage extends StatefulWidget {
  const NewsPage({super.key});
  @override
  State<NewsPage> createState() => _NewsPageState();
}

class _NewsPageState extends State<NewsPage> {
  bool _showArchived = false;
  int _filter = 0; // 0: All, 1: Invites, 2: Activity

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final inbox = s.inbox, asks = s.askedMe, circleInvites = s.myCircleInvites, old = s.archived;
    if (s.role == Role.owner) return const _OwnerNews();
    final inviteCount = asks.length + circleInvites.length;
    final showInvites = _filter != 2;
    final showActivity = _filter != 1;
    return SubPage(
      title: 'Notifications',
      children: [
        const SizedBox(height: 4),
        Row(
          children: [
            Choice('All', on: _filter == 0, onTap: () => setState(() => _filter = 0)),
            const SizedBox(width: 8),
            Choice(inviteCount > 0 ? 'Invites ($inviteCount)' : 'Invites', on: _filter == 1, onTap: () => setState(() => _filter = 1)),
            const SizedBox(width: 8),
            Choice('Activity', on: _filter == 2, onTap: () => setState(() => _filter = 2)),
            const Spacer(),
            if (showActivity && inbox.any((n) => !n.readBy.contains(s.meId)))
              TextButton(
                onPressed: s.readNews,
                child: Text('Read all', style: T.title(c.good, size: 13)),
              ),
          ],
        ),
        if (showInvites) ...[
          for (final cr in circleInvites)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Panel(
              child: Row(
                children: [
                  const CircleAddTile(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(cr.name, style: T.title(c.ink)),
                        Text('Invited you to a gym circle · ${cr.members.length} members', style: T.body(c.muted, size: 13)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Decline ${cr.name}',
                    onPressed: () => s.answerCircleInvite(cr, false),
                    icon: Icon(Icons.close_rounded, color: c.muted),
                  ),
                  IconButton.filled(
                    tooltip: 'Accept ${cr.name}',
                    style: IconButton.styleFrom(backgroundColor: accentFill),
                    onPressed: () => s.answerCircleInvite(cr, true),
                    icon: const Icon(Icons.check_rounded, color: cream),
                  ),
                ],
              ),
            ),
          ),
        for (final p in asks)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Panel(
              child: Row(
                children: [
                  Avatar(p, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name, style: T.title(c.ink)),
                        Text('Wants to be gym friends', style: T.body(c.muted, size: 13)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Decline ${p.first}',
                    onPressed: () => s.answerFriend(p, false),
                    icon: Icon(Icons.close_rounded, color: c.muted),
                  ),
                  IconButton.filled(
                    tooltip: 'Accept ${p.first}',
                    style: IconButton.styleFrom(backgroundColor: accentFill),
                    onPressed: () => s.answerFriend(p, true),
                    icon: const Icon(Icons.check_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_filter == 1 && inviteCount == 0) const Empty('No pending invites', 'Buddy and gym circle invites appear here.'),
        if (_filter == 2 && inbox.isEmpty) const Empty('No activity yet', 'Announcements from your gym appear here.'),
        if (_filter == 0 && inbox.isEmpty && asks.isEmpty && circleInvites.isEmpty)
          const Empty('All caught up', 'Announcements from your gym appear here.'),
        if (showActivity) ...[
          for (final n in inbox) Padding(padding: const EdgeInsets.only(top: 12), child: _Swipe(n)),
          if (old.isNotEmpty) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => setState(() => _showArchived = !_showArchived),
              icon: Icon(_showArchived ? Icons.expand_less_rounded : Icons.inventory_2_outlined, color: c.muted),
              label: Text(_showArchived ? 'Hide archived' : 'Archived, ${old.length}', style: T.title(c.muted, size: 13)),
            ),
            if (_showArchived)
              for (final n in old)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Opacity(
                    opacity: 0.7,
                    child: _Card(
                      n,
                      trail: IconButton(
                        tooltip: 'Move back',
                        onPressed: () => s.archive(n, false),
                        icon: Icon(Icons.unarchive_outlined, color: c.muted),
                      ),
                    ),
                  ),
                ),
          ],
        ],
      ],
    );
  }
}

class _Swipe extends StatelessWidget {
  final Announcement n;
  const _Swipe(this.n);
  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final read = n.readBy.contains(s.meId);
    Widget back(Color bg, IconData icon, String text, Alignment at) => Container(
      alignment: at,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      decoration: sq(color: bg, borderRadius: BorderRadius.circular(R.xl)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 8),
          Text(text, style: T.title(Colors.white)),
        ],
      ),
    );
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: read ? 'Mark as unread' : 'Mark as read'): () => s.markRead(n, !read),
        const CustomSemanticsAction(label: 'Archive'): () => s.archive(n),
      },
      child: Dismissible(
        key: ValueKey('n${n.id}'),
        background: back(accentFill, read ? Icons.mark_email_unread_outlined : Icons.done_all_rounded, read ? 'Unread' : 'Read', Alignment.centerLeft),
        secondaryBackground: back(context.c.muted, Icons.archive_outlined, 'Archive', Alignment.centerRight),
        confirmDismiss: (dir) async {
          if (dir == DismissDirection.startToEnd) {
            s.markRead(n, !read);
            s.say(read ? 'Marked unread' : 'Marked read', action: 'Undo', onAction: () => s.markRead(n, read));
            return false;
          }
          return true;
        },
        onDismissed: (_) {
          s.archive(n);
          s.say('Archived', action: 'Undo', onAction: () => s.archive(n, false));
        },
        child: _Card(n, unread: !read),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Announcement n;
  final bool unread;
  final Widget? trail;
  const _Card(this.n, {this.unread = false, this.trail});
  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    if (n.image != null) return _PhotoPost(n, unread: unread, trail: trail);
    return Panel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: sq(color: unread ? c.goodBg : c.surface, borderRadius: BorderRadius.circular(R.m)),
            child: Icon(n.pinned ? Icons.push_pin_rounded : Icons.campaign_outlined, size: 20, color: unread ? c.good : c.muted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(n.title, style: T.title(c.ink, size: 16).copyWith(fontWeight: unread ? FontWeight.w800 : FontWeight.w600)),
                    ),
                    if (unread)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: c.good, shape: BoxShape.circle),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(n.body, style: T.body(unread ? c.ink : c.muted)),
                const SizedBox(height: 6),
                Text('${s.gym.name} · ${agoText(n.at, s.now)}', style: T.body(c.muted, size: 12)),
              ],
            ),
          ),
          ?trail,
        ],
      ),
    );
  }
}

/// A post with a photo, laid out like Instagram: who posted it, the whole
/// photo edge to edge, then the caption under it.
class _PhotoPost extends StatelessWidget {
  final Announcement n;
  final bool unread;
  final Widget? trail;
  const _PhotoPost(this.n, {this.unread = false, this.trail});
  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    return Panel(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(R.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(color: unread ? c.goodBg : c.surface, shape: BoxShape.circle),
                    child: Icon(n.pinned ? Icons.push_pin_rounded : Icons.fitness_center_rounded, size: 17, color: unread ? c.good : c.muted),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.gym.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 14)),
                        Text(n.pinned ? 'Pinned · ${agoText(n.at, s.now)}' : agoText(n.at, s.now), style: T.body(c.muted, size: 12)),
                      ],
                    ),
                  ),
                  if (unread) Container(width: 8, height: 8, margin: const EdgeInsets.only(right: 6), decoration: BoxDecoration(color: c.good, shape: BoxShape.circle)),
                  ?trail,
                ],
              ),
            ),
            FeedPhoto(n.image!, title: n.title),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${n.title}  ', style: T.title(c.ink, size: 14).copyWith(fontWeight: unread ? FontWeight.w800 : FontWeight.w700)),
                    TextSpan(text: n.body, style: T.body(c.ink, size: 14)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small helper so other screens can show the bell the same way.
Widget bell(BuildContext context) {
  final s = context.watch<AppState>();
  return BellButton(count: s.unread, onTap: () => push(context, const NewsPage()));
}

/// The owner's bell: people waiting to join, then what the gym has sent.
class _OwnerNews extends StatelessWidget {
  const _OwnerNews();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final asks = s.requests;
    return SubPage(
      title: 'Notifications',
      children: [
        if (asks.isEmpty && s.gymRefunds.isEmpty && s.gymNews.isEmpty && s.gymClaims.isEmpty && s.openReports.isEmpty)
          const Empty('All caught up', 'Join requests, payments to confirm and reports appear here.'),
        const ClaimsPanel(),
        const ReportsPanel(),
        for (final r in s.gymRefunds)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Panel(
              child: Row(
                children: [
                  Icon(Icons.currency_rupee_rounded, color: c.bad),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Refund due \u00b7 \u20b9${r.amount}', style: T.title(c.ink, size: 16)),
                        Text(r.ref, style: T.body(c.muted, size: 13)),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => s.markRefunded(r),
                    child: Text('Returned', style: T.title(c.good, size: 14)),
                  ),
                ],
              ),
            ),
          ),
        for (final p in asks)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Panel(
              child: Row(
                children: [
                  Avatar(p, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name, style: T.title(c.ink, size: 16)),
                        if (p.isTrainer)
                          Text('⚠ Joining as a TRAINER, no fee paid. Reject if not your staff.', style: T.title(c.bad, size: 13))
                        else
                          Text('Wants to join \u00b7 ${p.plan}', style: T.body(c.muted, size: 13)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Decline ${p.first}',
                    onPressed: () => s.approve(p, false),
                    icon: Icon(Icons.close_rounded, color: c.muted),
                  ),
                  IconButton.filled(
                    tooltip: 'Accept ${p.first}',
                    style: IconButton.styleFrom(backgroundColor: accentFill),
                    onPressed: () => s.approve(p, true),
                    icon: const Icon(Icons.check_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        for (final a in s.gymNews) Padding(padding: const EdgeInsets.only(top: 12), child: _Card(a)),
      ],
    );
  }
}
