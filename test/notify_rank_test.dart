import 'support/seed.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/logic/notify_rank.dart';
import 'package:gymgen/models/models.dart';
import 'package:gymgen/state/app_state.dart';

void main() {
  test('topics come from alert keys and reminder ids', () {
    expect(topicOf('m:c1:1:p2'), Topic.chat);
    expect(topicOf('fee.renew'), Topic.fee);
    expect(topicOf('gd.small'), Topic.habit);
    expect(topicOf('bd:p1:0'), Topic.buddy);
    expect(topicOf('rq:p9'), Topic.desk);
    expect(topicOf('b:visits:2'), Topic.milestone);
  });

  test('opened topics get loud, ignored ones go quiet, essentials never quiet', () {
    final st = {Topic.buddy: TopicStats(shown: 10, opened: 6), Topic.like: TopicStats(shown: 12, opened: 0), Topic.fee: TopicStats(shown: 12, opened: 0)};
    expect(loudness(Topic.buddy, st), Loudness.loud);
    expect(loudness(Topic.like, st), Loudness.quiet);
    expect(loudness(Topic.fee, st), Loudness.normal);
    expect(loudness(Topic.news, st), Loudness.normal);
  });

  test('ignored habit reminders drop by one a week', () {
    expect(habitCap({Topic.habit: TopicStats(shown: 10)}, 3), 2);
    expect(habitCap({Topic.habit: TopicStats(shown: 10, opened: 5)}, 3), 3);
  });

  test('a tap is counted for its topic and saved', () {
    final s = AppState(demo: true, fixture: demoFixture)..enter(Role.member);
    s.openNotification('checkin|gd.small|gd.small');
    s.openNotification('tab:Home||bd:p1:0');
    expect(s.topicStats[Topic.habit]!.opened, 1);
    expect(s.topicStats[Topic.buddy]!.opened, 1);
  });

  test('owner sees join requests as desk alerts', () {
    final s = AppState(demo: true, fixture: demoFixture)..enter(Role.owner);
    final keys = s.dueAlerts().map((a) => a.key);
    expect(keys.where((k) => k.startsWith('rq:')).length, s.requests.length);
  });
}
