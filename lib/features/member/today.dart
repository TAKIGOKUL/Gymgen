import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'checkin.dart';
import 'train.dart';
import 'instants.dart';
import 'notifications.dart';
import 'people.dart';

/// Next workout in a simple rotation, based on what was trained longest ago.
Workout suggested(AppState s) {
  if (s.me.visits.length < 6) return workouts.first;
  int age(String m) => s.muscleAge(s.meId!, m) ?? 99;
  final options = [('push', age('Chest')), ('pull', age('Back')), ('legs', age('Legs'))]..sort((a, b) => b.$2 - a.$2);
  return workouts.firstWhere((w) => w.id == options.first.$1);
}

/// Says why this workout was picked, so the choice can be trusted.
String? reason(AppState s, Workout w) {
  final muscle = const {'push': 'Chest', 'pull': 'Back', 'legs': 'Legs'}[w.id];
  if (muscle == null) return null;
  final age = s.muscleAge(s.meId!, muscle);
  final verb = muscle == 'Legs' ? 'have' : 'has';
  return age == null
      ? 'You have not logged ${muscle.toLowerCase()} yet.'
      : 'Picked because your ${muscle.toLowerCase()} $verb rested $age ${age == 1 ? 'day' : 'days'}.';
}

class TodayTab extends StatefulWidget {
  const TodayTab({super.key});
  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  bool _stories = false, _snap = false;
  final _list = ScrollController();
  final _row = GlobalKey();

  // Pull down at the top, past a threshold, to show instants. With them
  // showing, pull again to open your own first. The list stretches like a
  // rubber band while pulling and springs back if you let go early.
  static const revealAt = 72.0, openAt = 104.0;
  double _pull = 0, _maxPull = 0;
  bool _dragging = false, _armed = false;

  void _release() {
    final went = _maxPull;
    _dragging = false;
    _maxPull = 0;
    _armed = false;
    if (!_stories && went >= revealAt) {
      setState(() => _stories = true);
    } else if (_stories && went >= openAt) {
      final s = context.read<AppState>();
      final groups = s.instantGroups;
      if (groups.isNotEmpty) {
        openInstants(context, groups.first.first.personId);
      } else if (s.canPostInstant) {
        postInstantFlow(context);
      }
    }
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification && n.dragDetails != null) _dragging = true;
    if (n is ScrollUpdateNotification || n is OverscrollNotification) {
      final pull = n.metrics.pixels < 0 ? -n.metrics.pixels : 0.0;
      final held = n is ScrollUpdateNotification ? n.dragDetails != null : (n as OverscrollNotification).dragDetails != null;
      if (_dragging && !held) _release();
      if (_dragging) {
        _maxPull = pull > _maxPull ? pull : _maxPull;
        final at = _stories ? openAt : revealAt;
        if (!_armed && pull >= at) {
          _armed = true;
          HapticFeedback.mediumImpact();
        } else if (_armed && pull < at) {
          _armed = false;
          HapticFeedback.selectionClick();
        }
      }
      if (pull != _pull) setState(() => _pull = pull);
    }
    if (n is ScrollEndNotification && _dragging) _release();
    if (_stories && n is ScrollUpdateNotification && n.dragDetails != null && (n.scrollDelta ?? 0) > 0 && n.metrics.pixels > 0) {
      // Once the stories have scrolled out of sight, tuck them away and
      // shift the list by the same amount so nothing on screen moves.
      final h = _row.currentContext?.size?.height ?? 0;
      if (h > 0 && n.metrics.pixels > h) {
        HapticFeedback.lightImpact();
        setState(() {
          _stories = false;
          _snap = true;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_list.hasClients) _list.jumpTo((_list.offset - (h - 14)).clamp(0, _list.position.maxScrollExtent));
          if (mounted) setState(() => _snap = false);
        });
      }
    }
    return false;
  }

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final me = s.me;
    final w = suggested(s);
    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: TabPage(
              controller: _list,
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              title: 'Hi',
              over: const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][s.today.weekday - 1],
              script: me.first,
              actions: [
                if (!_stories)
                  StoryStack(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _stories = true);
                    },
                  ),
                bell(context),
              ],
              children: [
                _PullHint(pull: _pull, stories: _stories, armed: _pull >= (_stories ? openAt : revealAt)),
                KeyedSubtree(
                  key: _row,
                  child: _snap
                      ? const SizedBox(width: double.infinity, height: 14)
                      : AnimatedSize(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: _stories
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                                  child: StoryRow(onHide: () => setState(() => _stories = false)),
                                )
                              : const SizedBox(width: double.infinity, height: 14),
                        ),
                ),
                // One wide card. Today's workout lives inside it, not beside it.
                Padding(
                  padding: pad,
                  child: StreakPanel(me, workout: w),
                ),
                const SizedBox(height: 8),
                Padding(padding: pad, child: const PeopleToday()),
                const SizedBox(height: 96),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The biggest thing on screen: streak, week and check-in.
class StreakPanel extends StatelessWidget {
  final Person p;

  /// Shown inside the card as what to do after checking in.
  final Workout? workout;
  const StreakPanel(this.p, {super.key, this.workout});

