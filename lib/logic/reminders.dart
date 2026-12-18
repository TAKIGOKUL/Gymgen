/// Habit reminders: what to say, when, and which wording to use for whom.
///
/// The weekly streak runs on a cycle, and each point of it has its own nudge:
///   Monday        weekStart   a fresh week, here is your goal
///   a gym day     gymDay      today is one of your days (scheduled ahead)
///   after a miss  missedDay   hope, not blame: never miss twice
///   short of goal oneLeft     "one more keeps your streak", while days remain
///   last day      lastChance  one visit, or a freeze, keeps it
///   mid-workout   finish      a few exercises left, finish strong
///
/// Every message is hopeful. None says "failed", "lost" or "broken".
///
/// Choosing the wording: each kind has several templates. The one sent is
/// picked per person by a small "recovering bandit", as in Duolingo's
/// published work: templates that got this person to the gym score higher,
/// and a template not used for a while gets a freshness bonus, so the same
/// line is not repeated until it stops working. A little exploration keeps
/// trying the others.
library;

import 'dart:math';

enum Nudge { weekStart, gymDay, missedDay, oneLeft, lastChance, finish, firstVisit }

class NudgeTemplate {
  final String id;
  final Nudge kind;
  final String title, body;

  /// Facts the wording needs: 'why', 'streak', 'crew', 'freeze'.
  final Set<String> needs;
  const NudgeTemplate(this.id, this.kind, this.title, this.body, {this.needs = const {}});
}

/// What the wording can say about this person right now.
class NudgeFacts {
  final String name, why, workout, crew;
  final int goal, done, toKeep, daysLeft, weeks, visits, freezes, left, pct;
  const NudgeFacts({
    required this.name,
    this.why = '',
    this.workout = '',
    this.crew = '',
    required this.goal,
    this.done = 0,
    this.toKeep = 0,
    this.daysLeft = 0,
    this.weeks = 0,
    this.visits = 0,
    this.freezes = 0,
    this.left = 0,
    this.pct = 0,
  });
}

const nudgeTemplates = [
  NudgeTemplate('fv.hello', Nudge.firstVisit, '👋 Your first visit', 'Scan the desk code when you walk in, {name}. That starts your streak.'),
  NudgeTemplate('fv.easy', Nudge.firstVisit, '🌱 Start small today', 'Twenty minutes is plenty for a first visit.'),
  NudgeTemplate('fv.why', Nudge.firstVisit, '🎯 Day one', 'You joined to {why}. Today is a good day to start.', needs: {'why'}),
  NudgeTemplate('ws.fresh', Nudge.weekStart, '🌅 New week, fresh start', '{goal} visits this week keeps your streak growing. Which days suit you?'),
  NudgeTemplate(
    'ws.streak',
    Nudge.weekStart,
    '🔥 Week {next} of your streak starts now',
    '{goal} visits and it is {next} weeks in a row. You have done this before.',
    needs: {'streak'},
  ),
  NudgeTemplate('gd.promise', Nudge.gymDay, '💪 Today is a gym day', 'You promised {goal} days a week to {why}. Today is one of them.', needs: {'why'}),
  NudgeTemplate('gd.small', Nudge.gymDay, '👟 Just show up today, {name}', 'Even 20 minutes counts as a full visit for your streak.'),
  NudgeTemplate(
    'gd.identity',
    Nudge.gymDay,
    '🏋️ Gym day, {name}',
    'People with a {weeks}-week streak do one thing: they turn up. See you there.',
    needs: {'streak'},
  ),
  NudgeTemplate('gd.crew', Nudge.gymDay, '👯 {crew} is going today', 'Your buddies are training today. Going together makes it easier.', needs: {'crew'}),
  NudgeTemplate('md.never', Nudge.missedDay, '🔁 Yesterday slipped. Today counts the same', 'One visit today and the week is back on track. Never miss twice.'),
  NudgeTemplate('md.kept', Nudge.missedDay, '📈 Plans change. Progress stays', 'Your {visits} visits are still yours. Come in today and keep going.'),
  NudgeTemplate(
    'md.why',
    Nudge.missedDay,
    '🎯 Still on your way to {why}',
    'A missed day is part of every streak. The next session is what matters.',
    needs: {'why'},
  ),
  NudgeTemplate(
    'ol.count',
    Nudge.oneLeft,
    '🔥 {toKeep} more to keep your {weeks}-week streak',
    '{daysLeft} days left this week. You have done it {weeks} weeks running.',
    needs: {'streak'},
  ),
  NudgeTemplate('ol.progress', Nudge.oneLeft, '⚡ So close: {done} of {goal} this week', '{toKeep} more and the week is yours. A short session counts.'),
  NudgeTemplate('ol.easy', Nudge.oneLeft, '⏱️ One short session saves the week', 'Warm up, two lifts, done. {daysLeft} days to fit it in.'),
  NudgeTemplate(
    'lc.today',
    Nudge.lastChance,
    '🚨 Today keeps your {weeks}-week streak alive',
    'One visit today and the streak lives on. You are nearly there.',
    needs: {'streak'},
  ),
  NudgeTemplate(
    'lc.freeze',
    Nudge.lastChance,
    '🧊 Can\'t make it today?',
    'Your streak freeze covers it. Come if you can; if not, it is safe.',
    needs: {'streak', 'freeze'},
  ),
  NudgeTemplate('fw.left', Nudge.finish, '🏁 {left} left in {workout}', 'You are {pct}% done. Finish strong, or save the rest for next time.'),
  NudgeTemplate('fw.close', Nudge.finish, '🏁 Nearly there: {pct}% of {workout}', '{left} more and today is complete.'),
];

