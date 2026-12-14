import 'dart:math';

import 'package:gymgen/logic/streak.dart';
import 'package:gymgen/state/app_state.dart';
import 'package:gymgen/models/models.dart';

List<Gym> seedGyms() => [
  Gym(
    'iron',
    'Ironyard Fitness',
    'Lakeside Road',
    'IRON24',
    {'Monthly': 1200, 'Quarterly': 3200, 'Yearly': 11000},
    perks: {
      'Monthly': 'Full gym access\nLocker room',
      'Quarterly': 'Full gym access\nLocker room\nOne trainer session a month',
      'Yearly': 'Full gym access\nPersonal locker\nTwo trainer sessions a month\nFree guest pass every month',
    },
    upi: 'ironyard.demo@upi',
    gstin: '32AAAAA0000A1Z5',
  ),
  Gym('pulse', 'Pulse House', 'Station Street', 'PULSE7', {'Monthly': 1500, 'Quarterly': 4000}, upi: 'pulsehouse.demo@upi', gstin: '32BBBBB0000B1Z5'),
];

class Seed {
  final List<Person> people = [];
  final List<Crew> crews = [];
  final List<Announcement> news = [];
  final List<Payment> payments = [];
  final List<SetLog> logs = [];
  final List<Instant> instants = [];

  /// 'a|b' with the ids sorted.
  final Set<String> friends = {};

  /// 'from|to'.
  final Set<String> asks = {};

