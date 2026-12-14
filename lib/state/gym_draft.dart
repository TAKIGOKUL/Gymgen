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

  /// A plan typed in but not yet added with the plus button; still kept on Next.
  (String, int, String) pending = ('', 0, '');
  String tier = gymgenTiers.first.name;

  String operator [](String id) => text[id] ?? '';
  List<String> picked(String id) => picks[id] ?? const [];

  void setText(String id, String v) => _set(() => text[id] = v);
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
    plans.add((name, fee, perks));
    pending = ('', 0, '');
  });
  void setPending(String name, int fee, String perks) => _set(() => pending = (name, fee, perks));

  /// Added plans plus a fully typed pending one.
  List<(String, int, String)> get allPlans {
    final (n, f, _) = pending;
    return [...plans, if (n.trim().isNotEmpty && f > 0 && !plans.any((p) => p.$1 == n.trim())) (n.trim(), f, pending.$3)];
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
      case FieldKind.multi || FieldKind.days || FieldKind.color:
        return f.required && picked(f.id).isEmpty ? 'Pick one' : null;
      case FieldKind.plans:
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
}
