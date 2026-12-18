import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/onboarding_fields.dart';
import '../models/models.dart';
import 'app_state.dart';

/// Answers to the owner walkthrough, kept apart from the screens that collect them.
class GymDraft extends ChangeNotifier {
  final Map<String, String> text = {};
  final Map<String, List<String>> picks = {
    F.openDays: [...weekdays],
  };
  final List<(String, int, String)> plans = [];

  /// How many months each plan covers, by plan name; the typed plan uses [pendingMonths].
  final Map<String, int> planMonths = {};
  int pendingMonths = 1;

  /// Sets how long the plan being typed covers.
  void setPendingMonths(int m) => _set(() => pendingMonths = m);

  /// A plan currently typed in the plan editor but not yet saved via Save plan.
  (String, int, String) pending = ('', 0, '');
  int _planSync = 0;
  int get planSync => _planSync;

  bool splitShift = false;
  bool weekendDiff = false;
  bool chargeJoinFee = false;

  String tier = gymgenTiers.first.name;

  bool get hasUnsavedPlan {
    final (n, f, p) = pending;
    return n.trim().isNotEmpty || f > 0 || p.trim().isNotEmpty;
  }

  void clearPendingPlan() => _set(() {
    pending = ('', 0, '');
    _planSync++;
  });

  void setSplitShift(bool v) => _set(() {
    splitShift = v;
    if (!v) {
      text.remove(F.opens2);
      text.remove(F.closes2);
    }
  });

  void setWeekendDiff(bool v) => _set(() {
    weekendDiff = v;
    if (!v) {
      text.remove(F.weekendOpens);
      text.remove(F.weekendCloses);
    }
  });

  void setChargeJoinFee(bool v) => _set(() {
    chargeJoinFee = v;
    if (!v) text[F.entryFee] = '0';
  });

  void applyBundle(GymBundle b) => _set(() {
    final m = {...picked(F.machines), ...b.machines};
    final f = {...picked(F.facilities), ...b.facilities};
    picks[F.machines] = m.toList();
    picks[F.facilities] = f.toList();
  });

