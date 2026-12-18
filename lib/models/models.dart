enum Role { member, trainer, owner }

enum GymStatus { active, grace, readOnly }

enum Going { none, coming, rest }

class Gym {
  final String id, name, area, code;
  GymStatus status;
  final Map<String, int> plans;

  /// What each plan includes, one benefit a line, written by the owner.
  final Map<String, String> perks;

  /// Months each custom plan covers; built-in names fall back to [AppState.monthsOf].
  final Map<String, int> months;

  /// Where members pay, the GST number on invoices, and the days after the
  /// due date before self check-in stops.
  String upi, gstin;
  int grace;

  /// Referral offer: the friend's discount on one month, in percent (30-50).
  /// The member who referred them gets a month free.
  int referPct;

  /// One-time admission fee, paid before the join request goes to the owner.
  int entryFee;

  /// Code staff type to join as a trainer. Changes only when the owner resets it.
  String trainerCode;

  /// Whether ownership documents have been verified. Unverified gyms run in
  /// scoped sandbox mode (plans/schedules/QRs work; public discovery & live payments wait).
  bool verified;
  Gym(
    this.id,
    this.name,
    this.area,
    this.code,
    this.plans, {
    this.status = GymStatus.active,
    Map<String, String>? perks,
    Map<String, int>? months,
    this.upi = '',
    this.gstin = '',
    this.grace = 10,
    this.referPct = 40,
    this.entryFee = 0,
    this.trainerCode = '',
    this.verified = true,
    this.profile,
    Map<String, String>? circleNames,
    Map<String, List<String>>? circleIds,
    Map<String, String>? channelPhotos,
  }) : perks = perks ?? {},
       months = months ?? {},
       circleNames = circleNames ?? {},
       circleIds = circleIds ?? {},
       channelPhotos = channelPhotos ?? {};

  /// Owner-made broadcast circles: audience key ('c:<id>') to name and members.
  final Map<String, String> circleNames;
  final Map<String, List<String>> circleIds;

  /// A picture for any broadcast channel, keyed by its audience.
  final Map<String, String> channelPhotos;

  /// Everything the owner filled in while creating the gym.
  GymProfile? profile;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'area': area,
    'code': code,
    'status': status.name,
    'plans': plans,
    'perks': perks,
    'months': months,
    'upi': upi,
    'gstin': gstin,
    'grace': grace,
    'referPct': referPct,
    'entry': entryFee,
    'tc': trainerCode,
    'verified': verified,
    if (profile != null) 'profile': profile!.toJson(),
    if (circleNames.isNotEmpty)
      'circles': {
        for (final k in circleNames.keys) k: {'name': circleNames[k], 'ids': circleIds[k] ?? const []},
      },
    if (channelPhotos.isNotEmpty) 'chPhotos': channelPhotos,
  };

  factory Gym.fromJson(Map<String, dynamic> j) => Gym(
    j['id'],
    j['name'],
    j['area'] ?? '',
    j['code'],
    Map<String, int>.from(j['plans'] ?? const {}),
    status: GymStatus.values.byName(j['status'] ?? 'active'),
    perks: Map<String, String>.from(j['perks'] ?? const {}),
    months: Map<String, int>.from(j['months'] ?? const {}),
    upi: j['upi'] ?? '',
    gstin: j['gstin'] ?? '',
    grace: j['grace'] ?? 10,
    referPct: j['referPct'] ?? 40,
    entryFee: j['entry'] ?? 0,
    trainerCode: j['tc'] as String? ?? '',
    verified: j['verified'] as bool? ?? true,
    profile: j['profile'] == null ? null : GymProfile.fromJson(Map<String, dynamic>.from(j['profile'])),
    circleNames: {for (final e in Map<String, dynamic>.from(j['circles'] ?? const {}).entries) e.key: (e.value as Map)['name'] as String? ?? ''},
    circleIds: {for (final e in Map<String, dynamic>.from(j['circles'] ?? const {}).entries) e.key: List<String>.from((e.value as Map)['ids'] ?? const [])},
    channelPhotos: Map<String, String>.from(j['chPhotos'] ?? const {}),
  );

  /// Plans cheapest first, for pickers and lists.
  List<MapEntry<String, int>> get planList => plans.entries.toList()..sort((a, b) => a.value.compareTo(b.value));

  List<String> perksOf(String plan) => (perks[plan] ?? '').split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
}

