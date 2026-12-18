import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/notify_banner.dart';
import '../../widgets/common.dart';
import 'checkin.dart';
import 'train.dart';
import 'instants.dart';
import 'home_extras.dart';
import '../../data/level_workouts.dart';
import 'notifications.dart';
import '../../services/quotes.dart';
import 'people.dart';
import '../../widgets/deck.dart';

/// Next workout at your level, based on what was trained longest ago.
Workout suggested(AppState s) {
  final all = levelWorkouts(s.myLevel.level, s.me.aim);
  Workout of(String kind) => all.firstWhere((w) => w.id.endsWith('-$kind'), orElse: () => all.first);
  if (s.me.visits.length < 6) return of('full');
  int age(String m) => s.muscleAge(s.meId!, m) ?? 99;
  final upper = [age('Chest'), age('Back'), age('Shoulders')].reduce((a, b) => a > b ? a : b);
  return age('Legs') > upper ? of('lower') : of('upper');
}

/// Says why this workout was picked, so the choice can be trusted.
String? reason(AppState s, Workout w) {
  final muscle = w.id.endsWith('-upper') ? 'Chest' : (w.id.endsWith('-lower') ? 'Legs' : null);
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

class _TodayTabState extends State<TodayTab> with StoryShelfMixin {
  PageController? _deckOrNull;
  PageController get _deck => _deckOrNull ??= PageController(viewportFraction: Deck.fraction(MediaQuery.sizeOf(context).width), initialPage: Deck.start);
  int _page = 0;

  bool? _wasDone;

  /// The cards take turns on their own, every few seconds, round and round.
  /// A swipe restarts the wait so it never jumps right after one.
  static const turn = Duration(seconds: 6);
  Timer? _auto;

  void _restartAuto() {
    _auto?.cancel();
    if (MediaQuery.disableAnimationsOf(context)) return;
    _auto = Timer.periodic(turn, (_) {
      if (!mounted || !_deck.hasClients || storyDragging) return;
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
            onNotification: onStoryScroll,
            child: TabPage(
              controller: storyList,
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              title: 'Hi',
              script: me.first,
              actions: [
                if (!stories) StoryStack(onTap: showStories),
                bell(context),
              ],
              children: [
                PullHint(pull: pull, stories: stories, armed: pull >= (stories ? StoryShelfMixin.openAt : StoryShelfMixin.revealAt)),
                buildStoryShelf(),
                const Padding(padding: pad, child: NotifyBanner()),
                Listener(
                  onPointerDown: (_) => _auto?.cancel(),
                  onPointerUp: (_) => _restartAuto(),
                  child: Deck(controller: _deck, onPage: (i) => setState(() => _page = i), children: cards),
                ),
                const SizedBox(height: 12),
                Dots(count: cards.length, at: _page),
                Padding(
                  padding: pad,
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [SizedBox(height: 4), BuddyActivity(), GymPost(), PeopleToday(), GymCirclesSection(), QuoteLine()],
                  ),
                ),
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
  Widget build(BuildContext context) {
    final muscles = {for (final e in w.exercises) e.muscle};
    final focusList = [for (final m in muscles) m];
    final compact = MediaQuery.sizeOf(context).width < 360 || MediaQuery.textScalerOf(context).scale(1) > 1.25;

    return Semantics(
      button: true,
      label: '${w.title}, ${w.minutes} minutes, ${w.exercises.length} exercises, ${w.level}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => push(context, WorkoutPage(w)),
        // No fixed height: Deck sizes all cards to the tallest child.
        child: Stack(
          children: [
            Positioned.fill(child: Art(w.art, radius: R.xl)),
            Positioned.fill(
              child: ClipRSuperellipse(
                borderRadius: BorderRadius.circular(R.xl),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.topRight,
                      colors: [
                        G.abyss.withValues(alpha: 0.86),
                        G.abyss.withValues(alpha: 0.56),
                        G.abyss.withValues(alpha: 0.22),
                      ],
                      stops: const [0, 0.55, 1],
                    ),
                  ),
                ),
              ),
            ),
            LayoutBuilder(
              builder: (_, box) => SizedBox(
                height: box.hasBoundedHeight ? box.maxHeight : null,
                child: Padding(
                  padding: const EdgeInsets.all(S.hero),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "TODAY'S WORKOUT",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.label(cream.withValues(alpha: 0.78), size: 12).copyWith(letterSpacing: 1.2),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  w.title.replaceAll('\n', ' '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: T.h1(cream, size: compact ? 24 : 28).copyWith(height: 1.04),
                                ),
                                const SizedBox(height: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _MetaPill(Icons.timer_outlined, '${w.minutes} min'),
                                    const SizedBox(height: 8),
                                    _MetaPill(Icons.fitness_center_rounded, '${w.exercises.length} moves'),
                                    const SizedBox(height: 8),
                                    _MetaPill(Icons.signal_cellular_alt_rounded, w.level),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.fromLTRB(16, 12, 20, 12),
                              decoration: BoxDecoration(gradient: limeGradient, borderRadius: BorderRadius.circular(R.full)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.play_arrow_rounded, color: onLime, size: 20),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      'Start workout',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: T.title(onLime, size: 16),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          BodyFocus(muscles, height: compact ? 132 : 156),
                          if (focusList.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            SizedBox(
                              width: compact ? 80 : 96,
                              child: Text(
                                focusList.take(2).join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: T.label(cream.withValues(alpha: 0.88), size: 12),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  final IconData icon;
  final String text;
  const _MetaPill(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: G.abyss.withValues(alpha: 0.44), borderRadius: BorderRadius.circular(R.m)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: lime),
        const SizedBox(width: 4),
        Text(text, style: T.label(cream, size: 12)),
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
                    padding: const EdgeInsets.only(bottom: 9, right: 10),
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.bottomLeft,
                        child: Fixed(
                          child: Text('week\nstreak', softWrap: false, style: T.h2(cream, size: 20).copyWith(height: 1.05)),
                        ),
                      ),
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


/// One quiet line at the bottom of Home: the same quote all day.
class QuoteLine extends StatelessWidget {
  const QuoteLine({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final q = Quotes.ofTheDay(s.visitedOn(s.me, s.now) ? Moment.finishWorkout : (s.now.hour < 11 ? Moment.morning : Moment.gymDay), s.today);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 28, 4, 0),
      child: Semantics(
        label: 'Quote: ${q.text}, ${q.author}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('“${q.text}”', style: T.body(c.muted, size: 13).copyWith(fontStyle: FontStyle.italic, height: 1.4)),
            const SizedBox(height: 6),
            Text('— ${q.author}', style: T.label(c.muted, size: 11)),
          ],
        ),
      ),
    );
  }
}
