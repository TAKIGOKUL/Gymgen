import 'support/seed.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/data/coach_lines.dart';
import 'package:gymgen/data/level_workouts.dart';
import 'package:gymgen/logic/levels.dart';
import 'package:gymgen/models/models.dart';
import 'package:gymgen/state/app_state.dart';

void main() {
  var now = DateTime(2026, 12, 3, 18);
  AppState make() => AppState(demo: true, fixture: demoFixture, clock: () => now);
  setUp(() => now = DateTime(2026, 12, 3, 18));

  group('six-level workouts', () {
    test('every level has its own sessions, ids resolve back', () {
      for (final l in Level.values) {
        final ws = levelWorkouts(l, 'Fit');
        expect(ws, isNotEmpty, reason: l.label);
        for (final w in ws) {
          expect(w.level, l.label);
          expect(w.exercises.length, greaterThanOrEqualTo(4));
          expect(workoutById(w.id, 'Fit')!.title, w.title);
        }
      }
    });

    test('levels climb: more sets or reps, longer rest, mostly new moves', () {
      for (var i = 1; i < Level.values.length; i++) {
        final lo = levelWorkout(Level.values[i - 1], 'full', 'Bulk');
        final hi = levelWorkout(Level.values[i], 'full', 'Bulk');
        final volLo = lo.exercises.first.sets * lo.exercises.first.reps;
        final volHi = hi.exercises.first.sets * hi.exercises.first.reps;
        expect(volHi > volLo || hi.exercises.first.rest > lo.exercises.first.rest, isTrue, reason: '${Level.values[i].label} vs below');
        final shared = hi.exercises.map((e) => e.name).toSet().intersection(lo.exercises.map((e) => e.name).toSet());
        expect(shared.length, lessThan(hi.exercises.length), reason: '${Level.values[i].label} repeats every move');
      }
    });

    test('each level has a program whose days exist', () {
      for (final l in Level.values) {
        final p = levelProgram(l);
        for (final id in p.workoutIds) {
          expect(workoutById(id, 'Lean'), isNotNull, reason: id);
        }
      }
    });

    test('unknown ids are null', () {
      expect(workoutById('push', 'Fit'), isNull);
      expect(workoutById('rookie-nope', 'Fit'), isNull);
    });
  });

  group('rest-screen coaching', () {
    test('looks back at the real set', () {
      expect(lookBack(name: 'Squat', done: 5, target: 10, kg: 40, timed: false), contains('Drop'));
      expect(lookBack(name: 'Squat', done: 10, target: 10, kg: 40, timed: false), contains('right on target'));
      expect(lookBack(name: 'Squat', done: 13, target: 10, kg: 40, timed: false), contains('Add 2 kg'));
    });
    test('looks ahead to the next set', () {
      expect(lookAhead(name: 'Row', cue: 'Pull to hip.', set: 3, sets: 3, newExercise: false), contains('Last set'));
      expect(lookAhead(name: 'Row', cue: 'Pull to hip.', set: 1, sets: 3, newExercise: true), startsWith('New move'));
    });
  });

  group('kudos and buddy activity', () {
    test('one kudos per person per day, and it counts', () {
      final s = make()..enter(Role.member);
      final b = s.buddies.first;
      s.logs.add(SetLog(b.id, 'Squat', 'Legs', 10, now.subtract(const Duration(hours: 2))));
      final a = s.buddyActivity().firstWhere((x) => x.p.id == b.id);
      expect(a.sets, greaterThanOrEqualTo(1));
      s.giveKudos(b, a.day);
      s.giveKudos(b, a.day);
      expect(s.kudoed(b, a.day), isTrue);
      expect(s.kudosOn(b, a.day), 1);
      expect(s.kudosThisWeek(b), 1);
    });
    test('kudos are plain strings, so the cloud merge unions them', () {
      final s = make()..enter(Role.member);
      final b = s.buddies.first;
      s.giveKudos(b, s.today);
      expect(s.kudos, contains('me|${b.id}|${s.today.toIso8601String().substring(0, 10)}'));
      s.giveKudos(s.me, s.today);
      expect(s.kudos.length, 1, reason: 'no kudos to yourself');
    });
  });

  group('classes and waitlist', () {
    test('full class waitlists, a cancel moves the first one up and tells them', () {
      final s = make()..enter(Role.owner);
      s.addClass('Yoga', now.add(const Duration(days: 1)).weekday, 18 * 60, 45, 1);
      final k = s.gymClasses.single;
      final d = s.nextRun(k);
      s.enter(Role.member);
      s.book(k, d);
      final other = s.members.firstWhere((p) => p.id != 'me' && p.gymId == 'iron');
      s.meId = other.id;
      s.book(k, d);
      expect(s.roll(k, d), ['me', other.id]);
      s.meId = 'me';
      s.cancelBooking(k, d);
      expect(s.roll(k, d), [other.id]);
      expect(s.news.last.to, {other.id});
    });
    test('only the owner adds or removes classes', () {
      final s = make()..enter(Role.member);
      s.addClass('HIIT', 1, 600, 30, 10);
      expect(s.gymClasses, isEmpty);
    });
  });

  group('owner desk', () {
    test('a reminder goes once a day per kind', () {
      final s = make()..enter(Role.owner);
      final late = s.members.where(s.overdue).toList();
      if (late.isEmpty) return;
      expect(s.remindPeople(late, 'fee', 'Fee', 'Pay'), late.length);
      expect(s.remindPeople(late, 'fee', 'Fee', 'Pay'), 0);
      expect(s.remindedToday('fee'), isTrue);
    });
    test('members away 10+ days are flagged', () {
      final s = make()..enter(Role.owner);
      for (final p in s.awayFor()) {
        expect(s.daysAway(p), greaterThanOrEqualTo(10));
      }
    });
  });

  group('membership', () {
    test('stop shows Leaving, tells the owner, undo clears it', () {
      final s = make()..enter(Role.member);
      final end = s.stopMembership(s.me);
      expect(s.leaving.map((p) => p.id), contains('me'));
      expect(s.news.last.title, contains('is leaving'));
      expect(end.isAfter(now), isTrue);
      s.undoStopMembership(s.me);
      expect(s.me.endsOn, isNull);
    });
    test('an ended membership settles as left', () {
      final s = make()..enter(Role.member);
      s.stopMembership(s.me);
      now = s.me.endsOn!.add(const Duration(days: 1));
      s.settleEndedMemberships();
      expect(s.me.leftOn, isNotNull);
    });
  });

  group('trainer tools', () {
    test('light, adherence and program', () {
      final s = make()..enter(Role.trainer);
      final p = s.clientsOf(s.meId!).first;
      expect([0, 1, 2], contains(s.lightOf(p)));
      expect(s.adherence(p), inInclusiveRange(0, 100));
      final ids = levelWorkouts(s.levelFor(p).level, p.aim).map((w) => w.id).take(2).toList();
      s.assignProgram(p, ids);
      expect(p.program, ids);
      expect(s.news.last.to, {p.id});
    });
    test('a member cannot assign programs', () {
      final s = make()..enter(Role.member);
      s.assignProgram(s.me, ['rookie-full']);
      expect(s.me.program, isEmpty);
    });
  });
}
