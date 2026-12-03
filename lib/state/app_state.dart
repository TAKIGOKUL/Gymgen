import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog.dart';
import '../data/seed.dart';
import '../logic/insights.dart';
import '../logic/streak.dart';
import '../models/models.dart';

enum Need { join, away, fee }

typedef NeedItem = ({Person person, Need kind, String why, int rank});

class AppState extends ChangeNotifier {
  static const _key = 'gymgen.v1';
  final SharedPreferences? prefs;
  final DateTime Function() clock;

  /// Role switching, sample data and fake payments exist only when this is on.
  /// It is off unless a build asks for it, so a demo cannot ship by accident.
  final bool demo;
  AppState({required this.demo, this.prefs, this.clock = DateTime.now}) {
    if (demo) {
      _seed();
      _load();
    } else {
      gyms = [];
      people = [];
      crews = [];
      news = [];
      payments = [];
      logs = [];
    }
  }

  late List<Gym> gyms;
  late List<Person> people;
  late List<Crew> crews;
  late List<Announcement> news;
  late List<Payment> payments;
  late List<SetLog> logs;
  List<Order> orders = [];
  Map<String, int> cart = {};
  Set<String> savedWorkouts = {};

  /// 'day|person' for everyone already nudged that day.
  Set<String> nudges = {};
  ThemeMode themeMode = ThemeMode.light;
  bool buddyAlerts = true, gymAlerts = true, streakAlerts = true, inLeague = false;

  String? meId;
  String gymId = 'iron';
  Role? role;
  int tab = 0;
  String? toast;
  int toastId = 0;

  DateTime get now => clock();
  DateTime get today => dayOf(now);

  // ---- session
  bool get signedIn => role != null;
  Gym get gym => gyms.firstWhere((g) => g.id == gymId);
  Person get me => person(meId ?? 'me');
  bool get locked => gym.status == GymStatus.readOnly;
  Person person(String id) => people.firstWhere((p) => p.id == id);
  Gym? gymByCode(String code) => gyms.where((g) => g.code == code.trim().toUpperCase()).firstOrNull;

  void enter(Role r, {String gym = 'iron'}) {
    if (!demo) return;
    gymId = gym;
    role = r;
    meId = switch ((gym, r)) {
      ('iron', Role.trainer) => 't1',
      ('iron', _) => 'me',
      (_, Role.trainer) => 'bt',
      _ => 'b0',
    };
    tab = 0;
    _commit();
  }

  void signOut() {
    role = null;
    tab = 0;
    _commit();
  }

  void go(int i) {
    tab = i;
    notifyListeners();
  }

  void say(String text) {
    toast = text;
    toastId++;
    notifyListeners();
  }

  void join(Gym g, String name, String phone, int goal) {
    if (signedIn || clean(name, 40).isEmpty) return;
    final id = _id('u');
    people.add(Person(
      id: id, gymId: g.id, name: clean(name, 40), phone: clean(phone, 16), plan: g.plans.keys.first, fee: g.plans.values.first,
      due: today, approved: false, goals: {weekOf(now): _goal(goal)},
    ));
    gymId = g.id;
    meId = id;
    role = Role.member;
    tab = 0;
    _commit();
  }

  // ---- views limited to the current gym
  List<Person> get roster => people.where((p) => p.gymId == gymId && p.approved).toList()..sort((a, b) => a.name.compareTo(b.name));
  List<Person> get requests => people.where((p) => p.gymId == gymId && !p.approved).toList();
  List<Person> get trainers => roster.where((p) => p.isTrainer).toList();
  List<Person> get members => roster.where((p) => !p.isTrainer).toList();
  List<Person> clientsOf(String id) => roster.where((p) => p.trainerId == id).toList();
  List<Crew> get myCrews => crews.where((c) => c.gymId == gymId && c.members.contains(meId)).toList();
  List<Announcement> get gymNews => news.where((n) => n.gymId == gymId).toList()
    ..sort((a, b) => a.pinned == b.pinned ? b.at.compareTo(a.at) : (a.pinned ? -1 : 1));
  List<Announcement> get myNews => gymNews.where((n) => reaches(n.audience, me)).toList();
  List<Payment> get gymPayments => payments.where((p) => p.gymId == gymId).toList()..sort((a, b) => b.at.compareTo(a.at));
  int get unread => myNews.where((n) => !n.readBy.contains(meId)).length;

