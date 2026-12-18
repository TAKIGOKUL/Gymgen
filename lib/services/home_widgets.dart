/// Feeds the home-screen widgets (see android/.../GymWidgets.kt).
///
/// Writes one JSON snapshot to SharedPreferences ("gymgen.widget") and asks
/// Android to redraw, only when the snapshot changed. The widgets read it with
/// the app closed: no network, no background work.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../logic/streak.dart' show addDays;
import 'quotes.dart';

class HomeWidgets {
  static const _channel = MethodChannel('gymgen/system');
  static const key = 'gymgen.widget';
  static String _last = '';

  static void start(AppState s, SharedPreferences prefs) {
    if (kIsWeb || !Platform.isAndroid) return;
    void sync() => update(s, prefs);
    s.addListener(sync);
    sync();
  }

  /// What the widgets show, as plain JSON.
  static Map<String, dynamic> snapshot(AppState s) {
    final out = <String, dynamic>{'signedIn': s.signedIn && s.role == Role.member, 'role': s.signedIn ? s.role!.name : ''};
    if (s.signedIn) out.addAll(_timelines(s));
    if (out['signedIn'] == true) {
      final st = s.streak(s.me);
      final monday = addDays(s.today, 1 - s.today.weekday);
      out.addAll({
        'weeks': st.weeks,
        'done': st.done,
        'goal': st.goal,
        // Per weekday: 1 came, 2 planned and still ahead, 0 nothing.
        'days': [
          for (var i = 0; i < 7; i++)
            s.visitedOn(s.me, addDays(monday, i)) ? 1 : (!addDays(monday, i).isBefore(s.today) && s.plannedOn(addDays(monday, i)) ? 2 : 0),
        ],
      });
    }
    // Two weeks of quotes; the widget shows the one for today's date.
    final pool = Quotes.all.where((q) => q.text.length <= 140).toList();
    if (pool.isNotEmpty) {
      final start = s.today.millisecondsSinceEpoch ~/ 86400000;
      out['quotes'] = [
        for (var i = 0; i < 14; i++)
          {'t': pool[(start + i) * 7919 % pool.length].text, 'a': pool[(start + i) * 7919 % pool.length].author},
      ];
    }
    return out;
  }

  /// Away-Time style tracks. Member: how busy the gym usually is per hour
  /// (last 4 weeks, same weekday) and who is in now. Owner: today's check-ins.
  static Map<String, dynamic> _timelines(AppState s) {
    final out = <String, dynamic>{};
    final everyone = s.roster;
    if (s.role == Role.member) {
      final busy = List<int>.filled(24, 0);
      for (final p in everyone) {
        for (final v in p.visits) {
          final age = s.today.difference(DateTime(v.year, v.month, v.day)).inDays;
          if (age > 0 && age <= 28 && v.weekday == s.now.weekday) busy[v.hour]++;
        }
      }
      out['crowd'] = {'hours': busy, 'now': everyone.where(s.inNow).length};
    }
    if (s.role == Role.owner) {
      final mins = <int>[
        for (final p in everyone)
          for (final v in p.visits)
            if (v.year == s.today.year && v.month == s.today.month && v.day == s.today.day) v.hour * 60 + v.minute,
      ]..sort();
      out['day'] = {'mins': mins, 'inside': everyone.where(s.inNow).length};
    }
    return out;
  }

  static Future<void> update(AppState s, SharedPreferences prefs) async {
    try {
      final json = jsonEncode(snapshot(s));
      if (json == _last) return;
      _last = json;
      await prefs.setString(key, json);
      await _channel.invokeMethod('updateWidgets');
    } catch (_) {}
  }
}
