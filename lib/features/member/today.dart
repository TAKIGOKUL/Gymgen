import 'dart:async';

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
import '../../widgets/deck.dart';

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
  PageController? _deckOrNull;
  PageController get _deck => _deckOrNull ??= PageController(viewportFraction: Deck.fraction(MediaQuery.sizeOf(context).width), initialPage: Deck.start);
  int _page = 0;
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

  bool? _wasDone;

  /// The cards take turns on their own, every few seconds, round and round.
  /// A swipe restarts the wait so it never jumps right after one.
  static const turn = Duration(seconds: 6);
  Timer? _auto;

  void _restartAuto() {
    _auto?.cancel();
    if (MediaQuery.disableAnimationsOf(context)) return;
    _auto = Timer.periodic(turn, (_) {
      if (!mounted || !_deck.hasClients || _dragging) return;
      final at = _deck.page?.round() ?? Deck.start;
      _deck.animateToPage(at + 1, duration: const Duration(milliseconds: 650), curve: Curves.easeOutCubic);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _auto ??= (() {
      _restartAuto();
      return _auto;
    })();
  }

  @override
  void dispose() {
    _auto?.cancel();
    _deckOrNull?.dispose();
    _list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final me = s.me;
    final w = suggested(s);
    final done = s.visitedOn(me, s.today);
    // Right after checking in, slide over to today's workout.
    if (_wasDone == false && done) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_deck.hasClients) {
          final at = _deck.page?.round() ?? Deck.start;
          if (at % 2 != 1) _deck.animateToPage(at + 1, duration: const Duration(milliseconds: 650), curve: Curves.easeOutCubic);
        }
      });
    }
    _wasDone = done;
    final cards = [StreakPanel(me), _WorkoutCard(w)];
    return Stack(
      children: [
        Positioned.fill(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: TabPage(
              controller: _list,
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              title: 'Hi',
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
                Listener(
                  onPointerDown: (_) => _auto?.cancel(),
                  onPointerUp: (_) => _restartAuto(),
                  child: Deck(controller: _deck, onPage: (i) => setState(() => _page = i), children: cards),
                ),
                const SizedBox(height: 12),
                Dots(count: cards.length, at: _page),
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

/// Second card: today's workout, edge to edge like the streak card.
class _WorkoutCard extends StatelessWidget {
  final Workout w;
  const _WorkoutCard(this.w);
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${w.title}, ${w.minutes} minutes',
    excludeSemantics: true,
    child: GestureDetector(
      onTap: () => push(context, WorkoutPage(w)),
      // No fixed height: the streak card sets the deck's height and this card
      // fills it edge to edge, with the same padding all round.
      child: Stack(
        children: [
          Positioned.fill(child: Art(w.art, radius: R.xl)),
          LayoutBuilder(
            builder: (_, box) => SizedBox(
              height: box.hasBoundedHeight ? box.maxHeight : null,
              child: IntrinsicHeight(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 14, 20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text("TODAY'S WORKOUT", style: T.label(Colors.white.withValues(alpha: 0.7), size: 11).copyWith(letterSpacing: 1.4)),
                            const SizedBox(height: 6),
                            Text(w.title.replaceAll('\n', ' '), maxLines: 2, style: T.h1(Colors.white, size: 32).copyWith(height: 1.0)),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _Chip(Icons.timer_outlined, '${w.minutes} min'),
                                _Chip(Icons.fitness_center_rounded, '${w.exercises.length} moves'),
                                _Chip(Icons.signal_cellular_alt_rounded, w.level),
                              ],
                            ),
                            const Spacer(),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
                              decoration: BoxDecoration(gradient: limeGradient, borderRadius: BorderRadius.circular(R.full)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.play_arrow_rounded, color: onLime, size: 22),
                                  const SizedBox(width: 4),
                                  Text('Start', style: T.title(onLime, size: 15)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Center(child: BodyFocus({for (final e in w.exercises) e.muscle}, height: 170)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Chip(this.icon, this.text);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(R.full)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.85)),
        const SizedBox(width: 4),
        Text(text, style: T.title(Colors.white, size: 12)),
      ],
    ),
  );
}

/// The biggest thing on screen: streak, week and check-in.
class StreakPanel extends StatelessWidget {
  final Person p;
  const StreakPanel(this.p, {super.key});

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
    return Hero2(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Fixed(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (st.weeks > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12, right: 4),
                    child: Icon(Icons.local_fire_department_rounded, size: 44, color: st.paused ? ice : ember),
                  ),
                TweenAnimationBuilder(
                  tween: Tween(begin: 0.0, end: st.weeks.toDouble()),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => Text('${v.round()}', style: T.number(cream, size: 78)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Fixed(
                      child: Text('week\nstreak', softWrap: false, overflow: TextOverflow.fade, style: T.h2(cream, size: 20).copyWith(height: 1.05)),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Semantics(
                    label: '${st.freezes} streak freezes',
                    excludeSemantics: true,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: const Color(0x26000000), borderRadius: BorderRadius.circular(R.full)),
                      child: Row(
                        children: [
                          const Icon(Icons.ac_unit_rounded, size: 16, color: ice),
                          const SizedBox(width: 4),
                          Text('${st.freezes}', style: T.title(cream, size: 14)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(message(st), style: T.body(cream.withValues(alpha: 0.85), size: 15).copyWith(height: 1.35)),
          const SizedBox(height: 16),
          WeekStrip(p, onDark: true),
          const SizedBox(height: 16),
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
              : AppButton('Check in', icon: Icons.qr_code_scanner_rounded, expand: true, lead: true, onTap: () => push(context, const CheckInScreen())),
        ],
      ),
    );
  }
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