  bool reaches(String audience, Person p) => switch (audience) {
    'Everyone' => true,
    'Fee overdue' => overdue(p),
    'Trainers' => p.isTrainer,
    _ => p.trainerId != null && person(p.trainerId!).name == audience,
  };
  int reachOf(String audience) => roster.where((p) => reaches(audience, p)).length;

  // ---- habit
  StreakState streak(Person p) => computeStreak(visits: p.visits, goals: p.goals, now: now, pausedWeeks: p.pausedWeeks);
  int score(Person p) => consistencyScore(p.visits, p.goals, now);
  bool visitedOn(Person p, DateTime d) => p.visits.any((v) => dayOf(v) == dayOf(d));
  bool inNow(Person p) => p.visits.any((v) => !v.isAfter(now) && now.difference(v).inMinutes < 90);
  int daysAway(Person p) => p.lastVisit == null ? 0 : today.difference(dayOf(p.lastVisit!)).inDays;
  bool isNew(Person p) => p.visits.isEmpty || today.difference(dayOf(p.visits.reduce((a, b) => a.isBefore(b) ? a : b))).inDays <= 42;
  bool isSlipping(Person p) =>
      p.lastVisit != null && !streak(p).paused && daysAway(p) >= HabitRules.slippingAfter(streak(p).goal, isNew: isNew(p));
  List<Person> get slipping => members.where(isSlipping).toList()..sort((a, b) => daysAway(b) - daysAway(a));
  int bounces(Person p) => bounceBacks(p.visits, p.intents.entries.where((e) => e.value.$1 == Going.coming).map((e) => e.key), now);

  /// A plan missed in the last few days with no visit since.
  bool missedPlan(Person p) {
    for (var i = 1; i <= HabitRules.bounceDays; i++) {
      final d = addDays(today, -i);
      if (visitedOn(p, d)) return false;
      if (intentOf(p, d).$1 == Going.coming) return !visitedOn(p, today);
    }
    return false;
  }

  String get usualTime {
    final h = usualHour(me.visits) ?? 18;
    return '${h % 12 == 0 ? 12 : h % 12}:00 ${h < 12 ? 'AM' : 'PM'}';
  }

  /// True when [time] on [day] has already gone by.
  bool timePassed(DateTime day, String time) => time.isNotEmpty && dayOf(day) == today && minutesOf(time) <= now.hour * 60 + now.minute;

  (Going, String) intentOf(Person p, DateTime d) => p.intents[dayOf(d)] ?? (Going.none, '');

  /// Share of the crew's planned visits done this week. Paused people are
  /// left out, and nobody can add more than their own goal.
  int crewPercent(Crew c) {
    var done = 0, goal = 0;
    for (final st in c.members.map((id) => streak(person(id))).where((x) => !x.paused)) {
      done += st.done.clamp(0, st.goal);
      goal += st.goal;
    }
    return goal == 0 ? 0 : (done / goal * 100).round();
  }

  /// Days this week when [p] and I were in the gym at about the same time.
  int together(Person p) => me.visits
      .where((v) => !dayOf(v).isBefore(weekOf(now)) && p.visits.any((o) => o.difference(v).inMinutes.abs() <= 90))
      .length;

  /// The one thing worth suggesting right now.
  Advice get advice {
    final (going, time) = intentOf(me, today);
    final buddies = <String, Buddy>{
      for (final id in myCrews.expand((c) => c.members))
        if (id != meId && intentOf(person(id), today).$1 == Going.coming && !visitedOn(person(id), today))
          id: (id: id, name: person(id).first, time: intentOf(person(id), today).$2),
    };
    return nextMove(
      st: streak(me), visits: me.visits, now: now, usual: usualTime, restToday: going == Going.rest,
      plannedAt: going == Going.coming ? time : null, missedPlan: missedPlan(me), buddies: buddies.values.toList(),
    );
  }

  String _nudgeKey(Person p) => '${today.toIso8601String()}|${p.id}';
  bool nudged(Person p) => nudges.contains(_nudgeKey(p));

  /// Only a crew mate with no plan, and only once a day from anyone.
  bool canNudge(Person p) =>
      p.id != meId && !nudged(p) && !visitedOn(p, today) && intentOf(p, today).$1 == Going.none && !streak(p).paused && myCrews.any((c) => c.members.contains(p.id));

  void nudge(Person p) {
    if (_denied(canNudge(p))) return;
    nudges = {...nudges.where((k) => k.startsWith(today.toIso8601String())), _nudgeKey(p)};
    say('${p.first} will see that you asked');
    _commit();
  }

