import 'support/seed.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/models/models.dart';
import 'package:gymgen/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 3, 18);
  AppState make([SharedPreferences? p]) => AppState(demo: true, fixture: demoFixture, prefs: p, clock: () => now);

  group('referrals', () {
    test('invite, join, owner approves, both discounts apply once', () {
      final s = make()..enter(Role.member);
      expect(s.refer('Asha K', '12345'), isNotNull, reason: 'bad number');
      expect(s.refer('Copy', '90000 10000'), isNotNull, reason: 'already has an account');
      expect(s.refer('Asha K', '98765 00001'), isNull);
      expect(s.refer('Asha again', '9876500001'), isNotNull, reason: 'one invite per number');
      expect(s.myReferrals.first.state, ReferState.invited);
      expect(s.amountDue(s.me), 1200, reason: 'nothing off before approval');

      s.signOut();
      s.join(s.gymByCode('IRON24')!, 'Asha K', '9876500001', 3, plan: 'Monthly');
      final asha = s.me;
      final r = s.referrals.firstWhere((r) => r.name == 'Asha K');
      expect((r.state, r.joinedId), (ReferState.joined, asha.id));

      s.signOut();
      s.enter(Role.owner);
      expect(s.referralAsks.map((r) => r.name), containsAll(['Asha K', 'Kiran Paul']));
      s.approve(asha, true);
      s.decideReferral(r, true);
      final dev = s.person('me');
      expect(s.amountDue(asha), 720, reason: '40% off one month of 1200');
      expect(s.amountDue(dev), 1200, reason: 'the free month waits for the friend to pay');

      s.pay(asha, 'Cash');
      expect(s.amountDue(dev), 0, reason: 'a free month for referring, once the friend paid');
      s.pay(dev, 'Cash');
      expect(s.payments.where((p) => p.personId == asha.id).last.amount, 720);
      expect(s.amountDue(asha), 1200, reason: 'the discount is used once');
      expect(s.amountDue(dev), 1200, reason: 'the free month is used once');
    });
    test('only the owner decides, and the offer supports 5-100% incl. custom', () {
      final s = make()..enter(Role.member);
      final kiran = s.referrals.first;
      s.decideReferral(kiran, true);
      expect(kiran.state, ReferState.joined, reason: 'a member cannot approve');
      s.signOut();
      s.enter(Role.owner);
      s.setGymPay(referPct: 120);
      expect(s.gym.referPct, 40);
      s.setGymPay(referPct: 25);
      expect(s.gym.referPct, 25);
      s.setGymPay(referPct: 50);
      expect(s.gym.referPct, 50);
      s.decideReferral(kiran, false);
      expect(s.referralAsks, isEmpty);
      expect(s.amountDue(s.person('me')), 1200, reason: 'declined offers give nothing');
    });
    test('referrals survive a restart', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final s = make(prefs)..enter(Role.member);
      s.refer('Asha K', '9876500001');
      final again = make(prefs);
      expect(again.referrals.map((r) => r.name), containsAll(['Asha K', 'Kiran Paul']));
    });
  });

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
    final asked = s.me;
    s.enter(Role.owner, gym: asked.gymId);
    expect(s.requests.contains(asked), isTrue);
    s.approve(asked, true);
    expect(s.roster.contains(asked), isTrue);
  });
  test('one check-in a day, only with a live desk code', () {
    final s = make()..enter(Role.member);
    expect(s.checkIn(s.me), isFalse, reason: 'members cannot mark themselves in');
    expect(s.checkInWith(s.deskCode()), CheckIn.done);
    expect(s.checkInWith(s.deskCode()), CheckIn.already);
  });
  test('desk codes cannot be faked, reused later or taken to another gym', () {
    var t = DateTime(2026, 12, 3, 18);
    final s = AppState(demo: true, fixture: demoFixture, clock: () => t)..enter(Role.member);
    final code = s.deskCode();
    expect(s.checkInWith(code.replaceRange(code.length - 4, null, 'abcd')), CheckIn.notOurs);
    expect(s.checkInWith('hello'), CheckIn.notOurs);
    expect(s.checkInWith(code.replaceFirst(':iron:', ':pulse:')), CheckIn.otherGym);
    t = t.add(const Duration(hours: 7));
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
  test('owner adds and removes a trainer\'s clients', () {
    final s = make()..enter(Role.owner);
    final t = s.trainers.first;
    final m = s.roster.firstWhere((p) => !p.isTrainer && p.trainerId != t.id);
    s.assign(m, t.id);
    expect(s.clientsOf(t.id), contains(m));
    s.assign(m, null);
    expect(s.clientsOf(t.id), isNot(contains(m)));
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
  test('an owner number signs in to the owner page, even if saved as a member', () {
    final s = make();
    final g = s.gymByCode('pulse7 ')!;
    final o = s.people.firstWhere((p) => p.gymId == g.id && p.isOwner, orElse: () => s.people.firstWhere((p) => p.gymId == g.id));
    o.isOwner = true;
    expect(s.signInDemo(o.phone), isTrue);
    expect(s.role, Role.owner);
    expect(s.roster.contains(o), isFalse);
  });
  test('an entry fee needs a UPI reference before the request is sent', () {
    final s = make();
    final g = s.gymByCode('pulse7 ')!..entryFee = 500;
    final before = s.people.length;
    s.join(g, 'Fee Person', '98765 11111', 3);
    expect(s.people.length, before, reason: 'no reference, no request');
    s.join(g, 'Fee Person', '98765 11111', 3, entryRef: 'UTR123456');
    expect(s.people.length, before + 1);
    expect(s.payments.any((p) => p.amount == 500 && p.plan == 'Entry fee'), isTrue);
  });
  test('a trainer joins without plan or fee and still waits for the owner', () {
    final s = make();
    final g = s.gymByCode('pulse7 ')!
      ..entryFee = 500
      ..trainerCode = 'ABC234';
    final pays = s.payments.length;
    final before = s.people.length;
    s.join(g, 'Coach Person', '98765 22222', 3, asTrainer: true, trainerCode: 'WRONG1');
    expect(s.people.length, before, reason: 'wrong trainer code is refused');
    s.join(g, 'Coach Person', '98765 22222', 3, asTrainer: true, trainerCode: 'abc234');
    expect(s.people.length, before, reason: 'a trainer must pick the days they come in');
    expect(s.join(g, 'Coach Person', '98765 22222', 3, asTrainer: true, trainerCode: 'abc234', workDays: {1, 3, 5, 9}), isNull);
    expect(s.role, Role.trainer, reason: 'a trainer lands in trainer mode, not member');
    final t = s.people.firstWhere((p) => p.name == 'Coach Person');
    expect(t.workDays, {1, 3, 5}, reason: 'only real weekdays are kept');
    expect(Person.fromJson(t.toJson()).workDays, {1, 3, 5});
    expect(t.isTrainer && !t.approved && t.fee == 0 && t.plan.isEmpty, isTrue);
    expect(s.payments.length, pays, reason: 'no entry fee for a trainer');
    s.signOut();
    s.enter(Role.owner, gym: g.id);
    expect(s.requests.contains(t), isTrue);
    s.approve(t, false);
    expect(s.people.contains(t), isFalse, reason: 'owner can reject a fake trainer');
  });

  test('a declined member\'s entry fee moves to refunds until returned', () {
    final s = make();
    final g = s.gymByCode('pulse7 ')!..entryFee = 500;
    s.join(g, 'Refund Person', '98765 33333', 3, entryRef: 'UTR999888');
    final p = s.people.firstWhere((x) => x.name == 'Refund Person');
    s.signOut();
    s.enter(Role.owner, gym: g.id);
    s.approve(p, false);
    expect(s.payments.any((x) => x.personId == p.id && x.plan == 'Entry fee'), isFalse);
    expect(s.gymRefunds.length, 1);
    expect(s.gymRefunds.first.amount, 500);
    s.markRefunded(s.gymRefunds.first);
    expect(s.gymRefunds, isEmpty);
  });

  test('owner resets the trainer code', () {
    final s = make();
    final g = s.gymByCode('pulse7 ')!;
    s.enter(Role.owner, gym: g.id);
    s.resetTrainerCode();
    final a = s.gym.trainerCode;
    expect(a.length, 6);
    s.resetTrainerCode();
    expect(s.gym.trainerCode, isNot(a));
  });

  test('owner adds, renames and removes fee plans', () {
    final s = make()..enter(Role.owner);
    final before = s.gym.plans.length;
    s.addPlan('Student', 900, 2);
    expect(s.gym.plans['Student'], 900);
    expect(AppState.monthsOf('Student', s.gym), 2);
    s.addPlan('student', 500, 1);
    expect(s.gym.plans.length, before + 1);
    final used = s.roster.firstWhere((p) => !p.isTrainer).plan;
    s.renamePlan(used, 'Gold');
    expect(s.gym.plans.containsKey(used), isFalse);
    expect(s.roster.where((p) => p.plan == used), isEmpty);
    expect(s.roster.where((p) => p.plan == 'Gold'), isNotEmpty);
    s.removePlan('Gold');
    expect(s.gym.plans.containsKey('Gold'), isTrue);
    s.removePlan('Student');
    expect(s.gym.plans.containsKey('Student'), isFalse);
  });

  test('owner sets the entry fee', () {
    final s = make()..enter(Role.owner);
    s.setEntryFee(750);
    expect(s.gym.entryFee, 750);
    s.setEntryFee(60000);
    expect(s.gym.entryFee, 750);
    s.setEntryFee(0);
    expect(s.gym.entryFee, 0);
  });

  test('tapping the faces opens People on present', () {
    final s = make()..enter(Role.owner);
    s.openPresent();
    expect(s.tab, 1);
    expect(s.peoplePresent, isTrue);
  });

  test('a failed join says why instead of dropping back to login', () {
    final s = make();
    final g = s.gymByCode('pulse7 ')!..trainerCode = '';
    final before = s.people.length;
    final err = s.join(g, 'Coach Two', '98765 44444', 3, asTrainer: true, trainerCode: 'ANY123', workDays: {1});
    expect(err, contains('no trainer code'));
    expect(s.people.length, before);
    expect(s.signedIn, isFalse);
    expect(s.join(g, 'Copy', s.people.first.phone, 3, entryRef: 'UTR123456'), contains('already has an account'));
  });

  test('real build reloads its saved session after a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final a = make(prefs);
    final owner = a.people.first;
    a.signOut();
    expect(a.signInDemo(owner.phone), isTrue);
    final b = AppState(demo: false, prefs: prefs, clock: () => now);
    expect(b.people.length, a.people.length);
    expect(b.role, a.role);
    expect(b.meId, owner.id);
  });

  test('circle invites expire after 7 days and clear when invitee is removed or deleted', () {
    var clock = now;
    final s = AppState(demo: true, fixture: demoFixture, clock: () => clock)..enter(Role.member, gym: 'iron');
    final f1 = s.roster.firstWhere((p) => p.id != s.meId && !p.isTrainer);
    final f2 = s.roster.firstWhere((p) => p.id != s.meId && p.id != f1.id && !p.isTrainer);
    final orig = s.meId;
    for (final f in [f1, f2]) {
      s.meId = orig;
      s.askFriend(f);
      s.meId = f.id;
      s.answerFriend(s.person(orig!), true);
    }
    s.meId = orig;

    final c = s.addCrew('Morning Crew', [f1.id], requireApproval: true)!;
    expect(c.invited, [f1.id]);

    // Removing f1 clears their pending invite so the seat is freed.
    s.enter(Role.owner, gym: 'iron');
    s.removePerson(f1);
    expect(c.invited, isEmpty);

    // Inviting f2 expires after 7 days and frees the seat.
    s.enter(Role.member, gym: 'iron');
    expect(s.inviteToCircle(c, f2.id), isTrue);
    expect(c.invited, [f2.id]);
    clock = clock.add(const Duration(days: 8));
    s.pruneCircleInvites(c);
    expect(c.invited, isEmpty);
  });

  test('findGym never overwrites an already signed-in session', () async {
    final s = make();
    final g = s.gymByCode('pulse7')!;
    s.signOut();
    expect(s.join(g, 'Late User', '98765 11223', 3, entryRef: 'UTR999999'), isNull);
    expect(s.signedIn, isTrue);
    final meBefore = s.meId;
    await s.findGym('UNKNOWN');
    expect(s.signedIn, isTrue);
    expect(s.meId, meBefore);
  });
}
