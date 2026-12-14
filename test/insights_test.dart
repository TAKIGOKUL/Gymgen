import 'support/seed.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/logic/insights.dart';
import 'package:gymgen/logic/streak.dart';
import 'package:gymgen/models/models.dart';
import 'package:gymgen/state/app_state.dart';

void main() {
  final now = DateTime(2026, 12, 3, 16); // Thursday
  final monday = DateTime(2026, 11, 30);
  final goals = {DateTime(2026, 1, 5): 4};
  Advice ask(List<DateTime> v, {DateTime? at, bool rest = false, String? planned, bool missed = false, List<Buddy> buddies = const []}) {
    final t = at ?? now;
    return nextMove(
      st: computeStreak(visits: v, goals: goals, now: t),
      visits: v,
      now: t,
      usual: '6:00 PM',
      restToday: rest,
      plannedAt: planned,
      missedPlan: missed,
      buddies: buddies,
    );
  }

  const arun = (id: 'a', name: 'Arun', time: '6:30 PM'), early = (id: 'b', name: 'Neha', time: '7:00 AM'), late = (id: 'c', name: 'Vishnu', time: '9:00 PM');
  List<DateTime> days(List<int> d, [int weeksAgo = 0]) => [for (final x in d) addDays(monday, x - 7 * weeksAgo).add(const Duration(hours: 18))];

  test('three days running means rest, even when buddies are coming', () {
    expect(ask(days([0, 1, 2]), buddies: [arun]).move, Move.rest);
    expect(
      ask(
        [
          ...days([1, 2]),
          now,
        ],
        buddies: [arun],
      ).move,
      Move.restTomorrow,
    );
  });
  test('offers the buddy closest to the usual time who has not started yet', () {
    final a = ask(days([0]), buddies: [early, late, arun]);
    expect((a.move, a.buddyId), (Move.join, 'a'));
    expect(ask(days([0]), buddies: [early]).move, Move.plan);
  });
  test('a streak at risk beats everything except an existing plan', () {
    final sat = DateTime(2026, 12, 5, 9);
    expect(ask([], at: sat, buddies: [late]).title, 'Today keeps your streak');
    expect(ask([], at: sat, planned: '6:00 PM').move, Move.none);
  });
  test('never offers a time that has already passed', () {
    final night = DateTime(2026, 12, 3, 21, 6), seven = DateTime(2026, 12, 3, 19);
    final a = ask(days([0]), at: night, buddies: [arun, late]);
    expect((a.move, a.time), (Move.planTomorrow, '6:00 PM'));
    expect(ask(days([0]), at: seven).time, '');
    expect(ask(days([0]), at: night, planned: '6:00 PM').title, 'Running late?');
    final sunday = ask([
      ...days([0, 2], 1),
      ...days([0, 2], 2),
      ...days([0]),
    ], at: DateTime(2026, 12, 6, 21));
    expect((sunday.move, sunday.time), (Move.plan, ''), reason: 'tomorrow would be too late for this week');
  });
  test('passed times are only hidden for today', () {
    final s = AppState(demo: true, fixture: demoFixture, clock: () => DateTime(2026, 12, 3, 21, 6));
    expect(s.timePassed(s.today, '6:30 PM'), isTrue);
    expect(s.timePassed(s.today, '9:30 PM'), isFalse);
    expect(s.timePassed(addDays(s.today, 1), '6:30 PM'), isFalse);
  });
  test('never pushes on a rest day', () => expect(ask(days([0]), rest: true, buddies: [arun]).move, Move.none));
  test('goal changes are suggested only on clear evidence', () {
    final over = [
      for (var w = 1; w <= 4; w++) ...days([0, 1, 2, 3, 4], w),
    ];
    final under = [
      for (var w = 1; w <= 4; w++) ...days([0, 1], w),
    ];
    expect(suggestedGoal(over, goals, now), 5);
    expect(suggestedGoal(under, goals, now), 3);
    expect(
      suggestedGoal(
        [
          for (var w = 1; w <= 4; w++) ...days([0, 1, 2, 3], w),
        ],
        goals,
        now,
      ),
      isNull,
    );
    expect(suggestedGoal(days([0, 1], 1), goals, now), isNull);
  });
  test('busy hours come from the same weekday, without today', () {
    final r = rushFor([
      now,
      for (var w = 1; w <= 4; w++) ...days([3], w),
      ...days([2], 1),
    ], now);
    expect((r.peak, r.hours[18 - Rush.from], r.usualByNow), (18, 1.0, 0.0));
  });
  test('owner list is ranked, shows each person once, and stays in one gym', () {
    final s = AppState(demo: true, fixture: demoFixture, clock: () => now)..enter(Role.owner);
    final n = s.needsYou;
    expect(n.first.kind, Need.join);
    expect({for (final x in n) x.person.id}.length, n.length);
    expect(n.every((x) => x.person.gymId == 'iron'), isTrue);
    expect(n.firstWhere((x) => x.person.id == 'a5').kind, Need.away, reason: 'say hello before asking for money');
  });
  test('a buddy gets at most one nudge a day, only from their own crew', () {
    final s = AppState(demo: true, fixture: demoFixture, clock: () => now)..enter(Role.member);
    final p = s.person('a7');
    p.visits.clear();
    expect(s.canNudge(p), isTrue);
    s.nudge(p);
    expect(s.canNudge(p), isFalse);
    expect(s.canNudge(s.person('a5')), isFalse, reason: 'not a crew mate or friend');
    expect(s.canNudge(s.person('a8')), isTrue, reason: 'a friend from outside the crews');
    expect(s.canNudge(s.person('a3')), isFalse, reason: 'resting');
  });
  test('trainer suggestion is the one with the fewest clients', () {
    expect((AppState(demo: true, fixture: demoFixture, clock: () => now)..enter(Role.owner)).lightestTrainer!.id, 't2');
  });
}
