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

  /// A plan typed in but not yet committed; automatically saved when moving between steps.
  (String, int, String) pending = ('', 0, '');
  int _planSync = 0;
  int get planSync => _planSync;

  String tier = gymgenTiers.first.name;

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
    pending = ('', 0, '');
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
    _planSync++;
  });

  /// Added plans plus a fully typed pending one.
  List<(String, int, String)> get allPlans {
    final (n, f, p) = pending;
    final cleanName = n.trim();
    return [
      ...plans,
      if (cleanName.isNotEmpty && f > 0 && !plans.any((x) => x.$1.toLowerCase() == cleanName.toLowerCase())) (cleanName, f, p.trim()),
    ];
  }

  void removePlan(int i) => _set(() => plans.removeAt(i));
  void setTier(String t) => _set(() => tier = t);

  void _set(VoidCallback f) {
    f();
    notifyListeners();
  }

  /// Null when [f] is fine, otherwise what to fix.
  String? error(FieldSpec f) {
    final v = this[f.id].trim();
    switch (f.kind) {
      case FieldKind.days:
        return f.required && picked(f.id).isEmpty ? 'Pick at least one open day' : null;
      case FieldKind.multi:
        return f.required && picked(f.id).isEmpty ? 'Pick one' : null;
      case FieldKind.plans:
        final (pn, pf, pp) = pending;
        final cleanName = pn.trim();
        if (cleanName.isEmpty && (pf > 0 || pp.trim().isNotEmpty)) return 'Enter a plan name';
        if (cleanName.isNotEmpty && pf <= 0) return 'Enter a fee for "$cleanName"';
        if (cleanName.isNotEmpty && plans.any((x) => x.$1.toLowerCase() == cleanName.toLowerCase())) {
          return 'Plan "$cleanName" is already added';
        }
        return f.required && allPlans.isEmpty ? 'Add at least one plan' : null;
      default:
        if (v.isEmpty) return f.required ? 'Required' : null;
    }
    return switch (f.kind) {
      FieldKind.phone => AppState.validPhone(v) ? null : 'Enter a 10-digit mobile number',
      FieldKind.email => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v) ? null : 'Enter a valid email',
      FieldKind.url => (Uri.tryParse(v)?.hasAuthority ?? false) ? null : 'Enter a full link starting with https://',
      _ => null,
    };
  }

  bool stepValid(StepSpec s) => s.fields.every((f) => error(f) == null);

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
    'p': [for (final (n, f, pr) in allPlans) [n, f, pr]],
    'tier': tier,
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
      if (m['tier'] is String) tier = m['tier'] as String;
      _planSync++;
      notifyListeners();
    } on Object {
      // Ignore malformed draft payload.
    }
  }
}
