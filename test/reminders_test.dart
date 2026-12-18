import 'support/seed.dart';

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/data/level_workouts.dart';
import 'package:gymgen/logic/achievements.dart';
import 'package:gymgen/logic/reminders.dart';
import 'package:gymgen/logic/streak.dart';
import 'package:gymgen/models/models.dart';
import 'package:gymgen/state/app_state.dart';
import 'package:gymgen/widgets/common.dart';

void main() {
  // Thursday 3 Dec 2026, 6 PM. Iron Gym is closed on Sundays.
  var now = DateTime(2026, 12, 3, 18);
  AppState make() => AppState(demo: true, fixture: demoFixture, clock: () => now)..enter(Role.member);
  setUp(() => now = DateTime(2026, 12, 3, 18));

  /// Dev with visits only before this week, plus [thisWeek] days.
  AppState dev({List<DateTime> thisWeek = const []}) {
    final s = make();
    final monday = weekOf(now);
    s.me.visits
      ..removeWhere((v) => !v.isBefore(monday))
      ..addAll(thisWeek);
    s.me.intents.clear();
    return s;
  }

  group('wording', () {
    const f = NudgeFacts(name: 'Dev', goal: 4, done: 1, toKeep: 1, daysLeft: 2, weeks: 6, visits: 40, freezes: 1, left: 2, pct: 60, workout: 'Push day');
    test('placeholders are filled', () {
      for (final t in nudgeTemplates.where((t) => fits(t, f))) {
        expect('${fillNudge(t.title, f)} ${fillNudge(t.body, f)}', isNot(contains('{')), reason: t.id);
      }
      expect(fillNudge('{left} left in {workout}', f), '2 exercises left in Push day');
    });
    test('hopeful only: no blame words anywhere', () {
      final blame = RegExp(r'\b(fail|failed|lost|lose your|broke|broken|lazy|shame|disappoint|gave up)\b', caseSensitive: false);
      for (final t in nudgeTemplates) {
        expect(blame.hasMatch('${t.title} ${t.body}'), isFalse, reason: t.id);
      }
    });
    test('templates needing facts the person lacks are left out', () {
      const bare = NudgeFacts(name: 'New', goal: 3);
      final ids = nudgeTemplates.where((t) => fits(t, bare)).map((t) => t.id);
      expect(ids, isNot(contains('gd.promise')), reason: 'no reason given yet');
      expect(ids, isNot(contains('gd.identity')), reason: 'no streak yet');
      expect(ids, isNot(contains('gd.crew')));
      expect(ids, isNot(contains('lc.freeze')));
      for (final k in [Nudge.gymDay, Nudge.missedDay, Nudge.oneLeft, Nudge.weekStart, Nudge.finish]) {
        expect(nudgeTemplates.any((t) => t.kind == k && fits(t, bare)), isTrue, reason: '$k always has something to say');
      }
    });
  });

  group('choosing the wording per person', () {
    const f = NudgeFacts(name: 'Dev', goal: 4, weeks: 6, why: 'build muscle');
    final day = DateTime(2026, 12, 3);
    // A Random whose first draw skips exploration.
    Random steady() => Random(3);
    test('the wording that brought this person in wins', () {
      final stats = {
        'gd.small': NudgeStats(sent: 10, won: 8, last: day),
        'gd.promise': NudgeStats(sent: 10, won: 1, last: day),
        'gd.identity': NudgeStats(sent: 10, won: 2, last: day),
      };
      expect(steady().nextDouble(), greaterThanOrEqualTo(0.1));
      expect(pickNudge(Nudge.gymDay, f, stats, day, steady()).id, 'gd.small');
    });
    test('a line used yesterday rests while an equal one is fresh', () {
      final stats = {
        'gd.small': NudgeStats(sent: 4, won: 2, last: day.subtract(const Duration(days: 1))),
        'gd.promise': NudgeStats(sent: 4, won: 2, last: day.subtract(const Duration(days: 7))),
        'gd.identity': NudgeStats(sent: 4, won: 2, last: day),
      };
      expect(pickNudge(Nudge.gymDay, f, stats, day, steady()).id, 'gd.promise');
    });
    test('sometimes tries another', () {
      final seen = {
        for (var i = 0; i < 300; i++) pickNudge(Nudge.gymDay, f, {'gd.small': NudgeStats(sent: 50, won: 49, last: day)}, day, Random(i)).id,
      };
      expect(seen.length, greaterThan(1));
    });
    test('stats survive saving', () {
      final back = NudgeStats.fromJson(NudgeStats(sent: 3, opened: 2, won: 1, last: day).toJson());
      expect((back.sent, back.opened, back.won, back.last), (3, 2, 1, day));
    });
  });

  group('timing', () {
    test('an hour before the time they said, never before 6 AM', () {
      final d = DateTime(2026, 12, 4);
      expect(remindAt(d, said: '6:30 PM'), DateTime(2026, 12, 4, 17, 30));
      expect(remindAt(d, usualHour: 19), DateTime(2026, 12, 4, 18));
      expect(remindAt(d, usualHour: 6), DateTime(2026, 12, 4, 6));
    });
    test('usual days are the most visited weekdays, not closed ones', () {
      final visits = [
        for (final d in [23, 24, 25, 26, 27, 28, 29])
          for (final w in [0, -7, -14])
            if ([23, 25, 27, 29].contains(d)) DateTime(2026, 11, d + w, 18),
      ];
      expect(habitDays(visits, now, 3, {7}), {DateTime.monday, DateTime.wednesday, DateTime.friday});
    });
  });

  group('the streak cycle', () {
    test('a missed planned day brings hope, not blame', () {
      final s = dev(thisWeek: [DateTime(2026, 11, 30, 18)]);
      s.me.intents[DateTime(2026, 12, 2)] = (Going.coming, '6:00 PM');
      final n = s.habitNudge!;
      expect(n.kind, Nudge.missedDay);
      expect(n.id, startsWith('md.'));
    });
    test('one more visit keeps the streak, while days remain', () {
      now = DateTime(2026, 12, 4, 10);
      final s = dev();
      s.me.intents[DateTime(2026, 12, 3)] = (Going.rest, '');
      expect(s.habitNudge!.kind, Nudge.oneLeft);
    });
    test('the last open day says today keeps it', () {
      now = DateTime(2026, 12, 5, 10);
      final s = dev(thisWeek: [DateTime(2026, 11, 30, 18)]);
      final n = s.habitNudge!;
      expect(n.kind, Nudge.lastChance);
      expect(n.title, contains('week streak'));
    });
    test('a workout left half done gets a finish-strong nudge', () {
      now = DateTime(2026, 12, 3, 17);
      final s = dev(thisWeek: [DateTime(2026, 12, 3, 16, 50)]);
      final w = levelWorkouts(s.myLevel.level, s.me.aim).firstWhere((w) => w.exercises.length >= 3);
      s.logSet(w.exercises[0], 10);
      s.logSet(w.exercises[1], 10);
      now = DateTime(2026, 12, 3, 17, 40);
      final n = s.habitNudge!;
      expect(n.kind, Nudge.finish);
      expect(n.title, contains(w.title.replaceAll('\n', ' ')));
      expect(n.title, isNot(contains('\n')));
    });
    test('quiet when paused, after a visit, or with nothing to say', () {
      final s = dev(thisWeek: [DateTime(2026, 11, 30, 18), DateTime(2026, 12, 1, 18)]);
      expect(s.habitNudge, isNull, reason: 'the week is already safe');
      final p = dev();
      p.pauseFor('Illness');
      expect(p.habitNudge, isNull);
      expect(p.upcomingNudges(), isEmpty, reason: 'no gym-day reminders while ill');
    });
    test('a reminder that brings them in counts as a win for its wording', () {
      now = DateTime(2026, 12, 3, 9);
      final s = dev(thisWeek: [DateTime(2026, 11, 30, 18)]);
      s.me.intents[DateTime(2026, 12, 3)] = (Going.coming, '6:00 PM');
      final plan = s.upcomingNudges();
      final today = plan.firstWhere((p) => p.at.day == 3);
      expect(today.at, DateTime(2026, 12, 3, 17));
      s.planNudges(plan.map((p) => (id: p.id, at: p.at)));
      final id = today.id;
      now = DateTime(2026, 12, 3, 17, 10);
      s.planNudges(s.upcomingNudges().map((p) => (id: p.id, at: p.at)));
      expect(s.nudgeStats[id]!.sent, 1, reason: 'counted once its time passed');
      expect(s.checkInWith(s.deskCode()), CheckIn.done);
      expect(s.nudgeStats[id]!.won, 0, reason: 'ten minutes later they were already on the way');
      now = DateTime(2026, 12, 3, 18);
      s.me.visits.removeLast();
      expect(s.checkInWith(s.deskCode()), CheckIn.done);
      expect(s.nudgeStats[id]!.won, 1);
      s.nudgeOpened(id);
      expect(s.nudgeStats[id]!.opened, 1);
    });
  });

  group('gym-day reminders planned ahead', () {
    test('only on gym days, worded the same each time', () {
      now = DateTime(2026, 12, 3, 9);
      final s = dev();
      s.me.intents[DateTime(2026, 12, 4)] = (Going.rest, '');
      s.me.intents[DateTime(2026, 12, 5)] = (Going.coming, '7:00 AM');
      final a = s.upcomingNudges(), b = s.upcomingNudges();
      expect([for (final p in a) p.id], [for (final p in b) p.id]);
      expect(a.any((p) => p.at.day == 4), isFalse, reason: 'a rest day');
      expect(a.firstWhere((p) => p.at.day == 5).at, DateTime(2026, 12, 5, 6), reason: 'an hour before 7 AM');
      expect(a.every((p) => p.at.isAfter(now)), isTrue);
    });
    test('handed-over reminders count as sent once their time passes', () {
      final s = dev();
      s.planNudges([(id: 'gd.small', at: now.add(const Duration(hours: 1)))]);
      expect(s.nudgeStats['gd.small'], isNull);
      now = now.add(const Duration(hours: 2));
      s.planNudges(const []);
      expect(s.nudgeStats['gd.small']!.sent, 1);
    });
  });

  group('freezes, easy weeks and Iron Society', () {
    test('illness can be set any day; travel by Thursday', () {
      now = DateTime(2026, 12, 5, 10);
      final s = dev();
      s.pauseFor('Travel');
      expect(s.streak(s.me).paused, isFalse);
      s.pauseFor('Illness');
      expect((s.streak(s.me).paused, s.pausedFor), (true, 'Illness'));
      s.togglePause();
      expect((s.streak(s.me).paused, s.pausedFor), (false, null));
    });
    test('the backup plan after time away asks less this week only', () {
      final s = make();
      final goal = goalFor(weekOf(now), s.me.goals);
      now = s.me.lastVisit!.add(const Duration(days: 10));
      expect(s.canEasyWeek, isTrue);
      s.easyWeek();
      expect(goalFor(weekOf(now), s.me.goals), 2);
      expect(goalFor(addDays(weekOf(now), 7), s.me.goals), goal, reason: 'back to the old goal next week');
      expect(s.canEasyWeek, isFalse, reason: 'once a week');
    });
    test('four weeks in a row on plan is the Iron Society', () {
      final a = achievementsFor(
        visits: const [],
        st: computeStreak(visits: const [], goals: const {}, now: now),
        bounces: 0,
        friends: 0,
      ).firstWhere((a) => a.id == 'streak');
      expect((a.title, a.tiers.first), ('Iron Society', 4));
    });
  });

  test('taps are counted by control, without redrawing', () {
    final s = make();
    var redraws = 0;
    s.addListener(() => redraws++);
    Taps.record = s.used;
    addTearDown(() => Taps.record = null);
    Taps.wrap('button:Pay', () {})!();
    Taps.wrap('button:Pay', () {})!();
    s.used('row:Change plan');
    expect(s.usage, {'button:Pay': 2, 'row:Change plan': 1});
    expect(redraws, 0);
    expect(Taps.wrap('x', null), isNull, reason: 'a disabled control stays disabled');
  });
}