  bool checkIn(Person p) {
    if (_denied(_isOwnerOf(p) || _isMe(p))) return false;
    if (visitedOn(p, now)) return false;
    p.visits.add(now);
    _commit();
    return true;
  }

  void setIntent(DateTime day, Going i, [String time = '']) {
    if (_blocked()) return;
    me.intents[dayOf(day)] = (i, clean(time, 8));
    _commit();
  }

  void setGoal(int goal) {
    final g = _goal(goal);
    me.goals[addDays(weekOf(now), 7)] = g;
    say('New goal starts Monday: $g days a week');
    _commit();
  }

  void togglePause() {
    final w = weekOf(now);
    final on = !me.pausedWeeks.remove(w);
    if (on) me.pausedWeeks.add(w);
    say(on ? 'This week is paused. Your streak is safe' : 'Welcome back. This week counts again');
    _commit();
  }

  // ---- crew
  void send(Crew c, String text) {
    final t = clean(text, 500);
    if (t.isEmpty || _denied(c.gymId == gymId && c.members.contains(meId))) return;
    c.chat.add(Message(meId!, t, now));
    _commit();
  }

  Crew? addCrew(String name, List<String> ids) {
    final ok = ids.length <= 5 && ids.every((id) => roster.any((p) => p.id == id)) && clean(name, 24).isNotEmpty;
    if (_denied(me.approved && ok)) return null;
    final c = Crew(_id('c'), gymId, clean(name, 24), {meId!, ...ids}.toList(), []);
    crews.add(c);
    _commit();
    return c;
  }

  void readNews() {
    var changed = false;
    for (final n in myNews) {
      changed = n.readBy.add(meId!) || changed;
    }
    if (changed) _commit();
  }

  // ---- training
  void logSet(Exercise e, int reps) {
    logs.add(SetLog(meId!, e.name, e.muscle, reps.clamp(1, 300), now));
    _commit();
  }

  /// Days since a muscle was trained, or null.
  int? muscleAge(String person, String muscle) {
    final hits = logs.where((l) => l.person == person && l.muscle == muscle).map((l) => today.difference(dayOf(l.at)).inDays);
    return hits.isEmpty ? null : hits.reduce((a, b) => a < b ? a : b);
  }

  void toggleSaved(String id) {
    if (!savedWorkouts.remove(id)) savedWorkouts.add(id);
    _commit();
  }

  // ---- money
  bool overdue(Person p) => !p.isTrainer && p.due.isBefore(today);
  int dueIn(Person p) => dayOf(p.due).difference(today).inDays;
  int get collected => gymPayments.where((p) => p.at.year == now.year && p.at.month == now.month).fold(0, (s, p) => s + p.amount);
  int get pending => members.where(overdue).fold(0, (s, p) => s + p.fee);

  void pay(Person p, String method) {
    final allowed = _isOwnerOf(p) ? const ['Cash', 'UPI'] : const ['UPI'];
    if (_denied((_isOwnerOf(p) || _isMe(p)) && allowed.contains(method) && !p.isTrainer)) return;
    payments.add(Payment(_id('p'), p.gymId, p.id, p.fee, method, now));
    final months = switch (p.plan) { 'Quarterly' => 3, 'Yearly' => 12, _ => 1 };
    final from = p.due.isBefore(today) ? today : p.due;
    final last = DateTime(from.year, from.month + months + 1, 0).day;
    p.due = DateTime(from.year, from.month + months, from.day > last ? last : from.day);
    say('₹${money(p.fee)} received from ${p.first}');
    _commit();
  }

  // ---- owner
  Rush get rush => rushFor(roster.expand((p) => p.visits), now);
  Person? get lightestTrainer => trainers.isEmpty ? null : (trainers..sort((a, b) => clientsOf(a.id).length - clientsOf(b.id).length)).first;

  /// Everything waiting for the owner, most useful first, one line per person.
  List<NeedItem> get needsYou {
    final out = <NeedItem>[
      for (final p in requests) (person: p, kind: Need.join, why: 'Wants to join', rank: 1000),
      for (final p in slipping)
        (
          person: p, kind: Need.away, rank: (isNew(p) ? 500 : 300) - daysAway(p),
          why: 'Away ${daysAway(p)} days${isNew(p) ? ', new member' : ''}${overdue(p) ? '. Fee is late too, say hello first' : ''}',
        ),
      for (final p in members.where((p) => overdue(p) && !isSlipping(p)))
        (person: p, kind: Need.fee, why: '₹${money(p.fee)} is ${-dueIn(p)} days late', rank: 200 - dueIn(p)),
    ];
    return out..sort((a, b) => b.rank - a.rank);
  }

