import 'dart:io';

import 'package:flutter/foundation.dart';
import '../platform/system.dart';

import '../theme/app_theme.dart' show G;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../state/app_state.dart';
import '../logic/notify_rank.dart';
import 'notify_art.dart';
import 'quotes.dart';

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
        onDidReceiveNotificationResponse: (r) => _opened(s, _withAction(r.payload, r.actionId)),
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

  /// A button tap opens the button's own place, keeping what the tap is credited to.
  static String? _withAction(String? payload, String? action) {
    if (action == null || action.isEmpty || payload == null) return payload;
    final parts = payload.split('|');
    return [action, ...parts.skip(1)].join('|');
  }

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
      final st = s.signedIn ? s.streak(s.me) : null;
      for (final (i, p) in plan.take(_maxPlanned).indexed) {
        final level = loudness(topicOf(p.id), s.topicStats);
        final fee = p.id.startsWith('fee.');
        // Streak reminders carry the streak as a picture card once it is worth showing.
        final card = !fee && st != null && st.weeks >= 2 ? await NotifyArt('🔥', '${st.weeks}', 'week streak', gym: s.gym.name).file() : null;
        final (channel, name, about) = switch (level) {
          Loudness.loud => _priority,
          Loudness.quiet => _quiet,
          Loudness.normal => _channels[AlertKind.streak]!,
        };
        await _plugin.zonedSchedule(
          id: _firstPlanned + i,
          title: p.title,
          body: p.body,
          payload: '${p.route}|${p.id}|${p.id}',
          scheduledDate: tz.TZDateTime.from(p.at, tz.local),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              channel,
              name,
              channelDescription: about,
              importance: level == Loudness.loud ? Importance.high : (level == Loudness.quiet ? Importance.low : Importance.defaultImportance),
              playSound: level != Loudness.quiet,
              color: G.primary,
              styleInformation: card != null
                  ? BigPictureStyleInformation(FilePathAndroidBitmap(card), contentTitle: p.title, summaryText: p.body, hideExpandedLargeIcon: true)
                  : BigTextStyleInformation(_withQuote(p.id, p.body, seed: p.at.millisecondsSinceEpoch ~/ 60000)),
              actions: [
                fee ? const AndroidNotificationAction('pay', 'Pay now', showsUserInterface: true) : const AndroidNotificationAction('checkin', 'Check in', showsUserInterface: true),
              ],
            ),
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

  /// The quote moment for a reminder id or alert key, or null for plain notes (fees, chats).
  static String? _moment(String key) => switch (key.split(RegExp('[:.]')).first) {
    'ws' => Moment.weekStart,
    'gd' || 'fv' => Moment.gymDay,
    'md' => Moment.missedDay,
    'ol' || 'lc' => Moment.streakRisk,
    'cb' => Moment.comeback,
    'f' || 'fw' => Moment.finishWorkout,
    'g' => Moment.goalDone,
    'b' || 'lv' => Moment.personalBest,
    _ => null,
  };

  /// Reminder text plus a quote under it, seen when the notification is expanded.
  static String _withQuote(String key, String body, {int? seed}) {
    final m = _moment(key);
    return m == null ? body : '$body\n\n${Quotes.pick(m, seed: seed).line}';
  }

  static const _priority = ('priority', 'Important to you', 'Updates you usually open');
  static const _quiet = ('quiet', 'Quiet updates', 'Updates you rarely open, shown without sound');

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
      // What this person cares about goes first and loud; what they ignore
      // goes quiet, folded into one silent summary.
      Loudness how(Alert a) => loudness(topicOf(a.key), s.topicStats, direct: a.route.startsWith('chat:'));
      double rate(Alert a) => s.topicStats[topicOf(a.key)]?.rate ?? 0.3;
      final ranked = [...due]..sort((a, b) => rate(b).compareTo(rate(a)));
      final quiet = ranked.where((a) => how(a) == Loudness.quiet).toList();
      final shown = ranked.where((a) => how(a) != Loudness.quiet).take(4).toList();
      final rest = ranked.length - shown.length - quiet.length;
      if (rest > 0) quiet.add(Alert('more', 'GymGen', '$rest more updates in the app', AlertKind.news, route: 'news'));
      if (quiet.length == 1) {
        shown.add(quiet.single);
      } else if (quiet.isNotEmpty) {
        shown.add(Alert('more:${quiet.length}', '${quiet.length} updates', quiet.map((a) => a.title).join(' · '), AlertKind.news, route: 'news'));
      }
      for (final a in shown) {
        final level = a.key.startsWith('more') ? Loudness.quiet : how(a);
        final (id, name, about) = switch (level) {
          Loudness.loud => _priority,
          Loudness.quiet => _quiet,
          Loudness.normal => _channels[a.kind]!,
        };
        // Picture: the gym's own photo if the post has one, else a drawn card.
        var picture = a.image != null && File(a.image!).existsSync() ? a.image : null;
        if (picture == null && a.art != null) {
          picture = await NotifyArt(a.art!.emoji, a.art!.number, a.art!.caption, gym: s.signedIn ? s.gym.name : '').file();
        }
        final face = a.avatar != null && File(a.avatar!).existsSync() ? FilePathAndroidBitmap(a.avatar!) : null;
        final StyleInformation style = picture != null
            ? BigPictureStyleInformation(
                FilePathAndroidBitmap(picture),
                largeIcon: face ?? (a.image == picture ? FilePathAndroidBitmap(picture) : null),
                contentTitle: a.title,
                summaryText: a.body,
                hideExpandedLargeIcon: true,
              )
            : a.key.startsWith('more:') && quiet.length > 1
            // Folded updates read as a list, like Amazon's "3 updates".
            ? InboxStyleInformation([for (final q in quiet.take(6)) q.title], contentTitle: a.title, summaryText: 'GymGen')
            : BigTextStyleInformation(_withQuote(a.key, a.body));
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
              importance: switch (level) {
                Loudness.loud => Importance.high,
                Loudness.quiet => Importance.low,
                Loudness.normal => a.kind == AlertKind.streak ? Importance.defaultImportance : Importance.high,
              },
              priority: level == Loudness.quiet ? Priority.low : Priority.high,
              playSound: level != Loudness.quiet,
              color: G.primary,
              largeIcon: picture == null ? face : null,
              styleInformation: style,
              // A progress bar, as delivery and ride apps show for an order on its way.
              showProgress: a.progress != null,
              maxProgress: 100,
              progress: a.progress ?? 0,
              actions: [for (final (label, route) in a.actions) AndroidNotificationAction(route, label, showsUserInterface: true)],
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
