import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/logic/levels.dart';
import 'package:gymgen/models/models.dart';

/// Simulates a member training [days] a week at [ratio] of the Rookie target.
(int, Level, double) sim(int days, double ratio, {int sessionsPerDay = 1, int weeks = 420}) {
  final start = DateTime(2025, 1, 6); // a Monday
  final logs = <SetLog>[];
  final goals = {start: days.clamp(1, 7)};
  final pick = [0, 2, 4, 1, 3, 5, 6].take(days).toList()..sort();
  int? beastWeek;
  for (var w = 0; w < weeks; w++) {
    final lv = levelOf(person: 'a', aim: 'Bulk', goals: goals, logs: logs, now: start.add(Duration(days: w * 7)), start: start).level;
    for (final d in pick) {
      for (var k = 0; k < sessionsPerDay; k++) {
        final t = start.add(Duration(days: w * 7 + d, hours: 7 + k * 4));
        // 4 sets per exercise; reps chosen so avg sets × reps / exercise = ratio × target.
        final per = ratio * LevelRules.target('Bulk', lv);
        final reps = (per / 4).round();
        for (var e = 0; e < lv.minExercises; e++) {
          for (var s = 0; s < 4; s++) {
            logs.add(SetLog('a', 'ex$e', 'm', reps, t.add(Duration(minutes: e * 10 + s))));
          }
        }
      }
    }
    {
      final st = levelOf(person: 'a', aim: 'Bulk', goals: goals, logs: logs, now: start.add(Duration(days: w * 7 + 7)), start: start);
      if (st.level == Level.beast) {
        beastWeek = w + 1;
        return (beastWeek, st.level, st.points);
      }
    }
  }
  final st = levelOf(person: 'a', aim: 'Bulk', goals: goals, logs: logs, now: start.add(Duration(days: weeks * 7)), start: start);
  return (-1, st.level, st.points);
}

void main() {
  // Weeks to Beast for each pace, within the planned windows.
  test('6 days normal volume: held by the minimum weeks, about 100', () => expect(sim(6, 1.0).$1, inInclusiveRange(100, 106)), timeout: const Timeout(Duration(minutes: 3)));
  test('3 days normal volume: about 3 years', () => expect(sim(3, 1.0).$1, inInclusiveRange(140, 170)));
  test('3 days light volume: about 4 years', () => expect(sim(3, 0.7).$1, inInclusiveRange(195, 235)));
  test('points chaser: never before week 100', () => expect(sim(5, 1.5, sessionsPerDay: 2).$1, inInclusiveRange(100, 104)));

  test('stop membership: 5 days notice before the payment date', () {
    expect(stopEndsOn(DateTime(2026, 4, 30), DateTime(2026, 5, 5)), DateTime(2026, 5, 5));
    expect(stopEndsOn(DateTime(2026, 5, 1), DateTime(2026, 5, 5)), DateTime(2026, 6, 5));
  });

  test('state from PIN', () {
    expect(stateOfPin('682030'), 'Kerala');
    expect(stateOfPin('560001'), 'Karnataka');
    expect(stateOfPin('12345'), isNull);
  });
}
