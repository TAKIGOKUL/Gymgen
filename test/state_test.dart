import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/models/models.dart';
import 'package:gymgen/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 3, 18);
  AppState make([SharedPreferences? p]) => AppState(demo: true, prefs: p, clock: () => now);

  test('each gym only sees its own data', () {
    final s = make()..enter(Role.owner, gym: 'pulse');
    expect(s.roster.every((p) => p.gymId == 'pulse'), isTrue);
    expect(s.gymPayments.every((p) => p.gymId == 'pulse'), isTrue);
    expect(s.gymNews.every((p) => p.gymId == 'pulse'), isTrue);
    expect(s.roster.length, 3);
  });
  test('joining needs approval', () {
    final s = make();
    s.join(s.gymByCode('pulse7 ')!, 'New Person', '98765 43210', 3);
    expect(s.me.approved, isFalse);
    expect(s.roster.contains(s.me), isFalse);
    s.approve(s.me, true);
    expect(s.me.approved, isFalse, reason: 'nobody can approve themselves');
    s.demoAcceptMe();
    expect(s.roster.contains(s.me), isTrue);
  });
  test('one check-in a day', () {
    final s = make()..enter(Role.member);
    expect(s.checkIn(s.me), isTrue);
    expect(s.checkIn(s.me), isFalse);
  });
  test('a read-only gym blocks changes but keeps history', () {
    final s = make()..enter(Role.member);
    final weeks = s.streak(s.me).weeks;
    s.gym.status = GymStatus.readOnly;
    expect(s.checkIn(s.me), isFalse);
    expect(s.streak(s.me).weeks, weeks);
  });
  test('late fee renews from today, early fee from the due date', () {
    final s = make()..enter(Role.owner);
    s.pay(s.person('a3'), 'Cash');
    expect(s.person('a3').due, DateTime(2027, 1, 3));
    s.pay(s.person('me'), 'UPI');
    expect(s.person('me').due, DateTime(2027, 1, 7));
    s.person('a1').due = DateTime(2027, 1, 31);
    s.pay(s.person('a1'), 'UPI');
    expect(s.person('a1').due, DateTime(2027, 2, 28));
  });
  test('removing a trainer tag frees their clients', () {
    final s = make()..enter(Role.owner);
    s.setTrainer(s.person('t1'), false);
    expect(s.person('me').trainerId, isNull);
  });
  test('state survives a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    make(p)
      ..enter(Role.member)
      ..setIntent(now, Going.coming, '6:30 PM')
      ..addToCart('p1', 2)
      ..checkout();
    final s = make(p);
    expect(s.role, Role.member);
    expect(s.intentOf(s.me, now), (Going.coming, '6:30 PM'));
    expect(s.myOrders.single.total, 4998);
  });
  test('money grouping', () => expect([money(999), money(11000), money(1234567)], ['999', '11,000', '12,34,567']));
}
