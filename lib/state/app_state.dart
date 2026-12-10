import 'dart:convert';
import 'dart:io';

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
    _prune();
  }

  late List<Gym> gyms;
  late List<Person> people;
  late List<Crew> crews;
  late List<Announcement> news;
  late List<Payment> payments;
  late List<SetLog> logs;
  List<Instant> instants = [];
  Set<String> friendships = {}, friendAsks = {};

  /// Days each gym is closed, 1 = Monday ... 7 = Sunday. Set by the owner.
  Map<String, Set<int>> offDays = {};
  Set<int> offDaysOf(String gymId) => offDays[gymId] ?? const {};
  int openDays(String gymId) => 7 - offDaysOf(gymId).length;

  void setOffDay(int weekday, bool closed) {
    if (role != Role.owner || _blocked()) return;
    final set = {...offDaysOf(gymId)};
    closed ? set.add(weekday) : set.remove(weekday);
    if (set.length > 6) return say('A gym needs at least one open day');
    offDays[gymId] = set;
    final most = openDays(gymId);
    for (final p in people.where((p) => p.gymId == gymId)) {
      p.goals.updateAll((_, g) => g > most ? most : g);
    }
    _commit();
  }

  /// The opening screen shows once each time the app starts.
  bool splashDone = false;

  /// Where the Instants button was dragged to, for this session.
  Offset? _bubbleAt;
  Offset? get bubbleAt => _bubbleAt;
  set bubbleAt(Offset? o) {
    _bubbleAt = o;
    notifyListeners();
  }

  void finishSplash() {
    splashDone = true;
    notifyListeners();
  }

  List<Order> orders = [];
  Map<String, int> cart = {};
  Set<String> wish = {};

  void toggleWish(String id) {
    if (!products.any((p) => p.id == id)) return;
    if (!wish.remove(id)) wish.add(id);
    _commit();
  }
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
    splashDone = false;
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

  (String, VoidCallback)? toastAction;
  void say(String text, {String? action, VoidCallback? onAction}) {
    toast = text;
    toastAction = action == null || onAction == null ? null : (action, onAction);
    toastId++;
    notifyListeners();
  }

  // ---- phone number: the one login for an account
  /// The last ten digits, so +91 and spaces do not make a second account.
  static String phoneKey(String phone) {
    final d = phone.replaceAll(RegExp(r'\D'), '');
    return d.length > 10 ? d.substring(d.length - 10) : d;
  }

  static bool validPhone(String phone) => RegExp(r'^[6-9]\d{9}$').hasMatch(phoneKey(phone));
  Person? byPhone(String phone) => people.where((p) => phoneKey(p.phone) == phoneKey(phone)).firstOrNull;

  /// Demo only. The live version must confirm a one-time code sent to the
  /// number before this runs, on the server, never on the phone.
  bool signInDemo(String phone) {
    final p = byPhone(phone);
    if (!demo || signedIn || p == null) return false;
    gymId = p.gymId;
    meId = p.id;
    role = p.isTrainer ? Role.trainer : Role.member;
    tab = 0;
    splashDone = false;
    _commit();
    return true;
  }

  void join(Gym g, String name, String phone, int goal, {String? plan, int? age, int? heightCm, int? weightKg, String gender = '', String aim = '', String level = 'Beginner', Set<String> health = const {}, String? photo}) {
    if (signedIn || clean(name, 40).isEmpty || !validPhone(phone) || byPhone(phone) != null) return;
    final chosen = g.plans.containsKey(plan) ? plan! : g.plans.keys.first;
    final id = _id('u');
    int? within(int? v, int lo, int hi) => v == null || v < lo || v > hi ? null : v;
    people.add(
      Person(
        id: id,
        gymId: g.id,
        name: clean(name, 40),
        phone: phoneKey(phone),
        plan: chosen,
        fee: g.plans[chosen]!,
        due: today,
        approved: false,
        goals: {weekOf(now): _goal(goal, g.id)},
        age: within(age, 12, 100),
        heightCm: within(heightCm, 100, 250),
        weightKg: within(weightKg, 25, 300),
        gender: genders.contains(gender) ? gender : '',
        aim: aims.contains(aim) ? aim : '',
        level: levels.contains(level) ? level : 'Beginner',
        health: health.where(conditions.contains).toSet(),
        photo: photo,
      ),
    );
    gymId = g.id;
    meId = id;
    role = Role.member;
    splashDone = false;
    tab = 0;
    _commit();
  }

  // ---- views limited to the current gym
  List<Person> get roster => people.where((p) => p.gymId == gymId && p.approved).toList()..sort((a, b) => a.name.compareTo(b.name));
  List<Person> get requests => people.where((p) => p.gymId == gymId && !p.approved).toList();
  List<Person> get trainers => roster.where((p) => p.isTrainer).toList();
  List<Person> get members => roster.where((p) => !p.isTrainer).toList();
  List<Person> clientsOf(String id) => roster.where((p) => p.trainerId == id).toList();
  List<Crew> get myCrews => crews.where((c) => c.gymId == gymId && !c.direct && c.members.contains(meId)).toList();
  List<Announcement> get gymNews => news.where((n) => n.gymId == gymId).toList()..sort((a, b) => a.pinned == b.pinned ? b.at.compareTo(a.at) : (a.pinned ? -1 : 1));
  List<Announcement> get myNews => gymNews.where((n) => reaches(n.audience, me)).toList();
  List<Payment> get gymPayments => payments.where((p) => p.gymId == gymId).toList()..sort((a, b) => b.at.compareTo(a.at));

  /// What the bell counts: announcements not read or archived, and friend requests.
  List<Announcement> get inbox => myNews.where((n) => !n.archivedBy.contains(meId)).toList();
  List<Announcement> get archived => myNews.where((n) => n.archivedBy.contains(meId)).toList();
  int get unread => role == Role.owner ? requests.length : inbox.where((n) => !n.readBy.contains(meId)).length + askedMe.length + (feeDue ? 1 : 0);

  /// Fee reminder from five days before the due date until it is paid.
  bool get feeDue => role == Role.member && meId != null && !me.isTrainer && dueIn(me) <= 5;

  bool reaches(String audience, Person p) => switch (audience) {
    'Everyone' => true,
    _ when audience.startsWith('to:') => p.id == audience.substring(3),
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
  bool isSlipping(Person p) => p.lastVisit != null && !streak(p).paused && daysAway(p) >= HabitRules.slippingAfter(streak(p).goal, isNew: isNew(p));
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

  /// The last time this person said they would come, kept on the phone.
  String lastTime = '';

  /// The watch or health app chosen on this phone, opened from the You page.
  String watchApp = '', watchLabel = '';
  void setWatchApp(String package, String label) {
    watchApp = clean(package, 200);
    watchLabel = clean(label, 60);
    _commit();
  }

  /// Health details are for the person and their own trainer only.
  bool canSeeHealth(Person p) => meId != null && (p.id == meId || (role == Role.trainer && p.gymId == gymId && p.trainerId == meId));

  /// The time to offer first: the one picked last, else the usual hour.
  String get myTime => lastTime.isNotEmpty ? lastTime : usualTime;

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
  int together(Person p) => me.visits.where((v) => !dayOf(v).isBefore(weekOf(now)) && p.visits.any((o) => o.difference(v).inMinutes.abs() <= 90)).length;

  /// The one thing worth suggesting right now.
  Advice get advice {
    final (going, time) = intentOf(me, today);
    final buddies = <String, Buddy>{
      for (final id in this.buddies.map((p) => p.id))
        if (intentOf(person(id), today).$1 == Going.coming && !visitedOn(person(id), today)) id: (id: id, name: person(id).first, time: intentOf(person(id), today).$2),
    };
    return nextMove(
      st: streak(me),
      visits: me.visits,
      now: now,
      usual: usualTime,
      restToday: going == Going.rest,
      plannedAt: going == Going.coming ? time : null,
      missedPlan: missedPlan(me),
      buddies: buddies.values.toList(),
    );
  }

  String _nudgeKey(Person p) => '${today.toIso8601String()}|${p.id}';
  bool nudged(Person p) => nudges.contains(_nudgeKey(p));

  /// Only a crew mate with no plan, and only once a day from anyone.
  bool canNudge(Person p) =>
      p.id != meId && !nudged(p) && !visitedOn(p, today) && intentOf(p, today).$1 == Going.none && !streak(p).paused && (isFriend(p) || myCrews.any((c) => c.members.contains(p.id)));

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
    if (i == Going.coming && time.isNotEmpty) lastTime = clean(time, 8);
    if (dayOf(day) == dayOf(today)) _holdShare();
    _commit();
  }

  /// Today's plan reaches the crew only after it has stayed the same for a
  /// short while, so a quick change of mind does not ping anyone.
  static const shareDelay = Duration(seconds: 30);
  DateTime? _shareAt;
  Duration get shareLeft => _shareAt == null ? Duration.zero : _shareAt!.difference(DateTime.now());
  bool get sharePending => shareLeft > Duration.zero;
  void _holdShare() => _shareAt = DateTime.now().add(shareDelay);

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
    if (c.direct) dmSeen[c.id] = now;
    _commit();
  }

  // ---- phone notifications

  /// Keys of things already shown as a phone notification.
  Set<String> alerted = {};

  /// What should pop up on the phone now and has not yet: messages from
  /// others, announcements that reach you, and a streak or goal nudge.
  List<Alert> dueAlerts() {
    if (!signedIn || !me.approved) return const [];
    final out = <Alert>[];
    for (final c in crews.where((c) => c.gymId == gymId && c.members.contains(meId))) {
      for (final m in c.chat.where((m) => m.from != meId && now.difference(m.at).inHours < 24)) {
        final key = 'm:${c.id}:${m.at.millisecondsSinceEpoch}:${m.from}';
        if (c.direct && !m.at.isAfter(dmSeen[c.id] ?? DateTime(2000))) continue;
        final who = person(m.from).first;
        out.add(Alert(key, c.direct ? person(m.from).name : c.name, c.direct ? m.text : '$who: ${m.text}', AlertKind.message));
      }
    }
    if (role != Role.owner) {
      for (final n in gymNews.where((n) => reaches(n.audience, me) && !n.readBy.contains(meId) && now.difference(n.at).inDays < 3)) {
        out.add(Alert('n:${n.id}', n.title, n.body, AlertKind.news, image: n.image));
      }
    }
    if (role == Role.member) {
      final st = streak(me);
      final week = weekOf(now).millisecondsSinceEpoch;
      if (st.weeks > 0 && st.atRisk) {
        out.add(Alert('s:$week', 'Your ${st.weeks}-week streak is at risk', '${st.toKeep} more ${st.toKeep == 1 ? 'visit' : 'visits'} this week keeps it. ${st.daysLeft} ${st.daysLeft == 1 ? 'day' : 'days'} left.', AlertKind.streak));
      } else if (st.goal > 0 && st.perfect) {
        out.add(Alert('g:$week', 'Weekly goal done', '${st.done} of ${st.goal} visits this week. Nice work.', AlertKind.streak));
      }
    }
    bool wanted(Alert a) => switch (a.kind) {
      AlertKind.message => buddyAlerts,
      AlertKind.news => gymAlerts,
      AlertKind.streak => streakAlerts,
    };
    return out.where((a) => !alerted.contains(a.key) && wanted(a)).toList();
  }

  /// Remembers alerts as shown, so each one pops up once.
  void markAlerted(Iterable<Alert> list) {
    if (list.isEmpty) return;
    alerted.addAll(list.map((a) => a.key));
    if (alerted.length > 400) alerted = alerted.skip(alerted.length - 300).toSet();
    _commit();
  }

  // ---- trainer and client chat
  static const keepChoices = [30, 90, 365];

  /// When this phone last opened each private chat, for the unread dot.
  Map<String, DateTime> dmSeen = {};

  /// The private chat between a trainer and their client, made on first use.
  /// Null when the two are not trainer and client.
  Crew? chatWith(Person other) {
    final pair = me.isTrainer ? (me, other) : (other, me);
    final ok = signedIn && other.gymId == gymId && pair.$2.trainerId == pair.$1.id && pair.$1.isTrainer;
    if (!ok) return null;
    final id = 'dm:${pair.$1.id}:${pair.$2.id}';
    final found = crews.where((c) => c.id == id).firstOrNull;
    if (found != null) return found;
    final c = Crew(id, gymId, '', [pair.$1.id, pair.$2.id], [], keepDays: 365);
    crews.add(c);
    _commit();
    return c;
  }

  /// The other person in a private chat.
  Person otherIn(Crew c) => person(c.members.firstWhere((m) => m != meId, orElse: () => c.members.first));

  /// Either side can shorten or lengthen how long messages are kept.
  void setKeep(Crew c, int days) {
    if (_denied(c.direct && c.members.contains(meId) && keepChoices.contains(days))) return;
    c.keepDays = days;
    _purgeChats();
    say('Messages now disappear after ${keepText(days)}');
    _commit();
  }

  static String keepText(int days) => days >= 365 ? '1 year' : '$days days';

  void markSeen(Crew c) {
    dmSeen[c.id] = now;
    _commit();
  }

  /// A message from the other side that this phone has not opened yet.
  bool unseen(Crew c) => c.chat.any((m) => m.from != meId && m.at.isAfter(dmSeen[c.id] ?? DateTime(2000)));

  /// Drops messages older than each chat's limit, on every phone that loads it.
  void _purgeChats() {
    for (final c in crews.where((c) => c.keepDays > 0)) {
      c.chat.removeWhere((m) => now.difference(m.at).inDays >= c.keepDays);
    }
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
    for (final n in inbox) {
      changed = n.readBy.add(meId!) || changed;
    }
    if (changed) _commit();
  }

  void markRead(Announcement n, [bool read = true]) {
    if (_denied(myNews.contains(n))) return;
    read ? n.readBy.add(meId!) : n.readBy.remove(meId);
    _commit();
  }

  void archive(Announcement n, [bool on = true]) {
    if (_denied(myNews.contains(n))) return;
    if (on) {
      n.archivedBy.add(meId!);
      n.readBy.add(meId!);
    } else {
      n.archivedBy.remove(meId);
    }
    _commit();
  }

  // ---- friends: anyone at the same gym, with their consent
  static String _pair(String a, String b) => a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';
  bool isFriend(Person p) => meId != null && friendships.contains(_pair(p.id, meId!));
  bool askedThem(Person p) => friendAsks.contains('$meId|${p.id}');
  List<Person> get friends => roster.where((p) => p.id != meId && isFriend(p)).toList();
  List<Person> get askedMe => roster.where((p) => friendAsks.contains('${p.id}|$meId')).toList();

  /// Crew mates and friends, once each, people at the gym or coming first.
  List<Person> get buddies {
    final ids = {for (final c in myCrews) ...c.members, for (final f in friends) f.id}..remove(meId);
    int rank(Person p) => inNow(p)
        ? 0
        : visitedOn(p, today)
        ? 2
        : switch (intentOf(p, today).$1) {
            Going.coming => 1,
            Going.none => 3,
            Going.rest => 4,
          };
    return [for (final id in ids) person(id)]..sort((a, b) => rank(a) == rank(b) ? a.name.compareTo(b.name) : rank(a) - rank(b));
  }

  bool canAskFriend(Person p) => p.id != meId && p.gymId == gymId && p.approved && me.approved && !isFriend(p) && !askedThem(p);

  void askFriend(Person p) {
    if (_denied(canAskFriend(p))) return;
    // If they already asked me, asking back is the same as saying yes.
    if (friendAsks.remove('${p.id}|$meId')) {
      friendships.add(_pair(p.id, meId!));
      say('You and ${p.first} are now gym friends');
    } else {
      friendAsks.add('$meId|${p.id}');
      say('${p.first} will see your request');
    }
    _commit();
  }

  void answerFriend(Person p, bool yes) {
    if (_denied(friendAsks.contains('${p.id}|$meId'))) return;
    friendAsks.remove('${p.id}|$meId');
    if (yes) friendships.add(_pair(p.id, meId!));
    _commit();
  }

  void unfriend(Person p) {
    friendships.remove(_pair(p.id, meId!));
    friendAsks.remove('$meId|${p.id}');
    _commit();
  }

  // ---- instants: photos for the gym, gone after 48 hours
  static const instantLife = Duration(hours: 48), instantLimit = 3;
  bool _live(Instant i) => now.difference(i.at) < instantLife;

  /// Visible to everyone at this gym, grouped by person, mine first, then newest.
  List<List<Instant>> get instantGroups {
    final live = instants.where((i) => i.gymId == gymId && !i.removed && _live(i) && roster.any((p) => p.id == i.personId)).toList()..sort((a, b) => a.at.compareTo(b.at));
    final groups = <String, List<Instant>>{};
    for (final i in live) {
      groups.putIfAbsent(i.personId, () => []).add(i);
    }
    int mine(List<Instant> g) => g.first.personId == meId ? 0 : 1;
    return groups.values.toList()..sort((a, b) => mine(a) != mine(b) ? mine(a) - mine(b) : b.last.at.compareTo(a.last.at));
  }

  int get unseenInstants => instantGroups.expand((g) => g).where((i) => i.personId != meId && !i.seenBy.contains(meId)).length;

  /// Deleted ones still count, so the limit cannot be reset by deleting.
  int get instantsLeft => instantLimit - instants.where((i) => i.personId == meId && _live(i)).length;
  DateTime? get nextInstantSlot {
    final mine = instants.where((i) => i.personId == meId && _live(i)).toList()..sort((a, b) => a.at.compareTo(b.at));
    return instantsLeft > 0 || mine.isEmpty ? null : mine.first.at.add(instantLife);
  }

  bool get canPostInstant => signedIn && me.approved && role != Role.owner && !locked;

  bool postInstant(String path, {String caption = ''}) {
    if (_denied(canPostInstant)) return false;
    if (instantsLeft <= 0) {
      say('Three photos per 48 hours. You can post again later');
      return false;
    }
    instants.add(Instant(_id('i'), gymId, meId!, now, path: path, caption: clean(caption, 80), seenBy: {meId!}));
    _commit();
    return true;
  }

  void removeInstant(Instant i) {
    if (_denied(i.personId == meId)) return;
    i.removed = true;
    _deleteFile(i);
    _commit();
  }

  void likeInstant(Instant i) {
    if (meId == null || i.personId == meId) return;
    if (!i.likedBy.remove(meId!)) i.likedBy.add(meId!);
    _commit();
  }

  void seeInstant(Instant i) {
    if (meId != null && i.seenBy.add(meId!)) _commit();
  }

  void _deleteFile(Instant i) {
    final f = i.path;
    i.path = null;
    if (f == null) return;
    try {
      File(f).deleteSync();
    } catch (_) {}
  }

  /// Expired photos leave the phone, not just the screen.
  void _prune() {
    for (final i in instants.where((i) => !_live(i))) {
      _deleteFile(i);
    }
    instants.removeWhere((i) => now.difference(i.at) > instantLife * 2);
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
    final months = switch (p.plan) {
      'Quarterly' => 3,
      'Yearly' => 12,
      _ => 1,
    };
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
          person: p,
          kind: Need.away,
          rank: (isNew(p) ? 500 : 300) - daysAway(p),
          why: 'Away ${daysAway(p)} days${isNew(p) ? ', new member' : ''}${overdue(p) ? '. Fee is late too, say hello first' : ''}',
        ),
      for (final p in members.where((p) => overdue(p) && !isSlipping(p))) (person: p, kind: Need.fee, why: '₹${money(p.fee)} is ${-dueIn(p)} days late', rank: 200 - dueIn(p)),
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

  /// Owners change anyone's plan; members change their own. The new price
  /// applies from the next payment, so nothing already paid is lost.
  void setPlan(Person p, String plan) {
    if (_denied((_isOwnerOf(p) || _isMe(p)) && !p.isTrainer && gym.plans.containsKey(plan))) return;
    if (p.plan == plan) return;
    p.plan = plan;
    p.fee = gym.plans[plan]!;
    if (_isMe(p)) say('$plan plan from your next payment');
    _commit();
  }

  /// Monthly price of a plan, to compare plans fairly.
  int perMonth(String plan) =>
      (gym.plans[plan]! /
              switch (plan) {
                'Quarterly' => 3,
                'Yearly' => 12,
                _ => 1,
              })
          .round();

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

  void broadcast(String title, String body, String audience, bool pin, {String? image}) {
    final known = const ['Everyone', 'Fee overdue', 'Trainers'].contains(audience) || trainers.any((t) => t.name == audience);
    if (_denied(role == Role.owner && known && clean(title, 60).isNotEmpty && clean(body, 400).isNotEmpty)) return;
    if (pin) {
      for (final n in gymNews) {
        n.pinned = false;
      }
    }
    news.add(Announcement(_id('n'), gymId, clean(title, 60), clean(body, 400), audience, now, pinned: pin, image: image));
    say('Posted to ${reachOf(audience)} people');
    _commit();
  }

  /// A trainer's message to one client, or to all of their clients.
  void messageClients(String text, {Person? to}) {
    final body = clean(text, 400);
    final ok = role == Role.trainer && body.isNotEmpty && (to == null || (to.gymId == gymId && to.trainerId == meId));
    if (_denied(ok)) return;
    final title = to == null ? '${me.first}, to all clients' : '${me.first}, your trainer';
    news.add(Announcement(_id('n'), gymId, title, body, to == null ? me.name : 'to:${to.id}', now, readBy: {meId!}));
    say(to == null ? 'Sent to ${clientsOf(meId!).length} clients' : 'Sent to ${to.first}');
    _commit();
  }

  /// Trainers move their own clients up or down a level.
  void setLevel(Person p, String level) {
    if (_denied(role == Role.trainer && p.trainerId == meId && levels.contains(level))) return;
    p.level = level;
    _commit();
  }

  /// A new face photo, after it passed the face check.
  void setPhoto(String path) {
    if (_denied(signedIn)) return;
    me.photo = path;
    say('Photo updated');
    _commit();
  }

  /// What a plan includes, one benefit a line. Members see it when choosing.
  void setPlanPerks(String plan, String text) {
    if (_denied(role == Role.owner && gym.plans.containsKey(plan))) return;
    gym.perks[plan] = text.split('\n').map((l) => clean(l, 60)).where((l) => l.isNotEmpty).take(8).join('\n');
    _commit();
  }

  /// Owners set their own plan prices. New members and plan changes pay the new price.
  void setPlanPrice(String plan, int price) {
    if (_denied(role == Role.owner && gym.plans.containsKey(plan) && price >= 100 && price <= 200000)) return;
    gym.plans[plan] = price;
    say('$plan is now ₹${money(price)}');
    _commit();
  }

  /// Everyone who checked in on [day], earliest first.
  List<Person> visitorsOn(DateTime day) {
    final d = dayOf(day);
    final hit = roster.where((p) => p.visits.any((v) => dayOf(v) == d)).toList();
    DateTime first(Person p) => p.visits.where((v) => dayOf(v) == d).reduce((a, b) => a.isBefore(b) ? a : b);
    hit.sort((a, b) => first(a).compareTo(first(b)));
    return hit;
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

  /// Display zoom for the whole app: everything scales, not only text.
  static const zooms = {'Small': 0.9, 'Medium': 1.0, 'Large': 1.12};
  double zoom = 1.0;
  void setZoom(double z) {
    if (!zooms.containsValue(z)) return;
    zoom = z;
    _commit();
  }

  /// A fine matte grain on the background.
  bool grain = true;
  void setGrain(bool on) {
    grain = on;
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
    lastTime = '';
    watchApp = '';
    watchLabel = '';
    savedWorkouts = {};
    nudges = {};
    for (final i in instants) {
      _deleteFile(i);
    }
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

  int _goal(int g, [String? gym]) => g.clamp(HabitRules.minGoal, openDays(gym ?? gymId));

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
    instants = s.instants;
    friendships = s.friends;
    friendAsks = s.asks;
    offDays = {'iron': {7}};
  }

  void _commit() {
    notifyListeners();
    prefs?.setString(
      _key,
      jsonEncode({
        'people': [for (final x in people) x.toJson()],
        'crews': [for (final x in crews) x.toJson()],
        'news': [for (final x in news) x.toJson()],
        'payments': [for (final x in payments) x.toJson()],
        'logs': [for (final x in logs) x.toJson()],
        'orders': [for (final x in orders) x.toJson()],
        'cart': cart,
        'wish': wish.toList(),
        'lastTime': lastTime,
        'alerted': alerted.toList(),
        'dmSeen': dmSeen.map((k, v) => MapEntry(k, v.toIso8601String())),
        'watch': [watchApp, watchLabel],
        'saved': savedWorkouts.toList(),
        'nudges': nudges.toList(),
        'instants': [for (final x in instants) x.toJson()],
        'friends': friendships.toList(),
        'asks': friendAsks.toList(),
        'off': {for (final e in offDays.entries) e.key: e.value.toList()},
        'status': {for (final g in gyms) g.id: g.status.name},
        'prices': {for (final g in gyms) g.id: g.plans},
        'perks': {for (final g in gyms) g.id: g.perks},
        'theme': themeMode.name,
        'zoom': zoom,
        'grain': grain,
        'alerts': [buddyAlerts, gymAlerts, streakAlerts, inLeague],
        'me': meId,
        'gym': gymId,
        'role': role?.name,
      }),
    );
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
      wish = Set<String>.from(j['wish'] ?? const []);
      lastTime = j['lastTime'] is String ? j['lastTime'] as String : '';
      alerted = {...((j['alerted'] ?? const []) as List).whereType<String>()};
      dmSeen = {for (final e in ((j['dmSeen'] ?? {}) as Map).entries) e.key as String: DateTime.parse(e.value as String)};
      if (j['watch'] case [String a, String b]) {
        watchApp = a;
        watchLabel = b;
      }
      savedWorkouts = Set<String>.from(j['saved']);
      nudges = Set<String>.from(j['nudges'] ?? const []);
      if (j['instants'] != null) {
        instants = list('instants', Instant.fromJson);
        friendships = Set<String>.from(j['friends']);
        friendAsks = Set<String>.from(j['asks']);
        offDays = {for (final e in ((j['off'] ?? {}) as Map).entries) e.key as String: Set<int>.from(e.value)};
      }
      for (final g in gyms) {
        g.status = GymStatus.values.byName(j['status'][g.id] ?? 'active');
        if (j['perks']?[g.id] case Map saved) {
          for (final e in saved.entries) {
            if (g.plans.containsKey(e.key) && e.value is String) g.perks[e.key as String] = e.value as String;
          }
        }
        if (j['prices']?[g.id] case Map saved) {
          for (final e in saved.entries) {
            if (g.plans.containsKey(e.key) && e.value is int) g.plans[e.key as String] = e.value as int;
          }
        }
      }
      _purgeChats();
      themeMode = ThemeMode.values.byName(j['theme']);
      if (j['zoom'] case num z when zooms.containsValue(z.toDouble())) zoom = z.toDouble();
      grain = j['grain'] as bool? ?? true;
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

enum AlertKind { message, news, streak }

/// One phone notification.
class Alert {
  final String key, title, body;
  final AlertKind kind;
  final String? image;
  const Alert(this.key, this.title, this.body, this.kind, {this.image});
}
