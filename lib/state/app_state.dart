import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import '../api/api_client.dart';
import '../api/cloud_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog.dart';
import '../data/onboarding_fields.dart';
import '../logic/achievements.dart';
import '../logic/comeback.dart';
import '../logic/desk_code.dart';
import '../logic/fit.dart';
import '../logic/insights.dart';
import '../logic/levels.dart';
import '../models/classes.dart';
import '../data/level_workouts.dart';
import '../logic/reminders.dart';
import '../logic/notify_rank.dart';
import '../logic/streak.dart';
import '../models/models.dart';

enum Need { join, away, fee }

typedef NeedItem = ({Person person, Need kind, String why, int rank});

class AppState extends ChangeNotifier {
  static const _key = 'gymgen.v2';
  static const _heatmapKey = 'gymgen.heatmap.v1';
  final SharedPreferences? prefs;
  final DateTime Function() clock;

  /// Role switching, sample data and fake payments exist only when this is on.
  /// It is off unless a build asks for it, so a demo cannot ship by accident.
  final bool demo;

  /// Tests fill a demo state with sample data through this. The app itself
  /// ships with no sample people or gyms: an owner creates the first gym.
  final void Function(AppState)? fixture;
  AppState({required this.demo, this.prefs, this.clock = DateTime.now, this.fixture}) {
    if (demo) {
      _seed();
      _load();
      final saved = prefs?.getString(_key);
      if (saved != null) CloudSync.instance.push(prefs!, saved);
    } else {
      gyms = [];
      people = [];
      crews = [];
      news = [];
      payments = [];
      refunds = [];
      logs = [];
      adjusts = [];
      claims = [];
      reports = [];
      referrals = [];
      // Real builds keep the signed-in session across restarts.
      _load();
      final saved = prefs?.getString(_key);
      if (saved != null) CloudSync.instance.push(prefs!, saved);
    }
    _prune();
    settleEndedMemberships();
  }

  late List<Gym> gyms;
  late List<Person> people;
  late List<Crew> crews;
  late List<Announcement> news;
  late List<Payment> payments;

  /// Entry fees owed back to people the owner turned away. The ref keeps
  /// their name, phone and UTR, since the person record is gone.
  List<Payment> refunds = [];
  late List<SetLog> logs;

  /// Points changes that are not workouts (gym moves).
  late List<PointAdjust> adjusts;
  List<Instant> instants = [];

  /// Weekly classes, and bookings as 'b|class|yyyy-mm-dd|person|ms' or
  /// cancellations as 'x|...'. Plain strings so the cloud merge unions them;
  /// the newest entry per person decides.
  List<GymClass> classes = [];
  Set<String> bookings = {};
  Set<String> friendships = {}, friendAsks = {};

