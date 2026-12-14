import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

/// Pushes the whole saved app state to the server shortly after every save,
/// so gyms, people and actions live in the cloud database, not only here.
class CloudSync {
  CloudSync._();
  static final instance = CloudSync._();

  final _api = ApiClient();
  Timer? _timer;
  String? _pending;
  bool _busy = false;

  void push(SharedPreferences prefs, String raw) {
    if (!_api.configured) return;
    _pending = raw;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 2), () => _send(prefs));
  }

  Future<void> _send(SharedPreferences prefs) async {
    if (_busy || _pending == null) return;
    _busy = true;
    final raw = _pending!;
    _pending = null;
    try {
      await _api.post('/v1/sync/state', {'device': _id(prefs, 'gymgen.device'), 'key': _id(prefs, 'gymgen.deviceKey'), 'state': (jsonDecode(raw) as Map<String, dynamic>)..remove('secrets')});
    } catch (_) {
      _pending ??= raw; // offline: retry on the next save or in 30 s
      _timer?.cancel();
      _timer = Timer(const Duration(seconds: 30), () => _send(prefs));
    } finally {
      _busy = false;
    }
    if (_pending != null && (_timer == null || !_timer!.isActive)) _send(prefs);
  }

  static String _id(SharedPreferences p, String k) {
    final v = p.getString(k);
    if (v != null) return v;
    final r = Random.secure();
    final id = List.generate(24, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    p.setString(k, id);
    return id;
  }
}
