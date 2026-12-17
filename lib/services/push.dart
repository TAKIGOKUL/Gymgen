import 'dart:io';

import 'package:flutter/foundation.dart';
import '../platform/system.dart';

import '../theme/app_theme.dart' show G;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../state/app_state.dart';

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

  /// Whether Android lets GymGen show notifications right now.
  static Future<bool> enabled() async {
    if (!_ready) return true;
    try {
      return await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.areNotificationsEnabled() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Ask Android for permission; if it was refused before, open the app's
  /// notification settings instead, since Android stops showing the box.
  static Future<bool> ask() async {
    if (!_ready) return true;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    try {
      final ok = await android?.requestNotificationsPermission() ?? true;
      if (ok) return true;
      await System.notifySettings();
    } catch (_) {}
    return false;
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

  static const _channels = {
    AlertKind.message: ('messages', 'Messages', 'Buddies and trainer chats'),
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
      if (due.length > shown.length) shown.add(Alert('more', 'GymGen', '${due.length - 4} more updates in the app', AlertKind.news, route: 'news'));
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
