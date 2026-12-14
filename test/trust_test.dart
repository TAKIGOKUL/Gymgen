import 'support/seed.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/logic/streak.dart';
import 'package:gymgen/models/models.dart';
import 'package:gymgen/state/app_state.dart';

void main() {
  var now = DateTime(2026, 12, 3, 10);
  AppState make() => AppState(demo: true, fixture: demoFixture, clock: () => now);
  setUp(() => now = DateTime(2026, 12, 3, 10));

  group('money', () {
    test('a claim settles exactly the plan and amount that was paid', () {
      final s = make()..enter(Role.member);
      final plan = s.me.plan, amount = s.amountDue(s.me), was = s.me.due;
      s.claimPaid('123456789012');
      s.setPlan(s.me, 'Yearly');
      expect(s.me.plan, plan, reason: 'no plan change while a claim waits');
      s.signOut();
      s.enter(Role.owner);
      final c = s.gymClaims.single;
      s.settleClaim(c, true);
      expect(c.state, ClaimState.confirmed);
      final paid = s.payments.last;
      expect((paid.plan, paid.amount, paid.ref), (plan, amount, '123456789012'));
      expect(s.person(c.personId).due.isAfter(was), isTrue);
    });
    test('a double tap records one payment', () {
      final s = make()..enter(Role.owner);
      final p = s.members.firstWhere((p) => !p.isTrainer && p.approved);
      final before = s.payments.length;
      expect(s.pay(p, 'Cash'), isTrue);
      expect(s.pay(p, 'Cash'), isFalse);
      expect(s.payments.length, before + 1);
    });
    test('due dates keep their day of the month', () {
      expect(AppState.addMonths(DateTime(2027, 1, 31), 1), DateTime(2027, 2, 28));
      expect(AppState.addMonths(DateTime(2027, 2, 28), 1, day: 31), DateTime(2027, 3, 31));
    });
  });

  test('a deleted member shows as "Deleted member" instead of crashing', () {
    final s = make()..enter(Role.owner);
    expect(s.person('nobody').name, 'Deleted member');
    expect(s.personOrNull('nobody'), isNull);
  });

  test('a freeze pauses every calendar week it touches', () {
    now = DateTime(2026, 12, 3, 10); // a Thursday
    final s = make()..enter(Role.owner);
    final p = s.members.firstWhere((p) => !p.isTrainer && p.approved && !s.frozen(p));
    p.pausedWeeks.clear();
    s.freeze(p, 1);
    expect(p.pausedWeeks, {weekOf(now), weekOf(now.add(const Duration(days: 7)))});
  });

  group('leagues', () {
    test('only people who joined are ranked', () {
      final s = make()..enter(Role.member);
      final rows = s.leagueRows(s.me);
      expect(rows.every((r) => r.$1.id == s.meId || s.leagueIds.contains(r.$1.id)), isTrue);
      final other = rows.firstWhere((r) => r.$1.id != s.meId).$1;
      s.leagueIds.remove(other.id);
      expect(s.leagueRows(s.me).any((r) => r.$1.id == other.id), isFalse);
    });
    test('a paused week does not lower the score', () {
      final monday = weekOf(now);
      final visits = [
        for (var w = 1; w <= 3; w++) ...[monday.subtract(Duration(days: 7 * w)), monday.subtract(Duration(days: 7 * w - 2))],
      ];
      final goals = {monday: 2};
      expect(consistencyScore(visits, goals, now), 75);
      expect(consistencyScore(visits, goals, now, paused: {monday}), 100);
    });
  });

  test('at most three habit reminders a week, never after 9 PM', () {
    final s = make()..enter(Role.member);
    for (var i = 0; i < 3; i++) {
      s.pushed.add(DateTime(2026, 11, 30 + i, 9));
    }
    final plan = s.upcomingNudges(days: 4).where((p) => !p.id.startsWith('fee'));
    expect(plan.where((p) => weekOf(p.at) == weekOf(now)), isEmpty);
    expect(plan.every((p) => p.at.hour < 21 && p.at.hour >= 6), isTrue);
  });

  test('a like tells the poster, and the poster sees who viewed', () {
    final s = make()..enter(Role.member, gym: 'iron');
    final me = s.meId!;
    final other = s.members.firstWhere((p) => p.id != me).id;
    final it = Instant('itest', s.gymId, me, now, caption: 'Leg day', seenBy: {me, other}, likedBy: {other});
    s.instants.add(it);
    final a = s.dueAlerts().where((a) => a.key == 'lk:itest:$other').single;
    expect(a.title, '❤️ ${s.person(other).name} liked your instant');
    expect(a.route, 'instant:itest');
    final v = s.instantViewers(it);
    expect(v.map((v) => v.who.id), [other]);
    expect(v.single.liked, isTrue);
  });

  test('owner removing instant alerts member, banning blocks posting until date', () {
    final s = make()..enter(Role.member, gym: 'iron');
    final me = s.meId!;
    final it = Instant('irem', s.gymId, me, now, caption: 'Gym shot');
    s.instants.add(it);
    s.signOut();
    s.enter(Role.owner, gym: 'iron');
    s.removeInstant(it);
    expect(it.removed, isTrue);
    expect(s.news.any((n) => n.to?.contains(me) == true && n.title.contains('Instant removed')), isTrue);

    s.banInstants(s.person(me), now.add(const Duration(days: 7)));
    s.signOut();
    s.enter(Role.member, gym: 'iron');
    expect(s.instantBanned(s.me), isTrue);
    expect(s.canPostInstant, isFalse);
    expect(s.postInstant('/tmp/x.jpg'), isFalse);

    s.signOut();
    s.enter(Role.owner, gym: 'iron');
    s.unbanInstants(s.person(me));
    expect(s.instantBanned(s.person(me)), isFalse);
  });

  test('plan switching blocked when overdue, custom referral pct allowed, and undo restores approval/removal', () {
    final s = make()..enter(Role.owner, gym: 'iron');
    final a3 = s.person('a3'); // dueIn == -3 (overdue)
    final oldPlan = a3.plan;
    s.setPlan(a3, 'Yearly');
    expect(a3.plan, oldPlan, reason: 'cannot switch plans while overdue');

    s.setGymPay(referPct: 25);
    expect(s.gym.referPct, 25);

    final req = s.requests.first;
    s.approve(req, false);
    expect(s.people.contains(req), isFalse);
    expect(s.toastSeconds, 10);
    s.toastAction!.$2();
    expect(s.people.contains(req), isTrue);
    expect(req.approved, isFalse);

    final target = s.members.firstWhere((m) => m.id != 'me');
    s.removePerson(target);
    expect(s.people.contains(target), isFalse);
    expect(s.toastSeconds, 10);
    s.toastAction!.$2();
    expect(s.people.contains(target), isTrue);
  });

  test('deleteMe wipes account data for member and owner', () {
    final s = make()..enter(Role.member, gym: 'iron');
    final id = s.meId!;
    s.deleteMe();
    expect(s.signedIn, isFalse);
    expect(s.personOrNull(id), isNull);

    final o = make()..enter(Role.owner, gym: 'iron');
    o.me.isOwner = true;
    o.deleteMe();
    expect(o.signedIn, isFalse);
    expect(o.gyms.any((g) => g.id == 'iron'), isFalse);
  });

  test('perMonth uses custom plan duration and addMember validates/normalizes phone', () {
    final s = make()..enter(Role.owner, gym: 'iron');
    s.addPlan('SixPack', 6000, 6);
    expect(s.perMonth('SixPack'), 1000);

    final before = s.people.length;
    s.addMember('Bad Phone', '123', 'Monthly');
    expect(s.people.length, before);
    s.addMember('Fresh User', '+91 98112 23344', 'Monthly');
    expect(s.people.length, before + 1);
    expect(s.people.last.phone, '9811223344');
    // Duplicate phone is rejected.
    s.addMember('Dup User', '9811223344', 'Monthly');
    expect(s.people.length, before + 1);
  });
}