  static String message(StreakState st) {
    if (st.paused) return 'This week is paused. Rest well.';
    if (st.perfect) return 'Perfect week. Anything more is a bonus.';
    if (st.secured) return 'Streak kept. ${st.toGoal} more for a perfect week.';
    if (st.done == 0 && st.weeks == 0) return 'Your first visit starts everything.';
    return '${st.toKeep} more ${st.toKeep == 1 ? 'visit keeps' : 'visits keep'} your streak this week.';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final st = s.streak(p);
    final done = s.visitedOn(p, s.now);
    final w = workout;
    return Hero2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('WEEK STREAK', style: T.label(cream.withValues(alpha: 0.75), size: 11).copyWith(letterSpacing: 1.6))),
              Semantics(
                label: '${st.freezes} streak freezes',
                excludeSemantics: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0x26000000), borderRadius: BorderRadius.circular(R.full)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.ac_unit_rounded, size: 14, color: ice),
                      const SizedBox(width: 4),
                      Text('${st.freezes}', style: T.label(cream, size: 12)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Fixed(
                child: TweenAnimationBuilder(
                  tween: Tween(begin: 0.0, end: st.weeks.toDouble()),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => Text('${v.round()}', style: T.number(cream, size: 84)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(st.weeks == 1 ? 'week in a row' : 'weeks in a row', style: T.label(cream.withValues(alpha: 0.7), size: 12)),
                    const SizedBox(height: 4),
                    Text(message(st), style: T.title(cream, size: 16)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          WeekStrip(p, onDark: true),
          const SizedBox(height: 18),
          done
              ? Container(
                  height: 54,
                  alignment: Alignment.center,
                  decoration: sq(color: const Color(0x33000000), borderRadius: BorderRadius.circular(R.l)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded, color: lime, size: 20),
                      const SizedBox(width: 8),
                      Text('Checked in today', style: T.title(cream)),
                    ],
                  ),
                )
              : AppButton('Scan to check in', icon: Icons.qr_code_scanner_rounded, expand: true, lead: true, onTap: () => push(context, const CheckInScreen())),
          if (w != null) ...[const SizedBox(height: 10), _WorkoutPeek(w, ready: done)],
        ],
      ),
    );
  }
}

/// Today's workout, previewed inside the streak card. Lights up once
/// they have checked in.
class _WorkoutPeek extends StatelessWidget {
  final Workout w;
  final bool ready;
  const _WorkoutPeek(this.w, {required this.ready});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Today\'s workout: ${w.title.replaceAll('\n', ' ')}, ${w.minutes} minutes',
    excludeSemantics: true,
    child: Material(
      color: ready ? const Color(0x33B8FF5C) : const Color(0x22000000),
      borderRadius: BorderRadius.circular(R.l),
      child: InkWell(
        borderRadius: BorderRadius.circular(R.l),
        onTap: () => push(context, WorkoutPage(w)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(
            children: [
              const Icon(Icons.fitness_center_rounded, size: 20, color: lime),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ready ? 'UP NEXT' : 'TODAY\'S WORKOUT', style: T.label(cream.withValues(alpha: 0.65), size: 10).copyWith(letterSpacing: 1.2)),
                    const SizedBox(height: 2),
                    Text('${w.title.replaceAll('\n', ' ')} · ${w.minutes} min', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(cream, size: 15)),
                  ],
                ),
              ),
              Icon(
                ready ? Icons.play_circle_fill_rounded : Icons.chevron_right_rounded,
                color: ready ? lime : cream.withValues(alpha: 0.7),
                size: ready ? 30 : 24,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Sits in the gap the stretch opens above the list and says what letting go
/// will do. Grows and fills in as you pull.
class _PullHint extends StatelessWidget {
  final double pull;
  final bool stories, armed;
  const _PullHint({required this.pull, required this.stories, required this.armed});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final at = stories ? _TodayTabState.openAt : _TodayTabState.revealAt;
    final p = (pull / at).clamp(0.0, 1.0);
    return SizedBox(
      height: 0,
      child: OverflowBox(
        alignment: Alignment.bottomCenter,
        maxHeight: 200,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: pull.clamp(0, 200),
            child: pull < 8
                ? null
                : Center(
                    child: Opacity(
                      opacity: p,
                      child: Transform.scale(
                        scale: 0.7 + 0.3 * p,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 26,
                              height: 26,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CircularProgressIndicator(value: p, strokeWidth: 3, color: armed ? c.good : c.muted, backgroundColor: c.line),
                                  AnimatedScale(
                                    duration: const Duration(milliseconds: 180),
                                    curve: Curves.easeOutBack,
                                    scale: armed ? 1 : 0.6,
                                    child: Icon(
                                      stories ? Icons.play_arrow_rounded : Icons.keyboard_arrow_down_rounded,
                                      size: 16,
                                      color: armed ? c.good : c.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              armed
                                  ? (stories ? 'Let go to open instants' : 'Let go to show instants')
                                  : (stories ? 'Pull more to open yours' : 'Pull for instants'),
                              style: T.title(armed ? c.good : c.muted, size: 13),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
