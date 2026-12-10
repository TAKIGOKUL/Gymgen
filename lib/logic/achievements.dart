import 'streak.dart';

/// Profile badges in the style of GitHub achievements: one badge per kind,
/// with a tier that grows (x2, x3, x4) as you keep going.
class Achievement {
  final String id, title, what;
  final List<int> tiers;
  final int value;
  const Achievement(this.id, this.title, this.what, this.tiers, this.value);

  /// 0 when not earned yet, otherwise 1 to tiers.length.
  int get tier => tiers.where((t) => value >= t).length;
  bool get earned => tier > 0;
  int? get next => tier < tiers.length ? tiers[tier] : null;
}

List<Achievement> achievementsFor({required List<DateTime> visits, required StreakState st, required int bounces, required int friends}) {
  final early = {for (final v in visits.where((v) => v.hour < 8)) dayOf(v)}.length;
  return [
    Achievement('visits', 'Turned up', 'Visits to the gym', const [1, 10, 50, 100], {for (final v in visits) dayOf(v)}.length),
    Achievement('streak', 'Iron Society', 'Weeks in a row on your plan', const [4, 12, 26, 52], st.best),
    Achievement('perfect', 'Perfect week', 'Weeks you hit your goal', const [1, 5, 10, 25], st.perfectWeeks),
    Achievement('bounce', 'Bounce back', 'Came back within 4 days of a missed plan', const [1, 3, 10], bounces),
    Achievement('early', 'Early bird', 'Visits before 8 AM', const [1, 10, 25], early),
    Achievement('friends', 'Gym friends', 'Friends at your gym', const [1, 3, 5], friends),
  ];
}
