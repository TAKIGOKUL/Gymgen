import 'dart:convert';

import 'package:crypto/crypto.dart';

/// The check-in code on the front desk screen. It names the gym and a
/// 30-second window, signed with the gym's secret, so a code cannot be made
/// up, reused later, or taken to another gym. In the live app the secret
/// stays on the server and the server checks the scan.
abstract final class DeskCode {
  static const window = 30; // seconds

  static int windowAt(DateTime t) => t.millisecondsSinceEpoch ~/ 1000 ~/ window;

  static String _sign(String gymId, int w, String secret) => Hmac(sha256, utf8.encode(secret)).convert(utf8.encode('$gymId:$w')).toString().substring(0, 20);

  static String make(String gymId, String secret, DateTime at) {
    final w = windowAt(at);
    return 'gymgen:in:$gymId:$w:${_sign(gymId, w, secret)}';
  }

  /// Seconds until the code on screen changes.
  static int secondsLeft(DateTime t) => window - (t.millisecondsSinceEpoch ~/ 1000) % window;

  /// Checks a scanned code. One window either side is allowed for a slow
  /// camera or a clock that is a little off.
  static CodeCheck check(String scanned, {required String gymId, required String secret, required DateTime at}) {
    final parts = scanned.trim().split(':');
    if (parts.length != 5 || parts[0] != 'gymgen' || parts[1] != 'in') return CodeCheck.notOurs;
    final w = int.tryParse(parts[3]);
    if (w == null) return CodeCheck.notOurs;
    if (parts[2] != gymId) return CodeCheck.otherGym;
    if (parts[4] != _sign(parts[2], w, secret)) return CodeCheck.forged;
    if ((windowAt(at) - w).abs() > 1) return CodeCheck.old;
    return CodeCheck.ok;
  }
}

enum CodeCheck { ok, notOurs, otherGym, forged, old }
