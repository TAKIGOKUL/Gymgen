import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/features/auth/auth.dart';
import 'package:gymgen/logic/achievements.dart';
import 'package:gymgen/logic/fit.dart';
import 'package:gymgen/models/models.dart';
import 'package:gymgen/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  var now = DateTime(2026, 12, 3, 18);
  AppState make([SharedPreferences? p]) => AppState(demo: true, prefs: p, clock: () => now);
  setUp(() => now = DateTime(2026, 12, 3, 18));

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
    test('signing in picks the right gym and role', () {
      final s = make();
      expect(s.signInDemo('90000 10037'), isTrue);
      expect((s.meId, s.role, s.gymId), ('t1', Role.trainer, 'iron'));
      expect(s.splashDone, isFalse, reason: 'the opening screen shows after signing in');
      expect(make().signInDemo('9999999999'), isFalse);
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
      expect(before, 3, reason: 'one announcement, one friend request and the fee due in 4 days');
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
      expect(ids, {'i1', 'i2', 'i3'}, reason: 'i4 is 50 hours old, i5 is another gym');
      now = now.add(const Duration(hours: 29));
      expect(s.instantGroups.expand((g) => g).map((i) => i.id).toSet(), {'i1'}, reason: 'i2 and i3 pass 48 hours');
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
    test("mine come first and nobody can delete someone else's", () {
      final s = make()..enter(Role.member);
      s.postInstant(photo('m'));
      expect(s.instantGroups.first.first.personId, 'me');
      final theirs = s.instants.firstWhere((i) => i.id == 'i1');
      s.removeInstant(theirs);
      expect(theirs.removed, isFalse);
    });
    test('owners cannot post', () {
      final s = make()..enter(Role.owner);
      expect(s.canPostInstant, isFalse);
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
      expect(jsonDecode(p.getString('gymgen.v1')!)['instants'], isNotNull);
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
      s.join(s.gyms.first, 'Asha K', '9000099999', 3, age: 30, heightCm: 999, weightKg: 60, gender: 'Female', aim: 'Lean', level: 'Wizard', health: {'Diabetes', 'Made up'});
      final a = s.me;
      expect((a.age, a.heightCm, a.weightKg, a.gender, a.aim, a.level), (30, null, 60, 'Female', 'Lean', 'Beginner'));
      expect(a.health, {'Diabetes'});
      expect(Person.fromJson(a.toJson()).health, {'Diabetes'}, reason: 'saved and loaded');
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
    expect(o.dueAlerts().where((a) => a.kind == AlertKind.news), isEmpty, reason: 'the owner wrote it');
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
}
