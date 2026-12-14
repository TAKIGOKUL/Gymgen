import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/gym_clock.dart';
import 'api_client.dart';

/// The front desk tablet's session: signs in with the gym code and the desk
/// password the owner set, shows the server's 6-hour check-in code, and only
/// leaves desk mode when the password is typed again.
class DeskService extends ChangeNotifier {
  DeskService(this.api) {
    api.auth = () => token == null ? {} : {'authorization': 'Desk $token'};
  }

  final ApiClient api;
  String? token, gymName, qr, short;
  DateTime? codeUntil;

  static const _k = 'desk.session';

  bool get locked => token != null;

  Future<void> restore() async {
    final p = await SharedPreferences.getInstance();
    final v = p.getStringList(_k);
    if (v != null && v.length == 3 && DateTime.parse(v[2]).isAfter(DateTime.now().toUtc())) {
      token = v[0];
      gymName = v[1];
      notifyListeners();
    }
  }

  /// Returns null on success, else a message to show.
  Future<String?> signIn(String gymCode, String password, {String label = 'Front desk'}) async {
    try {
      final r = await api.post('/v1/desk/login', {'gymCode': gymCode.trim(), 'password': password, 'label': label});
      token = r['token'] as String;
      gymName = r['gymName'] as String;
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_k, [token!, gymName!, r['expiresAt'] as String]);
      await refresh();
      return null;
    } on ApiError catch (e) {
      return switch (e.code) {
        'wrong' => 'Gym code or password is wrong.',
        'locked' => 'Too many tries. Wait 15 minutes.',
        'no_password' => 'The owner has not set a desk password yet.',
        'offline' => 'No server set for this build.',
        _ => 'Could not sign in. Check the internet.',
      };
    } catch (_) {
      return 'Could not sign in. Check the internet.';
    }
  }

  /// Gets the live code; the server reuses it until its 6 hours run out.
  Future<void> refresh() async {
    try {
      final r = await api.post('/v1/desk/session/code');
      qr = r['qr'] as String;
      short = r['short'] as String;
      codeUntil = GymClock.fromWire(r['expiresAt'] as String);
    } on ApiError catch (e) {
      if (e.status == 401) await _forget();
    } catch (_) {}
    notifyListeners();
  }

  /// Checks the desk password. With [keep] the desk stays signed in (only
  /// unpinned); without it the session ends. Returns null on success, or why not.
  Future<String?> unlock(String password, {bool keep = true}) async {
    try {
      await api.post('/v1/desk/session/unlock', {'password': password, 'keep': keep});
    } on ApiError catch (e) {
      if (e.code == 'wrong') return 'Wrong password';
      if (e.status == 401) {
        await _forget(); // session already gone on the server
        return null;
      }
      return 'Could not reach the server';
    } catch (_) {
      return 'Could not reach the server';
    }
    if (!keep) await _forget();
    return null;
  }

  /// Ends the desk session on this device and on the server.
  Future<void> signOut() async {
    try {
      await api.post('/v1/desk/session/end');
    } catch (_) {}
    await _forget();
  }

  Future<void> _forget() async {
    token = gymName = qr = short = null;
    codeUntil = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_k);
    notifyListeners();
  }
}
