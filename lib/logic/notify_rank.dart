/// Which kinds of updates matter to this person, learned from what they tap.
///
/// Every phone notification belongs to a [Topic]. For each topic we count how
/// many were shown and how many were tapped. Topics someone keeps opening are
/// sent loud (heads-up, sound); topics they keep ignoring go quiet (no sound,
/// folded into one summary) instead of being dropped, so nothing is lost and
/// the phone stops buzzing for things they don't care about. Essential topics
/// (direct messages, fees, gym desk work) are never quietened.
library;

enum Topic { chat, like, news, habit, fee, milestone, buddy, desk }

/// How loudly a notification is shown.
enum Loudness { loud, normal, quiet }

class TopicStats {
  int shown, opened;
  TopicStats({this.shown = 0, this.opened = 0});

  /// Smoothed tap rate: starts near 0.3 so new topics are neither loud nor quiet.
  double get rate => (opened + 1.2) / (shown + 4);
  Map<String, int> toJson() => {'s': shown, 'o': opened};
  factory TopicStats.fromJson(Map j) => TopicStats(shown: (j['s'] ?? 0) as int, opened: (j['o'] ?? 0) as int);
}

const essentialTopics = {Topic.fee, Topic.desk};

/// Enough history to judge a topic.
const judgeAfter = 8;

Loudness loudness(Topic t, Map<Topic, TopicStats> stats, {bool direct = false}) {
  final s = stats[t];
  if (essentialTopics.contains(t) || direct) return (s != null && s.shown >= judgeAfter && s.rate < 0.1) ? Loudness.normal : Loudness.loud;
  if (s == null || s.shown < judgeAfter) return Loudness.normal;
  if (s.rate >= 0.35) return Loudness.loud;
  if (s.rate < 0.1) return Loudness.quiet;
  return Loudness.normal;
}

/// Habit reminders a week: fewer for people who never act on them.
int habitCap(Map<Topic, TopicStats> stats, int base) {
  final s = stats[Topic.habit];
  if (s == null || s.shown < judgeAfter) return base;
  return s.rate < 0.1 ? base - 1 : base;
}

/// The topic of an alert key or reminder id.
Topic topicOf(String key) {
  final head = key.split(RegExp('[:.]')).first;
  return switch (head) {
    'm' => Topic.chat,
    'lk' => Topic.like,
    'n' || 'rf' || 'ap' || 'more' => Topic.news,
    'fee' || 'od' => Topic.fee,
    'b' || 'lv' => Topic.milestone,
    'bd' => Topic.buddy,
    'rq' || 'cl' || 'ds' || 'tc' || 'ra' => Topic.desk,
    _ => Topic.habit,
  };
}
