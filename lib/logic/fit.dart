import '../data/level_workouts.dart';
import 'levels.dart';
import '../models/models.dart';

/// Workouts that fit this person at their league [level]: their aim, and
/// nothing their health conditions rule out. Ones meant for their conditions first.
List<Workout> suitedTo(Person p, Level level) {
  final fit = levelWorkouts(level, p.aim).where((w) => w.avoid.intersection(p.health).isEmpty).toList();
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
