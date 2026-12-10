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
  test('one check-in a day, only with a live desk code', () {
    final s = make()..enter(Role.member);
    expect(s.checkIn(s.me), isFalse, reason: 'members cannot mark themselves in');
    expect(s.checkInWith(s.deskCode()), CheckIn.done);
    expect(s.checkInWith(s.deskCode()), CheckIn.already);
  });
  test('desk codes cannot be faked, reused later or taken to another gym', () {
    var t = DateTime(2026, 12, 3, 18);
    final s = AppState(demo: true, clock: () => t)..enter(Role.member);
    final code = s.deskCode();
    expect(s.checkInWith(code.replaceRange(code.length - 4, null, 'abcd')), CheckIn.notOurs);
    expect(s.checkInWith('hello'), CheckIn.notOurs);
    expect(s.checkInWith(code.replaceFirst(':iron:', ':pulse:')), CheckIn.otherGym);
    t = t.add(const Duration(minutes: 5));
    expect(s.checkInWith(code), CheckIn.old, reason: 'a photo of an old code stops working');
  });
  test('no check-in on a closed day or after the grace days', () {
    final s = make()..enter(Role.member);
    s.offDays['iron'] = {DateTime(2026, 12, 3).weekday};
    expect(s.checkInWith(s.deskCode()), CheckIn.closed);
    s.offDays['iron'] = {7};
    s.me.due = DateTime(2026, 11, 1);
    expect(s.lapsed(s.me), isTrue);
    expect(s.checkInWith(s.deskCode()), CheckIn.lapsed);
    s.me.due = DateTime(2026, 11, 28);
    expect(s.inGrace(s.me), isTrue);
    expect(s.checkInWith(s.deskCode()), CheckIn.done, reason: 'inside the grace days they still get in');
  });
  test('a lapsed GymGen plan locks the owner, not the members', () {
    final s = make()..enter(Role.member);
    final weeks = s.streak(s.me).weeks;
    s.gym.status = GymStatus.readOnly;
    expect(s.checkInWith(s.deskCode()), CheckIn.done);
    expect(s.streak(s.me).weeks, greaterThanOrEqualTo(weeks));
    final o = make()..enter(Role.owner);
    o.gym.status = GymStatus.readOnly;
    o.broadcast('Hi', 'There', 'Everyone', false);
    expect(o.gymNews.any((n) => n.title == 'Hi'), isFalse);
  });
  test('late fee inside grace renews from the due date, so late days are not free', () {
    final s = make()..enter(Role.owner);
    s.pay(s.person('a3'), 'Cash');
    expect(s.person('a3').due, DateTime(2026, 12, 30));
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
