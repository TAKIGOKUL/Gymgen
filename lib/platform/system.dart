import 'package:flutter/services.dart';

/// Small bridges to Android. In tests there is no Android, so failures are ignored.
class System {
  static const _ch = MethodChannel('gymgen/system');

  /// While on, the screen cannot be captured or recorded.
  static Future<void> secure(bool on) async {
    try {
      await _ch.invokeMethod('secure', on);
    } catch (_) {}
  }

  /// Opens the phone's dialler with [number] filled in.
  static Future<bool> dial(String number) async {
    try {
      return await _ch.invokeMethod<bool>('dial', number) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// The phone's own screen corner radius in pixels, 0 when unknown.
  static Future<double> corner() async {
    try {
      return (await _ch.invokeMethod<int>('corner') ?? 0).toDouble();
    } catch (_) {
      return 0;
    }
  }
}