/// The owner's answers from the gym setup walkthrough, keyed by field id
/// (see lib/data/onboarding_fields.dart), plus the GymGen plan they bought.
class GymProfile {
  final Map<String, String> text;
  final Map<String, List<String>> picks;
  final String gymgenPlan;
  final DateTime paidAt;
  GymProfile({required this.text, required this.picks, required this.gymgenPlan, required this.paidAt});

  String operator [](String id) => text[id] ?? '';

  Map<String, dynamic> toJson() => {'text': text, 'picks': picks, 'gymgenPlan': gymgenPlan, 'paidAt': paidAt.toIso8601String()};
  factory GymProfile.fromJson(Map<String, dynamic> j) => GymProfile(
    text: Map<String, String>.from(j['text'] ?? const {}),
    picks: {for (final e in Map<String, dynamic>.from(j['picks'] ?? const {}).entries) e.key: List<String>.from(e.value)},
    gymgenPlan: j['gymgenPlan'] ?? '',
    paidAt: DateTime.parse(j['paidAt']),
  );
}

class Person {
  final String id, gymId, name, phone;
  bool isTrainer, approved;

  /// Weekdays a trainer works, 1 = Monday ... 7 = Sunday. Empty for members.
  Set<int> workDays = {};

  /// The gym's owner: signs in to run it, never a paying member.
  bool isOwner;
  String? trainerId;
  String plan, note;

  /// Workout ids the trainer assigned, in the order to do them.
  List<String> program;
  int fee;
  DateTime due;
  final List<DateTime> visits;
  final Map<DateTime, int> goals;
  final Set<DateTime> pausedWeeks;

  /// Day -> what they told their buddies.
  final Map<DateTime, (Going, String)> intents;

  /// Told at sign-up, seen by their trainer.
  int? age, heightCm, weightKg;
  String gender, aim, level;
  final Set<String> health;

  /// A checked face photo on this phone.
  String? photo;

  /// Shows initials instead of the photo everywhere (the photo stays on file).
  bool initialsOnly = false;

  /// The day the gym accepted them. Null for people from before this was kept.
  DateTime? joined;

  /// What they agreed to share: 'face' (photo for the desk) and 'health'
  /// (conditions, seen by their own trainer only). Withdrawable any time.
  final Set<String> consent;

  /// Membership on hold until this day. The due date already moved.
  DateTime? frozenUntil;

  /// Why they started, picked while waiting for the gym, and the moment
  /// they committed. Reminders quote these back to them.
  final Set<String> why;
  DateTime? committed;

  /// Why a week was paused (Illness, Travel, ...), and weeks taken easy
  /// after time away.
  final Map<DateTime, String> pauseWhy;
  final Set<DateTime> easyWeeks;

  /// The day of the month fees fall due, so Jan 31 -> Feb 28 -> Mar 31
  /// instead of drifting to the 28th.
  int? dueDay;

  /// Blocked from posting Instants through this calendar date.
  DateTime? instantBanUntil;

  /// Membership stop: the day it ends (set by the member, undo clears it).
  DateTime? endsOn;

  /// The day the membership actually ended. Kept 3 years, then purged.
  DateTime? leftOn;

