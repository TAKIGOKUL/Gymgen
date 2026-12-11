/// What to say to a member who has been away, so coming back feels like
/// picking up where they left off rather than starting over.
///
/// Rules:
/// - Nothing in the first week: rest weeks and busy weeks are normal.
/// - One message a week from week one to week six, each smaller in its ask.
/// - Then silence: after six weeks reminders only annoy. The gym's own
///   people (owner, trainer) reach out instead, from their slipping lists.
library;

/// Reasons a member can give for starting. Shown while they wait for the
/// gym to accept them, quoted back in reminders.
const whys = ['Get stronger', 'Lose weight', 'Build muscle', 'Feel healthier', 'Confidence', 'Clear my head'];

/// The member's own reason, as a phrase that ends "you started to ...".
String whyPhrase(String why) => switch (why) {
  'Get stronger' => 'get stronger',
  'Lose weight' => 'lose weight',
  'Build muscle' => 'build muscle',
  'Feel healthier' => 'feel healthier',
  'Confidence' => 'feel more confident',
  'Clear my head' => 'clear your head',
  _ => why.toLowerCase(),
};

/// A short, true reason why the break did not undo the work.
String keptLine(String aim) => switch (aim) {
  'Bulk' => 'Muscle comes back faster the second time.',
  'Lean' => 'Every session still counts more than the one you skip.',
  'Fit' => 'Your heart and lungs remember the work.',
  _ => 'Nothing you built is lost.',
};

/// Weeks away after which reminders stop.
const comebackStopDays = 42;

/// The message for someone away [daysAway] days, or null when it is too
/// early or too late to say anything.
({String title, String body})? comeback({
  required int daysAway,
  required int visits,
  required int bestWeeks,
  required int badges,
  required String aim,
  required Set<String> why,
  required int goal,
}) {
  if (daysAway < 7 || daysAway >= comebackStopDays || visits == 0) return null;
  final reason = why.isEmpty ? '' : ' You started to ${whyPhrase(why.first)}.';
  final kept = [
    '$visits ${visits == 1 ? 'visit' : 'visits'}',
    if (badges > 0) '$badges ${badges == 1 ? 'badge' : 'badges'}',
    if (bestWeeks > 1) 'a best streak of $bestWeeks weeks',
  ];
  final have = kept.length == 1 ? kept.first : '${kept.take(kept.length - 1).join(', ')} and ${kept.last}';
  if (daysAway < 14) {
    return (title: '💚 Your progress is still here', body: '$have, all still yours. One easy session restarts the habit.$reason');
  }
  if (daysAway < 28) {
    return (title: '🌱 Start small. It still counts', body: '${keptLine(aim)} Come for 20 minutes: a warm-up and two lifts. Trust the process.$reason');
  }
  return (
    title: '👋 Your welcome-back week is ready',
    body: 'Plan ${goal > 2 ? 2 : goal} light ${goal > 1 ? 'sessions' : 'session'} this week, not $goal. Small steps rebuild the habit. $have still count.',
  );
}