  Seed(DateTime now) {
    final today = dayOf(now), monday = weekOf(now);

    /// [weeks] finished weeks at [goal] visits, plus visits earlier this week.
    Person add(
      String id,
      String gym,
      String name,
      int goal,
      int weeks,
      int thisWeek,
      int dueIn, {
      bool trainer = false,
      String? tid,
      int skipRecent = 0,
      bool approved = true,
      String plan = 'Monthly',
      int fee = 1200,
      (Going, String)? today_,
      (Going, String)? tomorrow,
      bool inNow = false,
    }) {
      final rnd = Random(id.hashCode);
      final visits = <DateTime>[];
      for (var w = weeks + skipRecent; w > skipRecent; w--) {
        final days = [0, 1, 2, 3, 4, 5]..shuffle(rnd);
        for (final d in days.take(goal)) {
          visits.add(addDays(monday, -7 * w + d).add(Duration(hours: 17 + rnd.nextInt(3), minutes: rnd.nextInt(60))));
        }
      }
      final passed = today.difference(monday).inDays;
      for (var i = 0; i < min(thisWeek, passed); i++) {
        visits.add(addDays(monday, i).add(Duration(hours: 18, minutes: rnd.nextInt(50))));
      }
      if (inNow) visits.add(now.subtract(Duration(minutes: 8 + rnd.nextInt(40))));
      final p = Person(
        id: id,
        gymId: gym,
        name: name,
        phone: '90000 ${10000 + people.length * 37}',
        plan: plan,
        fee: fee,
        due: addDays(today, dueIn),
        isTrainer: trainer,
        trainerId: tid,
        approved: approved,
        visits: visits,
        goals: {addDays(monday, -7 * (weeks + skipRecent + 1)): goal},
        intents: {if (today_ != null) today: today_, if (tomorrow != null) addDays(today, 1): tomorrow},
      );
      people.add(p);
      return p;
    }

    const go = Going.coming, rest = Going.rest;
    add('me', 'iron', 'Dev Menon', 4, 10, 2, 4, tid: 't1');
    add('t1', 'iron', 'Anita Rao', 5, 20, 3, 60, trainer: true, inNow: true, today_: (go, '5:00 PM'));
    add('t2', 'iron', 'Joel Mathew', 5, 16, 2, 60, trainer: true);
    add('a1', 'iron', 'Arun Das', 4, 11, 3, 12, tid: 't1', today_: (go, '6:30 PM'), tomorrow: (go, '6:30 PM'));
    add('a2', 'iron', 'Neha Pillai', 3, 10, 2, 20, tid: 't1', today_: (go, '7:00 PM'), tomorrow: (rest, ''));
    add('a3', 'iron', 'Vishnu Nair', 4, 10, 3, -3, today_: (rest, ''), tomorrow: (go, '6:00 AM'));
    add('a4', 'iron', 'Sara Thomas', 3, 6, 1, 9, tid: 't2', inNow: true);
    add('a5', 'iron', 'Imran Khan', 5, 8, 0, -6, skipRecent: 1);
    add('a6', 'iron', 'Leela Iyer', 3, 5, 0, 2, skipRecent: 2, tid: 't2');
    add('a7', 'iron', 'Rohit Shah', 4, 3, 1, 26, plan: 'Quarterly', fee: 3200, inNow: true);
    add('a8', 'iron', 'Maya George', 3, 2, 1, 17);
    add('r1', 'iron', 'Kiran Paul', 3, 0, 0, 0, approved: false);
    add('b0', 'pulse', 'Tara Singh', 3, 7, 1, 5, fee: 1500, tid: 'bt');
    add('bt', 'pulse', 'Omar Ali', 5, 12, 2, 60, trainer: true, fee: 1500);
    add('b1', 'pulse', 'Nikhil Jose', 4, 6, 2, -2, fee: 1500);

    // What members told their trainer when they joined.
    for (final (id, age, sex, cm, kg, aim, lv, hc) in [
      ('me', 27, 'Male', 176, 74, 'Bulk', 'Intermediate', <String>{}),
      ('a1', 34, 'Male', 170, 86, 'Lean', 'Beginner', {'High cholesterol', 'Diabetes'}),
      ('a2', 29, 'Female', 162, 58, 'Fit', 'Intermediate', {'Asthma'}),
      ('a3', 41, 'Male', 168, 80, 'Lean', 'Beginner', {'High blood pressure'}),
      ('a4', 25, 'Female', 158, 52, 'Bulk', 'Beginner', <String>{}),
      ('a6', 52, 'Female', 160, 70, 'Fit', 'Beginner', {'Heart condition', 'Joint or back pain'}),
    ]) {
      final p = people.firstWhere((p) => p.id == id);
      p
        ..age = age
        ..gender = sex
        ..heightCm = cm
        ..weightKg = kg
        ..aim = aim
        ..level = lv
        ..health.addAll(hc);
    }

    // Levels for the rest, so every league has someone in it.
    for (final (id, lv) in [('a5', 'Intermediate'), ('a7', 'Intermediate'), ('a8', 'Beginner'), ('b1', 'Advanced'), ('b0', 'Beginner')]) {
      people.firstWhere((p) => p.id == id).level = lv;
    }

    // A plan missed and recovered last week, so the demo shows one bounce-back.
    final me = people.first;
    me.visits.removeWhere((v) => dayOf(v) == addDays(monday, -6));
    me.intents[addDays(monday, -6)] = (go, '6:00 PM');
    if (!me.visits.any((v) => dayOf(v) == addDays(monday, -5))) me.visits.add(addDays(monday, -5).add(const Duration(hours: 18)));

    DateTime ago({int d = 0, int h = 0, int m = 0}) => now.subtract(Duration(days: d, hours: h, minutes: m));
    crews
      ..add(
        Crew(
          'c1',
          'iron',
          'Evening crew',
          ['me', 'a1', 'a2', 'a3'],
          [
            Message('a2', 'Legs today? I need company for lunges', ago(h: 5)),
            Message('a1', 'In at 6:30. @Dev are you coming?', ago(h: 2)),
            Message('a3', 'Resting today. See you all tomorrow', ago(h: 1)),
          ],
        ),
      )
      ..add(Crew('c2', 'iron', 'Morning lifters', ['a4', 'a7', 't1', 'me'], [Message('a7', 'Anyone for 6 AM on Saturday?', ago(d: 1))]))
      ..add(Crew('c3', 'pulse', 'Pulse regulars', ['b0', 'b1'], [Message('b1', 'See you at seven', ago(h: 3))]));
    news
      ..add(
        Announcement(
          'n1',
          'iron',
          'Closed this Sunday',
          'We are servicing the cable machines. Open again Monday at 5:30 AM.',
          'Everyone',
          ago(h: 6),
          pinned: true,
          readBy: {'a1', 'a2', 'a4', 't1'},
        ),
      )
      ..add(
        Announcement(
          'n2',
          'iron',
          'New squat rack',
          'A second rack is ready near the mirrors. Please re-rack your plates.',
          'Everyone',
          ago(d: 2),
          readBy: {'me', 'a1', 'a2', 'a3', 'a4', 't1', 't2'},
        ),
      )
      ..add(Announcement('n3', 'pulse', 'Yoga on Friday', 'Free for all members at 7 AM.', 'Everyone', ago(d: 1)));
    var n = 0;
    for (final (id, amount, how, d) in [
      ('a1', 1200, 'UPI', 1),
      ('a2', 1200, 'Cash', 2),
      ('a4', 1200, 'UPI', 2),
      ('a7', 3200, 'UPI', 4),
      ('a8', 1200, 'Cash', 13),
      ('me', 1200, 'UPI', 26),
    ]) {
      payments.add(Payment('p${n++}', 'iron', id, amount, how, ago(d: d)));
    }
    payments.add(Payment('p${n++}', 'pulse', 'b0', 1500, 'UPI', ago(d: 3)));
    // Maya is a friend from outside every crew; Leela wants to be one.
    friends.add('a8|me');
    asks.add('a6|me');
    for (final (id, who, gym, h, art, caption) in [
      ('i1', 'a1', 'iron', 3, 1, 'New 100 kg deadlift'),
      ('i2', 'a1', 'iron', 20, 4, 'Leg day survived'),
      ('i3', 'a4', 'iron', 30, 2, 'Six weeks in'),
      ('i4', 'a7', 'iron', 50, 3, 'Old one, already gone'),
      ('i5', 'b1', 'pulse', 2, 5, 'Pulse House only'),
      ('i6', 'gym:iron', 'iron', 6, 0, 'New squat racks are in. Book a slot at the desk'),
    ]) {
      instants.add(
        Instant(
          id,
          gym,
          who,
          ago(h: h),
          art: art,
          caption: caption,
        ),
      );
    }
    for (final (ex, mu, d) in [
      ('Bench press', 'Chest', 1),
      ('Overhead press', 'Shoulders', 1),
      ('Seated cable row', 'Back', 3),
      ('Dumbbell curl', 'Arms', 3),
      ('Back squat', 'Legs', 6),
    ]) {
      logs.add(SetLog('me', ex, mu, 8, ago(d: d)));
    }
  }
}

/// The old built-in demo data, now only for tests.
void demoFixture(AppState s) {
  final d = Seed(s.now);
  s.gyms = seedGyms();
  s.gymId = 'iron';
  s.people = d.people;
  s.crews = d.crews;
  s.news = d.news;
  s.payments = d.payments;
  s.logs = d.logs;
  s.instants = d.instants;
  s.friendships = d.friends;
  s.friendAsks = d.asks;
  s.offDays = {
    'iron': {7},
  };
  final kiran = s.people.firstWhere((p) => p.id == 'r1');
  s.referrals = [
    Referral(
      'rf1',
      'iron',
      'me',
      kiran.name,
      AppState.phoneKey(kiran.phone),
      40,
      s.now.subtract(const Duration(days: 3)),
      joinedId: 'r1',
      state: ReferState.joined,
    ),
  ];
  s.leagueIds = {
    for (final p in s.people)
      if (p.id != s.meId && p.visits.length > 5) p.id,
  };
  for (final p in s.people) {
    p.consent.addAll(const {'face', 'health'});
  }
}
