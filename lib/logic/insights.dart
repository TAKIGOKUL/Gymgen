import 'streak.dart';

/// What the app suggests next. One suggestion at a time, picked in order of
/// what matters most, so people never have to work out what to do.
enum Move { none, plan, join, rest, planTomorrow, restTomorrow }

class Advice {
  final Move move;
  final String title, body;
  final String? buddyId, time;
  const Advice(this.move, this.title, this.body, {this.buddyId, this.time});
}

typedef Buddy = ({String id, String name, String time});

/// Minutes after midnight, or -1 when [clock] holds no time.
int minutesOf(String clock) {
  final m = RegExp(r'^(\d+):(\d+) (AM|PM)$').firstMatch(clock);
  return m == null ? -1 : (int.parse(m[1]!) % 12 + (m[3] == 'PM' ? 12 : 0)) * 60 + int.parse(m[2]!);
}

/// Days trained in a row, ending at [end].
int daysInRow(Iterable<DateTime> visits, DateTime end) {
  final days = {for (final v in visits) dayOf(v)};
  var n = 0;
  while (days.contains(addDays(dayOf(end), -n))) {
    n++;
  }
  return n;
}

Advice nextMove({
  required StreakState st,
  required Iterable<DateTime> visits,
  required DateTime now,
  required String usual,
  required bool restToday,
  required String? plannedAt,
  required bool missedPlan,
  required List<Buddy> buddies,
}) {
  final doneToday = visits.any((v) => dayOf(v) == dayOf(now));
  final row = daysInRow(visits, doneToday ? now : addDays(dayOf(now), -1));
  final clock = now.hour * 60 + now.minute;
  // Never offer a time that has gone. After 8 PM, planning tomorrow is kinder.
  final today = minutesOf(usual) > clock ? usual : '';
  final tooLate = today.isEmpty && now.hour >= 20;
  // Nobody can join a session that has already started.
  final open = buddies.where((b) => minutesOf(b.time) > clock).toList()
    ..sort((a, b) => (minutesOf(a.time) - minutesOf(usual)).abs().compareTo((minutesOf(b.time) - minutesOf(usual)).abs()));

  if (st.paused) return const Advice(Move.none, 'Take the week you need', 'Your streak waits for you.');
  if (doneToday) {
    if (row >= 3) return Advice(Move.restTomorrow, 'Make tomorrow a rest day', 'You trained $row days in a row. Muscles grow when you rest.');
    if (st.perfect) return const Advice(Move.none, 'Your week is complete', 'Enjoy it. Extra days are optional.');
    return Advice(Move.planTomorrow, 'Lock in the next one', 'People who say when they are coming find it easier to turn up.', time: usual);
  }
  if (plannedAt != null) {
    if (plannedAt.isNotEmpty && minutesOf(plannedAt) <= clock) return const Advice(Move.none, 'Running late?', 'Any time today still counts.');
    return Advice(Move.none, plannedAt.isEmpty ? 'You are coming today' : 'See you at $plannedAt', 'Pack your bag now and the hard part is done.');
  }
  if (restToday) return const Advice(Move.none, 'Rest day, on plan', 'Nothing to do today. Sleep well.');
  if (st.atRisk) {
    return Advice(Move.plan, 'Today keeps your streak', 'A 20-minute session is enough.', time: today);
  }
  if (row >= 3) return Advice(Move.rest, 'Rest today', 'You trained $row days in a row. Resting will not cost you anything.');
  if (open.isNotEmpty) {
    final b = open.first;
    return Advice(
      Move.join,
      '${b.name} is coming at ${b.time}',
      missedPlan ? 'Join in and it counts as a bounce-back.' : 'Go together. It is close to your usual time.',
      buddyId: b.id,
      time: b.time,
    );
  }
  if (missedPlan && !tooLate) return Advice(Move.plan, 'Plans change', 'Come back today and it counts as a bounce-back.', time: today);
  if (st.perfect) return const Advice(Move.none, 'Your week is complete', 'Enjoy it. Extra days are optional.');
  if (tooLate) return Advice(Move.planTomorrow, 'Train tomorrow?', 'It is late today. You usually train around $usual.', time: usual);
  return Advice(Move.plan, 'Coming today?', today.isEmpty ? 'There is still time for a session.' : 'You usually train around $usual.', time: today);
}

/// Suggests a new weekly goal only when four finished weeks clearly show it.
int? suggestedGoal(Iterable<DateTime> visits, Map<DateTime, int> goals, DateTime now) {
  final days = {for (final v in visits) dayOf(v)};
  if (days.isEmpty) return null;
  final first = weekOf(days.reduce((a, b) => a.isBefore(b) ? a : b));
  final weeks = [for (var i = 1; i <= 4; i++) addDays(weekOf(now), -7 * i)];
  if (weeks.last.isBefore(first)) return null;
  final goal = goalFor(addDays(weekOf(now), 7), goals);
  final counts = [for (final w in weeks) days.where((d) => weekOf(d) == w).length];
  if (counts.where((n) => n > goal).length >= 3 && goal < HabitRules.maxGoal) return goal + 1;
  if (counts.where((n) => n < goal).length >= 3 && goal > HabitRules.minGoal) return goal - 1;
  return null;
}

class Rush {
  /// Average check-ins per hour on this weekday, from 5 AM to 10 PM.
  final List<double> hours;
  final int? peak;
  final double usualByNow;
  const Rush(this.hours, this.peak, this.usualByNow);
  static const from = 5, to = 22;
}

/// Learns busy hours from the last four of this weekday. Today is left out.
Rush rushFor(Iterable<DateTime> visits, DateTime now) {
  final days = {for (var i = 1; i <= 4; i++) addDays(dayOf(now), -7 * i)};
  final hit = visits.where((v) => days.contains(dayOf(v))).toList();
  final hours = [for (var h = Rush.from; h <= Rush.to; h++) hit.where((v) => v.hour == h).length / 4];
  final top = hours.reduce((a, b) => a > b ? a : b);
  final byNow = hit.where((v) => v.hour * 60 + v.minute <= now.hour * 60 + now.minute).length / 4;
  return Rush(hours, top == 0 ? null : Rush.from + hours.indexOf(top), byNow);
}

String hourText(int h) => '${h % 12 == 0 ? 12 : h % 12} ${h % 24 < 12 ? 'AM' : 'PM'}';
