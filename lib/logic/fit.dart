import '../data/catalog.dart';
import '../models/models.dart';

/// Which workout levels a person at [level] may be given.
/// Beginners start with beginner work; intermediates also keep the beginner
/// sessions; advanced lifters do intermediate and advanced.
List<String> levelsOpenTo(String level) => switch (level) {
  'Advanced' => const ['Intermediate', 'Advanced'],
  'Intermediate' => const ['Beginner', 'Intermediate'],
  _ => const ['Beginner'],
};

/// The level after [level], or null at the top.
String? nextLevel(String level) {
  final i = levels.indexOf(level);
  return i < 0 || i == levels.length - 1 ? null : levels[i + 1];
}

/// Workouts that fit this person: their level, their aim, and nothing that
/// their health conditions rule out. Ones meant for their conditions first.
List<Workout> suitedTo(Person p, [List<Workout> all = workouts]) {
  final open = levelsOpenTo(p.level);
  final fit = all
      .where((w) => open.contains(w.level) && (p.aim.isEmpty || w.aims.isEmpty || w.aims.contains(p.aim)) && w.avoid.intersection(p.health).isEmpty)
      .toList();
  int score(Workout w) => w.helps.intersection(p.health).length;
  fit.sort((a, b) => score(b).compareTo(score(a)));
  return fit;
}

/// Body mass index to one decimal, or null without height and weight.
double? bmiOf(Person p) {
  final h = p.heightCm, w = p.weightKg;
  if (h == null || w == null || h < 100) return null;
  final m = h / 100;
  return (w / (m * m) * 10).round() / 10;
}

/// Short readable BMI category.
String bmiCategory(double bmi) => bmi < 18.5
    ? 'Under'
    : bmi < 25
    ? 'Healthy'
    : bmi < 30
    ? 'Over'
    : 'High';

/// Chronological BMI log entries recorded when a member updates height or weight.
List<BodyLog> bmiHistoryOf(Person p) {
  final list = [...p.bodyLogs]..sort((a, b) => a.at.compareTo(b.at));
  return list;
}
