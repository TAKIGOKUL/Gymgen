import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../logic/insights.dart';
import '../../logic/streak.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/notify_banner.dart';
import '../auth/gym_setup.dart';
import '../../widgets/common.dart';
import '../../widgets/photo.dart';
import '../member/instants.dart';
import '../member/people.dart';
import 'care.dart';
import '../member/notifications.dart';
import 'more.dart';

class DeskTab extends StatefulWidget {
  const DeskTab({super.key});
  @override
  State<DeskTab> createState() => _DeskTabState();
}

class _DeskTabState extends State<DeskTab> with StoryShelfMixin {
  /// Instants show by default for the owner; swiping up or tapping Hide tucks them into the header.
  @override
  bool get storiesStartOpen => false;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final overdue = s.members.where(s.overdue).length;
    final asks = s.requests;
    return NotificationListener<ScrollNotification>(
      onNotification: onStoryScroll,
      child: TabPage(
        controller: storyList,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        over: s.gym.name,
        title: 'Hi',
        script: s.me.first,
        onTitle: () => _switchGym(context),
        actions: [
          if (!stories) StoryStack(onTap: showStories),
          RoundIcon(Icons.qr_code_2_rounded, tip: 'Front desk code', onTap: () => push(context, const DeskCodePage())),
          const SizedBox(width: 8),
          bell(context),
        ],
        children: [
          PullHint(pull: pull, stories: stories, armed: pull >= (stories ? StoryShelfMixin.openAt : StoryShelfMixin.revealAt)),
          buildStoryShelf(topPad: 4, bottomPad: 8, collapsedHeight: 4),
          Padding(
            padding: pad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!s.gym.verified) ...[
                  Panel(
                    color: c.warmBg,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text('Verification pending', style: T.title(c.ink, size: 16))),
                            Tag('Pending verification', bg: c.card, fg: c.warm),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Plans, schedules & invite QRs work now. Upload ownership proof to unlock public gym discovery & live member payments.',
                          style: T.body(c.muted, size: 13),
                        ),
                        const SizedBox(height: 10),
                        AppButton(
                          'Upload proof',
                          small: true,
                          kind: Btn.dark,
                          icon: Icons.verified_user_outlined,
                          onTap: () => _verifySheet(context, s),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                // Three squarish tiles grouped on one tray, each 75% of a third.
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: sq(color: c.card, borderRadius: BorderRadius.circular(R.xl), border: Border.all(color: c.line)),
                  child: Row(
                  children: [
                    for (final (i, t) in [
                      _stat(context, Icons.people_alt_rounded, '${s.members.length}', 'Members', c.ink, () => s.go(1)),
                      _stat(context, Icons.currency_rupee_rounded, '$overdue', 'Overdue', overdue == 0 ? c.good : c.bad, () => s.go(2)),
                      _stat(context, Icons.campaign_rounded, '${asks.length}', 'Want to join', asks.isEmpty ? c.muted : c.warm, null),
                    ].indexed)
                      Expanded(
                        child: Align(
                          alignment: [Alignment.centerLeft, Alignment.center, Alignment.centerRight][i],
                          child: FractionallySizedBox(widthFactor: 0.75, child: t),
                        ),
                      ),
                  ],
                ),
                ),
                const SizedBox(height: S.gutter),
                const NotifyBanner(),
                if (!s.gym.verified) ...[
                  Panel(
                    onTap: () => push(context, const _VerifyPage()),
                    child: Row(
                      children: [
                        const IconTile(Icons.verified_user_outlined),
                        const SizedBox(width: 12),
                        Expanded(child: Text('Verify your gym', style: T.title(context.c.ink))),
                        Tag('Pending', bg: context.c.warmBg, fg: context.c.warm),
                        Icon(Icons.chevron_right_rounded, color: context.c.muted),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                const AttendanceCard(),
                if (asks.isNotEmpty) ...[
                  Head('Wants to join, ${asks.length}'),
                  Panel(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    child: Column(
                      children: [
                        for (final (i, p) in asks.indexed)
                          Line(
                            lead: Avatar(p, size: 40),
                            title: p.name,
                            sub: p.isTrainer
                                ? '⚠ As TRAINER, no fee. Reject if not staff'
                                : [p.plan, if (s.entryFeeOf(p)?.ref.isNotEmpty ?? false) 'UTR ${s.entryFeeOf(p)!.ref}'].join(' · '),
                            last: i == asks.length - 1,
                            trail: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (s.entryFeeOf(p)?.shot case final shot?)
                                  IconButton(
                                    tooltip: 'Payment screenshot',
                                    onPressed: () => openPhoto(context, shot, title: '${p.name} · entry fee'),
                                    icon: Icon(Icons.receipt_long_rounded, color: c.good),
                                  ),
                                IconButton(
                                  tooltip: 'Decline ${p.name}',
                                  onPressed: () => s.approve(p, false),
                                  icon: Icon(Icons.close_rounded, color: c.muted),
                                ),
                                AppButton('Accept', small: true, onTap: () => s.approve(p, true)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const ClaimsPanel(),
                const ReferralsPanel(),
                const ReportsPanel(),
                const GymCirclesSection(),
                const SizedBox(height: S.section),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _verifySheet(BuildContext context, AppState s) {
    var kind = '';
    var path = '';
    sheet(
      context,
      'Verify gym ownership',
      (ctx) => StatefulBuilder(
        builder: (ctx, set) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ProofUploadCard(
              proofKind: kind,
              proofPath: path,
              onKindChanged: (k) => set(() => kind = k),
              onPathChanged: (p) => set(() => path = p),
            ),
            const SizedBox(height: 16),
            AppButton(
              'Submit proof',
              expand: true,
              onTap: path.isEmpty
                  ? null
                  : () {
                      s.submitVerification(kind, path);
                      Navigator.pop(ctx);
                    },
            ),
          ],
        ),
      ),
    );
  }

  static void _switchGym(BuildContext context) {
    final s = context.read<AppState>();
    sheet(
      context,
      'Your gyms',
      (ctx) => Column(
        children: [
          for (final g in s.myGyms)
            Line(
              lead: IconTile(Icons.fitness_center_rounded),
              title: g.name,
              sub: [g.area, if (s.waitingIn(g.id) > 0) '${s.waitingIn(g.id)} waiting'].where((t) => t.isNotEmpty).join(' · '),
              trail: g.id == s.gymId ? Icon(Icons.check_rounded, color: ctx.c.good) : null,
              onTap: () {
                Navigator.pop(ctx);
                if (g.id != s.gymId) s.switchGym(g.id);
              },
            ),
          Line(
            lead: const IconTile(Icons.add_business_outlined),
            title: 'Add another gym',
            last: true,
            onTap: () {
              Navigator.pop(ctx);
              push(context, const GymSetupScreen());
            },
          ),
        ],
      ),
    );
  }

  Widget _stat(BuildContext context, IconData icon, String n, String label, Color color, VoidCallback? onTap) {
    final c = context.c;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.l), side: BorderSide(color: c.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18, color: c.accent),
                  const SizedBox(width: 6),
                  Flexible(child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(c.ink, size: 18))),
                ],
              ),
              const SizedBox(height: 2),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(c.ink, size: 11)),
            ],
          ),
        ),
      ),
    );
  }
}

class RushChart extends StatelessWidget {
  final Rush rush;
  final int hour;
  const RushChart(this.rush, this.hour, {super.key});
  @override
  Widget build(BuildContext context) {
    final top = rush.hours.fold(0.0, (a, b) => a > b ? a : b);
    return Semantics(
      label: rush.peak == null ? 'No busy hours yet' : 'Busy hours, highest at ${hourText(rush.peak!)}',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: 52,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, n) in rush.hours.indexed)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      height: top == 0 ? 4 : 4 + 48 * n / top,
                      decoration: BoxDecoration(color: i + Rush.from == hour ? lime : cream.withValues(alpha: 0.32), borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Fixed(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final h in [5, 11, 17, 22]) Text(hourText(h), style: T.label(cream.withValues(alpha: 0.75))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// People in the gym now, and check-ins for any of the last 30 days.
class AttendanceCard extends StatefulWidget {
  const AttendanceCard({super.key});
  @override
  State<AttendanceCard> createState() => _AttendanceCardState();
}

class _AttendanceCardState extends State<AttendanceCard> {
  int _back = 0; // days before today
  static const _limit = 30;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final day = addDays(s.today, -_back);
    final today = _back == 0;
    final closed = s.offDaysOf(s.gymId).contains(day.weekday);
    final inNow = s.roster.where(s.inNow).toList();
    final came = s.visitorsOn(day);
    final allVisits = s.roster.expand((p) => p.visits);
    final weekdayRush = today ? s.rush : rushFor(allVisits, DateTime(day.year, day.month, day.day, 23, 59));
    final chartRush = today ? weekdayRush : _dayRush(allVisits, day, weekdayRush);
    final highlightHour = today ? s.now.hour : (chartRush.peak ?? -1);
    final faces = today ? inNow : came;

    Widget arrow(IconData icon, String tip, bool on, int to) => IconButton(
      tooltip: tip,
      onPressed: on ? () => setState(() => _back = to) : null,
      style: IconButton.styleFrom(
        minimumSize: const Size(40, 40),
        padding: const EdgeInsets.all(6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(icon, size: 22, color: on ? cream : cream.withValues(alpha: 0.25)),
    );

    final summaryLine = today
        ? '${came.length} ${came.length == 1 ? 'check-in' : 'check-ins'} today${_compare(came.length, weekdayRush)}'
        : closed
        ? 'Closed this day · ${came.length} ${came.length == 1 ? 'check-in' : 'check-ins'}'
        : '${came.length} ${came.length == 1 ? 'check-in' : 'check-ins'}${_compare(came.length, weekdayRush)}';

    final rushLabel = today
        ? (weekdayRush.peak == null ? 'Busy hours show after a few weeks' : 'Usually busiest ${hourText(weekdayRush.peak!)} to ${hourText(weekdayRush.peak! + 1)}')
        : came.isNotEmpty && chartRush.peak != null
        ? 'Busiest ${hourText(chartRush.peak!)} to ${hourText(chartRush.peak! + 1)}'
        : weekdayRush.peak != null
        ? 'Usually busiest ${hourText(weekdayRush.peak!)} to ${hourText(weekdayRush.peak! + 1)}'
        : 'Busy hours show after a few weeks';

    return Hero2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: today ? null : () => setState(() => _back = 0),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        today
                            ? 'Today'
                            : _back == 1
                            ? 'Yesterday'
                            : dateText(day),
                        style: T.title(cream, size: 15),
                      ),
                      if (!today) ...[
                        const SizedBox(width: 8),
                        Text('Tap for today', style: T.label(cream.withValues(alpha: 0.65), size: 11)),
                      ],
                    ],
                  ),
                ),
              ),
              arrow(Icons.chevron_left_rounded, 'Day before', _back < _limit, _back + 1),
              const SizedBox(width: 2),
              arrow(Icons.chevron_right_rounded, 'Day after', !today, _back - 1),
            ],
          ),
          const SizedBox(height: 2),
          Fixed(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${today ? inNow.length : came.length}', style: T.number(cream, size: 68)),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(
                    today
                        ? 'in the\ngym now'
                        : '${came.length == 1 ? 'check-in' : 'check-ins'}\n${_back == 1 ? 'yesterday' : 'that day'}',
                    style: T.h2(cream, size: 19),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(summaryLine, style: T.body(cream.withValues(alpha: 0.85), size: 14)),
          const SizedBox(height: 10),
          RushChart(chartRush, highlightHour),
          const SizedBox(height: 6),
          Text(rushLabel, style: T.body(cream.withValues(alpha: 0.85), size: 13)),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: faces.isNotEmpty
                ? GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      buzz();
                      today ? context.read<AppState>().openPresent() : context.read<AppState>().go(1);
                    },
                    child: Stack(
                      children: [
                        for (final (i, p) in faces.take(8).indexed) Positioned(left: i * 26.0, child: Avatar(p, size: 36)),
                        if (faces.length > 8)
                          Positioned(
                            left: 8 * 26.0 + 6,
                            top: 9,
                            child: Text('+${faces.length - 8}', style: T.title(cream, size: 14)),
                          ),
                      ],
                    ),
                  )
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      today
                          ? 'Nobody in the gym right now'
                          : closed
                          ? 'Closed this day'
                          : 'Nobody checked in',
                      style: T.body(cream.withValues(alpha: 0.72), size: 13),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// Hourly distribution for a past [day], falling back to [fallback] if nobody checked in.
  static Rush _dayRush(Iterable<DateTime> visits, DateTime day, Rush fallback) {
    final onDay = visits.where((v) => dayOf(v) == day).toList();
    if (onDay.isEmpty) return fallback;
    final hours = [for (var h = Rush.from; h <= Rush.to; h++) onDay.where((v) => v.hour == h).length.toDouble()];
    final top = hours.reduce((a, b) => a > b ? a : b);
    return Rush(hours, top == 0 ? null : Rush.from + hours.indexOf(top), fallback.usualByNow);
  }

  /// Compares with the same time on the last four of this weekday.
  static String _compare(int count, Rush r) {
    if (r.peak == null) return '';
    final d = count - r.usualByNow.round();
    return d == 0 ? ', as usual' : ', ${d.abs()} ${d > 0 ? 'more' : 'fewer'} than usual';
  }
}

class _VerifyPage extends StatefulWidget {
  const _VerifyPage();
  @override
  State<_VerifyPage> createState() => _VerifyPageState();
}

class _VerifyPageState extends State<_VerifyPage> {
  String kind = '';
  String path = '';

  @override
  Widget build(BuildContext context) => SubPage(
    title: 'Verify ownership',
    footer: AppButton(
      'Submit',
      kind: Btn.dark,
      expand: true,
      onTap: path.isEmpty
          ? null
          : () {
              context.read<AppState>().submitVerification(kind, path);
              Navigator.pop(context);
            },
    ),
    children: [
      const SizedBox(height: 8),
      ProofUploadCard(
        proofKind: kind,
        proofPath: path,
        onKindChanged: (k) => setState(() => kind = k),
        onPathChanged: (p) => setState(() => path = p),
      ),
    ],
  );
}
