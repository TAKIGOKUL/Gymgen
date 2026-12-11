import 'dart:io';

import 'package:flutter/foundation.dart';

import '../theme/app_theme.dart' show G;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/catalog.dart';
import '../logic/comeback.dart';
import '../logic/reminders.dart';
import '../state/app_state.dart';

/// Test builds only (--dart-define=NOTIFY_ALL=true): shows every kind of
/// notification once at start. Off in normal builds.
const _testAll = bool.fromEnvironment('NOTIFY_ALL');

/// Shows [AppState.dueAlerts] as Android notifications. Everything runs on
/// the phone: there is no server, so alerts appear when the app has the news.
class Push {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false, _busy = false, _asked = false;

  /// Whose backlog was last quietly cleared. Signing in, or opening the
  /// app, must not fire every old update at once: those wait in the in-app
  /// inbox, and only what arrives afterwards is pushed.
  static String? _settled;

  static Future<void> start(AppState s) async {
    if (kIsWeb || !Platform.isAndroid || Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      await _plugin.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
        onDidReceiveNotificationResponse: (r) => _opened(s, r.payload),
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) _opened(s, launch!.notificationResponse?.payload);
      _ready = true;
    } catch (_) {
      return;
    }
    if (_testAll) await _showAll(s);
    s.addListener(() => _tick(s));
    _tick(s);
  }

  /// Android's permission box appears once, and only after the person has a
  /// reason to say yes: a new member taps "Remind me" after committing.
  static Future<void> _tick(AppState s) async {
    if (!_asked && s.askPermission) {
      _asked = true;
      try {
        await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      } catch (_) {}
    }
    _flush(s);
    _schedule(s);
  }

  /// A tap on a reminder counts as "opened" for its template.
  static void _opened(AppState s, String? payload) => s.openNotification(payload);

  /// Gym-day reminders for the next few days, handed to Android so they
  /// arrive with the app closed. Re-planned only when the plan changes.
  static const _firstPlanned = 9000, _maxPlanned = 7;
  static String _lastPlan = '';
  static Future<void> _schedule(AppState s) async {
    final plan = s.upcomingNudges();
    final sig = plan.map((p) => '${p.id}@${p.at.toIso8601String()}').join(',');
    if (sig == _lastPlan) return;
    _lastPlan = sig;
    try {
      for (var i = 0; i < _maxPlanned; i++) {
        await _plugin.cancel(id: _firstPlanned + i);
      }
      final (channel, name, about) = _channels[AlertKind.streak]!;
      for (final (i, p) in plan.take(_maxPlanned).indexed) {
        await _plugin.zonedSchedule(
          id: _firstPlanned + i,
          title: p.title,
          body: p.body,
          payload: '${p.route}|${p.id}',
          scheduledDate: tz.TZDateTime.from(p.at, tz.local),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(channel, name, channelDescription: about, color: G.primary, styleInformation: BigTextStyleInformation(p.body)),
          ),
        );
      }
      s.planNudges(plan.map((p) => (id: p.id, at: p.at)));
    } catch (_) {}
  }

  /// Every reminder wording and every other alert, a moment apart
  /// (Android drops more than about 5 a second), plus one gym-day reminder
  /// scheduled a minute ahead to check delivery with the app closed.
  static Future<void> _showAll(AppState s) async {
    try {
      await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    } catch (_) {}
    const f = NudgeFacts(
      name: 'Dev',
      why: 'build muscle',
      workout: 'Push day',
      crew: 'Kiran and Asha are',
      goal: 4,
      done: 2,
      toKeep: 1,
      daysLeft: 2,
      weeks: 6,
      visits: 48,
      freezes: 1,
      left: 2,
      pct: 60,
    );
    final all = <Alert>[
      for (final t in nudgeTemplates)
        Alert(
          'test:${t.id}',
          '[${t.kind.name}] ${fillNudge(t.title, f)}',
          fillNudge(t.body, f),
          AlertKind.streak,
          nudge: t.id,
          route: switch (t.kind) {
            Nudge.finish => 'workout:${workouts.first.id}',
            Nudge.weekStart || Nudge.gymDay => 'tab:Home',
            _ => 'tab:You',
          },
        ),
      for (final d in [10, 20, 35])
        if (comeback(daysAway: d, visits: 48, bestWeeks: 6, badges: 5, aim: 'Build muscle', why: const {'Build muscle'}, goal: 4) case final b?)
          Alert('test:cb$d', '[comeback $d days] ${b.title}', b.body, AlertKind.streak, route: 'tab:You'),
      const Alert('test:goal', 'Weekly goal done', '4 of 4 visits this week. Nice work.', AlertKind.streak, route: 'tab:You'),
      const Alert('test:msg', 'Kiran in Morning crew', 'Leg day at 6? I will hold the squat rack.', AlertKind.message, route: 'chat:first'),
      const Alert('test:news', 'Iron Gym', 'Closed on 25 December for Christmas. Merry Christmas!', AlertKind.news, route: 'news'),
      const Alert('test:rf', 'Kiran joined Iron Gym', 'Thanks for bringing a friend. Your next month is free.', AlertKind.news, route: 'tab:You'),
      const Alert('test:ra', 'Referral offer to approve', 'Kiran joined on Dev\'s invite.', AlertKind.news, route: 'tab:Desk'),
    ];
    for (final (i, a) in all.indexed) {
      final (id, name, about) = _channels[a.kind]!;
      await _plugin.show(
        id: 8000 + i,
        title: a.title,
        body: a.body,
        payload: a.payload,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(id, name, channelDescription: about, color: G.primary, styleInformation: BigTextStyleInformation(a.body)),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
    final (channel, name, about) = _channels[AlertKind.streak]!;
    await _plugin.zonedSchedule(
      id: 8999,
      title: '[scheduled] Just show up today, Dev',
      body: 'Set a minute ago with the app closed. Even 20 minutes counts as a full visit.',
      payload: 'tab:Home|gd.small',
      scheduledDate: tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1)),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(channel, name, channelDescription: about, color: G.primary),
      ),
    );
  }

  static const _channels = {
    AlertKind.message: ('messages', 'Messages', 'Crew and trainer chats'),
    AlertKind.news: ('news', 'Gym announcements', 'Posts from your gym'),
    AlertKind.streak: ('streak', 'Streak and goals', 'Weekly streak and goal reminders'),
  };

  static Future<void> _flush(AppState s) async {
    if (!_ready || _busy) return;
    final due = s.dueAlerts();
    final who = s.meId;
    if (who != _settled) {
      _settled = who;
      if (due.isNotEmpty) s.markAlerted(due);
      return;
    }
    if (due.isEmpty) return;
    _busy = true;
    s.markAlerted(due);
    try {
      final shown = due.take(4).toList();
      if (due.length > shown.length) shown.add(Alert('more', 'GymGen', '${due.length - 4} more updates in the app', AlertKind.news));
      for (final a in shown) {
        final (id, name, about) = _channels[a.kind]!;
        final picture = a.image != null && File(a.image!).existsSync();
        await _plugin.show(
          id: a.key.hashCode & 0x7fffffff,
          title: a.title,
          body: a.body,
          payload: a.payload,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              id,
              name,
              channelDescription: about,
              importance: a.kind == AlertKind.streak ? Importance.defaultImportance : Importance.high,
              priority: Priority.high,
              color: G.primary,
              styleInformation: picture
                  ? BigPictureStyleInformation(
                      FilePathAndroidBitmap(a.image!),
                      largeIcon: FilePathAndroidBitmap(a.image!),
                      contentTitle: a.title,
                      summaryText: a.body,
                      hideExpandedLargeIcon: true,
                    )
                  : BigTextStyleInformation(a.body),
            ),
          ),
        );
      }
    } catch (_) {
    } finally {
      _busy = false;
    }
  }
}