String fillNudge(String text, NudgeFacts f) => text
    .replaceAll('{name}', f.name)
    .replaceAll('{why}', f.why)
    .replaceAll('{workout}', f.workout)
    .replaceAll('{crew}', f.crew)
    .replaceAll('{goal}', '${f.goal}')
    .replaceAll('{done}', '${f.done}')
    .replaceAll('{toKeep}', '${f.toKeep}')
    .replaceAll('{daysLeft}', '${f.daysLeft}')
    .replaceAll('{weeks}', '${f.weeks}')
    .replaceAll('{next}', '${f.weeks + 1}')
    .replaceAll('{visits}', '${f.visits}')
    .replaceAll('{left}', f.left == 1 ? '1 exercise' : '${f.left} exercises')
    .replaceAll('{pct}', '${f.pct}');

/// Templates allowed for these facts ("sleeping" arms are left out).
bool fits(NudgeTemplate t, NudgeFacts f) => t.needs.every(
  (n) => switch (n) {
    'why' => f.why.isNotEmpty,
    'streak' => f.weeks >= 2,
    'crew' => f.crew.isNotEmpty,
    'freeze' => f.freezes > 0,
    _ => true,
  },
);

/// How one template has done for this person.
class NudgeStats {
  int sent, opened, won;
  DateTime? last;
  NudgeStats({this.sent = 0, this.opened = 0, this.won = 0, this.last});
  double get rate => (won + 1) / (sent + 2);
  Map<String, dynamic> toJson() => {'s': sent, 'o': opened, 'w': won, if (last != null) 'l': last!.toIso8601String()};
  factory NudgeStats.fromJson(Map<String, dynamic> j) =>
      NudgeStats(sent: j['s'] ?? 0, opened: j['o'] ?? 0, won: j['w'] ?? 0, last: j['l'] == null ? null : DateTime.parse(j['l']));
}

/// Picks the wording: best record plus a bonus for not being used lately,
/// with a 10% chance of trying another.
NudgeTemplate pickNudge(Nudge kind, NudgeFacts f, Map<String, NudgeStats> stats, DateTime now, Random r) {
  final options = nudgeTemplates.where((t) => t.kind == kind && fits(t, f)).toList();
  if (r.nextDouble() < 0.1) return options[r.nextInt(options.length)];
  double score(NudgeTemplate t) {
    final s = stats[t.id];
    final idle = s?.last == null ? 7 : min(7, now.difference(s!.last!).inDays);
    return (s?.rate ?? 0.5) + 0.15 * idle / 7;
  }

  return options.reduce((a, b) => score(b) > score(a) ? b : a);
}

/// When a gym-day reminder goes out: an hour before the time they said, or
/// before the hour they usually come, never before 6 AM.
DateTime remindAt(DateTime day, {String said = '', int usualHour = 18}) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})\s*([AP]M)$').firstMatch(said.trim().toUpperCase());
  var hour = usualHour, minute = 0;
  if (m != null) {
    hour = int.parse(m[1]!) % 12 + (m[3] == 'PM' ? 12 : 0);
    minute = int.parse(m[2]!);
  }
  final at = DateTime(day.year, day.month, day.day, hour, minute).subtract(const Duration(hours: 1));
  final early = DateTime(day.year, day.month, day.day, quietUntil), late = DateTime(day.year, day.month, day.day, quietFrom - 1, 30);
  return at.isBefore(early) ? early : (at.isAfter(late) ? late : at);
}

/// No reminders from 9 PM to 6 AM.
const quietFrom = 21, quietUntil = 6;
bool quietHour(DateTime t) => t.hour >= quietFrom || t.hour < quietUntil;

/// The weekdays someone usually trains: their [goal] most visited weekdays
/// over the last four weeks, leaving out days the gym is closed.
Set<int> habitDays(Iterable<DateTime> visits, DateTime now, int goal, Set<int> closed) {
  final since = now.subtract(const Duration(days: 28));
  final count = <int, int>{};
  for (final d in {for (final v in visits.where((v) => v.isAfter(since))) DateTime(v.year, v.month, v.day)}) {
    if (!closed.contains(d.weekday)) count[d.weekday] = (count[d.weekday] ?? 0) + 1;
  }
  final ranked = count.keys.toList()..sort((a, b) => count[b] == count[a] ? a - b : count[b]! - count[a]!);
  return ranked.take(goal).toSet();
}