  static int? minutesOf(String raw) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)?$', caseSensitive: false).firstMatch(raw.trim());
    if (m == null) return null;
    var h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    final ap = m.group(3)?.toUpperCase();
    if (ap == 'PM' && h < 12) h += 12;
    if (ap == 'AM' && h == 12) h = 0;
    if (h < 0 || h > 23 || min < 0 || min > 59) return null;
    return h * 60 + min;
  }

  bool isOvernightFor(String openId, String closeId) {
    final o = minutesOf(this[openId]), c = minutesOf(this[closeId]);
    return o != null && c != null && c < o;
  }

  bool get isOvernight => isOvernightFor(F.opens, F.closes);
  bool get isOvernight2 => isOvernightFor(F.opens2, F.closes2);
  bool get isWeekendOvernight => isOvernightFor(F.weekendOpens, F.weekendCloses);

  String operator [](String id) => text[id] ?? '';
  List<String> picked(String id) => picks[id] ?? const [];

  void setText(String id, String v) => _set(() => text[id] = v);

  void setPicks(String id, Iterable<String> values) => _set(() => picks[id] = values.toList());

  void toggle(String id, String option) => _set(() {
    final list = [...picked(id)];
    if (singlePick.contains(id)) {
      picks[id] = [option];
    } else {
      list.contains(option) ? list.remove(option) : list.add(option);
      picks[id] = list;
    }
  });

  void addPlan(String name, int fee, [String perks = '']) => _set(() {
    final n = name.trim();
    if (n.isEmpty || fee <= 0) return;
    final existing = plans.indexWhere((p) => p.$1.toLowerCase() == n.toLowerCase());
    if (existing >= 0) {
      plans[existing] = (n, fee, perks.trim());
    } else {
      plans.add((n, fee, perks.trim()));
    }
    planMonths[n] = pendingMonths;
    pending = ('', 0, '');
    pendingMonths = 1;
    _planSync++;
  });

  void setPending(String name, int fee, String perks) => _set(() => pending = (name, fee, perks));

  /// Moves any complete typed plan into [plans] so it is visible and never lost across steps.
  bool commitPendingPlan() {
    final (n, f, p) = pending;
    final cleanName = n.trim();
    if (cleanName.isEmpty || f <= 0) return false;
    addPlan(cleanName, f, p);
    return true;
  }

  /// Loads an added plan back into the editor so the owner can change its price or features.
  void editPlan(int i) => _set(() {
    commitPendingPlan();
    final item = plans.removeAt(i);
    pending = item;
    pendingMonths = planMonths[item.$1] ?? 1;
    _planSync++;
  });

  /// Added plans plus a fully typed pending one (legacy helper kept for programmatic callers).
  List<(String, int, String)> get allPlans => plans;

  void removePlan(int i) => _set(() => planMonths.remove(plans.removeAt(i).$1));
  void setTier(String t) => _set(() => tier = t);

  void _set(VoidCallback f) {
    f();
    notifyListeners();
  }

  static final _upiRe = RegExp(r'^[a-zA-Z0-9._-]{2,}@[a-zA-Z0-9]{2,}$');

  /// Null when [f] is fine, otherwise what to fix.
  String? error(FieldSpec f) {
    final v = this[f.id].trim();
    switch (f.kind) {
      case FieldKind.days:
        return f.required && picked(f.id).isEmpty ? 'Pick at least one open day' : null;
      case FieldKind.multi:
        return f.required && picked(f.id).isEmpty ? 'Pick one' : null;
      case FieldKind.plans:
        return f.required && plans.isEmpty ? 'Save at least one plan before continuing' : null;
      case FieldKind.time:
        if (v.isEmpty) return f.required ? 'Required' : null;
        if (f.id == F.closes && minutesOf(this[F.opens]) != null && minutesOf(v) == minutesOf(this[F.opens])) {
          return 'Closing time must differ from opening time';
        }
        if (f.id == F.closes2 && minutesOf(this[F.opens2]) != null && minutesOf(v) == minutesOf(this[F.opens2])) {
          return 'Second slot closing must differ from opening';
        }
        if (f.id == F.weekendCloses && minutesOf(this[F.weekendOpens]) != null && minutesOf(v) == minutesOf(this[F.weekendOpens])) {
          return 'Weekend closing must differ from opening';
        }
        return null;
      default:
        if (v.isEmpty) return f.required ? 'Required' : null;
    }
    if (f.id == F.upi) return _upiRe.hasMatch(v) ? null : 'Enter a valid UPI ID (e.g. name@bank)';
    if (f.id == F.pin) return RegExp(r'^[1-9][0-9]{5}$').hasMatch(v) ? null : 'Enter a 6-digit PIN code';
    return switch (f.kind) {
      FieldKind.phone => AppState.validPhone(v) ? null : 'Enter a 10-digit mobile number',
      FieldKind.email => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v) ? null : 'Enter a valid email',
      FieldKind.url => (Uri.tryParse(v)?.hasAuthority ?? false) ? null : 'Enter a full link starting with https://',
      FieldKind.money => (int.tryParse(v) ?? -1) >= 0 ? null : 'Enter a valid amount (>= 0)',
      _ => null,
    };
  }

  bool stepValid(StepSpec s) {
    if (!s.fields.every((f) => error(f) == null)) return false;
    if (s.title == 'Timings' || s.title == 'Schedule & profile') {
      if (splitShift) {
        if (this[F.opens2].isEmpty || this[F.closes2].isEmpty || minutesOf(this[F.opens2]) == minutesOf(this[F.closes2])) return false;
      }
      if (weekendDiff) {
        if (this[F.weekendOpens].isEmpty || this[F.weekendCloses].isEmpty || minutesOf(this[F.weekendOpens]) == minutesOf(this[F.weekendCloses])) return false;
      }
    }
    return true;
  }

  GymProfile toProfile(DateTime paidAt) => GymProfile(
    text: Map.of(text),
    picks: {
      for (final e in picks.entries) e.key: [...e.value],
    },
    gymgenPlan: tier,
    paidAt: paidAt,
  );
  Map<String, int> get planMap => {for (final (n, f, _) in allPlans) n: f};
  Map<String, String> get perkMap => {
    for (final (n, _, p) in allPlans)
      if (p.trim().isNotEmpty) n: p,
  };

  String toJson() => jsonEncode({
    't': text,
    'k': picks,
    'p': [for (final (n, f, pr) in plans) [n, f, pr]],
    'pm': planMonths,
    'tier': tier,
    'split': splitShift,
    'wknd': weekendDiff,
    'joinFee': chargeJoinFee,
  });

  void loadJson(String raw) {
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final t = (m['t'] as Map?)?.map((k, v) => MapEntry('$k', '$v'));
      final k = (m['k'] as Map?)?.map((key, val) => MapEntry('$key', [for (final x in (val as List? ?? const [])) '$x']));
      final p = [
        for (final item in (m['p'] as List? ?? const []))
          if (item is List && item.length >= 3) ('${item[0]}', (item[1] as num).toInt(), '${item[2]}'),
      ];
      if (t != null) text..clear()..addAll(t);
      if (k != null) picks..clear()..addAll(k);
      plans..clear()..addAll(p);
      planMonths..clear()..addAll({for (final e in ((m['pm'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()});
      if (m['tier'] is String) tier = m['tier'] as String;
      splitShift = m['split'] == true;
      weekendDiff = m['wknd'] == true;
      chargeJoinFee = m['joinFee'] == true;
      _planSync++;
      notifyListeners();
    } on Object {
      // Ignore malformed draft payload.
    }
  }
}