  void approve(Person p, bool ok) {
    if (_denied(_isOwnerOf(p) && !p.approved)) return;
    _approve(p, ok);
  }

  /// Stands in for the front desk, so one phone can show the whole flow.
  void demoAcceptMe() {
    if (demo && !me.approved) _approve(me, true);
  }

  void _approve(Person p, bool ok) {
    if (ok) {
      p.approved = true;
    } else {
      people.remove(p);
    }
    say(ok ? '${p.first} can now use GymGen' : 'Request declined');
    _commit();
  }

  void addMember(String name, String phone, String plan) {
    if (_denied(role == Role.owner && gym.plans.containsKey(plan) && clean(name, 40).isNotEmpty)) return;
    people.add(Person(id: _id('u'), gymId: gymId, name: clean(name, 40), phone: clean(phone, 16), plan: plan, fee: gym.plans[plan]!, due: today, goals: {weekOf(now): 3}));
    say('${clean(name, 40)} added');
    _commit();
  }

  void setPlan(Person p, String plan) {
    if (_denied(_isOwnerOf(p) && gym.plans.containsKey(plan))) return;
    p.plan = plan;
    p.fee = gym.plans[plan]!;
    _commit();
  }

  void setTrainer(Person p, bool on) {
    if (_denied(_isOwnerOf(p))) return;
    p.isTrainer = on;
    if (on) p.trainerId = null;
    if (!on) {
      for (final c in clientsOf(p.id)) {
        c.trainerId = null;
      }
    }
    _commit();
  }

  void assign(Person p, String? trainerId) {
    if (_denied(_isOwnerOf(p) && (trainerId == null || trainers.any((t) => t.id == trainerId)))) return;
    p.trainerId = trainerId;
    _commit();
  }

  void setNote(Person p, String note) {
    if (_denied(role == Role.trainer && p.gymId == gymId && p.trainerId == meId)) return;
    p.note = clean(note, 160);
    _commit();
  }

  void broadcast(String title, String body, String audience, bool pin) {
    final known = const ['Everyone', 'Fee overdue', 'Trainers'].contains(audience) || trainers.any((t) => t.name == audience);
    if (_denied(role == Role.owner && known && clean(title, 60).isNotEmpty && clean(body, 400).isNotEmpty)) return;
    if (pin) {
      for (final n in gymNews) {
        n.pinned = false;
      }
    }
    news.add(Announcement(_id('n'), gymId, clean(title, 60), clean(body, 400), audience, now, pinned: pin));
    say('Posted to ${reachOf(audience)} people');
    _commit();
  }

  /// Demo switch. In the live app only the GymGen server can change this.
  void setGymStatus(GymStatus s) {
    if (!demo || role != Role.owner) return;
    gym.status = s;
    _commit();
  }

  // ---- shop: one GymGen catalogue, shared by every gym
  Product product(String id) => products.firstWhere((p) => p.id == id);
  int get cartCount => cart.values.fold(0, (a, b) => a + b);
  int get cartTotal => cart.entries.fold(0, (s, e) => s + product(e.key).price * e.value);
  List<Order> get myOrders => orders.where((o) => o.buyer == meId).toList().reversed.toList();

  void addToCart(String id, [int by = 1]) {
    if (!products.any((p) => p.id == id)) return;
    final n = ((cart[id] ?? 0) + by).clamp(0, 20);
    if (n <= 0) {
      cart.remove(id);
    } else {
      cart[id] = n;
    }
    _commit();
  }

  void checkout() {
    if (!demo || cart.isEmpty) return;
    orders.add(Order(_id('GG'), meId!, Map.of(cart), cartTotal, now));
    cart = {};
    say('Demo order placed. Nothing was charged');
    _commit();
  }

  /// Demo tracking: one step a day.
  int orderStep(Order o) => today.difference(dayOf(o.at)).inDays.clamp(0, 3);
  void askReturn(Order o) {
    if (o.buyer != meId) return;
    o.returnAsked = true;
    say('Return requested');
    _commit();
  }

  // ---- settings
  void setTheme(ThemeMode m) {
    themeMode = m;
    _commit();
  }

