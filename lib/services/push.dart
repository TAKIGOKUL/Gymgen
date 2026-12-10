import 'dart:io';

import 'package:flutter/foundation.dart';

import '../theme/app_theme.dart' show G;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../state/app_state.dart';

/// Shows [AppState.dueAlerts] as Android notifications. Everything runs on
/// the phone: there is no server, so alerts appear when the app has the news.
class Push {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false, _busy = false, _asked = false;

  static Future<void> start(AppState s) async {
    if (kIsWeb || !Platform.isAndroid || Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      await _plugin.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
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
  }

  static const _channels = {
    AlertKind.message: ('messages', 'Messages', 'Crew and trainer chats'),
    AlertKind.news: ('news', 'Gym announcements', 'Posts from your gym'),
    AlertKind.streak: ('streak', 'Streak and goals', 'Weekly streak and goal reminders'),
  };

  static Future<void> _flush(AppState s) async {
    if (!_ready || _busy) return;
    final due = s.dueAlerts();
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