  /// Body measurement history used to plot BMI changes over time.
  final List<BodyLog> bodyLogs;
  Person({
    required this.id,
    required this.gymId,
    required this.name,
    required this.phone,
    required this.plan,
    required this.fee,
    required this.due,
    this.isTrainer = false,
    this.isOwner = false,
    this.approved = true,
    this.trainerId,
    this.note = '',
    this.program = const [],
    List<DateTime>? visits,
    Map<DateTime, int>? goals,
    Set<DateTime>? pausedWeeks,
    Map<DateTime, (Going, String)>? intents,
    this.age,
    this.heightCm,
    this.weightKg,
    this.gender = '',
    this.aim = '',
    this.level = 'Beginner',
    Set<String>? health,
    this.photo,
    this.joined,
    Set<String>? consent,
    this.frozenUntil,
    Set<String>? why,
    this.committed,
    Map<DateTime, String>? pauseWhy,
    Set<DateTime>? easyWeeks,
    List<BodyLog>? bodyLogs,
  }) : consent = consent ?? {},
       why = why ?? {},
       pauseWhy = pauseWhy ?? {},
       easyWeeks = easyWeeks ?? {},
       health = health ?? {},
       visits = visits ?? [],
       goals = goals ?? {},
       pausedWeeks = pausedWeeks ?? {},
       intents = intents ?? {},
       bodyLogs = bodyLogs ?? [];

  String get first => name.split(' ').first;
  String get initials => name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join().toUpperCase();
  DateTime? get lastVisit => visits.isEmpty ? null : visits.reduce((a, b) => a.isAfter(b) ? a : b);

  Map<String, dynamic> toJson() => {
    'id': id,
    'gym': gymId,
    'name': name,
    'phone': phone,
    'plan': plan,
    'fee': fee,
    'due': _d(due),
    'tr': isTrainer,
    'ow': isOwner,
    'ok': approved,
    'tid': trainerId,
    'note': note,
    if (program.isNotEmpty) 'prg': program,
    'age': age,
    'cm': heightCm,
    'kg': weightKg,
    'sex': gender,
    'aim': aim,
    'lv': level,
    'hc': health.toList(),
    'ph': photo,
    if (initialsOnly) 'ini': true,
    'jn': joined == null ? null : _d(joined!),
    'cs': consent.toList(),
    'fz': frozenUntil == null ? null : _d(frozenUntil!),
    'why': why.toList(),
    'cmt': committed == null ? null : _d(committed!),
    'pw': pauseWhy.map((k, v) => MapEntry(_d(k), v)),
    'ew': easyWeeks.map(_d).toList(),
    if (dueDay != null) 'dd': dueDay,
    if (instantBanUntil != null) 'ibu': _d(instantBanUntil!),
    if (endsOn != null) 'end': _d(endsOn!),
    if (leftOn != null) 'left': _d(leftOn!),
    if (workDays.isNotEmpty) 'wd': (workDays.toList()..sort()),
    if (bodyLogs.isNotEmpty) 'bl': [for (final b in bodyLogs) b.toJson()],
    'v': visits.map(_d).toList(),
    'g': goals.map((k, v) => MapEntry(_d(k), v)),
    'p': pausedWeeks.map(_d).toList(),
    'i': intents.map((k, v) => MapEntry(_d(k), [v.$1.name, v.$2])),
  };
  factory Person.fromJson(Map<String, dynamic> j) => _withIni(
    j,
    Person(
        id: j['id'],
        gymId: j['gym'],
        name: j['name'],
        phone: j['phone'],
        plan: j['plan'],
        fee: j['fee'],
        due: _p(j['due']),
        isTrainer: j['tr'],
        isOwner: j['ow'] ?? false,
        approved: j['ok'],
        trainerId: j['tid'],
        note: j['note'],
        program: [for (final x in (j['prg'] ?? const []) as List) x as String],
        age: j['age'] as int?,
        heightCm: j['cm'] as int?,
        weightKg: j['kg'] as int?,
        gender: j['sex'] as String? ?? '',
        aim: j['aim'] as String? ?? '',
        level: j['lv'] as String? ?? 'Beginner',
        health: Set<String>.from(j['hc'] ?? const []),
        photo: j['ph'] as String?,
        joined: j['jn'] == null ? null : _p(j['jn']),
        consent: Set<String>.from(j['cs'] ?? const []),
        frozenUntil: j['fz'] == null ? null : _p(j['fz']),
        why: Set<String>.from(j['why'] ?? const []),
        committed: j['cmt'] == null ? null : _p(j['cmt']),
        pauseWhy: {for (final e in ((j['pw'] ?? {}) as Map).entries) _p(e.key as String): e.value as String},
        easyWeeks: {for (final d in (j['ew'] ?? const []) as List) _p(d as String)},
        visits: [for (final v in j['v']) _p(v)],
        goals: {for (final e in (j['g'] as Map).entries) _p(e.key): e.value as int},
        pausedWeeks: {for (final v in j['p']) _p(v)},
        intents: {for (final e in (j['i'] as Map).entries) _p(e.key): (Going.values.byName(e.value[0]), e.value[1] as String)},
        bodyLogs: [for (final b in (j['bl'] ?? const []) as List) BodyLog.fromJson(Map<String, dynamic>.from(b))],
      )
      ..dueDay = j['dd'] as int?
      ..instantBanUntil = j['ibu'] == null ? null : _p(j['ibu'])
      ..endsOn = j['end'] == null ? null : _p(j['end'])
      ..leftOn = j['left'] == null ? null : _p(j['left'])
      ..workDays = {for (final d in (j['wd'] ?? const []) as List) d as int},
  );
}

