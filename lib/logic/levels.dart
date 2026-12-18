/// Training levels: Rookie → Sprinter → Veteran → Pro → Elite → Beast.
///
/// Everything here is pure and replayed from the set log, so the result is
/// the same on every device and never drifts. See todo.txt for the full rules.
library;

import 'dart:math';

import '../models/models.dart';
import 'streak.dart' show goalFor, weekOf;

enum Level { rookie, sprinter, veteran, pro, elite, beast }

extension LevelInfo on Level {
  String get label => const ['Rookie', 'Sprinter', 'Veteran', 'Pro', 'Elite', 'Beast'][index];

  /// Running points total that unlocks this level.
  int get threshold => const [0, 1400, 3000, 4200, 6000, 8500][index];

  /// Weeks a member must stay in this level before the next one unlocks.
  int get minWeeks => const [10, 15, 20, 25, 30, 0][index];

  /// Exercises a session needs for full points.
  int get minExercises => index < Level.veteran.index ? 4 : 6;

  /// Suggested most exercises a session (a tip only, never a penalty).
  int get maxExercises => index < Level.veteran.index ? 5 : 10;

  /// Rookie to Pro rank inside the gym; Elite and Beast rank in public.
  bool get publicRank => index >= Level.elite.index;

  Level? get next => index == Level.values.length - 1 ? null : Level.values[index + 1];
}

/// Points rules, in one place so they are easy to tune.
abstract final class LevelRules {
  static const base = 17.0;
  static const ratioCap = 1.5;
  static const sessionsPerDay = 2;
  static const sessionsPerWeek = 10;

  /// A gap this long between sets starts a second session that day.
  static const sessionGap = Duration(minutes: 90);

  /// Points earned while the minimum weeks still hold the member count this much.
  static const heldRate = 0.5;

  /// Streak boost: +0.5% a week the weekly goal is hit, at most +10%, halved by a miss.
  static const boostStep = 0.005, boostMax = 0.10;

  /// A week this far above the usual pace counts as a heavy week.
  static const heavyWeek = 1.5;

  /// Gym moves: rejoining the same gym, or switching to another.
  static const rejoinCost = 300, switchCost = 500;

  /// Rookie reference volume per exercise (avg sets × avg reps) for each aim.
  static const vTarget = {'Fit': 48.0, 'Bulk': 40.0, 'Lean': 36.0};

  /// V_target grows 10% a level, so the same points ask for more work.
  static double target(String aim, Level l) => (vTarget[aim] ?? 40.0) * (1 + 0.1 * l.index);

  /// Days trained in the last 7 → frequency multiplier.
  static double freq(int days) => days >= 6 ? 1.15 : (days == 5 ? 1.10 : (days == 4 ? 1.05 : 1.0));
}

/// A points change that is not a workout, such as a gym move.
class PointAdjust {
  final String person, reason;
  final int delta;
  final DateTime at;
  const PointAdjust(this.person, this.delta, this.reason, this.at);
  Map<String, dynamic> toJson() => {'p': person, 'd': delta, 'r': reason, 'a': at.toIso8601String()};
  factory PointAdjust.fromJson(Map<String, dynamic> j) => PointAdjust(j['p'], j['d'], j['r'], DateTime.parse(j['a']));
}

/// One counted workout.
class Session {
  final DateTime start;
  final int sets, reps, exercises;
  final double points;

  /// True when the minimum weeks held the member, so it scored at half rate.
  final bool held;
  const Session(this.start, this.sets, this.reps, this.exercises, this.points, {this.held = false});
}

enum LevelAlert { dailyCap, weeklyCap, held, heavyWeek, fewExercises, manyExercises }

class LevelState {
  final Level level;
  final double points;
  final DateTime since;
  final double boost;
  final List<Session> sessions;
  final int todaySessions, weekSessions;
  final double weekPoints;
  final Set<LevelAlert> alerts;
  const LevelState({
    required this.level,
    required this.points,
    required this.since,
    required this.boost,
    required this.sessions,
    required this.todaySessions,
    required this.weekSessions,
    required this.weekPoints,
    required this.alerts,
  });

