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

  /// Pins the app on screen (Android screen pinning) for the front desk tablet.
  static Future<void> pin(bool on) async {
    try {
      await _ch.invokeMethod('pin', on);
    } catch (_) {}
  }

  /// Opens the phone's dialler with [number] filled in.
  /// Opens Android's notification settings for GymGen.
  static Future<void> notifySettings() async {
    try {
      await _ch.invokeMethod('notifySettings');
    } catch (_) {}
  }

  static Future<bool> dial(String number) async {
    try {
      return await _ch.invokeMethod<bool>('dial', number) ?? false;
    } catch (_) {
      return false;
    }
  }
}
