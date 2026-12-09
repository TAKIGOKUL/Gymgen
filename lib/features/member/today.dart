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
  return age == null ? 'You have not logged ${muscle.toLowerCase()} yet.' : 'Picked because your ${muscle.toLowerCase()} $verb rested $age ${age == 1 ? 'day' : 'days'}.';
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

  /// Pull down at the top to show stories.
  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (!_stories && n is OverscrollNotification && n.overscroll < -6 && n.dragDetails != null) {
      setState(() => _stories = true);
    } else if (!_stories && n is ScrollUpdateNotification && n.metrics.pixels < -40) {
      setState(() => _stories = true);
    } else if (_stories && n is ScrollUpdateNotification && (n.scrollDelta ?? 0) > 0) {
      // Once the stories have scrolled out of sight, tuck them away and
      // shift the list by the same amount so nothing on screen moves.
      final h = _row.currentContext?.size?.height ?? 0;
      if (h > 0 && n.metrics.pixels > h) {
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

  @override
  void dispose() {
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
              title: 'Hi',
              script: me.first,
              over: dateText(s.now),
              actions: [
                if (!_stories) StoryStack(onTap: () => setState(() => _stories = true)),
                bell(context),
              ],
              children: [
                KeyedSubtree(
                  key: _row,
                  child: _snap
                      ? const SizedBox(width: double.infinity, height: 14)
                      : AnimatedSize(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: _stories ? const Padding(padding: EdgeInsets.only(top: 10, bottom: 6), child: StoryRow()) : const SizedBox(width: double.infinity, height: 14),
                        ),
                ),
                Deck(controller: _deck, onPage: (i) => setState(() => _page = i), children: cards),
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
      child: Art(
        w.art,
        radius: R.xl,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 300, minWidth: double.infinity),
          child: IntrinsicHeight(child: Padding(
            padding: const EdgeInsets.fromLTRB(S.hero, S.hero, 8, S.hero),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(w.title, style: T.h1(Colors.white, size: 32)),
                      const SizedBox(height: S.gutter),
                      for (final (icon, text) in [
                        (Icons.timer_outlined, '${w.minutes} min'),
                        (Icons.format_list_bulleted_rounded, '${w.exercises.length} moves'),
                        (Icons.signal_cellular_alt_rounded, w.level),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(children: [
                            Icon(icon, size: 16, color: Colors.white70),
                            const SizedBox(width: 8),
                            Flexible(child: Text(text, style: T.title(Colors.white.withValues(alpha: 0.9), size: 14))),
                          ]),
                        ),
                      const Spacer(),
                      const SizedBox(height: S.gutter),
                      Container(
                        height: 48,
                        padding: const EdgeInsets.fromLTRB(14, 0, 20, 0),
                        decoration: BoxDecoration(gradient: limeGradient, borderRadius: BorderRadius.circular(R.full)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.play_arrow_rounded, color: onLime, size: 26),
                          const SizedBox(width: 4),
                          Text('Start', style: T.title(onLime, size: 15)),
                        ]),
                      ),
                    ],
                  ),
                ),
                BodyFocus({for (final e in w.exercises) e.muscle}, height: 240),
              ],
            ),
          )),
        ),
      ),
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
                    child: Icon(Icons.local_fire_department_rounded, size: 44, color: st.paused ? const Color(0xFF9CCBE0) : ember),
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
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomLeft,
                      child: Text('week\nstreak', style: T.h2(cream, size: 20)),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Semantics(
                    label: '${st.freezes} streak freezes',
                    excludeSemantics: true,
                    child: Row(
                      children: [
                        const Icon(Icons.ac_unit_rounded, size: 18, color: Color(0xFF9CCBE0)),
                        const SizedBox(width: 4),
                        Text('${st.freezes}', style: T.title(cream)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(message(st), style: T.body(cream.withValues(alpha: 0.85), size: 15)),
          const SizedBox(height: 18),
          WeekStrip(p, onDark: true),
          const SizedBox(height: 18),
          done
              ? Container(
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded, color: lime, size: 20),
                      const SizedBox(width: 8),
                      Text('Checked in today', style: T.title(cream)),
                    ],
                  ),
                )
              : AppButton('Check in', icon: Icons.qr_code_scanner_rounded, expand: true, onTap: () => push(context, const CheckInScreen())),
        ],
      ),
    );
  }
}