  /// Kudos as 'from|to|yyyy-mm-dd': one per person per workout day. A set of
  /// plain strings, so the cloud merge unions every phone's kudos.
  Set<String> kudos = {};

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
      final week = weekOf(now);
      p.goals.updateAll((w, g) => !w.isBefore(week) && g > most ? most : g);
      if (goalFor(week, p.goals) > most) p.goals[week] = most;
    }
    _commit();
  }

  /// Owner edits a gym setting kept in the onboarding profile, such as opening hours.
  void setGymText(String field, String value) {
    if (role != Role.owner || _blocked()) return;
    final pr = gym.profile;
    if (pr == null) return;
    gym.profile = GymProfile(text: {...pr.text, field: value}, picks: pr.picks, gymgenPlan: pr.gymgenPlan, paidAt: pr.paidAt);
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
  ThemeMode themeMode = ThemeMode.system;
  bool buddyAlerts = true, gymAlerts = true, streakAlerts = true, inLeague = false;

  String? meId;
  String gymId = '';
  Role? role;
  int tab = 0;
  String? toast;
  int toastId = 0;

  DateTime get now => clock();
  DateTime get today => dayOf(now);

  // ---- session
  bool get signedIn => role != null;
  Gym get gym => gyms.where((g) => g.id == gymId).firstOrNull ?? gyms.firstOrNull ?? _noGym;
  static final _noGym = Gym('', 'No gym yet', '', '', const {});
  Person get me => person(meId ?? 'me');
  bool get locked => gym.status == GymStatus.readOnly;

  /// Someone by id. A member who deleted their account comes back as a
  /// "Deleted member" stand-in, so lists that still mention them never crash.
  Person person(String id) => personOrNull(id) ?? _gone.putIfAbsent(id, () => _goneOf(id));
  Person? personOrNull(String id) => people.where((p) => p.id == id).firstOrNull;
  final _gone = <String, Person>{};
  static Person _goneOf(String id) =>
      Person(id: id, gymId: '', name: 'Deleted member', phone: '', plan: 'Monthly', fee: 0, due: DateTime(2000), approved: false);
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

  /// The end of the owner walkthrough: lists the gym, makes its owner and
  /// signs them in. Returns the new gym, or null when a required field is
  /// missing or the owner's phone is already taken.
  Gym? createGym(GymProfile p, Map<String, int> plans, {Map<String, String> perks = const {}, Map<String, int> months = const {}}) {
    final name = clean(p[F.gymName], 40), owner = clean(p[F.ownerName], 40);
    final cleanPlans = {
      for (final e in plans.entries)
        if (clean(e.key, 30).isNotEmpty && e.value > 0) clean(e.key, 30): e.value,
    };
    // A number already in use may only open another gym when its owner is
    // the one signed in: the same owner adding a branch.
    final taken = byPhone(p[F.ownerPhone]);
    final sameOwner = taken != null && signedIn && role == Role.owner && phoneKey(me.phone) == phoneKey(p[F.ownerPhone]);
    if (name.isEmpty || owner.isEmpty || !validPhone(p[F.ownerPhone]) || (taken != null && !sameOwner) || cleanPlans.isEmpty) return null;
    final letters = name.toUpperCase().replaceAll(RegExp('[^A-Z]'), '').padRight(3, 'G').substring(0, 3);
    var n = 10 + now.millisecondsSinceEpoch % 90, code = '$letters$n';
    while (gymByCode(code) != null) {
      code = '$letters${++n}';
    }
    final g = Gym(
      _id('g'),
      name,
      clean(p[F.area], 40),
      code,
      cleanPlans,
      upi: clean(p[F.upi], 60),
      entryFee: int.tryParse(p[F.entryFee].trim()) ?? 0,
      verified: p[F.proof].trim().isNotEmpty,
      profile: p,
    );
    for (final e in perks.entries) {
      final k = clean(e.key, 30);
      if (g.plans.containsKey(k)) g.perks[k] = _perkLines(e.value);
    }
    for (final e in months.entries) {
      final k = clean(e.key, 30);
      if (g.plans.containsKey(k) && e.value >= 1 && e.value <= 24) g.months[k] = e.value;
    }
    gyms.add(g);
    final id = _id('o');
    people.add(Person(id: id, gymId: g.id, name: owner, phone: phoneKey(p[F.ownerPhone]), plan: '', fee: 0, due: today, isOwner: true));
    final open = p.picks[F.openDays] ?? weekdays;
    offDays[g.id] = {
      for (final (i, d) in weekdays.indexed)
        if (!open.contains(d)) i + 1,
    };
    gymId = g.id;
    meId = id;
    role = Role.owner;
    splashDone = false;
    tab = 0;
    _commit();
    return g;
  }

  /// Owner submits ownership proof after skipping verification during setup.
  void submitVerification(String proofKind, String proofPath) {
    final g = gym;
    final p = g.profile;
    if (p != null) {
      p.text[F.proof] = proofPath;
      p.picks[F.proofKind] = [proofKind];
    }
    g.verified = true;
    say('Ownership proof submitted · ${g.name} is now verified');
    _commit();
  }

  /// An owner of several gyms moves between them without signing out.
  static const _demoIds = {'me', 't1', 'bt', 'b0'};

  /// Gyms whose owner has the signed-in owner's phone number. Never anyone
  /// else's gym, even when it is stored on this phone.
  List<Gym> get myGyms {
    if (!signedIn || role != Role.owner) return const [];
    final mine = phoneKey(me.phone);
    return gyms.where((g) => people.any((p) => p.isOwner && p.gymId == g.id && phoneKey(p.phone) == mine)).toList();
  }

  void switchGym(String id) {
    if (myGyms.every((g) => g.id != id)) return;
    final owner = people.where((p) => p.isOwner && p.gymId == id && phoneKey(p.phone) == phoneKey(me.phone)).firstOrNull;
    if (owner == null) return;
    meId = owner.id;
    if (demo && role != null && gyms.length > 1 && meId != null && id != gymId && _demoIds.contains(meId)) return enter(role!, gym: id);
    gymId = id;
    tab = 0;
    _commit();
  }

  void signOut() {
    role = null;
    tab = 0;
    _commit();
  }

  /// Set by the desk's Today card; People reads it once and clears it.
  bool peoplePresent = false;

  void openPresent() {
    peoplePresent = true;
    go(1);
  }

  static const _tabKey = 'gymgen.tab';

  void go(int i) {
    tab = i;
    if (role != null) prefs?.setInt('$_tabKey.${role!.name}', i);
    used('tab:$i');
    notifyListeners();
  }

  (String, VoidCallback)? toastAction;
  int? toastSeconds;
  void say(String text, {String? action, VoidCallback? onAction, int? countdown}) {
    toast = text;
    toastAction = action == null || onAction == null ? null : (action, onAction);
    toastSeconds = action == null || onAction == null ? null : countdown;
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
  /// The account on [phone]: the current one before any that left.
  Person? byPhone(String phone) {
    final all = people.where((p) => phoneKey(p.phone) == phoneKey(phone));
    return all.where((p) => p.leftOn == null).firstOrNull ?? all.firstOrNull;
  }

  /// Pulls the newest cloud state holding [phone] into this device, then
  /// signs in as that person. Returns null on success, else the reason.
  /// TODO: confirm a free one-time code before trusting the number.
  Future<String?> signInCloud(String phone) async {
    final api = ApiClient();
    // Always pull the shared cloud world so every account made on any phone
    // can sign in here; local-only items are kept by [_restore].
    if (!validPhone(phone)) return 'Enter a valid 10-digit mobile number.';
    final local = byPhone(phone) != null;
    if (!api.configured) return local ? null : 'No account with this number. Join a gym first.';
    final err = await _restore(api, '/v1/sync/restore', {'phone': phoneKey(phone)});
    if (err != null && local) return null;
    if (err != null) return restoreError(err);
    return byPhone(phone) == null ? 'No account with this number. Join a gym first.' : null;
  }

  /// True while [refreshCloud] pulls the newest cloud state.
  bool syncing = false;

  /// Pulls the newest cloud state for the signed-in person into this phone,
  /// keeping the session and any items the cloud has not received yet.
  Future<void> refreshCloud() async {
    final api = ApiClient();
    if (prefs == null || !signedIn || syncing || !api.configured) return;
    syncing = true;
    notifyListeners();
    try {
      await _restore(api, '/v1/sync/restore', {'phone': phoneKey(me.phone)}, keep: true);
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  /// Looks a gym code up in the cloud when this phone does not hold it yet
  /// (a fresh install starts empty). Only before anyone signs in, so a
  /// signed-in phone's own data is never replaced.
  Future<Gym?> findGym(String code) async {
    final local = gymByCode(code);
    if (local != null || meId != null) return local;
    final api = ApiClient();
    if (!api.configured) return null;
    await _restore(api, '/v1/sync/gym', {'code': code.trim().toUpperCase()}, onlyIfSignedOut: true);
    return gymByCode(code);
  }

  /// What to tell the person for a [_restore] result: 0 offline, -2 slow,
  /// -1 an unreadable reply, else the HTTP status.
  static String restoreError(int err) => switch (err) {
        0 => 'No internet connection. Check your network and try again.',
        -2 => 'GymGen is taking too long to answer. Try again.',
        400 => 'Enter a valid 10-digit mobile number.',
        404 => 'No account with this number. Join a gym first.',
        _ => 'GymGen had a problem signing you in. Try again in a moment.',
      };

  /// Loads a synced state from [path]; returns null, an HTTP status, 0 when
  /// offline, -2 on a timeout or -1 for any other failure.
  /// With [keep], this phone's signed-in session stays as it is.
  Future<int?> _restore(ApiClient api, String path, Map<String, dynamic> body, {bool keep = false, bool onlyIfSignedOut = false}) async {
    try {
      final r = await api.post(path, body);
      if (onlyIfSignedOut && meId != null) return null;
      final st = Map<String, dynamic>.from(r['state'] as Map)
        ..remove('me')
        ..remove('gym')
        ..remove('role');
      // Keep items this phone has that the cloud has not received yet.
      final mine = prefs?.getString(_key);
      if (mine != null) {
        final m = jsonDecode(mine) as Map<String, dynamic>;
        if (keep) for (final k in const ['me', 'gym', 'role']) st[k] = m[k];
        m.forEach((k, v) {
          final c = st[k];
          if (v is! List || c is! List) return;
          String id(dynamic x) => x is Map && x.containsKey('id') ? 'id:${x['id']}' : 'v:${jsonEncode(x)}';
          final have = c.map(id).toSet();
          st[k] = [...c, ...v.where((x) => !have.contains(id(x)))];
        });
      }
      st['secrets'] = secrets;
      await prefs?.setString(_key, jsonEncode(st));
      _load();
      settleEndedMemberships();
      notifyListeners();
      return null;
    } on ApiError catch (e) {
      return e.status;
    } on TimeoutException {
      return -2;
    } on SocketException {
      return 0;
    } on HttpException {
      return 0;
    } catch (e) {
      // http's ClientException wraps a dropped connection.
      return e.runtimeType.toString() == 'ClientException' ? 0 : -1;
    }
  }

  /// Signs in as the local person with [phone] (after [signInCloud] synced).
  bool signInDemo(String phone) {
    final p = byPhone(phone);
    if (signedIn || p == null) return false;
    gymId = p.gymId;
    meId = p.id;
    role = p.isOwner ? Role.owner : (p.isTrainer ? Role.trainer : Role.member);
    tab = 0;
    splashDone = false;
    _commit();
    return true;
  }

  /// Returns null on success, otherwise the reason to show the person.
  String? join(
    Gym g,
    String name,
    String phone,
    int goal, {
    String? plan,
    int? age,
    int? heightCm,
    int? weightKg,
    String gender = '',
    String aim = '',
    String level = 'Beginner',
    Set<String> health = const {},
    String? photo,
    Set<String> consent = const {},
    String entryRef = '',
    String? entryShot,
    bool asTrainer = false,
    String trainerCode = '',
    Set<int> workDays = const {},
  }) {
    if (signedIn) return 'Sign out first.';
    if (asTrainer && g.trainerCode.isEmpty) return 'This gym has no trainer code yet. Ask the owner to set one in More → Trainer code.';
    if (asTrainer && !trainerCodeOk(g, trainerCode)) return 'Wrong trainer code. Ask the owner.';
    final days = _openOnly(g.id, workDays);
    if (asTrainer && days.isEmpty) return 'Pick at least one day the gym is open.';
    if (asTrainer) goal = days.length;
    // A trainer pays no entry fee and picks no plan; the owner is warned on the request.
    if (!asTrainer && g.entryFee > 0 && clean(entryRef, 40).length < 6 && entryShot == null) return 'Add the payment reference or a screenshot.';
    if (clean(name, 40).isEmpty) return 'Enter your name.';
    if (!validPhone(phone)) return 'Enter a valid phone number.';
    // A member who left can join again (here or elsewhere); anyone else signs in.
    final before = people.where((p) => phoneKey(p.phone) == phoneKey(phone)).toList();
    if (before.any((p) => p.leftOn == null)) return 'This number already has an account. Sign in instead.';
    final moved = before.isEmpty || asTrainer ? null : (before..sort((a, b) => b.leftOn!.compareTo(a.leftOn!))).first;
    final chosen = g.plans.containsKey(plan) ? plan! : g.plans.keys.first;
    final id = _id('u');
    int? within(int? v, int lo, int hi) => v == null || v < lo || v > hi ? null : v;
    people.add(
      Person(
        id: id,
        gymId: g.id,
        name: clean(name, 40),
        phone: phoneKey(phone),
        plan: asTrainer ? '' : chosen,
        fee: asTrainer ? 0 : g.plans[chosen]!,
        due: today,
        approved: false,
        isTrainer: asTrainer,
        goals: {weekOf(now): _goal(goal, g.id)},
        age: within(age, 10, 90),
        heightCm: within(heightCm, 100, 250),
        weightKg: within(weightKg, 25, 300),
        bodyLogs: [
          if (within(heightCm, 100, 250) case final h?)
            if (within(weightKg, 25, 300) case final w?) BodyLog(now, h, w),
        ],
        gender: genders.contains(gender) ? gender : '',
        aim: asTrainer ? '' : (aims.contains(aim) ? aim : ''),
        level: asTrainer ? '' : 'Rookie',
        health: {
          for (final h in health)
            if (clean(h, 40).isNotEmpty && !(gender == 'Male' && femaleConditions.contains(h))) clean(h, 40),
        }.take(12).toSet(),
        photo: consent.contains('face') ? photo : null,
        consent: consent.where(const {'face', 'health'}.contains).toSet(),
      ),
    );
    if (asTrainer) people.last.workDays = days;
    if (!asTrainer && g.entryFee > 0) payments.add(Payment(_id('p'), g.id, id, g.entryFee, 'upi', now, ref: clean(entryRef, 40), plan: 'Entry fee', shot: entryShot));
    // Joined on a friend's invite: the owner now sees the offer to approve.
    final invite = referrals.where((r) => r.gymId == g.id && r.phone == phoneKey(phone) && r.state == ReferState.invited).firstOrNull;
    if (invite != null) {
      invite.joinedId = id;
      invite.state = ReferState.joined;
    }
    if (moved != null) {
      // Points live on the person id: carry the old sets and point changes across,
      // then charge the move. The level never drops.
      logs = [for (final l in logs) l.person == moved.id ? SetLog(id, l.exercise, l.muscle, l.reps, l.at) : l];
      adjusts = [for (final a in adjusts) a.person == moved.id ? PointAdjust(id, a.delta, a.reason, a.at) : a];
      people.last.joined = moved.joined;
      chargeGymMove(people.last, sameGym: moved.gymId == g.id);
    }
    gymId = g.id;
    meId = id;
    role = asTrainer ? Role.trainer : Role.member;
    splashDone = false;
    tab = 0;
    _commit();
    return null;
  }

  /// Updates the pending member's entry-fee UPI reference while waiting for approval.
  void updateEntryRef(String ref) {
    if (!signedIn || me.approved || me.isTrainer) return;
    final cleanRef = clean(ref, 40);
    if (cleanRef.length < 6) return;
    final existing = payments.where((p) => p.personId == me.id && p.plan == 'Entry fee').firstOrNull;
    if (existing != null) {
      final i = payments.indexOf(existing);
      payments[i] = Payment(existing.id, existing.gymId, existing.personId, existing.amount, existing.method, now, ref: cleanRef, plan: existing.plan);
    } else if (gym.entryFee > 0) {
      payments.add(Payment(_id('p'), gym.id, me.id, gym.entryFee, 'upi', now, ref: cleanRef, plan: 'Entry fee'));
    }
    _commit();
    say('UTR receipt updated');
  }

  /// Cancels an unapproved join request, removes temporary records, and signs out.
  void cancelPending() {
    if (!signedIn || me.isOwner || me.approved) return;
    final id = me.id;
    final gId = me.gymId;
    _dropPhoto(me);
    payments.removeWhere((x) => x.personId == id && x.plan == 'Entry fee');
    referrals.removeWhere((r) => r.joinedId == id && r.gymId == gId);
    people.removeWhere((p) => p.id == id);
    signOut();
    say('Join request cancelled');
  }

  // ---- views limited to the current gym
  List<Person> get roster => people.where((p) => p.gymId == gymId && p.approved && !p.isOwner).toList()..sort((a, b) => a.name.compareTo(b.name));
  int waitingIn(String id) => people.where((p) => p.gymId == id && !p.approved && !p.isOwner).length;
  List<Person> get requests => people.where((p) => p.gymId == gymId && !p.approved && !p.isOwner).toList();
  List<Person> get trainers => roster.where((p) => p.isTrainer).toList();
  List<Person> get members => roster.where((p) => !p.isTrainer).toList();
  List<Person> clientsOf(String id) => roster.where((p) => p.trainerId == id).toList();
  List<Crew> get myCrews => crews.where((c) => c.gymId == gymId && !c.direct && c.members.contains(meId)).toList();

  /// Invites to a gym circle expire after 7 days, or immediately when the invitee is removed/deleted.
  static const circleInviteLife = Duration(days: 7);

  bool _activeInvite(Crew c, String personId) {
    if (!c.invited.contains(personId) || c.members.contains(personId)) return false;
    final p = people.where((x) => x.id == personId).firstOrNull;
    if (p == null || p.gymId != c.gymId || !p.approved) return false;
    final at = c.inviteAt[personId];
    return at == null || now.difference(at) < circleInviteLife;
  }

  /// Drops expired circle invites and invites for removed/deleted people so they never hold a seat.
  void pruneCircleInvites([Crew? target]) {
    final list = target != null ? [target] : crews;
    for (final c in list) {
      c.invited.removeWhere((id) => !_activeInvite(c, id));
      c.inviteAt.removeWhere((id, _) => !c.invited.contains(id));
    }
  }

  /// Circles this member has been invited to join and has not accepted yet.
  List<Crew> get myCircleInvites => crews.where((c) => c.gymId == gymId && !c.direct && _activeInvite(c, meId!)).toList();
  List<Announcement> get gymNews =>
      news.where((n) => n.gymId == gymId).toList()..sort((a, b) => a.pinned == b.pinned ? b.at.compareTo(a.at) : (a.pinned ? -1 : 1));
  List<Announcement> get myNews => gymNews.where((n) => gets(n, me)).toList();
  List<Payment> get gymPayments => payments.where((p) => p.gymId == gymId).toList()..sort((a, b) => b.at.compareTo(a.at));

  /// What the bell counts: announcements not read or archived, friend requests, and circle invites.
  List<Announcement> get inbox => myNews.where((n) => !n.archivedBy.contains(meId)).toList();
  List<Announcement> get archived => myNews.where((n) => n.archivedBy.contains(meId)).toList();
  int get unread => role == Role.owner
      ? requests.length + gymClaims.length + openReports.length
      : inbox.where((n) => !n.readBy.contains(meId)).length + askedMe.length + myCircleInvites.length;

  /// Fee reminder from five days before the due date until it is paid.
  bool get feeDue => role == Role.member && meId != null && !me.isTrainer && dueIn(me) <= 5;

  bool reaches(String audience, Person p) => switch (audience) {
    'Everyone' => true,
    _ when audience.startsWith('to:') => p.id == audience.substring(3),
    // A trainer's clients, by the trainer's id, so a rename or two trainers
    // with one name never send a message to the wrong people.
    _ when audience.startsWith('tr:') => p.trainerId == audience.substring(3),
    _ when audience.startsWith('c:') => gym.circleIds[audience]?.contains(p.id) ?? false,
    'Fee overdue' => overdue(p),
    'Trainers' => p.isTrainer,
    'Owner' => p.isOwner,
    _ => p.trainerId != null && person(p.trainerId!).name == audience,
  };

  /// Whether [p] got this post. Posts to a changing group, like people with
  /// a late fee, keep the list from the moment they were sent.
  bool gets(Announcement n, Person p) => n.to != null ? n.to!.contains(p.id) : reaches(n.audience, p);
  int reachOf(String audience) => roster.where((p) => reaches(audience, p)).length;

  // ---- habit
  StreakState streak(Person p) => computeStreak(visits: p.visits, goals: p.goals, now: now, pausedWeeks: p.pausedWeeks, closedDays: offDaysOf(p.gymId));
  int score(Person p) => consistencyScore(p.visits, p.goals, now, paused: p.pausedWeeks);

  /// Members who chose to play in leagues. Nobody is ranked without asking.
  Set<String> leagueIds = {};

  /// The league [p] plays in: members of the same gym at the same training
  /// level (Rookie to Beast), ranked by level points. Only people who joined
  /// the league with a few visits are ranked, plus [p] themselves.
  List<(Person, int)> leagueRows(Person p) {
    final lv = levelFor(p).level;
    final rows = <(Person, int)>[];
    for (final o in members.where((o) => o.gymId == p.gymId && (o.id == p.id || (leagueIds.contains(o.id) && o.visits.length > 5)))) {
      final st = levelFor(o);
      if (st.level == lv) rows.add((o, st.points.round()));
    }
    if (!rows.any((r) => r.$1.id == p.id)) rows.add((p, levelFor(p).points.round()));
    rows.sort((a, b) => b.$2 == a.$2 ? a.$1.name.compareTo(b.$1.name) : b.$2 - a.$2);
    return rows;
  }

  /// The league name for [p], e.g. "Rookie league".
  /// Client health for a trainer: 0 on track, 1 slipping, 2 missed 7+ days.
  int lightOf(Person p) {
    if (streak(p).paused) return 0;
    if (daysAway(p) >= 7) return 2;
    return isSlipping(p) ? 1 : 0;
  }

  /// Share of planned visits made over the last 4 weeks, 0 to 100.
  int adherence(Person p) {
    final from = today.subtract(const Duration(days: 27));
    final done = p.visits.where((v) => !dayOf(v).isBefore(from)).map(dayOf).toSet().length;
    final goal = streak(p).goal * 4;
    return goal == 0 ? 0 : (done * 100 / goal).round().clamp(0, 100);
  }

  /// The next day this person said they are coming, within a week.
  DateTime? nextSession(Person p) {
    for (var i = 0; i < 7; i++) {
      final d = today.add(Duration(days: i));
      if (intentOf(p, d).$1 == Going.coming && !(i == 0 && visitedOn(p, d))) return d;
    }
    return null;
  }

  /// The trainer sets the client's program; an empty list clears it.
  void assignProgram(Person p, List<String> ids) {
    if (_denied(role == Role.trainer && p.trainerId == meId)) return;
    p.program = List.of(ids.take(7));
    news.add(Announcement(_id('n'), p.gymId, 'New program from ${me.first}', '${ids.length} workouts, on your Train page.', 'to:${p.id}', now, to: {p.id}));
    _commit();
  }

  String leagueName(Person p) => '${levelFor(p).level.label} league';

  /// Place in their league (1 is top) and how many are in it.
  (int, int) leagueRank(Person p) {
    final r = leagueRows(p);
    return (r.indexWhere((x) => x.$1.id == p.id) + 1, r.length);
  }

  bool visitedOn(Person p, DateTime d) => p.visits.any((v) => dayOf(v) == dayOf(d));
  bool inNow(Person p) => p.visits.any((v) => !v.isAfter(now) && now.difference(v).inMinutes < 90);
  int daysAway(Person p) {
    final since = p.lastVisit ?? p.joined;
    return since == null ? 0 : today.difference(dayOf(since)).inDays;
  }

  bool isNew(Person p) => p.visits.isEmpty || today.difference(dayOf(p.visits.reduce((a, b) => a.isBefore(b) ? a : b))).inDays <= 42;
  bool isSlipping(Person p) =>
      (p.lastVisit != null || p.joined != null) && !frozen(p) && !streak(p).paused && daysAway(p) >= HabitRules.slippingAfter(streak(p).goal, isNew: isNew(p));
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

  /// The music app chosen on this phone, opened from Train.
  String musicApp = '', musicLabel = '';
  void setMusicApp(String package, String label) {
    musicApp = clean(package, 200);
    musicLabel = clean(label, 60);
    _commit();
  }

  void clearMusicApp() {
    musicApp = '';
    musicLabel = '';
    say('Music app delinked');
    _commit();
  }

  void setWatchApp(String package, String label) {
    watchApp = clean(package, 200);
    watchLabel = clean(label, 60);
    _commit();
  }

  void clearWatchApp() {
    watchApp = '';
    watchLabel = '';
    say('Watch app delinked');
    _commit();
  }

  /// Health details are for the person and their own trainer only.
  bool canSeeHealth(Person p) =>
      meId != null && (p.id == meId || (role == Role.trainer && p.gymId == gymId && p.trainerId == meId && p.consent.contains('health')));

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
        if (intentOf(person(id), today).$1 == Going.coming && !visitedOn(person(id), today))
          id: (id: id, name: person(id).first, time: intentOf(person(id), today).$2),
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
      p.id != meId &&
      !nudged(p) &&
      !visitedOn(p, today) &&
      intentOf(p, today).$1 == Going.none &&
      !streak(p).paused &&
      (isFriend(p) || myCrews.any((c) => c.members.contains(p.id)));

  void nudge(Person p) {
    if (_denied(canNudge(p))) return;
    nudges = {...nudges.where((k) => k.startsWith(today.toIso8601String())), _nudgeKey(p)};
    say('${p.first} will see that you asked');
    _commit();
  }

  /// The front desk marks someone in by hand.
  bool checkIn(Person p) {
    if (_denied(_isOwnerOf(p))) return false;
    if (closedOn(p.gymId, today)) {
      say('${gym.name} is closed today');
      return false;
    }
    if (visitedOn(p, now)) return false;
    p.visits.add(now);
    _commit();
    return true;
  }

  /// A member scans the code on the desk screen. Each rule gives its own
  /// answer, so the screen can say exactly what to do.
  CheckIn checkInWith(String scanned) {
    if (!_isMe(me) || me.isTrainer && role != Role.trainer) return CheckIn.notMember;
    final trimmed = scanned.trim();
    final CodeCheck code;
    if (RegExp(r'^\d{6}$').hasMatch(trimmed)) {
      code = trimmed == DeskCode.short(me.gymId, _secret(me.gymId), now) ? CodeCheck.ok : CodeCheck.forged;
    } else {
      code = DeskCode.check(trimmed, gymId: me.gymId, secret: _secret(me.gymId), at: now);
    }
    final result = switch (code) {
      CodeCheck.notOurs => CheckIn.notOurs,
      CodeCheck.otherGym => CheckIn.otherGym,
      CodeCheck.forged => CheckIn.notOurs,
      CodeCheck.old => CheckIn.old,
      CodeCheck.ok when closedOn(me.gymId, today) => CheckIn.closed,
      CodeCheck.ok when lapsed(me) => CheckIn.lapsed,
      CodeCheck.ok when visitedOn(me, now) => CheckIn.already,
      CodeCheck.ok => CheckIn.done,
    };
    if (result == CheckIn.done) {
      me.visits.add(now);
      _nudgeWorked();
      if (frozen(me)) me.frozenUntil = null;
      _commit();
    }
    return result;
  }

  /// The code the desk screen shows now. Only the owner's phone makes it;
  /// in the live app it comes from the server.
  String deskCode() =>
      role == Role.owner || demo ? DeskCode.make(role == Role.owner ? gymId : me.gymId, _secret(role == Role.owner ? gymId : me.gymId), now) : '';

  /// Per gym, made once. The live app keeps these on the server only.
  Map<String, String> secrets = {};
  String deskShort() {
    final g = role == Role.owner ? gymId : me.gymId;
    return role == Role.owner || demo ? DeskCode.short(g, _secret(g), now) : '';
  }

  String _secret(String gymId) => secrets.putIfAbsent(gymId, () {
    final r = Random.secure();
    return List.generate(24, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  });

  static String _day(DateTime d) => '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]}';

  bool closedOn(String gymId, DateTime day) => offDaysOf(gymId).contains(day.weekday);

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

  /// A pause covers one week, once every four weeks, and has to be set by
  /// Thursday, so it cannot rescue a week that is already lost.
  static const pauseGap = 4;

  /// Why someone pauses. Illness can be set any day of the week, since
  /// nobody plans to get sick; travel, exams and family by Thursday.
  static const pauseReasons = ['Illness', 'Travel', 'Exams', 'Family'];
  String? get pauseBlock => pauseBlockFor('Travel');
  String? pauseBlockFor(String reason) {
    final w = weekOf(now);
    if (me.pausedWeeks.contains(w)) return null;
    if (reason != 'Illness' && now.weekday > DateTime.thursday) return 'A ${reason.toLowerCase()} pause has to be set by Thursday. Illness can be set any day';
    final last = me.pausedWeeks.where((p) => p.isBefore(w)).fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    if (last != null && w.difference(last).inDays < 7 * pauseGap) {
      return 'One pause every $pauseGap weeks. Next from ${_day(addDays(last, 7 * pauseGap))}';
    }
    return null;
  }

  /// Pauses this week for a reason. The streak is safe and reminders stop.
  void pauseFor(String reason) {
    if (!pauseReasons.contains(reason)) return;
    final w = weekOf(now);
    final block = pauseBlockFor(reason);
    if (block != null) return say(block);
    me.pausedWeeks.add(w);
    me.pauseWhy[w] = reason;
    say(reason == 'Illness' ? 'Get well soon. Your streak is safe this week' : 'This week is paused. Your streak is safe');
    _commit();
  }

  String? get pausedFor => streak(me).paused ? (me.pauseWhy[weekOf(now)] ?? 'Other') : null;

  void togglePause() {
    final w = weekOf(now);
    final on = !me.pausedWeeks.contains(w);
    if (on && pauseBlock != null) return say(pauseBlock!);
    on ? me.pausedWeeks.add(w) : me.pausedWeeks.remove(w);
    if (!on) me.pauseWhy.remove(w);
    say(on ? 'This week is paused. Your streak is safe' : 'Welcome back. This week counts again');
    _commit();
  }

  // ---- crew
  void send(Crew c, String text) {
    final t = clean(text, 500);
    if (t.isEmpty || _denied(c.gymId == gymId && c.members.contains(meId) && chatOpen(c))) return;
    c.chat.add(Message(meId!, t, now));
    if (c.direct) dmSeen[c.id] = now;
    c.read[meId!] = now;
    _commit();
  }

  /// Senders may delete a message for everyone within this window.
  static const deleteWindow = Duration(minutes: 10);
  bool canDelete(Message m) => m.from == meId && !m.deleted && m.badge.isEmpty && now.difference(m.at) < deleteWindow;

  void deleteForAll(Crew c, Message m) {
    if (_denied(canDelete(m) && c.chat.contains(m))) return;
    m
      ..text = ''
      ..deleted = true
      ..pinned = false;
    say('Message deleted');
    _commit();
  }

  /// Everyone else in the chat has read [m].
  bool readByAll(Crew c, Message m) {
    final others = c.members.where((id) => id != m.from);
    return others.isNotEmpty && others.every((id) => !(c.read[id]?.isBefore(m.at) ?? true));
  }

  /// This phone has not yet recorded reading the newest message from someone else.
  bool notReadYet(Crew c) => meId != null && c.chat.any((m) => m.from != meId && (c.read[meId]?.isBefore(m.at) ?? true));

  // ---- phone notifications

  /// Keys of things already shown as a phone notification.
  Set<String> alerted = {};

  /// What should pop up on the phone now and has not yet: messages from
  /// others, announcements that reach you, and a streak or goal nudge.
  List<Alert> dueAlerts() {
    if (!signedIn || !me.approved) return const [];
    final out = <Alert>[];
    for (final c in crews.where((c) => c.gymId == gymId && c.members.contains(meId))) {
      for (final m in c.chat.where((m) => m.from != meId && !m.deleted && now.difference(m.at).inHours < 24)) {
        final key = 'm:${c.id}:${m.at.millisecondsSinceEpoch}:${m.from}';
        if (c.direct && !m.at.isAfter(dmSeen[c.id] ?? DateTime(2000))) continue;
        final who = person(m.from).first;
        out.add(Alert(key, c.direct ? person(m.from).name : c.name, c.direct ? m.text : '$who: ${m.text}', AlertKind.message, route: 'chat:${c.id}'));
      }
    }
    // Someone liked my instant: one note per person, while it is still up.
    for (final i in instants.where((i) => i.personId == instantId && i.gymId == gymId && now.difference(i.at).inHours < 24)) {
      for (final who in i.likedBy.where((w) => w != instantId)) {
        out.add(
          Alert(
            'lk:${i.id}:$who',
            '❤️ ${instantAuthor(who).name} liked your instant',
            i.caption.isEmpty ? 'Tap to see who viewed it.' : '"${i.caption}"',
            AlertKind.message,
            route: 'instant:${i.id}',
          ),
        );
      }
    }
    if (role != Role.owner) {
      for (final n in gymNews.where((n) => gets(n, me) && !n.readBy.contains(meId) && now.difference(n.at).inDays < 3)) {
        out.add(Alert('n:${n.id}', n.title, n.body, AlertKind.news, image: n.image, route: 'news'));
      }
    }
    if (role == Role.member) {
      final st = streak(me);
      final week = weekOf(now).millisecondsSinceEpoch;
      // Habit reminders are Android alarms (see upcomingNudges), so they
      // reach people who never open the app. Only "finish your workout"
      // depends on the sets just logged, so it is shown from here.
      final nudge = habitNudge;
      if (nudge != null && nudge.kind == Nudge.finish && !quietHour(now) && !pushedOn(today)) {
        out.add(
          Alert(
            '${nudge.kind == Nudge.finish ? 'f' : 'h'}:${today.millisecondsSinceEpoch}',
            nudge.title,
            nudge.body,
            AlertKind.streak,
            nudge: nudge.id,
            route: nudge.route,
            progress: nudge.kind == Nudge.finish ? (habitNudgeProgress ?? 0) : null,
            actions: [('Resume workout', nudge.route)],
          ),
        );
      }
      if (st.goal > 0 && st.perfect) {
        out.add(Alert('g:$week', '🎉 Weekly goal done', '${st.done} of ${st.goal} visits this week. Nice work.', AlertKind.streak,
            route: 'tab:You', art: (emoji: '🔥', number: '${st.done}/${st.goal}', caption: st.weeks >= 2 ? '${st.weeks + 1}-week streak in reach' : 'visits this week')));
      }
    }
    if (role == Role.member) {
      for (final r in referrals.where((r) => r.from == meId && rewardReady(r))) {
        out.add(
          Alert('rf:${r.id}', '${r.name} joined ${gym.name}', 'Thanks for bringing a friend. Your next month is free.', AlertKind.news, route: 'tab:You'),
        );
      }
    } else if (role == Role.owner) {
      for (final r in referralAsks) {
        out.add(Alert('ra:${r.id}', 'Referral offer to approve', '${r.name} joined on ${person(r.from).first}\'s invite.', AlertKind.news, route: 'tab:Desk'));
      }
    }
    out.addAll(_journeyAlerts());
    bool wanted(Alert a) => switch (a.kind) {
      AlertKind.message => buddyAlerts,
      AlertKind.news => gymAlerts,
      AlertKind.streak => streakAlerts,
    };
    return out.where((a) => !alerted.contains(a.key) && wanted(a)).toList();
  }

  /// The rest of the journey: joining, first visit, milestones, buddies,
  /// fees, and the desk work owners and trainers act on.
  List<Alert> _journeyAlerts() {
    final out = <Alert>[];
    final day = today.millisecondsSinceEpoch;
    if (role == Role.member) {
      out.add(Alert('ap:$meId', "✅ You're in at ${gym.name}", me.visits.isEmpty ? 'Scan the desk code on your first visit to start your streak.' : 'Welcome back.', AlertKind.news, route: 'checkin'));
      if (me.visits.length == 1 && visitedOn(me, now)) {
        out.add(Alert('lv:first:$meId', '🎉 First visit done', 'One down. Come back this week and your streak begins.', AlertKind.streak,
            route: 'tab:You', art: (emoji: '🎉', number: '1', caption: 'first visit done')));
      }
      for (final b in badgesOf(me).where((b) => b.earned)) {
        out.add(Alert('b:${b.id}:${b.tier}', '🏅 New badge: ${b.title}', b.what, AlertKind.streak,
            route: 'tab:You', art: (emoji: '🏅', number: '${b.value}', caption: b.title)));
      }
      // A buddy at the gym right now: only while it is still useful.
      for (final b in buddies.where((b) => b.visits.any((v) => now.difference(v).inMinutes.abs() < 90))) {
        out.add(Alert('bd:${b.id}:$day', '💪 ${b.first} is at the gym', 'Join them if you can.', AlertKind.message,
            route: 'checkin', avatar: b.initialsOnly ? null : b.photo, actions: const [('Check in', 'checkin')]));
      }
      if (overdue(me) && !lapsed(me)) {
        out.add(Alert('od:${dayOf(me.due).millisecondsSinceEpoch}', '🗓️ Fee due for ${me.plan}', '₹${money(amountDue(me))}. Pay by UPI in the app.', AlertKind.news,
            route: 'pay', actions: const [('Pay now', 'pay')]));
      }
    } else if (role == Role.owner) {
      for (final r in requests) {
        out.add(Alert('rq:${r.id}', '🙋 ${r.name} wants to join', 'Approve them from the desk.', AlertKind.news,
            route: 'tab:Desk', avatar: r.initialsOnly ? null : r.photo, actions: const [('Review', 'tab:Desk')]));
      }
      for (final c in gymClaims) {
        out.add(Alert('cl:${c.id}', '💸 Payment to confirm', '${person(c.personId).name} paid ₹${money(c.amount)} for ${c.plan}.', AlertKind.news,
            route: 'tab:Money', actions: const [('Confirm', 'tab:Money')]));
      }
      if (now.hour >= 20 && !quietHour(now)) {
        final came = roster.where((p) => visitedOn(p, now)).length;
        if (came > 0) {
          out.add(Alert('ds:$day', '📊 Today at ${gym.name}', '$came check-ins.', AlertKind.news,
              route: 'tab:Desk', art: (emoji: '📊', number: '$came', caption: 'check-ins today')));
        }
      }
    } else if (role == Role.trainer) {
      for (final c in clientsOf(meId!)) {
        out.add(Alert('tc:${c.id}', '🤝 New client: ${c.name}', 'Say hello and set their first plan.', AlertKind.news, route: 'tab:Clients'));
      }
    }
    return out;
  }

  /// What this person taps, per kind of update (see notify_rank.dart).
  Map<Topic, TopicStats> topicStats = {};
  void _topicShown(String key) => topicStats.putIfAbsent(topicOf(key), TopicStats.new).shown++;

  /// Remembers alerts as shown, so each one pops up once.
  void markAlerted(Iterable<Alert> list) {
    if (list.isEmpty) return;
    alerted.addAll(list.map((a) => a.key));
    for (final a in list) {
      _topicShown(a.key);
    }
    for (final a in list.where((a) => a.nudge.isNotEmpty)) {
      nudgeSent(a.nudge);
    }
    if (alerted.length > 400) alerted = alerted.skip(alerted.length - 300).toSet();
    _commit();
  }

  // ---- trainer and client chat
  static const keepChoices = [30, 90, 365];

  /// When this phone last opened each private chat, for the unread dot.
  Map<String, DateTime> dmSeen = {};

  /// Whether [a] and [b] are currently an active trainer-client pair.
  static bool isTrainerPair(Person a, Person b) => (a.isTrainer && b.trainerId == a.id) || (b.isTrainer && a.trainerId == b.id);

  /// Only mutually accepted friends (from the People page) or trainer-client pairs can message privately.
  bool canMessage(Person other) =>
      signedIn &&
      me.approved &&
      other.id != meId &&
      other.gymId == gymId &&
      other.approved &&
      !blocked.contains(other.id) &&
      (isTrainerPair(me, other) || isFriend(other) || me.isOwner || other.isOwner);

  /// The private chat between a trainer and their client, or between two accepted buddies.
  /// Null when neither trainer-client nor mutually accepted friends.
  Crew? chatWith(Person other) {
    if (!canMessage(other)) return null;
    final pair = me.isTrainer && other.trainerId == me.id
        ? (me, other)
        : (other.isTrainer && me.trainerId == other.id ? (other, me) : null);
    final id = pair != null ? 'dm:${pair.$1.id}:${pair.$2.id}' : 'dm:${_pair(meId!, other.id)}';
    final members = pair != null ? [pair.$1.id, pair.$2.id] : _pair(meId!, other.id).split('|');
    final found = crews.where((c) => c.id == id).firstOrNull;
    if (found != null) return found;
    final c = Crew(id, gymId, '', members, [], keepDays: 30);
    crews.add(c);
    _commit();
    return c;
  }

  /// A private chat stays open only while the two are trainer-client or still accepted buddies (and not blocked).
  bool chatOpen(Crew c) {
    if (!c.direct) return true;
    if (c.members.length != 2 || !c.members.contains(meId)) return false;
    final a = person(c.members[0]), b = person(c.members[1]);
    if (blocked.contains(a.id) || blocked.contains(b.id)) return false;
    if (!c.id.contains('|')) return a.isTrainer && b.trainerId == a.id;
    if (a.isOwner || b.isOwner) return true;
    return friendships.contains(_pair(a.id, b.id)) && roster.any((p) => p.id == a.id) && roster.any((p) => p.id == b.id);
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
    if (meId != null) c.read[meId!] = now;
    _purgeChats();
    _commit();
  }

  /// A message from the other side that this phone has not opened yet.
  bool unseen(Crew c) => c.chat.any((m) => m.from != meId && m.at.isAfter(dmSeen[c.id] ?? DateTime(2000)));

  /// How many messages from others arrived since this phone last opened [c].
  int unreadCount(Crew c) => c.chat.where((m) => m.from != meId && m.at.isAfter(dmSeen[c.id] ?? DateTime(2000))).length;

  /// Drops messages older than each chat's limit, on every phone that loads it.
  void _purgeChats() {
    for (final c in crews.where((c) => c.keepDays > 0)) {
      c.chat.removeWhere((m) => now.difference(m.at).inDays >= (m.pinned ? 365 : c.keepDays));
    }
  }

  /// Pins a message so it stays (up to a year) and shows at the top.
  void togglePin(Crew c, Message m) {
    if (meId == null || !c.members.contains(meId)) return;
    m.pinned = !m.pinned;
    _commit();
  }

  /// The entry-fee payment someone sent with their join request.
  Payment? entryFeeOf(Person p) => payments.where((x) => x.personId == p.id && x.plan == 'Entry fee').firstOrNull;

  /// Whether [c] is a circle the signed-in person made.
  /// The maker, or the gym's owner (admin), may rename it and change its picture.
  bool madeCrew(Crew c) => meId != null && !c.direct && (c.by == meId || (role == Role.owner && c.gymId == gymId));

  void renameCrew(Crew c, String name) {
    final n = clean(name, 24);
    if (_denied(madeCrew(c) && n.isNotEmpty)) return;
    c.name = n;
    _commit();
  }

  void setCrewPhoto(Crew c, String? path) {
    if (_denied(madeCrew(c))) return;
    c.photo = path;
    _commit();
  }

  Crew? addCrew(String name, List<String> ids, {bool requireApproval = true, String? photo}) {
    final cleanIds = [for (final id in ids.toSet()) if (id != meId) id];
    final ok = cleanIds.length <= 5 && cleanIds.every((id) => roster.any((p) => p.id == id && canCircle(p))) && clean(name, 24).isNotEmpty;
    if (_denied(me.approved && ok)) return null;
    final n = clean(name, 24);
    final c = Crew(
      _id('c'),
      gymId,
      n,
      requireApproval ? [meId!] : [meId!, ...cleanIds],
      [],
      invited: requireApproval ? cleanIds : [],
      inviteAt: requireApproval ? {for (final id in cleanIds) id: now} : {},
      requireApproval: requireApproval,
      by: meId,
      photo: photo,
    );
    crews.add(c);
    if (cleanIds.isEmpty) {
      say('$n created');
    } else if (requireApproval) {
      say('$n created · ${cleanIds.length == 1 ? 'request sent' : '${cleanIds.length} requests sent'}');
    } else {
      say('$n created');
    }
    _commit();
    return c;
  }

  /// Sends a join request (or adds directly if [c.requireApproval] is off) for an accepted gym buddy.
  bool inviteToCircle(Crew c, String personId) {
    pruneCircleInvites(c);
    final ok =
        signedIn &&
        me.approved &&
        !c.direct &&
        c.gymId == gymId &&
        c.members.contains(meId) &&
        personId != meId &&
        roster.any((p) => p.id == personId && canCircle(p)) &&
        !c.members.contains(personId) &&
        !c.invited.contains(personId) &&
        (c.members.length + c.invited.length) < 6;
    if (_denied(ok)) return false;
    final who = person(personId);
    if (c.requireApproval) {
      c.invited.add(personId);
      c.inviteAt[personId] = now;
      say('Sent ${c.name} invite to ${who.first}');
    } else {
      c.members.add(personId);
      say('${who.first} joined ${c.name}');
    }
    _commit();
    return true;
  }

  /// Approves or declines a pending invite to a gym circle.
  void answerCircleInvite(Crew c, bool accept) {
    pruneCircleInvites(c);
    final ok = signedIn && me.approved && !c.direct && c.gymId == gymId && c.invited.contains(meId);
    if (_denied(ok)) return;
    c.invited.remove(meId);
    c.inviteAt.remove(meId);
    if (accept) {
      if (!c.members.contains(meId)) c.members.add(meId!);
      say('Joined ${c.name}');
    } else {
      say('Declined ${c.name}');
    }
    _commit();
  }

  /// Toggles whether invited members must approve joining before being added.
  void setCircleApproval(Crew c, bool require) {
    if (_denied(signedIn && !c.direct && c.gymId == gymId && c.members.contains(meId))) return;
    c.requireApproval = require;
    _commit();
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
  String _kday(DateTime d) => dayOf(d).toIso8601String().substring(0, 10);

  /// Whether I gave [p] kudos for their workout on [day].
  bool kudoed(Person p, DateTime day) => kudos.contains('$meId|${p.id}|${_kday(day)}');

  /// Kudos [p] got for [day].
  int kudosOn(Person p, DateTime day) {
    final tail = '|${p.id}|${_kday(day)}';
    return kudos.where((k) => k.endsWith(tail)).length;
  }

  /// Kudos [p] got in the last 7 days.
  int kudosThisWeek(Person p) {
    final from = today.subtract(const Duration(days: 6));
    return kudos.where((k) {
      final f = k.split('|');
      if (f.length != 3 || f[1] != p.id) return false;
      final d = DateTime.tryParse(f[2]);
      return d != null && !d.isBefore(from);
    }).length;
  }

  void giveKudos(Person p, DateTime day) {
    if (meId == null || p.id == meId || kudoed(p, day)) return;
    kudos.add('$meId|${p.id}|${_kday(day)}');
    _commit();
  }

  /// Recent workouts by my buddies, newest first: who, which day, sets, muscles.
  List<({Person p, DateTime day, int sets, Set<String> muscles})> buddyActivity({int days = 3}) {
    final from = today.subtract(Duration(days: days - 1));
    final out = <({Person p, DateTime day, int sets, Set<String> muscles})>[];
    for (final b in buddies) {
      final mine = logs.where((l) => l.person == b.id && !dayOf(l.at).isBefore(from));
      final byDay = <DateTime, List<SetLog>>{};
      for (final l in mine) {
        byDay.putIfAbsent(dayOf(l.at), () => []).add(l);
      }
      for (final e in byDay.entries) {
        out.add((p: b, day: e.key, sets: e.value.length, muscles: {for (final l in e.value) l.muscle}));
      }
    }
    out.sort((a, b) => b.day.compareTo(a.day));
    return out;
  }

  bool isFriend(Person p) => meId != null && friendships.contains(_pair(p.id, meId!));
  bool askedThem(Person p) => friendAsks.contains('$meId|${p.id}');
  List<Person> get friends => roster.where((p) => p.id != meId && isFriend(p)).toList();

  /// Who can be put in a circle: accepted gym buddies, plus my trainer or my clients.
  bool canCircle(Person p) => p.id != meId && (role == Role.owner || isFriend(p) || (signedIn && isTrainerPair(me, p)));
  List<Person> get circleMates => roster.where(canCircle).toList();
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

  void cancelFriendRequest(Person p) {
    if (!friendAsks.remove('$meId|${p.id}')) return;
    say('Request cancelled');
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

  /// Who posts and views instants: the gym itself when the owner is signed in.
  String? get instantId => role == Role.owner ? 'gym:$gymId' : meId;
  static bool isGymInstant(String personId) => personId.startsWith('gym:');

  /// The author of an instant; the gym's own posts show as the gym.
  Person instantAuthor(String id) => isGymInstant(id) ? Person(id: id, gymId: gymId, name: gym.name, phone: '', plan: '', fee: 0, due: today) : person(id);

  /// Visible to everyone at this gym, grouped by person. The gym's own posts
  /// are pinned first (oldest first inside), then mine, then the newest.
  List<List<Instant>> get instantGroups {
    final live =
        instants
            .where(
              (i) =>
                  i.gymId == gymId &&
                  !i.removed &&
                  !blocked.contains(i.personId) &&
                  _live(i) &&
                  (i.personId == 'gym:$gymId' || roster.any((p) => p.id == i.personId)),
            )
            .toList()
          ..sort((a, b) => a.at.compareTo(b.at));
    final groups = <String, List<Instant>>{};
    for (final i in live) {
      groups.putIfAbsent(i.personId, () => []).add(i);
    }
    int rank(List<Instant> g) => isGymInstant(g.first.personId) ? 0 : (g.first.personId == instantId ? 1 : 2);
    return groups.values.toList()..sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : b.last.at.compareTo(a.last.at));
  }

  int get unseenInstants => instantGroups.expand((g) => g).where((i) => i.personId != instantId && !i.seenBy.contains(instantId)).length;

  /// Deleted ones still count, so the limit cannot be reset by deleting.
  int get instantsLeft => instantLimit - instants.where((i) => i.personId == instantId && _live(i)).length;
  DateTime? get nextInstantSlot {
    final mine = instants.where((i) => i.personId == instantId && _live(i)).toList()..sort((a, b) => a.at.compareTo(b.at));
    return instantsLeft > 0 || mine.isEmpty ? null : mine.first.at.add(instantLife);
  }

  bool instantBanned(Person p) => p.instantBanUntil != null && !today.isAfter(dayOf(p.instantBanUntil!));

  bool get canPostInstant => signedIn && (role == Role.owner || (me.approved && !instantBanned(me))) && !locked;

  bool postInstant(String path, {String caption = ''}) {
    if (_denied(canPostInstant)) return false;
    if (instantsLeft <= 0) {
      say('Three photos per 48 hours. You can post again later');
      return false;
    }
    instants.add(Instant(_id('i'), gymId, instantId!, now, path: path, caption: clean(caption, 80), seenBy: {instantId!}));
    _commit();
    return true;
  }

  void removeInstant(Instant i) {
    if (_denied(i.personId == instantId || (role == Role.owner && i.gymId == gymId))) return;
    final byOwner = role == Role.owner && i.personId != instantId && !isGymInstant(i.personId);
    i.removed = true;
    _deleteFile(i);
    if (byOwner) {
      news.add(
        Announcement(
          _id('n'),
          gymId,
          'Instant removed by ${gym.name}',
          'The gym owner removed one of your instant photos.',
          'to:${i.personId}',
          now,
          to: {i.personId},
        ),
      );
      say('Removed and member notified');
    }
    _commit();
  }

  /// Owner pauses a member or trainer from posting instants through [until].
  void banInstants(Person p, DateTime until, {Instant? alsoRemove}) {
    final day = dayOf(until);
    if (_denied(_isOwnerOf(p) && !p.isOwner && day.isAfter(today))) return;
    p.instantBanUntil = day;
    if (alsoRemove != null && alsoRemove.personId == p.id && !alsoRemove.removed) {
      alsoRemove.removed = true;
      _deleteFile(alsoRemove);
    }
    news.add(
      Announcement(
        _id('n'),
        gymId,
        'Instants paused by ${gym.name}',
        'You cannot post instants until ${_day(day)}.',
        'to:${p.id}',
        now,
        to: {p.id},
      ),
    );
    say('${p.first} cannot post instants until ${_day(day)}');
    _commit();
  }

  void unbanInstants(Person p) {
    if (_denied(_isOwnerOf(p) && p.instantBanUntil != null)) return;
    p.instantBanUntil = null;
    say('${p.first} can post instants again');
    _commit();
  }

  void likeInstant(Instant i) {
    if (instantId == null || i.personId == instantId) return;
    if (!i.likedBy.remove(instantId!)) i.likedBy.add(instantId!);
    _commit();
  }

  /// Who viewed my instant, likers first, then everyone else. Never me.
  List<({Person who, bool liked})> instantViewers(Instant i) {
    final ids = {...i.likedBy, ...i.seenBy}..remove(instantId);
    return [for (final id in ids) (who: instantAuthor(id), liked: i.likedBy.contains(id))]
      ..sort((a, b) => a.liked == b.liked ? a.who.name.compareTo(b.who.name) : (a.liked ? -1 : 1));
  }

  void seeInstant(Instant i) {
    if (instantId != null && i.seenBy.add(instantId!)) _commit();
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

  // ── Training levels (see lib/logic/levels.dart and todo.txt) ───────────

  /// [p]'s level, replayed from their sets and point changes.
  LevelState levelFor(Person p) =>
      levelOf(person: p.id, aim: p.aim, goals: p.goals, logs: logs, adjusts: adjusts, now: now, start: p.joined);

  LevelState get myLevel => levelFor(me);

  /// Charges a gym move: rejoining the same gym or switching to another.
  /// The level never drops, even if the points fall below its start.
  void chargeGymMove(Person p, {required bool sameGym}) {
    adjusts.add(PointAdjust(p.id, -(sameGym ? LevelRules.rejoinCost : LevelRules.switchCost), sameGym ? 'rejoin' : 'switch', now));
    _commit();
  }

  /// The member stops their membership. Ends on the payment date if asked
  /// 5+ days before it, else the one after. Returns the end date.
  DateTime stopMembership(Person p) {
    p.endsOn = stopEndsOn(now, p.due);
    // The owner hears about it; nobody else does.
    news.add(Announcement(_id('n'), p.gymId, '${p.name} is leaving', 'Membership ends on ${_day(p.endsOn!)}.', 'Owner', now, readBy: {p.id}));
    _commit();
    return p.endsOn!;
  }

  void undoStopMembership(Person p) {
    p.endsOn = null;
    _commit();
  }

  /// Members whose stop date has passed: marked as left (kept 3 years).
  void settleEndedMemberships() {
    var changed = false;
    for (final p in people.where((p) => p.endsOn != null && p.leftOn == null && !now.isBefore(p.endsOn!))) {
      p.leftOn = p.endsOn;
      changed = true;
    }
    if (changed) _commit();
  }

  /// Members leaving soon ("Leaving <date>" for the owner).
  List<Person> get leaving => members.where((p) => p.endsOn != null && p.leftOn == null).toList();

  /// The state this gym ranks in, from its PIN code.
  String? get gymState => stateOfPin(gym.profile?.text[F.pin] ?? '');


  // ---- training
  SetLog logSet(Exercise e, int reps) {
    final l = SetLog(meId!, e.name, e.muscle, reps.clamp(1, 300), now);
    logs.add(l);
    if (lastNudgeId.startsWith('fw.')) _nudgeWorked();
    _commit();
    return l;
  }

  /// Takes back sets this phone just logged (a discarded workout), and only those.
  void unlogSets(List<SetLog> mine) {
    if (mine.isEmpty) return;
    // Matched by value: a cloud refresh mid-workout may have replaced the objects.
    logs.removeWhere((l) => mine.any((m) => m.person == l.person && m.exercise == l.exercise && m.at == l.at));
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
  int get pending => members.where(overdue).fold(0, (s, p) => s + amountDue(p));
  Gym gymOf(Person p) => gyms.firstWhere((g) => g.id == p.gymId, orElse: () => gym);

  /// What the next payment costs: today's price for their plan. A price
  /// change reaches everyone at their next renewal, never mid-period.
  int feeOf(Person p) => gymOf(p).plans[p.plan] ?? p.fee;

  /// Past the due date but inside the gym's grace days: still let in.
  bool inGrace(Person p) => overdue(p) && !lapsed(p);

  /// Past the grace days too: self check-in stops until they pay.
  bool lapsed(Person p) => !p.isTrainer && today.isAfter(addDays(dayOf(p.due), gymOf(p).grace));
  bool frozen(Person p) => p.frozenUntil != null && !today.isAfter(dayOf(p.frozenUntil!));

  static int monthsOf(String plan, [Gym? g]) =>
      g?.months[plan] ??
      switch (plan) {
        'Quarterly' => 3,
        'Half-yearly' => 6,
        'Yearly' => 12,
        _ => 1,
      };

  static DateTime addMonths(DateTime from, int months, {int? day}) {
    final d = day ?? from.day, last = DateTime(from.year, from.month + months + 1, 0).day;
    return DateTime(from.year, from.month + months, d > last ? last : d);
  }

  /// Only the gym records money. Members send a [Claim] that the owner
  /// confirms after seeing it in their bank app.
  /// [plan] and [amount] come from a member's claim: what they paid is
  /// what is credited, whatever the plan says now. Returns whether it was
  /// recorded.
  bool pay(Person p, String method, {String ref = '', String? plan, int? amount}) {
    if (_denied(_isOwnerOf(p) && const ['Cash', 'UPI'].contains(method) && !p.isTrainer && p.approved)) return false;
    // A double tap, or the same UPI reference twice, records nothing new.
    final twice = payments.any((x) => x.personId == p.id && (ref.isNotEmpty ? x.ref == ref : now.difference(x.at).inSeconds.abs() < 30));
    if (twice) {
      say('Already recorded');
      return false;
    }
    final paid = plan != null && gymOf(p).plans.containsKey(plan) ? plan : p.plan;
    final bill = billOf(p), fee = amount ?? bill.amount;
    // Paid within grace: the period runs on from the due date, so late days
    // are not free. Paid after it lapsed: they had no access, so it starts today.
    final from = lapsed(p) ? today : dayOf(p.due);
    if (lapsed(p) || p.dueDay == null) p.dueDay = from.day;
    final until = addMonths(from, monthsOf(paid, gymOf(p)), day: p.dueDay);
    payments.add(Payment(_id('p'), p.gymId, p.id, fee, method, now, ref: ref, plan: paid, from: from, until: until));
    p.fee = feeOf(p);
    p.due = until;
    if (fee == bill.amount) _spendRewards(p, bill);
    say('₹${money(fee)} received from ${p.first}');
    _commit();
    return true;
  }

  // ---- referrals: a member invites a friend, the owner approves the offer
  late List<Referral> referrals;
  static const maxOpenInvites = 10;
  List<Referral> get myReferrals => referrals.where((r) => r.from == meId).toList()..sort((a, b) => b.at.compareTo(a.at));
  List<Referral> get referralAsks => referrals.where((r) => r.gymId == gymId && r.state == ReferState.joined).toList();
  Referral? referralOf(Person p) => referrals.where((r) => r.joinedId == p.id && r.state != ReferState.declined).firstOrNull;

  /// Invites a friend. Returns why it could not, or null once sent.
  String? refer(String name, String phone) {
    if (!signedIn || role != Role.member || !me.approved) return 'Only members can invite friends';
    final n = clean(name, 40);
    if (n.isEmpty) return 'Add your friend\'s name';
    if (!validPhone(phone)) return 'Enter a 10-digit mobile number';
    if (byPhone(phone) != null) return 'That number already has a GymGen account';
    final key = phoneKey(phone);
    if (referrals.any((r) => r.gymId == me.gymId && r.phone == key && r.state != ReferState.declined)) return 'This number already has an invite';
    if (myReferrals.where((r) => r.state == ReferState.invited).length >= maxOpenInvites) return 'Up to $maxOpenInvites open invites at a time';
    referrals.add(Referral(_id('rf'), me.gymId, me.id, n, key, gymOf(me).referPct, now));
    _commit();
    return null;
  }

  /// The owner approves or declines the offer once the friend has joined.
  void decideReferral(Referral r, bool ok) {
    if (_denied(role == Role.owner && r.gymId == gymId && r.state == ReferState.joined)) return;
    r.state = ok ? ReferState.approved : ReferState.declined;
    say(ok ? 'Offer approved. ${person(r.from).first} gets a month free after ${r.name}\'s first payment' : 'Offer declined');
    _commit();
  }

  /// One month at [p]'s gym: the monthly price, or the plan spread over its months.
  int monthFee(Person p) => gymOf(p).plans['Monthly'] ?? (feeOf(p) / monthsOf(p.plan, gymOf(p))).round();

  /// What [p] pays next: the plan price, less the friend's discount on one
  /// month (once) and a free month for each approved referral, never below 0.
  ({int amount, int off, int free}) billOf(Person p) {
    final base = feeOf(p), month = monthFee(p);
    final mine = referralOf(p);
    final off = mine != null && mine.state == ReferState.approved && !mine.friendUsed ? (month * mine.pct / 100).round() : 0;
    final credits = referrals.where((r) => r.from == p.id && rewardReady(r)).length;
    final free = min(credits, monthsOf(p.plan, gymOf(p)));
    return (amount: max(0, base - off - free * month), off: off, free: free);
  }

  int amountDue(Person p) => billOf(p).amount;

  /// The free month is earned once the friend has really paid, so an
  /// approved invite that never turns into a member costs the gym nothing.
  bool rewardReady(Referral r) =>
      r.state == ReferState.approved && !r.referrerUsed && r.joinedId != null && payments.any((x) => x.personId == r.joinedId && x.amount > 0);

  void _spendRewards(Person p, ({int amount, int off, int free}) bill) {
    if (bill.off > 0) referralOf(p)?.friendUsed = true;
    for (final r in referrals.where((r) => r.from == p.id && rewardReady(r)).take(bill.free)) {
      r.referrerUsed = true;
    }
  }

  // ---- claims: member says "I paid", the gym confirms
  late List<Claim> claims;
  static bool validRef(String ref) => RegExp(r'^\d{12}$').hasMatch(ref.trim());
  Claim? get myClaim => claims.where((c) => c.personId == meId && c.state == ClaimState.waiting).firstOrNull;
  List<Claim> get gymClaims => claims.where((c) => c.gymId == gymId && c.state == ClaimState.waiting).toList();
  Claim? lastClaimOf(Person p) => claims.where((c) => c.personId == p.id).fold<Claim?>(null, (a, b) => a == null || b.at.isAfter(a.at) ? b : a);

  void claimPaid(String ref) {
    final ok = _isMe(me) && !me.isTrainer && validRef(ref) && myClaim == null && !claims.any((c) => c.ref == ref.trim());
    if (_denied(ok)) return;
    claims.add(Claim(_id('c'), me.gymId, me.id, amountDue(me), ref.trim(), now, plan: me.plan));
    say('Sent to ${gym.name} to confirm');
    _commit();
  }

  void settleClaim(Claim c, bool ok) {
    if (_denied(role == Role.owner && c.gymId == gymId && c.state == ClaimState.waiting)) return;
    final p = personOrNull(c.personId);
    if (ok && p != null) {
      // Confirmed only once the payment is recorded, for exactly what was claimed.
      if (pay(p, 'UPI', ref: c.ref, plan: c.plan.isEmpty ? null : c.plan, amount: c.amount)) {
        c.state = ClaimState.confirmed;
        _commit();
      }
      return;
    }
    c.state = ClaimState.rejected;
    say(p == null ? 'That member has left' : 'Marked as not received');
    _commit();
  }

  bool claimWaiting(Person p) => claims.any((c) => c.personId == p.id && c.state == ClaimState.waiting);

  /// Payments that will fall due in the next [days], at today's prices.
  List<(Person, int)> renewals(int days) => [
    for (final p in members.where((p) => !overdue(p) && dueIn(p) <= days).toList()..sort((a, b) => a.due.compareTo(b.due))) (p, amountDue(p)),
  ];

  /// Puts a membership on hold: the due date moves and the streak is safe.
  void freeze(Person p, int weeks) {
    if (_denied(_isOwnerOf(p) && weeks >= 1 && weeks <= 4 && !p.isTrainer && !frozen(p))) return;
    p.due = addDays(dayOf(p.due), 7 * weeks);
    p.dueDay = p.due.day;
    p.frozenUntil = addDays(today, 7 * weeks - 1);
    for (var w = weekOf(now); !w.isAfter(weekOf(p.frozenUntil!)); w = addDays(w, 7)) {
      p.pausedWeeks.add(w);
    }
    say('${p.first} is on hold until ${_day(p.frozenUntil!)}');
    _commit();
  }

  /// How likely someone is to stop coming, 0 to 100, with the reasons.
  ({int score, List<String> why}) churnRisk(Person p) {
    var score = 0;
    final why = <String>[];
    final away = daysAway(p);
    if (p.lastVisit == null && p.joined != null) {
      score += 45;
      why.add('Has not come yet');
    } else if (away >= 14) {
      score += 40;
      why.add('Away $away days');
    } else if (away >= 7) {
      score += 22;
      why.add('Away $away days');
    }
    int count(int from, int to) => p.visits.where((v) {
      final d = today.difference(dayOf(v)).inDays;
      return d >= from && d < to;
    }).length;
    final recent = count(0, 28), before = count(28, 56);
    if (before >= 4 && recent <= before / 2) {
      score += 25;
      why.add('Visits fell from $before to $recent a month');
    }
    if (lapsed(p)) {
      score += 25;
      why.add('Membership lapsed');
    } else if (overdue(p)) {
      score += 12;
      why.add('Fee is late');
    }
    if (p.trainerId == null && !crews.any((c) => !c.direct && c.members.contains(p.id))) {
      score += 8;
      why.add('No trainer or buddies');
    }
    return (score: score.clamp(0, 100), why: why);
  }

  List<Person> get atRisk => members.where((p) => !frozen(p) && churnRisk(p).score >= 40).toList()..sort((a, b) => churnRisk(b).score - churnRisk(a).score);

  void setGymPay({String? upi, String? gstin, int? grace, int? referPct}) {
    final upiOk = upi == null || RegExp(r'^[\w.\-]{2,64}@[a-zA-Z]{2,32}$').hasMatch(upi.trim());
    final gstOk = gstin == null || gstin.trim().isEmpty || RegExp(r'^\d{2}[A-Z]{5}\d{4}[A-Z][A-Z\d]Z[A-Z\d]$').hasMatch(gstin.trim().toUpperCase());
    final referOk = referPct == null || (referPct >= 5 && referPct <= 100);
    if (_denied(role == Role.owner && upiOk && gstOk && (grace == null || grace == 7 || grace == 10) && referOk)) return;
    if (upi != null) gym.upi = upi.trim();
    if (gstin != null) gym.gstin = gstin.trim().toUpperCase();
    if (grace != null) gym.grace = grace;
    if (referPct != null) gym.referPct = referPct;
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
      for (final p in members.where((p) => overdue(p) && !isSlipping(p)))
        (person: p, kind: Need.fee, why: '₹${money(p.fee)} is ${-dueIn(p)} days late', rank: 200 - dueIn(p)),
    ];
    return out..sort((a, b) => b.rank - a.rank);
  }

  void approve(Person p, bool ok) {
    if (_denied(_isOwnerOf(p) && !p.approved)) return;
    _approve(p, ok);
  }

  void _approve(Person p, bool ok) {
    final prevApproved = p.approved;
    final prevJoined = p.joined;
    final prevDue = p.due;
    final prevIdx = people.indexOf(p);
    final moved = <(Payment old, Payment ref)>[];
    if (ok) {
      p.approved = true;
      // The membership starts on the day the gym accepts them.
      p.joined = today;
      p.due = today;
    } else {
      for (final x in payments.where((x) => x.personId == p.id && x.plan == 'Entry fee').toList()) {
        payments.remove(x);
        final r = Payment(x.id, x.gymId, p.id, x.amount, x.method, x.at, ref: '${p.name} · ${p.phone} · UTR ${x.ref}', plan: 'Refund due');
        refunds.add(r);
        moved.add((x, r));
      }
      people.remove(p);
    }
    final msg = ok ? '${p.first} can now use GymGen' : (moved.isNotEmpty ? 'Request declined. Entry fee added to refunds' : 'Request declined');
    say(
      msg,
      action: 'Undo',
      countdown: 10,
      onAction: () {
        if (ok) {
          p.approved = prevApproved;
          p.joined = prevJoined;
          p.due = prevDue;
        } else {
          if (!people.contains(p)) people.insert(prevIdx.clamp(0, people.length), p);
          for (final (oldPay, refPay) in moved) {
            refunds.remove(refPay);
            if (!payments.contains(oldPay)) payments.add(oldPay);
          }
        }
        say('Undone');
        _commit();
      },
    );
    _commit();
  }

  /// Removes a member or trainer from this gym, with a 10-second Undo window.
  void removePerson(Person p) {
    if (_denied(_isOwnerOf(p) && !p.isOwner)) return;
    final idx = people.indexOf(p);
    final formerClients = [for (final m in people.where((x) => x.gymId == gymId && x.trainerId == p.id)) m];
    final removedCrews = [for (final c in crews.where((c) => c.gymId == gymId && c.members.contains(p.id))) c];
    for (final m in formerClients) {
      m.trainerId = null;
    }
    for (final c in removedCrews) {
      c.members.remove(p.id);
    }
    for (final c in crews.where((c) => c.gymId == gymId)) {
      c.invited.remove(p.id);
      c.inviteAt.remove(p.id);
    }
    people.remove(p);
    say(
      '${p.name} removed',
      action: 'Undo',
      countdown: 10,
      onAction: () {
        if (!people.contains(p)) people.insert(idx.clamp(0, people.length), p);
        for (final m in formerClients) {
          m.trainerId = p.id;
        }
        for (final c in removedCrews) {
          if (!c.members.contains(p.id)) c.members.add(p.id);
        }
        say('${p.first} restored');
        _commit();
      },
    );
    _commit();
  }

  /// True when [code] matches the gym's trainer code. No code set means no trainer can join.
  bool trainerCodeOk(Gym g, String code) => g.trainerCode.isNotEmpty && code.trim().toUpperCase() == g.trainerCode;

  /// Owner makes a new trainer code; the old one stops working.
  void resetTrainerCode() {
    if (_denied(role == Role.owner)) return;
    const abc = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    gym.trainerCode = String.fromCharCodes([for (var i = 0; i < 6; i++) abc.codeUnitAt(r.nextInt(abc.length))]);
    say('New trainer code: ${gym.trainerCode}');
    _commit();
  }

  /// Entry fees this gym still has to pay back.
  List<Payment> get gymRefunds => refunds.where((r) => r.gymId == gymId).toList();

  /// Owner has sent the entry fee back; it leaves the list.
  void markRefunded(Payment r) {
    if (_denied(role == Role.owner && r.gymId == gymId)) return;
    refunds.remove(r);
    say('Marked as returned');
    _commit();
  }

  void addMember(String name, String phone, String plan) {
    final cleanName = clean(name, 40);
    if (_denied(role == Role.owner && gym.plans.containsKey(plan) && cleanName.isNotEmpty && validPhone(phone))) return;
    if (byPhone(phone) != null) {
      say('This number already has an account');
      return;
    }
    people.add(
      Person(
        id: _id('u'),
        gymId: gymId,
        name: cleanName,
        phone: phoneKey(phone),
        plan: plan,
        fee: gym.plans[plan]!,
        due: today,
        goals: {weekOf(now): 3},
      ),
    );
    say('$cleanName added');
    _commit();
  }

  /// Owners change anyone's plan; members change their own. The new price
  /// applies from the next payment, so nothing already paid is lost.
  void setPlan(Person p, String plan) {
    if (_denied((_isOwnerOf(p) || _isMe(p)) && !p.isTrainer && gym.plans.containsKey(plan))) return;
    if (p.plan == plan) return;
    if (overdue(p) && amountDue(p) > 0) {
      say(_isMe(p) ? 'Clear your pending dues before switching plans' : 'Clear ${p.first}\'s pending dues before switching plans');
      return;
    }
    if (claimWaiting(p)) {
      say(_isMe(p) ? 'Your payment is being confirmed. Change the plan after that' : 'Settle ${p.first}\'s payment claim first');
      return;
    }
    p.plan = plan;
    p.fee = gym.plans[plan]!;
    if (_isMe(p)) say('$plan plan from your next payment');
    _commit();
  }

  /// Monthly price of a plan, to compare plans fairly.
  int perMonth(String plan) => (gym.plans[plan]! / monthsOf(plan, gym)).round();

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

  /// A trainer takes on a gym member who has no trainer yet.
  void takeClient(Person p) {
    if (_denied(role == Role.trainer && p.gymId == gymId && !p.isTrainer && !p.isOwner && p.trainerId == null)) return;
    p.trainerId = meId;
    _commit();
    say('${p.first} is now your client');
  }

  void setNote(Person p, String note) {
    if (_denied(role == Role.trainer && p.gymId == gymId && p.trainerId == meId)) return;
    p.note = clean(note, 160);
    _commit();
  }

  /// Owner: sends one reminder to just these people (fees, renewals, come back).
  /// Each person gets at most one of [kind] a day.
  int remindPeople(List<Person> to, String kind, String title, String body) {
    if (_denied(role == Role.owner) || to.isEmpty) return 0;
    final key = 'rm:$kind:${today.toIso8601String().substring(0, 10)}';
    final fresh = to.where((p) => !news.any((n) => n.audience == key && (n.to?.contains(p.id) ?? false))).map((p) => p.id).toSet();
    if (fresh.isEmpty) return 0;
    news.add(Announcement(_id('n'), gymId, clean(title, 60), clean(body, 400), key, now, to: fresh, readBy: {meId!}));
    _commit();
    return fresh.length;
  }

  /// Whether a [kind] reminder already went out today.
  bool remindedToday(String kind) => news.any((n) => n.gymId == gymId && n.audience == 'rm:$kind:${today.toIso8601String().substring(0, 10)}');

  /// Members not seen in [days]+ days: flagged automatically for the owner.
  List<Person> awayFor({int days = 10}) =>
      members.where((p) => p.approved && p.leftOn == null && !frozen(p) && (p.lastVisit != null || p.joined != null) && daysAway(p) >= days).toList()
        ..sort((a, b) => daysAway(b).compareTo(daysAway(a)));

  /// Members whose fee falls due in the next 7 days.
  List<Person> get expiringSoon => members.where((p) => p.approved && p.leftOn == null && !overdue(p) && dueIn(p) <= 7).toList()..sort((a, b) => a.due.compareTo(b.due));

  // ---- classes

  List<GymClass> get gymClasses => classes.where((k) => k.gymId == gymId && !k.off).toList()..sort((a, b) => a.weekday != b.weekday ? a.weekday - b.weekday : a.start - b.start);

  /// The next date [k] runs, today included if it has not started.
  DateTime nextRun(GymClass k) {
    for (var i = 0; i < 8; i++) {
      final d = today.add(Duration(days: i));
      if (d.weekday == k.weekday && (i > 0 || now.hour * 60 + now.minute < k.start)) return d;
    }
    return today.add(const Duration(days: 7));
  }

  String _cday(DateTime d) => dayOf(d).toIso8601String().substring(0, 10);

  /// Everyone holding a place for [k] on [d], in booking order: the first
  /// [GymClass.cap] are in, the rest wait.
  List<String> roll(GymClass k, DateTime d) {
    final pre = '|${k.id}|${_cday(d)}|';
    final last = <String, (bool, int)>{};
    for (final b in bookings.where((b) => b.contains(pre))) {
      final f = b.split('|');
      if (f.length != 5) continue;
      final ms = int.tryParse(f[4]) ?? 0;
      final prev = last[f[3]];
      // Same moment: a cancel beats a booking.
      if (prev == null || ms > prev.$2 || (ms == prev.$2 && f[0] == 'x')) last[f[3]] = (f[0] == 'b', ms);
    }
    final on = last.entries.where((e) => e.value.$1).toList()..sort((a, b) => a.value.$2.compareTo(b.value.$2));
    return [for (final e in on) e.key];
  }

  void book(GymClass k, DateTime d) {
    if (!signedIn || roll(k, d).contains(meId)) return;
    bookings.add('b|${k.id}|${_cday(d)}|$meId|${now.millisecondsSinceEpoch}');
    _commit();
  }

  void cancelBooking(GymClass k, DateTime d) {
    final r = roll(k, d);
    if (!r.contains(meId)) return;
    final wasIn = r.indexOf(meId!) < k.cap;
    bookings.add('x|${k.id}|${_cday(d)}|$meId|${now.millisecondsSinceEpoch}');
    // The first on the waitlist moves up and is told.
    if (wasIn && r.length > k.cap) {
      final up = r[k.cap];
      news.add(Announcement(_id('n'), k.gymId, 'You are in: ${k.title}', 'A place opened up for ${dateText0(d)} at ${k.time}.', 'to:$up', now, to: {up}));
    }
    _commit();
  }

  static String dateText0(DateTime d) => '${const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1]} ${d.day}';

  void addClass(String title, int weekday, int start, int minutes, int cap) {
    if (_denied(role == Role.owner) || clean(title, 30).isEmpty) return;
    classes.add(GymClass(_id('k'), gymId, clean(title, 30), weekday.clamp(1, 7), start.clamp(0, 1439), minutes.clamp(15, 180), cap.clamp(1, 200)));
    _commit();
  }

  void removeClass(GymClass k) {
    if (_denied(role == Role.owner)) return;
    k.off = true;
    _commit();
  }

  void broadcast(String title, String body, String audience, bool pin, {String? image}) {
    final known = const ['Everyone', 'Fee overdue', 'Trainers'].contains(audience) || trainers.any((t) => audience == 'tr:${t.id}') || gym.circleNames.containsKey(audience);
    if (_denied(role == Role.owner && known && clean(title, 60).isNotEmpty && clean(body, 400).isNotEmpty)) return;
    if (pin) {
      for (final n in gymNews) {
        n.pinned = false;
      }
    }
    final snapshot = audience == 'Fee overdue' ? {for (final p in roster.where((p) => reaches(audience, p))) p.id} : null;
    news.add(Announcement(_id('n'), gymId, clean(title, 60), clean(body, 400), audience, now, pinned: pin, image: image, to: snapshot));
    say('Posted to ${reachOf(audience)} people');
    _commit();
  }

  /// A broadcast circle the owner names and fills with people from the roster.
  /// Returns its audience key, or null if not allowed.
  String? createCircle(String name, Set<String> ids, {String? photo}) {
    final n = clean(name, 30);
    final keep = [for (final id in ids) if (roster.any((p) => p.id == id)) id];
    if (_denied(role == Role.owner && n.isNotEmpty && keep.isNotEmpty)) return null;
    final key = 'c:${_id('c')}';
    gym.circleNames[key] = n;
    gym.circleIds[key] = keep;
    if (photo != null) gym.channelPhotos[key] = photo;
    say('Circle "$n" created');
    _commit();
    return key;
  }

  /// Rename a circle the owner made, or give a built-in channel a new label.
  void renameChannel(String key, String name) {
    final n = clean(name, 30);
    if (_denied(role == Role.owner && n.isNotEmpty)) return;
    gym.circleNames[key] = n;
    _commit();
  }

  void deleteCircle(String key) {
    if (_denied(role == Role.owner && gym.circleNames.containsKey(key))) return;
    gym.circleNames.remove(key);
    gym.circleIds.remove(key);
    gym.channelPhotos.remove(key);
    _commit();
  }

  /// A picture for a broadcast channel; null clears it.
  void setChannelPhoto(String audience, String? path) {
    if (_denied(role == Role.owner)) return;
    path == null ? gym.channelPhotos.remove(audience) : gym.channelPhotos[audience] = path;
    _commit();
  }

  /// A trainer's message to one client, or to all of their clients.
  void messageClients(String text, {Person? to}) {
    final body = clean(text, 400);
    final ok = role == Role.trainer && body.isNotEmpty && (to == null || (to.gymId == gymId && to.trainerId == meId));
    if (_denied(ok)) return;
    final title = to == null ? '${me.first}, to all clients' : '${me.first}, your trainer';
    news.add(Announcement(_id('n'), gymId, title, body, to == null ? 'tr:$meId' : 'to:${to.id}', now, readBy: {meId!}));
    say(to == null ? 'Sent to ${clientsOf(meId!).length} clients' : 'Sent to ${to.first}');
    _commit();
  }


  /// A new face photo, after it passed the face check.
  void setInitialsOnly(bool on) {
    if (_denied(signedIn)) return;
    me.initialsOnly = on;
    _commit();
  }

  void setPhoto(String path) {
    if (_denied(signedIn)) return;
    me.photo = path;
    say('Photo updated');
    _commit();
  }

  /// What a plan includes, one benefit a line. Members see it when choosing.
  void setPlanPerks(String plan, String text) {
    if (_denied(role == Role.owner && gym.plans.containsKey(plan))) return;
    gym.perks[plan] = _perkLines(text);
    _commit();
  }

  /// Owners set their own plan prices. Everyone on the plan pays the new
  /// price from their next renewal; nothing already paid changes.
  void setPlanPrice(String plan, int price) {
    if (_denied(role == Role.owner && gym.plans.containsKey(plan) && price >= 100 && price <= 200000)) return;
    gym.plans[plan] = price;
    say('$plan is now ₹${money(price)} from each member\u2019s next renewal');
    _commit();
  }

  bool _planName(String n) => RegExp(r"^[A-Za-z0-9 '+\-]{2,24}$").hasMatch(n);

  /// A new plan the owner sells, [months] long.
  void addPlan(String name, int price, int months) {
    final n = clean(name, 24);
    if (_denied(
      role == Role.owner &&
          _planName(n) &&
          !gym.plans.keys.any((k) => k.toLowerCase() == n.toLowerCase()) &&
          price >= 100 &&
          price <= 200000 &&
          months >= 1 &&
          months <= 24,
    ))
      return;
    gym.plans[n] = price;
    gym.months[n] = months;
    say('$n plan added');
    _commit();
  }

  /// Renames a plan and moves everyone on it to the new name.
  void renamePlan(String from, String to) {
    final n = clean(to, 24);
    if (n == from) return;
    if (_denied(
      role == Role.owner && gym.plans.containsKey(from) && _planName(n) && !gym.plans.keys.any((k) => k != from && k.toLowerCase() == n.toLowerCase()),
    ))
      return;
    final m = monthsOf(from, gym);
    final plans = {for (final e in gym.plans.entries) e.key == from ? n : e.key: e.value};
    gym.plans
      ..clear()
      ..addAll(plans);
    if (gym.perks.remove(from) case final pk?) gym.perks[n] = pk;
    gym.months.remove(from);
    gym.months[n] = m;
    for (final p in roster.where((p) => p.plan == from)) {
      p.plan = n;
    }
    _commit();
  }

  /// Drops a plan nobody is on; the last plan stays.
  void removePlan(String plan) {
    if (_denied(role == Role.owner && gym.plans.containsKey(plan) && gym.plans.length > 1 && !roster.any((p) => p.plan == plan))) return;
    gym.plans.remove(plan);
    gym.perks.remove(plan);
    gym.months.remove(plan);
    say('$plan removed');
    _commit();
  }

  void setEntryFee(int fee) {
    if (_denied(role == Role.owner && fee >= 0 && fee <= 50000)) return;
    gym.entryFee = fee;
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

  /// Last chosen Activity view on the You carousel, kept locally on this phone.
  bool preferHeatmap = false;
  void setPreferHeatmap(bool on) {
    if (preferHeatmap == on) return;
    preferHeatmap = on;
    prefs?.setBool(_heatmapKey, on);
    notifyListeners();
  }

  /// Logs a member's height/weight update so BMI and its trend graph update.
  bool logBody({int? heightCm, required int weightKg}) {
    final h = heightCm ?? me.heightCm;
    if (_denied(signedIn && me.approved && h != null && h >= 100 && h <= 250 && weightKg >= 25 && weightKg <= 300)) return false;
    me.heightCm = h;
    me.weightKg = weightKg;
    final d = today;
    me.bodyLogs.removeWhere((b) => dayOf(b.at) == d);
    me.bodyLogs.add(BodyLog(now, h!, weightKg));
    if (me.bodyLogs.length > 24) {
      me.bodyLogs.removeRange(0, me.bodyLogs.length - 24);
    }
    final bmi = bmiOf(me);
    say(bmi == null ? 'Body stats updated' : 'Updated · BMI ${bmi.toStringAsFixed(1)}');
    _commit();
    return true;
  }

  void setAlerts({bool? buddy, bool? gym, bool? streak}) {
    buddyAlerts = buddy ?? buddyAlerts;
    gymAlerts = gym ?? gymAlerts;
    streakAlerts = streak ?? streakAlerts;
    _commit();
  }

  /// Whether the member wants workout reminders: '' not asked yet, 'yes' or 'no'.
  /// Android's permission box only appears after they say yes.
  String remind = '';

  /// New members are asked after they commit, while waiting for the gym;
  /// everyone else (owners, trainers, members from before) as the app opens.
  bool get askPermission => signedIn && remind != 'no' && (remind == 'yes' || role != Role.member || me.approved);

  /// The member's reasons and the moment they committed to their goal.
  void commitTo(Set<String> why) {
    if (!signedIn || role != Role.member) return;
    me.why
      ..clear()
      ..addAll(why.where(whys.contains));
    me.committed = now;
    _commit();
  }

  void answerRemind(bool yes) {
    if (!signedIn) return;
    remind = yes ? 'yes' : 'no';
    streakAlerts = yes;
    _commit();
  }

  /// Their own promise, quoted back: " You promised 4 days a week to build muscle."
  String promise(Person p) {
    final goal = streak(p).goal;
    if (p.committed == null || goal == 0) return '';
    return ' You promised $goal ${goal == 1 ? 'day' : 'days'} a week${p.why.isEmpty ? '' : ' to ${whyPhrase(p.why.first)}'}.';
  }

  int badgeCount(Person p) => badgesOf(p).where((a) => a.earned).length;

  // ---- badges and milestones: a new badge tier is offered to the crew once

  /// Badge tiers this member shared or put aside, as 'id:tier'.
  Set<String> badgesShared = {};
  int _friendsOf(Person p) => friendships.where((f) => f.split('|').contains(p.id)).length;
  List<Achievement> badgesOf(Person p) => achievementsFor(visits: p.visits, st: streak(p), bounces: bounces(p), friends: _friendsOf(p));

  /// The badges [p] had [days] ago, from their history.
  List<Achievement> _badgesBefore(Person p, int days) {
    final then = now.subtract(Duration(days: days));
    final visits = p.visits.where((v) => v.isBefore(then)).toList();
    final st = computeStreak(visits: visits, goals: p.goals, now: then, pausedWeeks: p.pausedWeeks, closedDays: offDaysOf(p.gymId));
    final planned = p.intents.entries.where((e) => e.value.$1 == Going.coming && e.key.isBefore(then)).map((e) => e.key);
    return achievementsFor(visits: visits, st: st, bounces: bounceBacks(visits, planned, then), friends: _friendsOf(p));
  }

  /// A tier reached in the last week and not yet shared or put aside: the
  /// milestone card on You. Older badges never pop up as new.
  Achievement? get newBadge {
    if (!signedIn || role != Role.member || !me.approved) return null;
    final before = {for (final a in _badgesBefore(me, 7)) a.id: a.tier};
    return badgesOf(me).where((a) => a.earned && a.tier > (before[a.id] ?? 0) && !badgesShared.contains('${a.id}:${a.tier}')).firstOrNull;
  }

  /// The badge a crew message points at, shown at the tier it was earned.
  Achievement? badgeOfMessage(Message m) {
    final [id, tier] = m.badge.split(':');
    final a = badgesOf(person(m.from)).where((a) => a.id == id).firstOrNull;
    final t = int.tryParse(tier) ?? 0;
    if (a == null || t < 1 || t > a.tiers.length) return null;
    return Achievement(a.id, a.title, a.what, a.tiers, a.tiers[t - 1]);
  }

  /// Posts the milestone to every crew the member is in.
  void shareBadge(Achievement a) {
    if (!signedIn || role != Role.member || !a.earned || myCrews.isEmpty) return;
    final title = a.tier > 1 ? '${a.title} ×${a.tier}' : a.title;
    for (final c in myCrews) {
      c.chat.add(Message(me.id, '${me.first} earned $title', now, badge: '${a.id}:${a.tier}'));
    }
    badgesShared.add('${a.id}:${a.tier}');
    say('Shared with your buddies');
    _commit();
  }

  void keepBadge(Achievement a) {
    badgesShared.add('${a.id}:${a.tier}');
    _commit();
  }

  /// A cheer on a crewmate's milestone; tap again to take it back.
  void cheer(Crew c, Message m) {
    if (_denied(signedIn && c.gymId == gymId && c.members.contains(meId) && m.badge.isNotEmpty && m.from != meId)) return;
    m.cheers.contains(me.id) ? m.cheers.remove(me.id) : m.cheers.add(me.id);
    _commit();
  }

  // ---- habit reminders and what people use

  /// How each reminder template has done for this person.
  Map<String, NudgeStats> nudgeStats = {};
  String lastNudgeId = '';
  DateTime? lastNudgeAt;

  /// Gym-day reminders handed to Android, counted as sent once their time passes.
  List<({String id, DateTime at})> plannedNudges = [];

  /// Taps per control ('button:Pay', 'tab:3', ...) on this phone.
  Map<String, int> usage = {};
  Random rng = Random();

  /// Counts a tap. Saved, but nothing redraws.
  void used(String id) {
    usage[id] = (usage[id] ?? 0) + 1;
    _save();
  }

  void nudgeSent(String id, [DateTime? at]) {
    final s = nudgeStats.putIfAbsent(id, NudgeStats.new);
    s.sent++;
    s.last = at ?? now;
    lastNudgeId = id;
    lastNudgeAt = at ?? now;
    pushed = [...pushed.where((t) => now.difference(t).inDays < 14), at ?? now];
    _save();
  }

  /// Habit reminders sent in the last two weeks: at most one a day and
  /// [maxPushesPerWeek] a week.
  List<DateTime> pushed = [];
  static const maxPushesPerWeek = 3;
  bool pushedOn(DateTime d) => pushed.any((t) => dayOf(t) == dayOf(d));

  /// One day in ten has no habit reminder, so visits on reminder days can be
  /// compared with visits without one. Fixed per person and day.
  bool restDay(DateTime d) =>
      Random(dayOf(d).millisecondsSinceEpoch ~/ 3600000 + (meId ?? '').codeUnits.fold(0, (a, b) => (a * 31 + b) % 9973)).nextInt(10) == 0;

  /// The member tapped the notification.
  void nudgeOpened(String id) {
    nudgeStats.putIfAbsent(id, NudgeStats.new).opened++;
    used('notification:$id');
  }

  /// They came (or finished their workout) within six hours of a reminder.
  static const nudgeWindow = Duration(hours: 6);
  void _nudgeWorked() {
    // A visit within half an hour of the reminder was already on the way:
    // it does not count as the reminder working.
    if (lastNudgeAt == null || lastNudgeId.isEmpty) return;
    final since = now.difference(lastNudgeAt!);
    if (since > nudgeWindow || since < const Duration(minutes: 30)) return;
    nudgeStats.putIfAbsent(lastNudgeId, NudgeStats.new).won++;
    lastNudgeAt = null;
  }

  /// Where a tapped notification should open, picked up by the shell.
  String? openTo;
  void openNotification(String? payload) {
    if (payload == null || payload.isEmpty) return;
    final [route, ...rest] = payload.split('|');
    final nudge = rest.isEmpty ? '' : rest.first;
    final key = rest.length > 1 ? rest[1] : nudge;
    if (nudge.isNotEmpty) nudgeOpened(nudge);
    if (key.isNotEmpty) {
      topicStats.putIfAbsent(topicOf(key), TopicStats.new).opened++;
      _save();
    }
    if (route.isNotEmpty) {
      openTo = route;
      notifyListeners();
    }
  }

  NudgeFacts nudgeFacts({DateTime? day, int? done, int? toKeep, int? daysLeft}) {
    final st = streak(me), d = dayOf(day ?? now);
    final going = <String>{
      for (final c in myCrews)
        for (final id in c.members)
          if (id != meId && intentOf(person(id), d).$1 == Going.coming) person(id).first,
    }.toList();
    return NudgeFacts(
      name: me.first,
      why: me.why.isEmpty ? '' : whyPhrase(me.why.first),
      crew: going.isEmpty ? '' : (going.length == 1 ? '${going.first} is' : '${going.take(2).join(' and ')} are'),
      goal: st.goal,
      done: done ?? st.done,
      toKeep: toKeep ?? st.toKeep,
      daysLeft: daysLeft ?? st.daysLeft,
      weeks: st.weeks,
      visits: {for (final v in me.visits) dayOf(v)}.length,
      freezes: st.freezes,
    );
  }

  /// No habit pushes for owners, people on hold, or members whose plan has
  /// lapsed: they get one renewal note instead, never streak pressure.
  bool get _quiet => !signedIn || role != Role.member || !me.approved || frozen(me) || streak(me).paused || lapsed(me);

  /// Whether [d] is one of the member's gym days: they said they are coming,
  /// or it is one of their usual weekdays and they did not say they rest.
  bool plannedOn(DateTime d) {
    final (going, _) = intentOf(me, d);
    if (going != Going.none) return going == Going.coming;
    if (closedOn(me.gymId, d)) return false;
    if (me.isTrainer && me.workDays.isNotEmpty) return me.workDays.contains(d.weekday);
    return habitDays(me.visits, now, goalFor(weekOf(d), me.goals), offDaysOf(me.gymId)).contains(d.weekday);
  }

  /// The one habit reminder that fits this moment, or null. Hopeful only.
  /// How far the unfinished workout got, for the notification's progress bar.
  int? habitNudgeProgress;

  ({Nudge kind, String id, String title, String body, String route})? get habitNudge {
    if (_quiet) return null;
    final st = streak(me), f = nudgeFacts();
    ({Nudge kind, String id, String title, String body, String route}) say(Nudge k, NudgeFacts facts, [String? route]) {
      final t = pickNudge(k, facts, nudgeStats, now, Random(today.millisecondsSinceEpoch ~/ 1000 + k.index));
      return (
        kind: k,
        id: t.id,
        title: fillNudge(t.title, facts),
        body: fillNudge(t.body, facts),
        route: route ?? (k == Nudge.weekStart ? 'tab:Home' : 'tab:You'),
      );
    }

    final todayLogs = logs.where((l) => l.person == meId && dayOf(l.at) == today).toList();
    if (todayLogs.isNotEmpty) {
      final last = todayLogs.map((l) => l.at).reduce((a, b) => a.isAfter(b) ? a : b);
      final idle = now.difference(last);
      final done = todayLogs.map((l) => l.exercise).toSet();
      final w = levelWorkouts(myLevel.level, me.aim)
          .where((w) => w.exercises.any((e) => done.contains(e.name)))
          .fold<Workout?>(
            null,
            (best, w) =>
                best == null || w.exercises.where((e) => done.contains(e.name)).length > best.exercises.where((e) => done.contains(e.name)).length ? w : best,
          );
      if (w != null && idle.inMinutes >= 30 && idle.inHours < 3) {
        final left = w.exercises.where((e) => !done.contains(e.name)).length;
        if (left > 0) {
          final pct = ((w.exercises.length - left) / w.exercises.length * 100).round();
          habitNudgeProgress = pct;
          return say(Nudge.finish, NudgeFacts(name: me.first, workout: w.title.replaceAll('\n', ' '), goal: st.goal, left: left, pct: pct), 'workout:${w.id}');
        }
      }
    }
    if (visitedOn(me, now)) return null;
    final yesterday = addDays(today, -1);
    if (!st.secured && st.daysLeft == 1 && (st.toKeep == 1 || st.freezes > 0) && st.weeks >= 1) return say(Nudge.lastChance, f);
    if (weekOf(yesterday) == weekOf(today) && plannedOn(yesterday) && !visitedOn(me, yesterday)) return say(Nudge.missedDay, f);
    if (!st.secured && st.daysLeft > 1 && st.daysLeft <= st.toKeep + 1) return say(Nudge.oneLeft, f);
    if (now.weekday == DateTime.monday && st.done == 0) return say(Nudge.weekStart, f);
    return null;
  }

  /// Reminders for the next [days] days, handed to Android so they arrive
  /// even when the app is closed. Each day gets at most one, picked by how
  /// the week will look if nothing changes; a check-in opens the app, which
  /// plans again. Away a week or more, only the welcome-back message is
  /// sent. Worded the same way every time for a given day.
  List<({String id, DateTime at, String title, String body, String route})> upcomingNudges({int days = 3}) {
    if (!signedIn || role != Role.member || !me.approved || frozen(me) || !streakAlerts) return const [];
    final st = streak(me), usual = usualHour(me.visits) ?? 18, away = daysAway(me);
    final picks = <({int rank, String id, DateTime at, String title, String body, String route})>[];
    for (var i = 0; i < days; i++) {
      final d = addDays(today, i);
      if (i == 0 && (visitedOn(me, now) || pushedOn(today))) continue;
      final at = remindAt(d, said: intentOf(me, d).$2, usualHour: usual);
      // One renewal note five days ahead, plain and without streak talk.
      final fee = DateTime(d.year, d.month, d.day, 10);
      if (!me.isTrainer && dayOf(me.due).difference(d).inDays == 5 && fee.isAfter(now)) {
        picks.add((
          rank: -1,
          id: 'fee.renew',
          at: fee,
          title: '🗓️ Your plan renews in 5 days',
          body: '₹${money(amountDue(me))} for ${me.plan}. Pay by UPI in the app and ${gymOf(me).name} confirms it.',
          route: 'pay',
        ));
        continue;
      }
      // The day after the due date, once, plainly.
      if (!me.isTrainer && d.difference(dayOf(me.due)).inDays == 1 && fee.isAfter(now)) {
        picks.add((rank: -1, id: 'fee.late', at: fee, title: '🗓️ Fee due for ${me.plan}', body: '₹${money(amountDue(me))}. Pay by UPI in the app.', route: 'pay'));
        continue;
      }
      // Approved but never came: two gentle invitations, then silence.
      if (me.visits.isEmpty) {
        final joined = daysAway(me);
        if (at.isAfter(now) && i < 2 && joined < 14 && intentOf(me, d).$1 != Going.rest) {
          final f = nudgeFacts(day: d, done: 0, toKeep: 0, daysLeft: 0);
          final t = pickNudge(Nudge.firstVisit, f, nudgeStats, now, Random(d.millisecondsSinceEpoch ~/ 1000));
          picks.add((rank: 1, id: t.id, at: at, title: fillNudge(t.title, f), body: fillNudge(t.body, f), route: 'checkin'));
        }
        continue;
      }
      // A day they said they rest is never nagged: rest days cost nothing.
      if (!at.isAfter(now) || lapsed(me) || me.pausedWeeks.contains(weekOf(d)) || intentOf(me, d).$1 == Going.rest) continue;
      final gone = away + i;
      if (me.visits.isNotEmpty && gone >= 7) {
        if (const [7, 14, 28].contains(gone)) {
          final back = comeback(
            daysAway: gone,
            visits: {for (final v in me.visits) dayOf(v)}.length,
            bestWeeks: st.best,
            badges: badgeCount(me),
            aim: me.aim,
            why: me.why,
            goal: goalFor(weekOf(d), me.goals),
          );
          if (back != null) picks.add((rank: 2, id: 'cb.$gone', at: at, title: back.title, body: back.body, route: 'tab:You'));
        }
        continue;
      }
      if (restDay(d)) continue;
      final done = weekOf(d) == weekOf(today) ? st.done : 0;
      final toKeep = max(0, HabitRules.floor - done), left = i == 0 ? st.daysLeft : 8 - d.weekday;
      final yesterday = addDays(d, -1);
      final missed = weekOf(yesterday) == weekOf(d) && plannedOn(yesterday) && !visitedOn(me, yesterday);
      final kind = toKeep > 0 && left == 1 && (toKeep == 1 || st.freezes > 0) && st.weeks >= 1
          ? Nudge.lastChance
          : missed
          ? Nudge.missedDay
          : toKeep > 0 && left > 1 && left <= toKeep + 1
          ? Nudge.oneLeft
          : plannedOn(d)
          ? Nudge.gymDay
          : d.weekday == DateTime.monday && done == 0
          ? Nudge.weekStart
          : null;
      if (kind == null) continue;
      final f = nudgeFacts(day: d, done: done, toKeep: toKeep, daysLeft: left);
      final t = pickNudge(kind, f, nudgeStats, now, Random(d.millisecondsSinceEpoch ~/ 1000 + kind.index));
      final rank = switch (kind) {
        Nudge.lastChance => 0,
        Nudge.missedDay => 1,
        Nudge.oneLeft => 3,
        Nudge.gymDay => 4,
        _ => 5,
      };
      // Straight to the scanner: the reminder is about turning up today.
      final route = kind == Nudge.weekStart ? 'tab:Home' : 'checkin';
      picks.add((rank: rank, id: t.id, at: at, title: fillNudge(t.title, f), body: fillNudge(t.body, f), route: route));
    }
    // Weekly cap: keep the most useful ones in each week.
    final kept = <({int rank, String id, DateTime at, String title, String body, String route})>[];
    for (final w in {for (final p in picks) weekOf(p.at)}) {
      final room = max(0, habitCap(topicStats, maxPushesPerWeek) - pushed.where((t) => weekOf(t) == w).length);
      final inWeek = picks.where((p) => weekOf(p.at) == w).toList()..sort((a, b) => a.rank - b.rank);
      kept.addAll(inWeek.where((p) => p.rank < 0));
      kept.addAll(inWeek.where((p) => p.rank >= 0).take(room));
    }
    kept.sort((a, b) => a.at.compareTo(b.at));
    return [for (final p in kept) (id: p.id, at: p.at, title: p.title, body: p.body, route: p.route)];
  }

  /// Records what was handed to Android; reminders whose time has passed
  /// count as sent.
  void planNudges(Iterable<({String id, DateTime at})> next) {
    for (final p in plannedNudges.where((p) => !p.at.isAfter(now))) {
      nudgeSent(p.id, p.at);
      _topicShown(p.id);
    }
    plannedNudges = next.where((p) => p.at.isAfter(now)).toList();
    _save();
  }

  /// The backup plan after time away: this week asks for less, next week
  /// goes back to the old goal.
  bool get canEasyWeek {
    if (myComeback == null) return false;
    final w = weekOf(now), g = goalFor(w, me.goals);
    return g > HabitRules.floor && !me.easyWeeks.contains(w);
  }

  void easyWeek() {
    if (!canEasyWeek) return;
    final w = weekOf(now), g = goalFor(w, me.goals);
    final next = addDays(w, 7);
    me.goals.putIfAbsent(next, () => goalFor(next, me.goals));
    me.goals[w] = HabitRules.floor;
    me.easyWeeks.add(w);
    say('Easy week: ${HabitRules.floor} visits keep everything. Back to $g next week');
    _commit();
  }

  /// A gentle message for a member back from 1-6 weeks away, or null.
  ({String title, String body})? get myComeback {
    if (!signedIn || role != Role.member || !me.approved || frozen(me) || streak(me).paused) return null;
    return comeback(
      daysAway: daysAway(me),
      visits: {for (final v in me.visits) dayOf(v)}.length,
      bestWeeks: streak(me).best,
      badges: badgeCount(me),
      aim: me.aim,
      why: me.why,
      goal: goalFor(weekOf(now), me.goals),
    );
  }

  void setLeague(bool on) {
    inLeague = on;
    if (meId case final id?) on ? leagueIds.add(id) : leagueIds.remove(id);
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

  // ---- safety: report, block, remove
  late List<Report> reports;

  /// People this phone has blocked: their photos and messages are hidden.
  Set<String> blocked = {};
  List<Report> get openReports => reports.where((r) => r.gymId == gymId && !r.closed).toList();

  void report(String kind, String target, String about, String text) {
    if (_denied(signedIn && about != meId && !reports.any((r) => r.by == meId && r.target == target))) return;
    reports.add(Report(_id('r'), gymId, meId!, kind, target, about, clean(text, 120), now));
    say('Reported. ${gym.name} will take a look');
    _commit();
  }

  /// The owner decides: take the photo or message down, or leave it.
  void closeReport(Report r, {required bool remove}) {
    if (_denied(role == Role.owner && r.gymId == gymId)) return;
    r.closed = true;
    if (remove) {
      if (r.kind == 'instant') {
        for (final i in instants.where((i) => i.id == r.target)) {
          i.removed = true;
          _deleteFile(i);
        }
      } else {
        final [crewId, at, from] = r.target.split('|');
        for (final c in crews.where((c) => c.id == crewId)) {
          c.chat.removeWhere((m) => m.from == from && '${m.at.millisecondsSinceEpoch}' == at);
        }
      }
    }
    say(remove ? 'Taken down' : 'Left as it is');
    _commit();
  }

  static String messageKey(Crew c, Message m) => '${c.id}|${m.at.millisecondsSinceEpoch}|${m.from}';

  void setBlocked(String personId, bool on) {
    if (personId == meId) return;
    on ? blocked.add(personId) : blocked.remove(personId);
    say(on ? '${person(personId).first} is blocked. You will not see their photos or messages' : 'Unblocked');
    _commit();
  }

  // ---- consent and your data
  void setConsent(String what, bool on) {
    if (_denied(signedIn && const {'face', 'health'}.contains(what))) return;
    on ? me.consent.add(what) : me.consent.remove(what);
    if (what == 'face' && !on) _dropPhoto(me);
    say(on ? 'Thanks, saved' : (what == 'health' ? 'Your trainer can no longer see your health details' : 'Your photo is removed'));
    _commit();
  }

  /// Everything GymGen keeps about you, as JSON, for you to keep or share.
  String myData() {
    final p = me;
    return const JsonEncoder.withIndent('  ').convert({
      'exported': now.toIso8601String(),
      'profile': p.toJson()..remove('ph'),
      'gym': gymOf(p).name,
      'payments': [for (final x in payments.where((x) => x.personId == p.id)) x.toJson()],
      'paymentClaims': [for (final x in claims.where((x) => x.personId == p.id)) x.toJson()],
      'crewMessages': [
        for (final c in crews)
          for (final m in c.chat.where((m) => m.from == p.id)) {'crew': c.direct ? 'private' : c.name, ...m.toJson()},
      ],
    });
  }

  /// Removes your account and every related record, then signs out.
  void deleteMe() {
    if (_denied(signedIn)) return;
    final p = me;
    final wasOwner = p.isOwner;
    final gId = p.gymId;
    _dropPhoto(p);
    for (final i in instants.where((i) => i.personId == p.id)) {
      i.removed = true;
      _deleteFile(i);
    }
    instants.removeWhere((i) => i.personId == p.id);
    for (final c in crews) {
      c.members.remove(p.id);
      c.chat.removeWhere((m) => m.from == p.id);
    }
    for (final c in crews) {
      c.members.remove(p.id);
      c.invited.remove(p.id);
      c.inviteAt.remove(p.id);
    }
    crews.removeWhere((c) => c.direct && c.members.length < 2);
    claims.removeWhere((c) => c.personId == p.id);
    payments.removeWhere((x) => x.personId == p.id);
    refunds.removeWhere((x) => x.personId == p.id);
    referrals.removeWhere((r) => r.from == p.id || r.joinedId == p.id);
    reports.removeWhere((r) => r.by == p.id || r.about == p.id);
    friendships.removeWhere((f) => f.split('|').contains(p.id));
    friendAsks.removeWhere((k) => k.split('|').contains(p.id));
    logs.removeWhere((l) => l.person == p.id);
    adjusts.removeWhere((a) => a.person == p.id);
    orders.removeWhere((o) => o.buyer == p.id);
    leagueIds.remove(p.id);
    for (final m in people.where((x) => x.trainerId == p.id)) {
      m.trainerId = null;
    }
    people.remove(p);
    if (wasOwner && !people.any((x) => x.gymId == gId && x.isOwner)) {
      gyms.removeWhere((g) => g.id == gId);
      offDays.remove(gId);
      secrets.remove(gId);
      for (final m in people.where((x) => x.gymId == gId)) {
        _dropPhoto(m);
      }
      people.removeWhere((x) => x.gymId == gId);
      for (final i in instants.where((i) => i.gymId == gId)) {
        _deleteFile(i);
      }
      instants.removeWhere((i) => i.gymId == gId);
      crews.removeWhere((c) => c.gymId == gId);
      news.removeWhere((n) => n.gymId == gId);
      payments.removeWhere((x) => x.gymId == gId);
      refunds.removeWhere((x) => x.gymId == gId);
      claims.removeWhere((c) => c.gymId == gId);
      referrals.removeWhere((r) => r.gymId == gId);
      reports.removeWhere((r) => r.gymId == gId);
    }
    role = null;
    meId = null;
    gymId = gyms.firstOrNull?.id ?? '';
    tab = 0;
    say('Your account and data are deleted');
    _commit();
  }

  void _dropPhoto(Person p) {
    final path = p.photo;
    p.photo = null;
    if (path == null) return;
    try {
      File(path).deleteSync();
    } catch (_) {}
  }

  static String _perkLines(String text) =>
      text.split('\n').map((l) => clean(l.replaceFirst(RegExp(r'^\s*[•\-*]\s*'), ''), 60)).where((l) => l.isNotEmpty).take(8).join('\n');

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

  Set<int> _openOnly(String gymId, Set<int> days) => {
    for (final d in days)
      if (d >= 1 && d <= 7 && !offDaysOf(gymId).contains(d)) d,
  };

  /// A trainer changes the weekdays they work; their weekly goal follows.
  void setWorkDays(Set<int> days) {
    if (!signedIn || !me.isTrainer) return;
    final ok = _openOnly(me.gymId, days);
    if (ok.isEmpty) return;
    me.workDays = ok;
    me.goals[weekOf(now)] = ok.length;
    _commit();
  }

  int _goal(int g, [String? gym]) => g.clamp(HabitRules.minGoal, openDays(gym ?? gymId));

  /// A lapsed GymGen plan locks the owner's tools only. Members keep checking
  /// in and the gym keeps collecting its own fees.
  bool _blocked() {
    if (role != Role.owner || !locked) return false;
    say('${gym.name} is read-only until its GymGen plan is renewed');
    return true;
  }

  /// Starts empty; a test fixture may fill it.
  void _seed() {
    gyms = [];
    people = [];
    crews = [];
    news = [];
    payments = [];
    refunds = [];
    logs = [];
    adjusts = [];
    instants = [];
    classes = [];
    bookings = {};
    friendships = {};
    kudos = {};
    friendAsks = {};
    offDays = {};
    claims = [];
    reports = [];
    referrals = [];
    leagueIds = {};
    fixture?.call(this);
  }

  /// Version of the saved data, to migrate it when its shape changes.
  static const schema = 2;
  Set<String> _leagueSeed() => {
    for (final p in people)
      if (p.id != meId && p.visits.length > 5) p.id,
  };

  void _commit() {
    notifyListeners();
    _save();
  }

  void _save() {
    final raw = jsonEncode({
        'gyms': [for (final x in gyms) x.toJson()],
        'people': [for (final x in people) x.toJson()],
        'crews': [for (final x in crews) x.toJson()],
        'news': [for (final x in news) x.toJson()],
        'payments': [for (final x in payments) x.toJson()],
        'refunds': [for (final x in refunds) x.toJson()],
        'claims': [for (final x in claims) x.toJson()],
        'refs': [for (final x in referrals) x.toJson()],
        'reports': [for (final x in reports) x.toJson()],
        'blocked': blocked.toList(),
        'secrets': secrets,
        'gymcfg': {
          for (final g in gyms) g.id: {'upi': g.upi, 'gst': g.gstin, 'grace': g.grace, 'ref': g.referPct},
        },
        'logs': [for (final x in logs) x.toJson()],
        'adj': [for (final x in adjusts) x.toJson()],
        'orders': [for (final x in orders) x.toJson()],
        'cart': cart,
        'wish': wish.toList(),
        'lastTime': lastTime,
        'alerted': alerted.toList(),
        'dmSeen': dmSeen.map((k, v) => MapEntry(k, v.toIso8601String())),
        'watch': [watchApp, watchLabel],
        'music': [musicApp, musicLabel],
        'saved': savedWorkouts.toList(),
        'nudges': nudges.toList(),
        'badgesShared': badgesShared.toList(),
        'nudgeStats': nudgeStats.map((k, v) => MapEntry(k, v.toJson())),
        'topicStats': topicStats.map((k, v) => MapEntry(k.name, v.toJson())),
        'lastNudge': [lastNudgeId, lastNudgeAt?.toIso8601String()],
        'planned': [
          for (final p in plannedNudges) [p.id, p.at.toIso8601String()],
        ],
        'usage': usage,
        'pushed': [for (final t in pushed) t.toIso8601String()],
        'league': leagueIds.toList(),
        'schema': schema,
        'instants': [for (final x in instants) x.toJson()],
        'classes': [for (final x in classes) x.toJson()],
        'book': bookings.toList(),
        'friends': friendships.toList(),
        'kudos': kudos.toList(),
        'asks': friendAsks.toList(),
        'off': {for (final e in offDays.entries) e.key: e.value.toList()},
        'status': {for (final g in gyms) g.id: g.status.name},
        'prices': {for (final g in gyms) g.id: g.plans},
        'perks': {for (final g in gyms) g.id: g.perks},
        'theme': themeMode.name,
        'zoom': zoom,
        'grain': grain,
        'alerts': [buddyAlerts, gymAlerts, streakAlerts, inLeague],
        'remind': remind,
        'me': meId,
        'gym': gymId,
        'role': role?.name,
      });
    prefs?.setString(_key, raw);
    if (prefs != null) CloudSync.instance.push(prefs!, raw);
  }

  void _load() {
    preferHeatmap = prefs?.getBool(_heatmapKey) ?? preferHeatmap;
    final raw = prefs?.getString(_key);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      List<T> list<T>(String k, T Function(Map<String, dynamic>) f) => [for (final x in j[k]) f(x)];
      if (j['gyms'] != null) gyms = list('gyms', Gym.fromJson);
      people = list('people', Person.fromJson);
      // Older builds saved the owner as a plain member: the number typed as
      // the owner's in gym setup always signs in to run the gym.
      for (final g in gyms) {
        final ph = g.profile?[F.ownerPhone] ?? '';
        if (ph.isEmpty) continue;
        for (final p in people) {
          if (p.gymId == g.id && phoneKey(p.phone) == phoneKey(ph)) {
            p
              ..isOwner = true
              ..approved = true;
          }
        }
      }
      crews = list('crews', Crew.fromJson);
      news = list('news', Announcement.fromJson);
      payments = list('payments', Payment.fromJson);
      refunds = j['refunds'] == null ? [] : list('refunds', Payment.fromJson);
      claims = j['claims'] == null ? [] : list('claims', Claim.fromJson);
      reports = j['reports'] == null ? [] : list('reports', Report.fromJson);
      if (j['refs'] != null) referrals = list('refs', Referral.fromJson);
      blocked = Set<String>.from(j['blocked'] ?? const []);
      secrets = Map<String, String>.from(j['secrets'] ?? const {});
      logs = j['logs'] == null ? [] : list('logs', SetLog.fromJson);
      adjusts = j['adj'] == null ? [] : list('adj', PointAdjust.fromJson);
      orders = j['orders'] == null ? [] : list('orders', Order.fromJson);
      cart = Map<String, int>.from(j['cart'] ?? const {});
      wish = Set<String>.from(j['wish'] ?? const []);
      lastTime = j['lastTime'] is String ? j['lastTime'] as String : '';
      alerted = {...((j['alerted'] ?? const []) as List).whereType<String>()};
      dmSeen = {for (final e in ((j['dmSeen'] ?? {}) as Map).entries) e.key as String: DateTime.parse(e.value as String)};
      if (j['music'] case [String a, String b]) {
        musicApp = a;
        musicLabel = b;
      }
      if (j['watch'] case [String a, String b]) {
        watchApp = a;
        watchLabel = b;
      }
      savedWorkouts = Set<String>.from(j['saved'] ?? const []);
      nudges = Set<String>.from(j['nudges'] ?? const []);
      badgesShared = Set<String>.from(j['badgesShared'] ?? const []);
      topicStats = {
        for (final e in ((j['topicStats'] ?? {}) as Map).entries)
          if (Topic.values.any((t) => t.name == e.key)) Topic.values.byName(e.key as String): TopicStats.fromJson(e.value as Map),
      };
      nudgeStats = {for (final e in ((j['nudgeStats'] ?? {}) as Map).entries) e.key as String: NudgeStats.fromJson(Map<String, dynamic>.from(e.value))};
      if (j['lastNudge'] case [String id, String? at]) {
        lastNudgeId = id;
        lastNudgeAt = at == null ? null : DateTime.parse(at);
      }
      plannedNudges = [for (final p in (j['planned'] ?? const []) as List) (id: p[0] as String, at: DateTime.parse(p[1] as String))];
      usage = Map<String, int>.from(j['usage'] ?? const {});
      pushed = [for (final t in (j['pushed'] ?? const []) as List) DateTime.parse(t as String)];
      leagueIds = j['league'] == null ? _leagueSeed() : Set<String>.from(j['league']);
      classes = j['classes'] == null ? [] : list('classes', GymClass.fromJson);
      bookings = Set<String>.from(j['book'] ?? const []);
      if (j['instants'] != null) {
        instants = list('instants', Instant.fromJson);
        friendships = Set<String>.from(j['friends']);
        kudos = Set<String>.from(j['kudos'] ?? const []);
        friendAsks = Set<String>.from(j['asks']);
        offDays = {for (final e in ((j['off'] ?? {}) as Map).entries) e.key as String: Set<int>.from(e.value)};
      }
      for (final g in gyms) {
        g.status = GymStatus.values.byName(j['status'][g.id] ?? 'active');
        if (j['gymcfg']?[g.id] case Map cfg) {
          g.upi = cfg['upi'] as String? ?? g.upi;
          g.gstin = cfg['gst'] as String? ?? g.gstin;
          g.grace = cfg['grace'] as int? ?? g.grace;
          g.referPct = cfg['ref'] as int? ?? g.referPct;
        }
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
      pruneCircleInvites();
      themeMode = ThemeMode.values.asNameMap()[j['theme']] ?? themeMode;
      if (j['zoom'] case num z when zooms.containsValue(z.toDouble())) zoom = z.toDouble();
      grain = j['grain'] as bool? ?? true;
      if (j['alerts'] case [bool a, bool b, bool c, bool d]) {
        buddyAlerts = a;
        gymAlerts = b;
        streakAlerts = c;
        inLeague = d;
      }
      remind = j['remind'] as String? ?? '';
      meId = j['me'];
      gymId = j['gym'] as String? ?? '';
      role = j['role'] == null ? null : Role.values.byName(j['role']);
      // Reopen on the page last used, even after an update.
      tab = prefs?.getInt('$_tabKey.${role?.name}') ?? 0;
    } catch (e) {
      // The error text can contain member data, so only its type is logged.
      debugPrint('Saved demo data unreadable (${e.runtimeType}), starting fresh');
      // Kept aside, never overwritten, so it can be recovered.
      prefs?.setString('$_key.unreadable', raw);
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

  /// The reminder template it was worded with, for the response numbers.
  final String nudge;

  /// Where a tap on it opens: 'tab:You', 'chat:crewId', 'news', 'workout:id'.
  final String route;

  /// Rich parts: a drawn picture card, a progress bar (0-100), a person's
  /// photo on the right, and buttons as (label, route).
  final ({String emoji, String number, String caption})? art;
  final int? progress;
  final String? avatar;
  final List<(String, String)> actions;
  const Alert(this.key, this.title, this.body, this.kind,
      {this.image, this.nudge = '', this.route = '', this.art, this.progress, this.avatar, this.actions = const []});

  /// What the notification carries back when tapped.
  String get payload => '$route|$nudge|$key';
}

/// What happened when a member scanned the desk code.
enum CheckIn { done, already, closed, lapsed, old, otherGym, notOurs, notMember }