class BodyLog {
  final DateTime at;
  final int heightCm, weightKg;
  const BodyLog(this.at, this.heightCm, this.weightKg);

  double get bmi {
    if (heightCm < 100) return 0;
    final m = heightCm / 100;
    return (weightKg / (m * m) * 10).round() / 10;
  }

  Map<String, dynamic> toJson() => {'a': _d(at), 'h': heightCm, 'w': weightKg};
  factory BodyLog.fromJson(Map<String, dynamic> j) => BodyLog(_p(j['a']), j['h'] as int, j['w'] as int);
}

String _d(DateTime d) => d.toIso8601String();
DateTime _p(dynamic s) => DateTime.parse(s as String);

class Message {
  final String from;
  String text;

  /// Deleted for everyone by the sender; shown as a "deleted" note.
  bool deleted;
  final DateTime at;

  /// A shared milestone, as 'badge id:tier'. Empty for a normal message.
  final String badge;

  /// Crewmates who cheered a milestone.
  final Set<String> cheers;

  /// Pinned and saved: kept for up to a year whatever the chat's timer.
  bool pinned;
  Message(this.from, this.text, this.at, {this.badge = '', Set<String>? cheers, this.pinned = false, this.deleted = false}) : cheers = cheers ?? {};
  Map<String, dynamic> toJson() => {
    'f': from,
    't': text,
    'a': _d(at),
    if (badge.isNotEmpty) 'b': badge,
    if (cheers.isNotEmpty) 'ch': cheers.toList(),
    if (pinned) 'pn': true,
    if (deleted) 'del': true,
  };
  factory Message.fromJson(Map<String, dynamic> j) =>
      Message(j['f'], j['t'], _p(j['a']), badge: j['b'] as String? ?? '', cheers: Set<String>.from(j['ch'] ?? const []), pinned: j['pn'] == true, deleted: j['del'] == true);
}

class Crew {
  final String id, gymId;
  String name;

  /// Who made the circle; only they can rename it or change its picture.
  final String by;

  /// The circle's picture, or null for its first letter.
  String? photo;
  final List<String> members;

  /// Members who have been sent a circle join request and must accept first.
  final List<String> invited;

  /// When each pending invite was sent (used to expire stale invites).
  final Map<String, DateTime> inviteAt;

  /// When each member last read this chat, for read receipts.
  final Map<String, DateTime> read;

  /// When true (the default, like WhatsApp), new additions receive a join
  /// request and only join once they approve. Can be turned off per circle.
  bool requireApproval;
  final List<Message> chat;

