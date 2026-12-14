import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../logic/insights.dart';
import '../../logic/streak.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../member/instants.dart';
import 'care.dart';
import '../member/notifications.dart';
import 'more.dart';

class DeskTab extends StatefulWidget {
  const DeskTab({super.key});
  @override
  State<DeskTab> createState() => _DeskTabState();
}

class _DeskTabState extends State<DeskTab> {
  /// Owner can tuck instants away; no header button to bring them back (they return next launch).
  bool _stories = true;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final overdue = s.members.where(s.overdue).length;
    final asks = s.requests;
    return TabPage(
      title: s.gym.name,
      onTitle: s.gyms.length > 1 ? () => _switchGym(context) : null,
      actions: [
        RoundIcon(Icons.qr_code_2_rounded, tip: 'Front desk code', onTap: () => push(context, const DeskCodePage())),
        const SizedBox(width: 8),
        bell(context),
      ],
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _stories
              ? Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 8),
                  child: StoryRow(onHide: () => setState(() => _stories = false)),
                )
              : const SizedBox(width: double.infinity, height: 6),
        ),
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 14),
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
                          sub: p.isTrainer ? '⚠ As TRAINER, no fee. Reject if not staff' : p.plan,
                          last: i == asks.length - 1,
                          trail: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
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
              const Head('Keep them coming'),
              const AtRiskLine(),
              Head('Money this month', action: 'Details', onAction: () => s.go(2)),
              Panel(
                onTap: () => s.go(2),
                child: Row(
                  children: [
                    Expanded(child: _money(context, 'Collected', s.collected, c.good)),
                    Expanded(child: _money(context, 'Overdue, $overdue ${overdue == 1 ? 'person' : 'people'}', s.pending, s.pending == 0 ? c.good : c.bad)),
                  ],
                ),
              ),
              const SizedBox(height: S.section),
            ],
          ),
        ),
      ],
    );
  }

  static void _switchGym(BuildContext context) {
    final s = context.read<AppState>();
    sheet(
      context,
      'Your gyms',
      (ctx) => Column(
        children: [
          for (final g in s.gyms)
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
        ],
      ),
    );
  }

  Widget _money(BuildContext context, String label, int n, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('₹${money(n)}', style: T.h1(color, size: 26)),
      const SizedBox(height: 2),
      Text(label, style: T.body(context.c.muted, size: 13)),
    ],
  );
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
    final inNow = s.roster.where(s.inNow).toList();
    final came = s.visitorsOn(day);
    final rush = s.rush;
    final faces = today ? inNow : came;
    Widget arrow(IconData icon, String tip, bool on, int to) => IconButton(
      tooltip: tip,
      onPressed: on ? () => setState(() => _back = to) : null,
      icon: Icon(icon, color: on ? cream : cream.withValues(alpha: 0.25)),
    );
    return Hero2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: today ? null : () => setState(() => _back = 0),
                  child: Text(
                    today
                        ? 'Today'
                        : _back == 1
                        ? 'Yesterday'
                        : dateText(day),
                    style: T.title(cream, size: 15),
                  ),
                ),
              ),
              arrow(Icons.chevron_left_rounded, 'Day before', _back < _limit, _back + 1),
              arrow(Icons.chevron_right_rounded, 'Day after', !today, _back - 1),
            ],
          ),
          Fixed(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${today ? inNow.length : came.length}', style: T.number(cream, size: 72)),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Text(
                    today
                        ? 'in the\ngym now'
                        : came.length == 1
                        ? 'check-in'
                        : 'check-ins',
                    style: T.h2(cream, size: 20),
                  ),
                ),
              ],
            ),
          ),
          if (today) ...[
            Text(
              '${came.length} ${came.length == 1 ? 'check-in' : 'check-ins'} today${_compare(came.length, rush)}',
              style: T.body(cream.withValues(alpha: 0.85), size: 15),
            ),
            const SizedBox(height: 14),
            RushChart(rush, s.now.hour),
            const SizedBox(height: 8),
            Text(
              rush.peak == null ? 'Busy hours show after a few weeks' : 'Usually busiest ${hourText(rush.peak!)} to ${hourText(rush.peak! + 1)}',
              style: T.body(cream.withValues(alpha: 0.85), size: 13),
            ),
          ],
          if (faces.isNotEmpty) ...[
            const SizedBox(height: 14),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                buzz();
                today ? context.read<AppState>().openPresent() : context.read<AppState>().go(1);
              },
              child: SizedBox(
                height: 36,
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
              ),
            ),
          ] else if (!today) ...[
            const SizedBox(height: 6),
            Text(s.offDaysOf(s.gymId).contains(day.weekday) ? 'Closed this day' : 'Nobody checked in', style: T.body(cream.withValues(alpha: 0.85))),
          ],
        ],
      ),
    );
  }

  /// Compares with the same time on the last four of this weekday.
  static String _compare(int today, Rush r) {
    if (r.peak == null) return '';
    final d = today - r.usualByNow.round();
    return d == 0 ? ', as usual' : ', ${d.abs()} ${d > 0 ? 'more' : 'fewer'} than usual';
  }
}