  void setAlerts({bool? buddy, bool? gym, bool? streak}) {
    buddyAlerts = buddy ?? buddyAlerts;
    gymAlerts = gym ?? gymAlerts;
    streakAlerts = streak ?? streakAlerts;
    _commit();
  }

  void setLeague(bool on) {
    inLeague = on;
    _commit();
  }

  void resetDemo() {
    if (!demo) return;
    inLeague = false;
    orders = [];
    cart = {};
    savedWorkouts = {};
    nudges = {};
    role = null;
    tab = 0;
    _seed();
    _commit();
  }

  // ---- internals
  int _n = 0;
  String _id(String prefix) => '$prefix${now.millisecondsSinceEpoch.toRadixString(36)}${_n++}';

  bool _isMe(Person p) => signedIn && p.id == meId && p.approved && role != Role.owner;
  bool _isOwnerOf(Person p) => role == Role.owner && p.gymId == gymId;

  /// Every write that touches shared data passes through here. Hiding a button
  /// is not a permission check. The server must repeat these same rules.
  bool _denied(bool allowed) {
    if (!allowed) {
      say('You do not have permission to do that');
      return true;
    }
    return _blocked();
  }

  int _goal(int g) => g.clamp(HabitRules.minGoal, HabitRules.maxGoal);

  bool _blocked() {
    if (locked) say('${gym.name} is read-only until its GymGen plan is renewed');
    return locked;
  }

  void _seed() {
    final s = Seed(now);
    gyms = seedGyms();
    people = s.people;
    crews = s.crews;
    news = s.news;
    payments = s.payments;
    logs = s.logs;
  }

  void _commit() {
    notifyListeners();
    prefs?.setString(_key, jsonEncode({
      'people': [for (final x in people) x.toJson()],
      'crews': [for (final x in crews) x.toJson()],
      'news': [for (final x in news) x.toJson()],
      'payments': [for (final x in payments) x.toJson()],
      'logs': [for (final x in logs) x.toJson()],
      'orders': [for (final x in orders) x.toJson()],
      'cart': cart,
      'saved': savedWorkouts.toList(),
      'nudges': nudges.toList(),
      'status': {for (final g in gyms) g.id: g.status.name},
      'theme': themeMode.name,
      'alerts': [buddyAlerts, gymAlerts, streakAlerts, inLeague],
      'me': meId, 'gym': gymId, 'role': role?.name,
    }));
  }

  void _load() {
    final raw = prefs?.getString(_key);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      List<T> list<T>(String k, T Function(Map<String, dynamic>) f) => [for (final x in j[k]) f(x)];
      people = list('people', Person.fromJson);
      crews = list('crews', Crew.fromJson);
      news = list('news', Announcement.fromJson);
      payments = list('payments', Payment.fromJson);
      logs = list('logs', SetLog.fromJson);
      orders = list('orders', Order.fromJson);
      cart = Map<String, int>.from(j['cart']);
      savedWorkouts = Set<String>.from(j['saved']);
      nudges = Set<String>.from(j['nudges'] ?? const []);
      for (final g in gyms) {
        g.status = GymStatus.values.byName(j['status'][g.id] ?? 'active');
      }
      themeMode = ThemeMode.values.byName(j['theme']);
      final alerts = List<bool>.from(j['alerts']);
      buddyAlerts = alerts[0];
      gymAlerts = alerts[1];
      streakAlerts = alerts[2];
      inLeague = alerts[3];
      meId = j['me'];
      gymId = j['gym'];
      role = j['role'] == null ? null : Role.values.byName(j['role']);
    } catch (e) {
      // The error text can contain member data, so only its type is logged.
      debugPrint('Saved demo data unreadable (${e.runtimeType}), starting fresh');
      _seed();
    }
  }
}

/// Indian digit grouping: 1,20,000.
String money(int n) {
  final s = n.toString();
  if (s.length <= 3) return s;
  final head = s.substring(0, s.length - 3).replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+$)'), (m) => '${m[1]},');
  return '$head,${s.substring(s.length - 3)}';
}

/// Trims, removes control and text-direction characters (used to disguise
/// names) and limits length.
String clean(String text, int max) {
  final t = text.replaceAll(RegExp('[\u0000-\u0009\u000B-\u001F\u007F-\u009F\u202A-\u202E\u2066-\u2069]'), '').trim();
  return t.runes.length <= max ? t : String.fromCharCodes(t.runes.take(max));
}
