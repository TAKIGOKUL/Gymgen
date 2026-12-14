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

  /// Leaves desk mode. Returns false when the password is wrong.
  Future<bool> unlock(String password) async {
    try {
      await api.post('/v1/desk/session/unlock', {'password': password});
    } on ApiError catch (e) {
      if (e.code == 'wrong') return false;
      await _forget(); // session already gone on the server
      return true;
    } catch (_) {
      return false;
    }
    await _forget();
    return true;
  }

  Future<void> _forget() async {
    token = gymName = qr = short = null;
    codeUntil = null;
    final p = await SharedPreferences.getInstance();
    await p.remove(_k);
    notifyListeners();
  }
}