  /// Days a message is kept before it disappears from every phone.
  /// Zero keeps them. Trainer and client chats start at a year.
  int keepDays;
  Crew(
    this.id,
    this.gymId,
    this.name,
    this.members,
    this.chat, {
    this.keepDays = 30,
    List<String>? invited,
    Map<String, DateTime>? inviteAt,
    Map<String, DateTime>? read,
    this.requireApproval = true,
    String? by,
    this.photo,
  }) : invited = invited ?? [],
       inviteAt = inviteAt ?? {},
       read = read ?? {},
       by = by ?? (members.isEmpty ? '' : members.first);

  /// A private chat between a trainer and one client.
  bool get direct => id.startsWith('dm:');
  Map<String, dynamic> toJson() => {
    'id': id,
    'g': gymId,
    'n': name,
    'm': members,
    'inv': invited,
    if (inviteAt.isNotEmpty) 'invAt': {for (final e in inviteAt.entries) e.key: e.value.toIso8601String()},
    'req': requireApproval,
    if (read.isNotEmpty) 'rd': {for (final e in read.entries) e.key: e.value.toIso8601String()},
    'c': [for (final m in chat) m.toJson()],
    'k': keepDays,
    'by': by,
    if (photo != null) 'ph': photo,
  };
  factory Crew.fromJson(Map<String, dynamic> j) => Crew(
    j['id'],
    j['g'],
    j['n'],
    List<String>.from(j['m']),
    [for (final m in j['c']) Message.fromJson(m)],
    keepDays: j['k'] as int? ?? 30,
    invited: List<String>.from(j['inv'] ?? const []),
    inviteAt: {
      for (final e in Map<String, dynamic>.from(j['invAt'] ?? const {}).entries)
        if (e.value is String) e.key: DateTime.parse(e.value as String),
    },
    read: {
      for (final e in Map<String, dynamic>.from(j['rd'] ?? const {}).entries)
        if (e.value is String) e.key: DateTime.parse(e.value as String),
    },
    requireApproval: j['req'] as bool? ?? true,
    by: j['by'] as String?,
    photo: j['ph'] as String?,
  );
}

class Announcement {
  final String id, gymId, title, body, audience;
  final DateTime at;
  bool pinned;
  final Set<String> readBy;

  /// People who swiped it away. Archived also counts as read.
  final Set<String> archivedBy;

  /// A photo on this phone attached to the post, if any.
  final String? image;

  /// For audiences that change over time, like 'Fee overdue': the people it
  /// was sent to, fixed at the moment of sending.
  final Set<String>? to;
  Announcement(
    this.id,
    this.gymId,
    this.title,
    this.body,
    this.audience,
    this.at, {
    this.pinned = false,
    Set<String>? readBy,
    Set<String>? archivedBy,
    this.image,
    this.to,
  }) : readBy = readBy ?? {},
       archivedBy = archivedBy ?? {};
  Map<String, dynamic> toJson() => {
    'id': id,
    'g': gymId,
    't': title,
    'b': body,
    'u': audience,
    'a': _d(at),
    'p': pinned,
    'r': readBy.toList(),
    'x': archivedBy.toList(),
    'img': image,
    'to': to?.toList(),
  };
  factory Announcement.fromJson(Map<String, dynamic> j) => Announcement(
    j['id'],
    j['g'],
    j['t'],
    j['b'],
    j['u'],
    _p(j['a']),
    pinned: j['p'],
    readBy: Set<String>.from(j['r']),
    archivedBy: Set<String>.from(j['x'] ?? const []),
    image: j['img'] as String?,
    to: j['to'] == null ? null : Set<String>.from(j['to']),
  );
}

/// A gym photo that disappears 48 hours after it is posted.
class Instant {
  final String id, gymId, personId, caption;
  final DateTime at;

  /// Photo file on this phone. Null for the sample ones, which are drawn.
  String? path;
  final int art;

