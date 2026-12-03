import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/logic/streak.dart';

void main() {
  // Thursday
  final now = DateTime(2026, 12, 3, 18);
  final monday = DateTime(2026, 11, 30);
  final goals = {DateTime(2026, 1, 5): 3};
  List<DateTime> week(int ago, int n) => [for (var i = 0; i < n; i++) addDays(monday, -7 * ago + i)];
  StreakState run(List<DateTime> v, {Set<DateTime> paused = const {}, Map<DateTime, int>? g}) =>
      computeStreak(visits: v, goals: g ?? goals, now: now, pausedWeeks: paused);

  test('no visits gives an empty streak and one starter freeze', () {
    final s = run([]);
    expect((s.weeks, s.done, s.toKeep, s.toGoal, s.freezes), (0, 0, 2, 3, 1));
  });
  test('unfinished current week does not break the streak', () {
    final s = run([...week(2, 3), ...week(1, 3), ...week(0, 1)]);
    expect((s.weeks, s.done), (2, 1));
  });
  test('two visits keep the streak even when the goal is missed', () {
    final s = run([...week(2, 2), ...week(1, 3), ...week(0, 2)]);
    expect((s.weeks, s.perfectWeeks, s.secured, s.perfect), (3, 1, true, false));
  });
  test('two scans on one day count once', () {
    expect(run([DateTime(2026, 12, 3, 7), DateTime(2026, 12, 3, 19)]).done, 1);
  });
  test('one freeze covers one missing visit', () {
    final s = run([...week(3, 3), ...week(2, 1), ...week(1, 3)]);
    expect((s.weeks, s.freezes), (2, 0));
    expect(s.frozenWeeks, {addDays(monday, -14)});
  });
  test('an empty week needs two freezes', () {
    expect(run([...week(3, 3), ...week(1, 3)]).weeks, 1);
    expect(run([for (var i = 3; i < 7; i++) ...week(i, 3), ...week(1, 3)]).weeks, 5);
  });
  test('paused week neither grows, breaks nor uses a freeze', () {
    final s = run([...week(3, 3), ...week(1, 3)], paused: {addDays(monday, -14)});
    expect((s.weeks, s.freezes), (2, 1));
  });
  test('changing the goal leaves finished weeks alone', () {
    final s = run([...week(2, 3), ...week(1, 3)], g: {...goals, monday: 5});
    expect((s.perfectWeeks, s.goal), (2, 5));
  });
  test('at risk only when every remaining day is needed', () {
    final sat = DateTime(2026, 12, 5, 9);
    expect(run([]).atRisk, isFalse);
    expect(computeStreak(visits: [], goals: goals, now: sat).atRisk, isTrue);
  });
  test('coming back soon after a missed plan is a bounce-back', () {
    final plan = [DateTime(2026, 11, 24)];
    expect(bounceBacks([DateTime(2026, 11, 26, 18)], plan, now), 1);
    expect(bounceBacks([DateTime(2026, 11, 24, 18)], plan, now), 0);
    expect(bounceBacks([DateTime(2026, 12, 2, 18)], plan, now), 0);
  });
  test('calendar highlights only the streak that is running', () {
    final s = run([...week(6, 3), ...week(2, 3), ...week(1, 2), ...week(0, 2)]);
    expect(s.streakWeeks, {monday, addDays(monday, -7), addDays(monday, -14)});
    expect(run([...week(1, 3), ...week(0, 1)]).streakWeeks, {addDays(monday, -7)});
  });
  test('league score caps extra days', () {
    expect(consistencyScore([for (var i = 0; i < 4; i++) ...week(i, 6)], goals, now), 100);
    expect(consistencyScore([for (var i = 0; i < 2; i++) ...week(i, 6)], goals, now), 50);
  });
}