  Level? get next => level.next;

  /// Earliest date the next level can unlock, whatever the points.
  DateTime? get earliestUnlock => next == null ? null : since.add(Duration(days: 7 * level.minWeeks));

  /// Points still needed for the next level (0 when only the weeks are left).
  double get toNext => next == null ? 0 : max(0, next!.threshold - points);

  /// 0 to 1 across the current level.
  double get progress {
    final n = next;
    if (n == null) return 1;
    return ((points - level.threshold) / (n.threshold - level.threshold)).clamp(0.0, 1.0);
  }
}

/// Splits one person's sets into sessions: by day, with a long gap starting a new one.
List<List<SetLog>> _sessions(List<SetLog> sets) {
  final sorted = [...sets]..sort((a, b) => a.at.compareTo(b.at));
  final out = <List<SetLog>>[];
  for (final s in sorted) {
    final last = out.isEmpty ? null : out.last.last;
    final sameDay = last != null && last.at.year == s.at.year && last.at.month == s.at.month && last.at.day == s.at.day;
    if (last == null || !sameDay || s.at.difference(last.at) >= LevelRules.sessionGap) {
      out.add([s]);
    } else {
      out.last.add(s);
    }
  }
  return out;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Replays [person]'s whole history into their level as of [now].
LevelState levelOf({
  required String person,
  required String aim,
  required Map<DateTime, int> goals,
  required List<SetLog> logs,
  List<PointAdjust> adjusts = const [],
  required DateTime now,
  DateTime? start,
}) {
  final mine = logs.where((l) => l.person == person && !l.at.isAfter(now)).toList();
  final groups = _sessions(mine);
  final events = <(DateTime, Object)>[
    for (final g in groups) (g.first.at, g),
    for (final a in adjusts.where((a) => a.person == person && !a.at.isAfter(now))) (a.at, a),
  ]..sort((a, b) => a.$1.compareTo(b.$1));

  var level = Level.rookie;
  var points = 0.0;
  var since = start ?? (events.isEmpty ? now : events.first.$1);
  var boost = 0.0;
  DateTime? boostWeek; // the week the boost was last settled for
  final counted = <Session>[];
  final perDay = <DateTime, int>{};
  final perWeek = <DateTime, int>{};
  final trainedDays = <DateTime>{};

  int daysIn(DateTime week) => [for (var i = 0; i < 7; i++) DateTime(week.year, week.month, week.day + i)].where(trainedDays.contains).length;

  // Settle the streak boost for every finished week before [week].
  void settle(DateTime week) {
    boostWeek ??= weekOf(since);
    while (boostWeek!.isBefore(week)) {
      final hit = daysIn(boostWeek!) >= goalFor(boostWeek!, goals);
      boost = hit ? min(boost + LevelRules.boostStep, LevelRules.boostMax) : boost / 2;
      boostWeek = boostWeek!.add(const Duration(days: 7));
    }
  }

  void promote(DateTime at) {
    while (true) {
      final n = level.next;
      if (n == null || points < n.threshold) return;
      final gate = since.add(Duration(days: 7 * level.minWeeks));
      if (at.isBefore(gate)) return;
      level = n;
      since = gate.isAfter(at) ? gate : at;
    }
  }

  for (final (at, e) in events) {
    promote(at);
    if (e is PointAdjust) {
      // Level never drops; points may fall below the level's start.
      points = max(0, points + e.delta);
      continue;
    }
    final sets = e as List<SetLog>;
    final day = _day(at), week = weekOf(at);
    settle(week);
    trainedDays.add(day);
    if ((perDay[day] ?? 0) >= LevelRules.sessionsPerDay || (perWeek[week] ?? 0) >= LevelRules.sessionsPerWeek) continue;
    perDay[day] = (perDay[day] ?? 0) + 1;
    perWeek[week] = (perWeek[week] ?? 0) + 1;

    final exercises = sets.map((s) => s.exercise).toSet().length;
    final reps = sets.fold<int>(0, (a, s) => a + s.reps);
    final ratio = min((reps / exercises) / LevelRules.target(aim, level), LevelRules.ratioCap);
    final e2 = min(exercises / level.minExercises, 1.0);
    final last7 = [for (var i = 0; i < 7; i++) DateTime(day.year, day.month, day.day - i)].where(trainedDays.contains).length;
    var p = LevelRules.base * ratio * e2 * LevelRules.freq(last7) * (1 + boost);
    final n = level.next;
    final held = n != null && points >= n.threshold && at.isBefore(since.add(Duration(days: 7 * level.minWeeks)));
    if (held) p *= LevelRules.heldRate;
    points += p;
    counted.add(Session(at, sets.length, reps, exercises, p, held: held));
    promote(at);
  }
  promote(now);
  settle(weekOf(now));

  final today = _day(now), week = weekOf(now);
  final weekPts = counted.where((s) => !s.start.isBefore(week)).fold<double>(0, (a, s) => a + s.points);
  // Usual pace: the average of up to four earlier weeks that had any points.
  final earlier = <double>[
    for (var i = 1; i <= 4; i++)
      counted
          .where((s) => !s.start.isBefore(week.subtract(Duration(days: 7 * i))) && s.start.isBefore(week.subtract(Duration(days: 7 * (i - 1)))))
          .fold<double>(0, (a, s) => a + s.points),
  ].where((v) => v > 0).toList();
  final usual = earlier.isEmpty ? 0.0 : earlier.reduce((a, b) => a + b) / earlier.length;
  final lastEx = groups.isEmpty ? null : groups.last.map((s) => s.exercise).toSet().length;
  final n = level.next;

  return LevelState(
    level: level,
    points: points,
    since: since,
    boost: boost,
    sessions: counted,
    todaySessions: perDay[today] ?? 0,
    weekSessions: perWeek[week] ?? 0,
    weekPoints: weekPts,
    alerts: {
      if ((perDay[today] ?? 0) >= LevelRules.sessionsPerDay) LevelAlert.dailyCap,
      if ((perWeek[week] ?? 0) >= LevelRules.sessionsPerWeek) LevelAlert.weeklyCap,
      if (n != null && points >= n.threshold) LevelAlert.held,
      if (earlier.length >= 2 && weekPts > usual * LevelRules.heavyWeek) LevelAlert.heavyWeek,
      if (lastEx != null && lastEx < level.minExercises) LevelAlert.fewExercises,
      if (lastEx != null && lastEx > level.maxExercises) LevelAlert.manyExercises,
    },
  );
}

/// What a level alert says to the member.
String alertText(LevelAlert a, LevelState s) => switch (a) {
  LevelAlert.dailyCap => '2 sessions today count. More won\'t add points.',
  LevelAlert.weeklyCap => '10 sessions this week. Rest counts too.',
  LevelAlert.held => '${s.next?.label} unlocks on ${_date(s.earliestUnlock!)}. Points count half until then.',
  LevelAlert.heavyWeek => 'Much heavier week than usual. Mind the caps and recover.',
  LevelAlert.fewExercises => '${s.level.label} needs ${s.level.minExercises} exercises a session for full points.',
  LevelAlert.manyExercises => 'Keep it under ${s.level.maxExercises + 1} exercises a session.',
};

String _date(DateTime d) => '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]}';

// ── Membership stop ──────────────────────────────────────────────────────

/// Days before the payment date a stop must be asked.
const stopNoticeDays = 5;

/// The day a membership stopped on [askedOn] ends, given the next payment
/// date [due] and a monthly cycle: [due] if asked at least 5 days before it,
/// otherwise the payment date after.
DateTime stopEndsOn(DateTime askedOn, DateTime due) {
  var end = _day(due);
  final asked = _day(askedOn);
  while (asked.isAfter(end.subtract(const Duration(days: stopNoticeDays)))) {
    end = DateTime(end.year, end.month + 1, end.day);
  }
  return end;
}

// ── Data retention for people who left ───────────────────────────────────

/// How long a left member's record is kept.
DateTime purgeOn(DateTime leftOn) => DateTime(leftOn.year + 3, leftOn.month, leftOn.day);

/// Reminder dates (SMS or email): 2 years 6 months after leaving, and 30 days before the purge.
List<DateTime> purgeReminders(DateTime leftOn) => [
  DateTime(leftOn.year + 2, leftOn.month + 6, leftOn.day),
  purgeOn(leftOn).subtract(const Duration(days: 30)),
];

// ── Gym state from a PIN code (for state rankings) ───────────────────────

/// The Indian state or UT for a 6-digit PIN, from its leading digits. Null if unknown.
String? stateOfPin(String pin) {
  if (!RegExp(r'^[1-9][0-9]{5}$').hasMatch(pin)) return null;
  const three = {
    '403': 'Goa', '605': 'Puducherry', '737': 'Sikkim', '744': 'Andaman and Nicobar', '682': 'Kerala', '160': 'Chandigarh',
    '194': 'Ladakh', '790': 'Arunachal Pradesh', '791': 'Arunachal Pradesh', '792': 'Arunachal Pradesh', '793': 'Meghalaya',
    '794': 'Meghalaya', '795': 'Manipur', '796': 'Mizoram', '797': 'Nagaland', '798': 'Nagaland', '799': 'Tripura',
    '244': 'Uttarakhand', '246': 'Uttarakhand', '247': 'Uttarakhand', '248': 'Uttarakhand', '249': 'Uttarakhand', '262': 'Uttarakhand', '263': 'Uttarakhand',
    '396': 'Dadra and Nagar Haveli and Daman and Diu',
  };
  final t = three[pin.substring(0, 3)];
  if (t != null) return t;
  final two = int.parse(pin.substring(0, 2));
  return switch (two) {
    11 => 'Delhi',
    12 || 13 => 'Haryana',
    14 || 15 || 16 => 'Punjab',
    17 => 'Himachal Pradesh',
    18 || 19 => 'Jammu and Kashmir',
    >= 20 && <= 28 => 'Uttar Pradesh',
    >= 30 && <= 34 => 'Rajasthan',
    >= 36 && <= 39 => 'Gujarat',
    >= 40 && <= 44 => 'Maharashtra',
    >= 45 && <= 48 => 'Madhya Pradesh',
    49 => 'Chhattisgarh',
    50 => 'Telangana',
    >= 51 && <= 53 => 'Andhra Pradesh',
    >= 56 && <= 59 => 'Karnataka',
    >= 60 && <= 64 => 'Tamil Nadu',
    >= 67 && <= 69 => 'Kerala',
    >= 70 && <= 74 => 'West Bengal',
    >= 75 && <= 77 => 'Odisha',
    78 => 'Assam',
    80 || 81 || 82 || 83 || 84 || 85 => two >= 81 && two <= 83 ? 'Jharkhand' : 'Bihar',
    _ => null,
  };
}

// ── Prescription: optimal sets × reps for a member's aim and level ───────

/// Sets and reps per exercise that hit the level's volume target for [aim]:
/// the fewest sets (3 to 5) that keep reps at 12 or under.
(int, int) prescription(String aim, Level l) {
  final t = LevelRules.target(aim, l);
  for (var sets = 3; sets <= 5; sets++) {
    final reps = (t / sets).round();
    if (reps <= 12) return (sets, reps);
  }
  return (5, (t / 5).round());
}

/// The workout band a level belongs to (catalog workouts and programs use these).
String bandOf(Level l) => l.index < 2 ? 'Beginner' : (l.index < 4 ? 'Intermediate' : 'Advanced');