  /// Kept after deletion so deleting does not reset the three-a-day limit.
  bool removed;
  final Set<String> seenBy, likedBy;
  Instant(
    this.id,
    this.gymId,
    this.personId,
    this.at, {
    this.path,
    this.art = 0,
    this.caption = '',
    this.removed = false,
    Set<String>? seenBy,
    Set<String>? likedBy,
  }) : seenBy = seenBy ?? {},
       likedBy = likedBy ?? {};
  Map<String, dynamic> toJson() => {
    'id': id,
    'g': gymId,
    'p': personId,
    'a': _d(at),
    'f': path,
    'r': art,
    'c': caption,
    'x': removed,
    's': seenBy.toList(),
    'l': likedBy.toList(),
  };
  factory Instant.fromJson(Map<String, dynamic> j) => Instant(
    j['id'],
    j['g'],
    j['p'],
    _p(j['a']),
    path: j['f'],
    art: j['r'],
    caption: j['c'],
    removed: j['x'],
    seenBy: Set<String>.from(j['s']),
    likedBy: Set<String>.from(j['l'] ?? const []),
  );
}

class Payment {
  final String id, gymId, personId, method;
  final int amount;
  final DateTime at;

  /// UPI reference (UTR), plan, and the period this payment covers.
  final String ref, plan;
  final DateTime? from, until;

  /// Screenshot of the payment, when one was given instead of or with [ref].
  final String? shot;
  const Payment(this.id, this.gymId, this.personId, this.amount, this.method, this.at, {this.ref = '', this.plan = '', this.from, this.until, this.shot});
  Map<String, dynamic> toJson() => {
    'id': id,
    'g': gymId,
    'p': personId,
    'n': amount,
    'm': method,
    'a': _d(at),
    'ref': ref,
    'pl': plan,
    'fr': from == null ? null : _d(from!),
    'un': until == null ? null : _d(until!),
    if (shot != null) 'sh': shot,
  };
  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
    j['id'],
    j['g'],
    j['p'],
    j['n'],
    j['m'],
    _p(j['a']),
    ref: j['ref'] as String? ?? '',
    plan: j['pl'] as String? ?? '',
    from: j['fr'] == null ? null : _p(j['fr']),
    until: j['un'] == null ? null : _p(j['un']),
    shot: j['sh'] as String?,
  );
}

enum ClaimState { waiting, confirmed, rejected }

/// A member says they paid by UPI. Nothing changes until the gym confirms it
/// in their bank app; then it becomes a [Payment].
class Claim {
  final String id, gymId, personId, ref;
  final int amount;
  final DateTime at;

  /// The plan the member paid for, fixed when they sent the claim, so the
  /// gym confirms exactly what was paid.
  final String plan;
  ClaimState state;
  Claim(this.id, this.gymId, this.personId, this.amount, this.ref, this.at, {this.plan = '', this.state = ClaimState.waiting});
  Map<String, dynamic> toJson() => {'id': id, 'g': gymId, 'p': personId, 'n': amount, 'ref': ref, 'a': _d(at), 'pl': plan, 's': state.name};
  factory Claim.fromJson(Map<String, dynamic> j) =>
      Claim(j['id'], j['g'], j['p'], j['n'], j['ref'], _p(j['a']), plan: j['pl'] as String? ?? '', state: ClaimState.values.byName(j['s']));
}

/// invited -> joined (the friend signed up with that number) -> approved or
/// declined by the owner. Nothing is discounted until the owner approves.
enum ReferState { invited, joined, approved, declined }

/// A member invited a friend to their gym.
class Referral {
  final String id, gymId, from, name, phone;

  /// The friend's discount on one month, fixed when the invite was sent.
  final int pct;
  final DateTime at;
  String? joinedId;
  ReferState state;

