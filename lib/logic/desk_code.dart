import 'dart:convert';

import 'package:crypto/crypto.dart';

/// The check-in code on the front desk screen. It names the gym and a
/// 6-hour block, signed with the gym's secret, so a code cannot be made up,
/// taken to another gym, or used after its block ends. A 6-digit short code
/// is shown too for members whose camera won't scan. In the live app the
/// server issues the code and checks the scan (see server/src/app.ts).
abstract final class DeskCode {
  static const ttl = Duration(hours: 6);
  static final _ttlSec = ttl.inSeconds;

  static int blockAt(DateTime t) => t.millisecondsSinceEpoch ~/ 1000 ~/ _ttlSec;

  static String _sign(String gymId, int b, String secret) => Hmac(sha256, utf8.encode(secret)).convert(utf8.encode('$gymId:$b')).toString().substring(0, 20);

  static String make(String gymId, String secret, DateTime at) {
    final b = blockAt(at);
    return 'gymgen:in:$gymId:$b:${_sign(gymId, b, secret)}';
  }

  /// Six digits a member can type instead of scanning.
  static String short(String gymId, String secret, DateTime at) {
    final n = int.parse(_sign(gymId, blockAt(at), secret).substring(0, 8), radix: 16) % 1000000;
    return n.toString().padLeft(6, '0');
  }

  /// When the code on screen stops working.
  static DateTime expiresAt(DateTime t) => DateTime.fromMillisecondsSinceEpoch((blockAt(t) + 1) * _ttlSec * 1000, isUtc: true);

  static CodeCheck check(String scanned, {required String gymId, required String secret, required DateTime at}) {
    final parts = scanned.trim().split(':');
    if (parts.length != 5 || parts[0] != 'gymgen' || parts[1] != 'in') return CodeCheck.notOurs;
    final b = int.tryParse(parts[3]);
    if (b == null) return CodeCheck.notOurs;
    if (parts[2] != gymId) return CodeCheck.otherGym;
    if (parts[4] != _sign(parts[2], b, secret)) return CodeCheck.forged;
    if (blockAt(at) != b) return CodeCheck.old;
    return CodeCheck.ok;
  }
}

enum CodeCheck { ok, notOurs, otherGym, forged, old }
