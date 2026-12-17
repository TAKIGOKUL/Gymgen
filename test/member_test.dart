import 'support/seed.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/features/auth/auth.dart';
import 'package:gymgen/logic/achievements.dart';
import 'package:gymgen/logic/comeback.dart';
import 'package:gymgen/logic/fit.dart';
import 'package:gymgen/models/models.dart';
import 'package:gymgen/logic/streak.dart';
import 'package:gymgen/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  var now = DateTime(2026, 12, 3, 18);
  AppState make([SharedPreferences? p]) => AppState(demo: true, fixture: demoFixture, prefs: p, clock: () => now);
  setUp(() => now = DateTime(2026, 12, 3, 18));

  group('comeback and promises', () {
    ({String title, String body})? at(int days, {int visits = 30}) =>
        comeback(daysAway: days, visits: visits, bestWeeks: 6, badges: 4, aim: 'Bulk', why: {'Build muscle'}, goal: 4);
    test('quiet in the first week and after six weeks', () {
      expect(at(6), isNull);
      expect(at(comebackStopDays), isNull);
      expect(at(10, visits: 0), isNull, reason: 'never came, nothing to come back to');
    });
    test('each week asks for less', () {
      expect(at(9)!.body, contains('30 visits, 4 badges and a best streak of 6 weeks'));
      expect(at(9)!.body, contains('You started to build muscle'));
      expect(at(20)!.body, contains('Muscle comes back faster'));
      expect(at(20)!.body, contains('Trust the process'));
      expect(at(30)!.body, contains('Plan 2 light sessions this week, not 4'));
    });
    test('a member away ten days sees it on You and once as an alert', () {
      final s = make()..enter(Role.member);
      expect(s.myComeback, isNull, reason: 'Dev trains this week');
      now = s.me.lastVisit!.add(const Duration(days: 10));
      final back = s.myComeback!;
      expect(back.title, '💚 Your progress is still here');
      expect(s.dueAlerts().where((a) => a.key.startsWith('cb:')), isEmpty, reason: 'sent as an Android alarm instead');
      final last = s.me.lastVisit!;
      now = DateTime(last.year, last.month, last.day + 13, 7);
      final plan = s.upcomingNudges();
      expect(plan.map((p) => p.id), ['cb.14'], reason: 'only the welcome-back message, on the day it changes');
      expect((plan.single.title, plan.single.route), ('🌱 Start small. It still counts', 'tab:You'));
    });
    test('promises are quoted back; reminders wait for a yes', () {
      final s = make();
      s.join(s.gymByCode('IRON24')!, 'New Person', '9876543210', 4);
      expect(s.askPermission, isFalse, reason: 'not before they commit');
      s.commitTo({'Lose weight', 'Not a reason'});
      expect(s.me.why, {'Lose weight'});
      expect(s.promise(s.me), ' You promised 4 days a week to lose weight.');
      s.answerRemind(false);
      expect((s.askPermission, s.streakAlerts), (false, false));
      s.answerRemind(true);
      expect((s.askPermission, s.streakAlerts), (true, true));
      final old = make()..enter(Role.member);
      expect(old.askPermission, isTrue, reason: 'members from before are asked as the app opens');
    });
  });

  group('milestone badges', () {
    AppState tenthVisitToday() {
      final s = make()..enter(Role.member);
      s.me.visits
        ..clear()
        ..addAll([for (var i = 0; i < 9; i++) DateTime(2026, 11, 9 + i, 18)])
        ..add(DateTime(2026, 12, 3, 17));
      return s;
    }

    test('a tier reached this week is offered once; old ones never', () {
      final s = tenthVisitToday();
      final fresh = s.newBadge!;
      expect((fresh.id, fresh.tier), ('visits', 2));
      s.keepBadge(fresh);
      expect(s.newBadge?.id, isNot('visits'), reason: 'put aside, not offered again');
      now = DateTime(2026, 12, 20, 18);
      final later = make()..enter(Role.member);
      expect(later.newBadge, isNull, reason: 'no new tier in the last week');
    });
    test('shared to the crew, cheered by crewmates, not by yourself', () {
      final s = tenthVisitToday();
      s.shareBadge(s.newBadge!);
      final crew = s.myCrews.first;
      final m = crew.chat.last;
      expect((m.badge, m.text), ('visits:2', 'Dev earned Turned up ×2'));
      expect(s.badgeOfMessage(m)!.value, 10);
      s.cheer(crew, m);
      expect(m.cheers, isEmpty, reason: 'no cheering your own badge');
      s.meId = crew.members.firstWhere((id) => id != 'me' && !s.person(id).isTrainer);
      s.cheer(crew, m);
      expect(m.cheers, {s.meId});
      s.cheer(crew, m);
      expect(m.cheers, isEmpty, reason: 'tap again to take it back');
      final back = Message.fromJson(jsonDecode(jsonEncode((Message('me', 'x', now, badge: 'visits:2', cheers: {'a7'})).toJson())));
      expect(back.badge, 'visits:2');
      expect(back.cheers, {'a7'}, reason: 'cheers are saved');
    });
  });

  group('leagues by level', () {
    test('a league holds only one gym and one level', () {
      final s = make();
      final rows = s.leagueRows(s.me);
      expect(rows.map((r) => r.$1.level).toSet(), {'Intermediate'});
      expect(rows.map((r) => r.$1.gymId).toSet(), {'iron'});
      expect(rows.any((r) => r.$1.isTrainer), isFalse);
      expect(rows.length, greaterThan(1), reason: 'the demo league has rivals');
    });
    test('changing level moves you to that league', () {
      final s = make();
      s.me.level = 'Advanced';
      final rows = s.leagueRows(s.me);
      expect(rows.map((r) => r.$1.id), ['me'], reason: 'nobody else at Iron is advanced');
    });
    test('ranked best first on your own goal', () {
      final s = make();
      final scores = [for (final r in s.leagueRows(s.me)) r.$2];
      expect(scores, [...scores]..sort((a, b) => b - a));
    });
  });

  group('phone number is the login', () {
    test('one account per number, however it is typed', () {
      final s = make();
      expect(AppState.phoneKey('+91 90000-10000'), '9000010000');
      expect(s.byPhone('+91 90000 10000')!.id, 'me');
      s.join(s.gymByCode('IRON24')!, 'Copy Cat', '9000010000', 3);
      expect(s.signedIn, isFalse, reason: 'number already used');
      expect(AppState.validPhone('12345'), isFalse);
      expect(AppState.validPhone('5000010000'), isFalse, reason: 'Indian mobiles start with 6 to 9');
    });
    test('gym codes match local gyms in any case and reject unknown ones', () async {
      SharedPreferences.setMockInitialValues({});
      final o = make(await SharedPreferences.getInstance());
      final code = o.gyms.first.code;
      expect((await o.findGym(' ${code.toLowerCase()} '))?.code, code);
      expect(await o.findGym('ZZZ99'), isNull);
    });

    test('a cloud restore without me/gym/role still opens the owner app', () async {
      SharedPreferences.setMockInitialValues({});
      final p = await SharedPreferences.getInstance();
      final o = make(p), g = o.people.first.gymId;
      o.people.add(Person(id: 'own2', gymId: g, name: 'Owner', phone: '9000000002', plan: '', fee: 0, due: o.people.first.due, isOwner: true));
      o.signInDemo('9000000002');
      final j = Map<String, dynamic>.from(jsonDecode(p.getString('gymgen.v2')!))..remove('me')..remove('gym')..remove('role');
      await p.setString('gymgen.v2', jsonEncode(j));
      final s = make(p);
      expect(s.byPhone('9000000002')?.isOwner, isTrue, reason: 'restored people must survive the load');
      expect(s.signInDemo('9000000002'), isTrue);
      expect((s.role, s.gymId), (Role.owner, g));
    });
    test('signing in picks the right gym and role', () {
      final s = make();
      expect(s.signInDemo('90000 10037'), isTrue);
      expect((s.meId, s.role, s.gymId), ('t1', Role.trainer, 'iron'));
      expect(s.splashDone, isFalse, reason: 'the opening screen shows after signing in');
      expect(make().signInDemo('9999999999'), isFalse);
      final o = make(), g = o.people.first.gymId;
      final owner = Person(id: 'own1', gymId: g, name: 'Owner', phone: '9000000001', plan: '', fee: 0, due: o.people.first.due, isOwner: true);
      o.people.add(owner);
      expect(o.signInDemo(owner.phone), isTrue);
      expect((o.meId, o.role, o.gymId), (owner.id, Role.owner, owner.gymId), reason: "an owner's number opens the owner app");
    });
    test('the plan chosen at sign-up is kept', () {
      final s = make();
      s.join(s.gymByCode('IRON24')!, 'New Person', '9876543210', 3, plan: 'Quarterly');
      expect((s.me.plan, s.me.fee, s.me.phone), ('Quarterly', 3200, '9876543210'));
    });
  });

  test("members change their own plan, never someone else's", () {
    final s = make()..enter(Role.member);
    s.setPlan(s.me, 'Yearly');
    expect((s.me.plan, s.me.fee), ('Yearly', 11000));
    s.setPlan(s.person('a1'), 'Yearly');
    expect(s.person('a1').plan, 'Monthly');
    s.setPlan(s.me, 'Weekly');
    expect(s.me.plan, 'Yearly', reason: 'not a plan this gym sells');
    expect(s.perMonth('Yearly'), 917);
  });

  group('friends', () {
    test('a request needs the other person to accept', () {
      final s = make()..enter(Role.member);
      final rohit = s.person('a7');
      s.askFriend(rohit);
      expect((s.isFriend(rohit), s.askedThem(rohit)), (false, true));
      expect(s.canAskFriend(rohit), isFalse, reason: 'no repeat requests');
      s.meId = 'a7';
      expect(s.askedMe.map((p) => p.id), contains('me'));
      s.answerFriend(s.person('me'), true);
      s.meId = 'me';
      expect(s.isFriend(rohit), isTrue);
    });
    test('asking someone who already asked you makes you friends', () {
      final s = make()..enter(Role.member);
      s.askFriend(s.person('a6'));
      expect(s.isFriend(s.person('a6')), isTrue);
      expect(s.askedMe, isEmpty);
    });
    test('only people from your own gym', () {
      final s = make()..enter(Role.member);
      expect(s.canAskFriend(s.person('b1')), isFalse);
      s.askFriend(s.person('b1'));
      expect(s.friendAsks.any((k) => k.contains('b1')), isFalse);
    });
    test('home list has crew mates and friends once each', () {
      final s = make()..enter(Role.member);
      final ids = s.buddies.map((p) => p.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(ids, containsAll(['a1', 'a8', 't1']));
      expect(ids, isNot(contains('me')));
      final first = s.buddies.first;
      expect(s.inNow(first) || s.intentOf(first, s.today).$1 == Going.coming, isTrue, reason: 'people at the gym or coming come first');
    });
  });

  group('notifications', () {
    test('read and archive change the bell count', () {
      final s = make()..enter(Role.member);
      final pinned = s.inbox.firstWhere((n) => n.pinned);
      final before = s.unread;
      expect(before, 2, reason: 'one announcement and one friend request (no persistent fee notice)');
      s.markRead(pinned);
      expect(s.unread, before - 1);
      s.markRead(pinned, false);
      s.archive(pinned);
      expect((s.unread, s.inbox.contains(pinned), s.archived.contains(pinned)), (before - 1, false, true));
      s.archive(pinned, false);
      expect(s.inbox.contains(pinned), isTrue);
    });
    test("nobody can archive another gym's announcement", () {
      final s = make()..enter(Role.member);
      final other = s.news.firstWhere((n) => n.gymId == 'pulse');
      s.archive(other);
      expect(other.archivedBy, isEmpty);
    });
  });

  group('instants', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('instants'));
    tearDown(() => dir.deleteSync(recursive: true));
    String photo(String name) => (File('${dir.path}/$name.jpg')..writeAsBytesSync([1, 2, 3])).path;

    test('only your gym sees them, and only for 48 hours', () {
      final s = make()..enter(Role.member);
      final ids = s.instantGroups.expand((g) => g).map((i) => i.id).toSet();
      expect(ids, {'i1', 'i2', 'i3', 'i6'}, reason: 'i4 is 50 hours old, i5 is another gym, i6 is the gym itself');
      now = now.add(const Duration(hours: 29));
      expect(s.instantGroups.expand((g) => g).map((i) => i.id).toSet(), {'i1', 'i6'}, reason: 'i2 and i3 pass 48 hours');
    });
    test('three per 48 hours, and deleting does not reset it', () {
      final s = make()..enter(Role.member);
      final a = photo('a');
      expect([s.postInstant(a), s.postInstant(photo('b')), s.postInstant(photo('c'))], [true, true, true]);
      expect(s.instantsLeft, 0);
      s.removeInstant(s.instants.firstWhere((i) => i.personId == 'me'));
      expect(File(a).existsSync(), isFalse, reason: 'deleted from the phone');
      expect(s.postInstant(photo('d')), isFalse);
      expect(s.nextInstantSlot, now.add(AppState.instantLife));
      now = now.add(const Duration(hours: 48, minutes: 1));
      expect(s.postInstant(photo('e')), isTrue);
    });
    test("the gym's posts are pinned first, then mine, and nobody can delete someone else's", () {
      final s = make()..enter(Role.member);
      s.postInstant(photo('m'));
      expect(s.instantGroups.map((g) => g.first.personId).take(2), ['gym:iron', 'me']);
      final theirs = s.instants.firstWhere((i) => i.id == 'i1');
      s.removeInstant(theirs);
      expect(theirs.removed, isFalse);
      final pinned = s.instants.firstWhere((i) => i.id == 'i6');
      s.removeInstant(pinned);
      expect(pinned.removed, isFalse, reason: "a member cannot take down the gym's post");
    });
    test('owners post as the gym, pinned first, oldest first inside', () {
      final s = make()..enter(Role.owner);
      expect(s.canPostInstant, isTrue);
      expect(s.instantId, 'gym:iron');
      expect(s.postInstant(photo('o')), isTrue);
      final g = s.instantGroups.first;
      expect(g.map((i) => i.id).first, 'i6', reason: 'the first post the gym made stays first');
      expect(g.every((i) => i.personId == 'gym:iron'), isTrue);
      expect(s.instantAuthor('gym:iron').name, s.gym.name);
      s.enter(Role.member);
      expect(s.instantGroups.first.first.personId, 'gym:iron', reason: 'members see it pinned first');
    });
    test('expired photo files are removed when the app starts', () async {
      SharedPreferences.setMockInitialValues({});
      final p = await SharedPreferences.getInstance();
      final s = make(p)..enter(Role.member);
      final f = photo('old');
      s.postInstant(f);
      now = now.add(const Duration(hours: 49));
      make(p);
      expect(File(f).existsSync(), isFalse);
      expect(jsonDecode(p.getString('gymgen.v2')!)['instants'], isNotNull);
    });
  });

  test('the last coming time is remembered on the phone', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    final s = make(p)..enter(Role.member);
    s.setIntent(s.today, Going.coming, '7:35 PM');
    final again = make(p)..enter(Role.member);
    expect(again.lastTime, '7:35 PM');
    expect(again.myTime, '7:35 PM', reason: 'offered first next time');
  });

  group('fitness profile', () {
    test('levels open the right workouts', () {
      expect(levelsOpenTo('Beginner'), ['Beginner']);
      expect(levelsOpenTo('Intermediate'), ['Beginner', 'Intermediate']);
      expect(levelsOpenTo('Advanced'), ['Intermediate', 'Advanced']);
      expect(nextLevel('Beginner'), 'Intermediate');
      expect(nextLevel('Advanced'), isNull);
    });
    test('suited workouts respect level, aim and health', () {
      final s = make()..enter(Role.member);
      final arun = s.person('a1');
      final fits = suitedTo(arun);
      expect(fits, isNotEmpty);
      expect(fits.every((w) => w.level == 'Beginner'), isTrue);
      expect(fits.every((w) => w.aims.isEmpty || w.aims.contains('Lean')), isTrue);
      expect(fits.first.helps.intersection(arun.health), isNotEmpty, reason: 'ones meant for their conditions first');
      final heart = s.person('a6');
      expect(suitedTo(heart).any((w) => w.avoid.contains('Heart condition')), isFalse);
    });
    test('sign-up details are kept and checked', () {
      final s = make();
      s.join(
        s.gyms.first,
        'Asha K',
        '9000099999',
        3,
        age: 30,
        heightCm: 999,
        weightKg: 60,
        gender: 'Female',
        aim: 'Lean',
        level: 'Wizard',
        health: {'Diabetes', 'Sciatica'},
      );
      final a = s.me;
      expect((a.age, a.heightCm, a.weightKg, a.gender, a.aim, a.level), (30, null, 60, 'Female', 'Lean', 'Beginner'));
      expect(a.health, {'Diabetes', 'Sciatica'});
      expect(Person.fromJson(a.toJson()).health, {'Diabetes', 'Sciatica'}, reason: 'saved and loaded');
      final m = make()..join(s.gyms.first, 'Boy', '9000088888', 3, gender: 'Male', health: {'Asthma', 'Pregnancy'});
      expect(m.me.health, {'Asthma'}, reason: 'pregnancy is never kept for Male');
    });
    test('health details are for the person and their own trainer only', () {
      final t = make()..enter(Role.trainer);
      expect(t.canSeeHealth(t.person('a1')), isTrue, reason: 'Arun is their client');
      expect(t.canSeeHealth(t.person('a6')), isFalse, reason: 'Leela trains with Joel');
      final o = make()..enter(Role.owner);
      expect(o.canSeeHealth(o.person('a1')), isFalse, reason: 'the owner does not see health');
      final m = make()..enter(Role.member);
      expect(m.canSeeHealth(m.me), isTrue);
      expect(m.canSeeHealth(m.person('a1')), isFalse);
    });
    test('the chosen watch app is remembered and reset clears it', () async {
      SharedPreferences.setMockInitialValues({});
      final p = await SharedPreferences.getInstance();
      make(p)
        ..enter(Role.member)
        ..setWatchApp('com.example.band', 'Band');
      final again = make(p)..enter(Role.member);
      expect((again.watchApp, again.watchLabel), ('com.example.band', 'Band'));
      again.resetDemo();
      expect(again.watchApp, '');
    });
    test('only their trainer can change a level or message them', () {
      final s = make()..enter(Role.member);
      s.setLevel(s.person('a1'), 'Advanced');
      expect(s.person('a1').level, 'Beginner');
      final t = make()..enter(Role.trainer);
      t.setLevel(t.person('a3'), 'Advanced');
      expect(t.person('a3').level, 'Beginner', reason: 'Vishnu is not their client');
      final before = t.news.length;
      t.messageClients('hi', to: t.person('a3'));
      expect(t.news.length, before);
      t.messageClients('hi', to: t.person('a1'));
      expect(t.news.length, before + 1);
    });
  });

  test('owners set plan prices, kept after a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    final o = make(p)..enter(Role.owner);
    o.setPlanPrice('Monthly', 1500);
    o.setPlanPrice('Monthly', 5);
    expect(o.gym.plans['Monthly'], 1500, reason: 'silly prices are refused');
    expect((make(p)..enter(Role.owner)).gym.plans['Monthly'], 1500);
    final m = make(p)..enter(Role.member);
    m.setPlanPrice('Monthly', 100);
    expect(m.gym.plans['Monthly'], 1500, reason: 'members cannot');
  });

  test('height and weight have to make sense together', () {
    expect(bodyMakesSense(170, 70), isTrue);
    expect(bodyMakesSense(170, 250), isFalse, reason: 'BMI 86, a typo');
    expect(bodyMakesSense(230, 30), isFalse);
    expect(bodyMakesSense(null, 70), isTrue, reason: 'optional');
  });

  test('private chats: only trainer and client, and old messages go', () {
    final t = make()..enter(Role.trainer);
    expect(t.chatWith(t.person('a3')), isNull, reason: 'Vishnu is not their client');
    final c = t.chatWith(t.person('a1'))!;
    t.send(c, 'hello');
    c.chat.add(Message('a1', 'old one', now.subtract(const Duration(days: 40))));
    t.setKeep(c, 30);
    expect(c.chat.map((m) => m.text), ['hello']);
    t.setKeep(c, 7);
    expect(c.keepDays, 30, reason: 'only 30, 90 or 365 days');
    final m = make()..enter(Role.member);
    expect(m.chatWith(m.person('t2')), isNull, reason: 'not their trainer');
  });

  test('phone alerts: announcements and messages pop up once', () {
    final o = make()..enter(Role.owner);
    o.broadcast('Holiday', 'Closed on Friday', 'Everyone', false);
    final m = make();
    m.people
      ..clear()
      ..addAll(o.people);
    m.news
      ..clear()
      ..addAll(o.news);
    m.enter(Role.member);
    final due = m.dueAlerts();
    expect(due.any((a) => a.title == 'Holiday' && a.kind == AlertKind.news), isTrue);
    m.markAlerted(due);
    expect(m.dueAlerts().where((a) => a.title == 'Holiday'), isEmpty, reason: 'shown once');
    expect(o.dueAlerts().where((a) => a.title == 'Holiday'), isEmpty, reason: 'the owner wrote it');
    expect(o.dueAlerts().map((a) => a.title), contains('Referral offer to approve'), reason: 'the owner hears about offers to approve');
  });

  test('members cannot mark themselves paid; the gym confirms a UPI claim', () {
    final m = make()..enter(Role.member);
    final due = m.me.due;
    m.pay(m.me, 'UPI');
    expect(m.me.due, due, reason: 'only the gym records money');
    m.claimPaid('12345');
    expect(m.myClaim, isNull, reason: 'a UPI reference is 12 digits');
    m.claimPaid('123456789012');
    expect(m.myClaim, isNotNull);
    expect(m.me.due, due, reason: 'a claim alone changes nothing');
    m.claimPaid('123456789013');
    expect(m.claims.length, 1, reason: 'one claim at a time');
    m.enter(Role.owner);
    m.settleClaim(m.gymClaims.single, true);
    expect(m.person('me').due.isAfter(due), isTrue);
    expect(m.payments.last.ref, '123456789012');
  });

  test('pause: one week, once every four weeks, set by Thursday', () {
    final m = make()..enter(Role.member);
    m.togglePause();
    expect(m.streak(m.me).paused, isTrue);
    m.me.pausedWeeks
      ..clear()
      ..add(weekOf(now).subtract(const Duration(days: 14)));
    expect(m.pauseBlock, contains('One pause every'));
    m.togglePause();
    expect(m.streak(m.me).paused, isFalse);
    final sat = AppState(demo: true, fixture: demoFixture, clock: () => DateTime(2026, 12, 5, 21))..enter(Role.member);
    sat.me.pausedWeeks.clear();
    sat.togglePause();
    expect(sat.streak(sat.me).paused, isFalse, reason: 'too late to rescue the week');
  });

  test('a new price reaches members at their next renewal', () {
    final o = make()..enter(Role.owner);
    final p = o.person('a1');
    final paid = p.fee;
    o.setPlanPrice(p.plan, paid + 300);
    expect(p.fee, paid, reason: 'nothing changes mid-period');
    expect(o.feeOf(p), paid + 300);
    o.pay(p, 'Cash');
    expect(o.payments.last.amount, paid + 300);
  });

  test('a hold moves the due date and keeps the streak safe', () {
    final o = make()..enter(Role.owner);
    final p = o.person('a2');
    final due = p.due;
    o.freeze(p, 2);
    expect(p.due, due.add(const Duration(days: 14)));
    expect(o.frozen(p), isTrue);
    expect(o.streak(p).paused, isTrue);
  });

  test('health needs consent; private chat closes when the client moves', () {
    final t = make()..enter(Role.trainer);
    final me = t.person('me');
    expect(t.canSeeHealth(me), isTrue);
    me.consent.remove('health');
    expect(t.canSeeHealth(me), isFalse);
    final c = t.chatWith(me)!;
    me.trainerId = 't2';
    t.send(c, 'still here?');
    expect(c.chat.where((m) => m.text == 'still here?'), isEmpty);
    expect(t.chatOpen(c), isFalse);
  });

  test('reports reach the owner, who can take a photo down', () {
    final m = make()..enter(Role.member);
    final other = m.instantGroups.firstWhere((g) => g.first.personId != m.meId).first;
    m.report('instant', other.id, other.personId, other.caption);
    m.enter(Role.owner);
    expect(m.openReports.length, 1);
    m.closeReport(m.openReports.single, remove: true);
    expect(other.removed, isTrue);
  });

  test('fee-overdue posts keep the people they were sent to', () {
    final o = make()..enter(Role.owner);
    o.broadcast('Fees', 'Please pay', 'Fee overdue', false);
    final n = o.gymNews.firstWhere((n) => n.title == 'Fees');
    final late = o.roster.firstWhere(o.overdue);
    expect(o.gets(n, late), isTrue);
    o.pay(late, 'Cash');
    expect(o.gets(n, late), isTrue, reason: 'paying later does not unsend it');
  });

  test('badges grow in tiers', () {
    final s = make()..enter(Role.member);
    final a = achievementsFor(visits: s.me.visits, st: s.streak(s.me), bounces: s.bounces(s.me), friends: s.friends.length);
    final visits = a.firstWhere((x) => x.id == 'visits');
    expect(visits.tier, 2, reason: 'over 10 but under 50 visits');
    expect(visits.next, 50);
    expect(a.firstWhere((x) => x.id == 'friends').tier, 1);
  });

  test('a like toggles, and you cannot like your own photo', () {
    final s = make()..enter(Role.member);
    final theirs = s.instantGroups.firstWhere((g) => g.first.personId != s.meId).first;
    s.likeInstant(theirs);
    expect(theirs.likedBy, contains(s.meId));
    s.likeInstant(theirs);
    expect(theirs.likedBy, isEmpty);
  });

  test("today's plan waits before the crew sees it", () {
    final s = make()..enter(Role.member);
    expect(s.sharePending, isFalse);
    s.setIntent(s.today, Going.rest);
    expect(s.sharePending, isTrue);
    expect(s.shareLeft.inSeconds, inInclusiveRange(28, 30));
  });

  test('gym circles require member approval when enabled and allow optional instant add', () {
    final s = make()..enter(Role.member);
    // Strangers cannot be added to a circle or messaged directly until mutually accepted on People.
    expect(s.canMessage(s.person('a1')), isFalse);
    expect(s.chatWith(s.person('a1')), isNull);
    expect(s.addCrew('Strangers', ['a1']), isNull);

    // Mutually accept a1 and a3 as friends from People requests.
    for (final id in ['a1', 'a3']) {
      s.meId = 'me';
      s.askFriend(s.person(id));
      s.meId = id;
      s.answerFriend(s.person('me'), true);
    }
    s.meId = 'me';
    expect(s.canMessage(s.person('a1')), isTrue);
    final dm = s.chatWith(s.person('a1'))!;
    expect(s.chatOpen(dm), isTrue);
    s.send(dm, 'Hey Arun, chest day at 6?');
    expect(dm.chat.last.text, 'Hey Arun, chest day at 6?');

    final circle = s.addCrew('Peak circle', ['a1', 'a3'])!;
    expect(circle.requireApproval, isTrue);
    expect(circle.members, ['me']);
    expect(circle.invited, ['a1', 'a3']);
    expect(s.unread, greaterThan(0));

    // Non-friend a5 cannot be invited to an existing circle.
    expect(s.inviteToCircle(circle, 'a5'), isFalse);

    // Pending invite shows for invited buddy and adds only on acceptance.
    s.meId = 'a1';
    expect(s.myCircleInvites.map((c) => c.id), contains(circle.id));
    s.answerCircleInvite(circle, true);
    expect(circle.members, containsAll(['me', 'a1']));
    expect(circle.invited, ['a3']);

    // Declining removes request without adding member.
    s.meId = 'a3';
    s.answerCircleInvite(circle, false);
    expect(circle.members, ['me', 'a1']);
    expect(circle.invited, isEmpty);

    // Unfriending closes direct chat so spam stops immediately.
    s.meId = 'me';
    s.unfriend(s.person('a1'));
    expect(s.canMessage(s.person('a1')), isFalse);
    expect(s.chatOpen(dm), isFalse);
    final beforeMsgCount = dm.chat.length;
    s.send(dm, 'blocked message');
    expect(dm.chat.length, beforeMsgCount);

    // Accept a5 as buddy -> optional instant add works when approval is turned off.
    s.askFriend(s.person('a5'));
    s.meId = 'a5';
    s.answerFriend(s.person('me'), true);
    s.meId = 'me';
    s.setCircleApproval(circle, false);
    expect(s.inviteToCircle(circle, 'a5'), isTrue);
    expect(circle.members, contains('a5'));
    expect(circle.invited, isEmpty);

    // Round-trip serialization preserves invited and requireApproval fields.
    final roundTrip = Crew.fromJson(jsonDecode(jsonEncode(circle.toJson())));
    expect(roundTrip.requireApproval, isFalse);
    expect(roundTrip.invited, isEmpty);
    expect(roundTrip.members, circle.members);
  });

  test('activity heatmap default preference is remembered locally in SharedPreferences', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final s1 = make(prefs);
    expect(s1.preferHeatmap, isFalse);
    s1.setPreferHeatmap(true);
    expect(s1.preferHeatmap, isTrue);

    final s2 = make(prefs);
    expect(s2.preferHeatmap, isTrue);
  });

  test('logBody records chronological BMI entries and round-trips through JSON', () {
    final s = make()..enter(Role.member);
    s.me.bodyLogs.clear();
    expect(s.logBody(heightCm: 175, weightKg: 75), isTrue);
    now = now.add(const Duration(days: 7));
    expect(s.logBody(weightKg: 72), isTrue);
    expect(bmiOf(s.me), 23.5);
    expect(bmiHistoryOf(s.me).length, 2);
    expect(bmiHistoryOf(s.me).map((b) => b.weightKg), [75, 72]);

    final copy = Person.fromJson(jsonDecode(jsonEncode(s.me.toJson())));
    expect(copy.bodyLogs.length, 2);
    expect(copy.bodyLogs.last.bmi, 23.5);
  });
}