  /// Each side's reward is spent on their next payment.
  bool friendUsed, referrerUsed;
  Referral(
    this.id,
    this.gymId,
    this.from,
    this.name,
    this.phone,
    this.pct,
    this.at, {
    this.joinedId,
    this.state = ReferState.invited,
    this.friendUsed = false,
    this.referrerUsed = false,
  });
  Map<String, dynamic> toJson() => {
    'id': id,
    'g': gymId,
    'f': from,
    'n': name,
    'p': phone,
    'pc': pct,
    'a': _d(at),
    'j': joinedId,
    's': state.name,
    'fu': friendUsed,
    'ru': referrerUsed,
  };
  factory Referral.fromJson(Map<String, dynamic> j) => Referral(
    j['id'],
    j['g'],
    j['f'],
    j['n'],
    j['p'],
    j['pc'],
    _p(j['a']),
    joinedId: j['j'] as String?,
    state: ReferState.values.byName(j['s']),
    friendUsed: j['fu'] as bool? ?? false,
    referrerUsed: j['ru'] as bool? ?? false,
  );
}

/// Someone flagged a photo or a message for the owner to look at.
class Report {
  final String id, gymId, by, kind, target, about, text;
  final DateTime at;
  bool closed;
  Report(this.id, this.gymId, this.by, this.kind, this.target, this.about, this.text, this.at, {this.closed = false});
  Map<String, dynamic> toJson() => {'id': id, 'g': gymId, 'b': by, 'k': kind, 't': target, 'o': about, 'x': text, 'a': _d(at), 'c': closed};
  factory Report.fromJson(Map<String, dynamic> j) =>
      Report(j['id'], j['g'], j['b'], j['k'], j['t'], j['o'], j['x'], _p(j['a']), closed: j['c'] as bool? ?? false);
}

class Order {
  final String id, buyer;
  final Map<String, int> items;
  final int total;
  final DateTime at;
  bool returnAsked;
  Order(this.id, this.buyer, this.items, this.total, this.at, {this.returnAsked = false});
  Map<String, dynamic> toJson() => {'id': id, 'b': buyer, 'i': items, 't': total, 'a': _d(at), 'r': returnAsked};
  factory Order.fromJson(Map<String, dynamic> j) => Order(j['id'], j['b'], Map<String, int>.from(j['i']), j['t'], _p(j['a']), returnAsked: j['r']);
}

/// One logged set. Saved the moment it is tapped.
class SetLog {
  final String person, exercise, muscle;
  final int reps;
  final DateTime at;
  const SetLog(this.person, this.exercise, this.muscle, this.reps, this.at);
  Map<String, dynamic> toJson() => {'p': person, 'e': exercise, 'm': muscle, 'r': reps, 'a': _d(at)};
  factory SetLog.fromJson(Map<String, dynamic> j) => SetLog(j['p'], j['e'], j['m'], j['r'], _p(j['a']));
}

class Exercise {
  final String name, muscle, cue;
  final int sets, reps, rest;
  const Exercise(this.name, this.muscle, this.sets, this.reps, this.rest, this.cue);
}

class Workout {
  final String id, title, level, blurb;
  final int minutes, art;
  final List<Exercise> exercises;

  /// Aims it serves (Lean, Bulk, Fit), conditions it is meant for, and
  /// conditions it should not be given to. Empty means no restriction.
  final Set<String> aims, helps, avoid;
  const Workout(
    this.id,
    this.title,
    this.level,
    this.minutes,
    this.art,
    this.blurb,
    this.exercises, {
    this.aims = const {},
    this.helps = const {},
    this.avoid = const {},
  });
}

class Program {
  final String title, level, blurb;
  final int weeks, perWeek, art;
  final List<String> workoutIds;
  const Program(this.title, this.level, this.weeks, this.perWeek, this.art, this.blurb, this.workoutIds);
}

class Technique {
  final String title, level, muscle;
  final List<String> steps;
  final String mistake;
  const Technique(this.title, this.level, this.muscle, this.steps, this.mistake);
}

class Product {
  final String id, name, brand, category, why, suits, avoid;
  final int price;
  const Product(this.id, this.name, this.brand, this.category, this.price, this.why, this.suits, this.avoid);
}

Person _withIni(Map<String, dynamic> j, Person p) => p..initialsOnly = j['ini'] == true;
