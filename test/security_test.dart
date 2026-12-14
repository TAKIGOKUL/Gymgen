import 'support/seed.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/models/models.dart';
import 'package:gymgen/state/app_state.dart';

void main() {
  final now = DateTime(2026, 12, 3, 18);
  AppState as(Role r, {String gym = 'iron'}) => AppState(demo: true, fixture: demoFixture, clock: () => now)..enter(r, gym: gym);
  String dump(AppState s) => [
    for (final p in s.people) p.toJson(),
    for (final n in s.news) n.toJson(),
    for (final p in s.payments) p.toJson(),
    for (final c in s.crews) c.toJson(),
    for (final g in s.gyms) g.status,
  ].toString();

  /// Every owner-only action. Add new ones here.
  final ownerOnly = <String, void Function(AppState, Person)>{
    'approve': (s, p) => s.approve(s.people.firstWhere((x) => !x.approved), true),
    'decline': (s, p) => s.approve(s.people.firstWhere((x) => !x.approved), false),
    'addMember': (s, p) => s.addMember('X Y', '9000000000', 'Monthly'),
    'setPlan': (s, p) => s.setPlan(p, 'Quarterly'),
    'setTrainer': (s, p) => s.setTrainer(p, !p.isTrainer),
    'assign': (s, p) => s.assign(p, 't2'),
    'broadcast': (s, p) => s.broadcast('a', 'b', 'Everyone', true),
    'pay for someone else': (s, p) => s.pay(p, 'Cash'),
    'check in someone else': (s, p) => s.checkIn(p),
    'remove someone': (s, p) => s.removePerson(p),
    'ban instants': (s, p) => s.banInstants(p, now.add(const Duration(days: 7))),
    'unban instants': (s, p) => s.unbanInstants(p),
  };

  for (final e in ownerOnly.entries) {
    for (final r in [Role.member, Role.trainer]) {
      test('${r.name} cannot: ${e.key}', () {
        final s = as(r), before = dump(s);
        e.value(s, s.person('a3'));
        expect(dump(s), before);
      });
    }
  }

  test('an owner cannot change another gym', () {
    final s = as(Role.owner, gym: 'pulse'), before = dump(s), p = s.person('a3');
    s
      ..setPlan(p, 'Monthly')
      ..setTrainer(p, true)
      ..assign(p, 'bt')
      ..pay(p, 'Cash')
      ..checkIn(p)
      ..approve(s.person('r1'), true);
    expect(dump(s), before);
  });
  test('a member cannot mark their own fee as paid in cash', () {
    final s = as(Role.member), before = dump(s);
    s.pay(s.me, 'Cash');
    expect(dump(s), before);
  });
  test('a trainer can only write notes for their own clients', () {
    final s = as(Role.trainer)..setNote(AppState(demo: true, fixture: demoFixture, clock: () => now).person('a1'), 'x');
    s.setNote(s.person('a4'), 'not my client');
    expect(s.person('a4').note, '');
    s.setNote(s.person('a1'), 'mine');
    expect(s.person('a1').note, 'mine');
  });
  test('only crew members can post, and crews stay inside one gym', () {
    final s = as(Role.member), other = s.crews.firstWhere((c) => c.gymId == 'pulse'), n = other.chat.length;
    s.send(other, 'hello');
    expect(other.chat.length, n);
    expect(s.addCrew('Mixed', ['b1']), isNull);
  });
  test('a person who is not accepted yet cannot act', () {
    final s = AppState(demo: true, fixture: demoFixture, clock: () => now);
    s.join(s.gyms.first, 'New One', '9000000000', 99);
    expect(s.me.goals.values.single, 6, reason: 'capped at the gym open days, Ironyard closes Sundays');
    expect(s.checkIn(s.me), isFalse);
    expect(s.addCrew('Mine', ['a1']), isNull);
  });
  test('text is cleaned and limited', () {
    expect(clean('  a\u0000b\u202Ec  ', 10), 'abc');
    expect(clean('x' * 900, 500).length, 500);
    expect(clean('line\nbreak', 20), 'line\nbreak');
    expect(clean('💪' * 5, 2), '💪💪');
  });
  test('shop quantities are limited and unknown products ignored', () {
    final s = as(Role.member)
      ..addToCart('p1', 999)
      ..addToCart('nope')
      ..addToCart('w1', -5);
    expect(s.cart, {'p1': 20});
  });
  test('without the demo switch there is no sample data and no role bypass', () {
    final s = AppState(demo: false, clock: () => now)..enter(Role.owner);
    expect(s.signedIn, isFalse);
    expect(s.people, isEmpty);
  });
}
