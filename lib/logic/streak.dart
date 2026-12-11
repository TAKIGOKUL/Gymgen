/// Every habit rule lives here so it can be tuned without touching screens.
class HabitRules {
  static const minGoal = 1, maxGoal = 7;

  /// Visits that keep the streak alive, whatever the personal goal is.
  static const floor = 2;

  /// One freeze covers one missing visit. Everyone starts with one and earns
  /// another every [freezeEvery] streak weeks. Never sold.
  static const startFreezes = 1, freezeEvery = 4, maxFreezes = 2;
  static const visitBadges = [1, 3, 6, 10, 25, 50, 100];
  static const weekBadges = [4, 12, 26, 52];

  /// A crew wins its week together, so one absence never ruins it.
  static const crewTarget = 80;

  /// Return within this many days of a missed plan to earn a bounce-back.
  static const bounceDays = 4;

  /// Days away before the owner is told. New members are flagged sooner.
  static int slippingAfter(int goal, {required bool isNew}) => isNew ? 5 : (14 / goal).ceil() + 2;
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
DateTime weekOf(DateTime d) => DateTime(d.year, d.month, d.day - (d.weekday - 1));

class StreakState {
  final int weeks, best, freezes, done, goal, daysLeft, perfectWeeks;
  final Set<DateTime> frozenWeeks;

  /// Mondays of every week in the streak that is running now.
  final Set<DateTime> streakWeeks;
  final bool paused;
  const StreakState({
    required this.weeks,
    required this.best,
    required this.freezes,
    required this.done,
    required this.goal,
    required this.daysLeft,
    required this.perfectWeeks,
    required this.frozenWeeks,
    required this.streakWeeks,
    required this.paused,
  });

  /// Visits still needed to keep the streak.
  int get toKeep => (HabitRules.floor - done).clamp(0, HabitRules.floor);
  int get toGoal => (goal - done).clamp(0, goal);
  bool get secured => toKeep == 0;
  bool get perfect => toGoal == 0;

  /// The streak can still be kept, but no spare days are left.
  bool get atRisk => !secured && !paused && toKeep == daysLeft;
}

/// Goals are keyed by the Monday they start from, so changing a goal never
/// rewrites weeks that are already finished.
int goalFor(DateTime week, Map<DateTime, int> goals) {
  final keys = goals.keys.toList()..sort();
  var goal = goals.isEmpty ? 3 : goals[keys.first]!;
  for (final k in keys) {
    if (!k.isAfter(week)) goal = goals[k]!;
  }
  return goal;
}

/// Replays history from the first visit. Streaks count weeks, not days:
/// rest days are part of training and must never cost anything.
StreakState computeStreak({
  required Iterable<DateTime> visits,
  required Map<DateTime, int> goals,
  required DateTime now,
  Set<DateTime> pausedWeeks = const {},
  Set<int> closedDays = const {},
}) {
  final days = {for (final v in visits) dayOf(v)};
  final today = dayOf(now);
  final thisWeek = weekOf(today);
  final perWeek = <DateTime, int>{};
  for (final d in days) {
    perWeek.update(weekOf(d), (n) => n + 1, ifAbsent: () => 1);
  }
  var streak = 0, best = 0, freezes = HabitRules.startFreezes, perfect = 0;
  final frozen = <DateTime>{}, run = <DateTime>{};
  void win(DateTime week) {
    streak++;
    run.add(week);
    if (streak > best) best = streak;
    if (streak % HabitRules.freezeEvery == 0 && freezes < HabitRules.maxFreezes) freezes++;
  }

  if (perWeek.isNotEmpty) {
    var w = perWeek.keys.reduce((a, b) => a.isBefore(b) ? a : b);
    while (w.isBefore(thisWeek)) {
      final n = perWeek[w] ?? 0;
      final short = HabitRules.floor - n;
      if (n >= goalFor(w, goals)) perfect++;
      if (short <= 0) {
        win(w);
      } else if (pausedWeeks.contains(w)) {
        if (streak > 0) run.add(w);
        // Illness or travel: the streak neither grows nor breaks.
      } else if (streak > 0 && freezes >= short) {
        freezes -= short;
        frozen.add(w);
        run.add(w);
      } else {
        streak = 0;
        run.clear();
      }
      w = addDays(w, 7);
    }
  }
  final goal = goalFor(thisWeek, goals);
  final done = perWeek[thisWeek] ?? 0;
  if (done >= HabitRules.floor) win(thisWeek);
  if (done >= goal) perfect++;
  return StreakState(
    weeks: streak,
    best: best,
    freezes: freezes,
    done: done,
    goal: goal,
    // Days still open to visit this week: closed days and a day already
    // visited do not count, since only one visit a day counts.
    daysLeft: [for (var d = today.weekday; d <= 7; d++) d].where((d) => !closedDays.contains(d) && !(d == today.weekday && days.contains(today))).length,
    perfectWeeks: perfect,
    frozenWeeks: frozen,
    streakWeeks: run,
    paused: pausedWeeks.contains(thisWeek),
  );
}

/// League score: share of your own goal reached in the last four weeks.
/// Capped per week, so extra days never beat a steady beginner.
int consistencyScore(Iterable<DateTime> visits, Map<DateTime, int> goals, DateTime now, {Set<DateTime> paused = const {}}) {
  final days = {for (final v in visits) dayOf(v)};
  var total = 0.0, counted = 0;
  for (var i = 0; i < 4; i++) {
    final w = addDays(weekOf(now), -7 * i);
    // A week paused for illness or travel is left out, not scored as zero.
    if (paused.contains(w)) continue;
    final n = days.where((d) => weekOf(d) == w).length;
    total += (n / goalFor(w, goals)).clamp(0.0, 1.0);
    counted++;
  }
  return counted == 0 ? 0 : (total / counted * 100).round();
}

/// Times someone missed a day they had planned and still came back soon.
/// The habit that matters is never missing twice.
int bounceBacks(Iterable<DateTime> visits, Iterable<DateTime> planned, DateTime now) {
  final days = {for (final v in visits) dayOf(v)};
  final returns = <DateTime>{};
  for (final p in planned.map(dayOf).where((d) => d.isBefore(dayOf(now)) && !days.contains(d))) {
    for (var i = 1; i <= HabitRules.bounceDays; i++) {
      if (days.contains(addDays(p, i))) {
        returns.add(addDays(p, i));
        break;
      }
    }
  }
  return returns.length;
}

/// Most common arrival hour, used to time the one daily reminder.
int? usualHour(Iterable<DateTime> visits) {
  if (visits.length < 3) return null;
  final h = visits.map((v) => v.hour).toList()..sort();
  return h[h.length ~/ 2];
}
