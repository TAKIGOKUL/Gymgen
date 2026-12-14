/// Time rules for the whole app. Store and send UTC; count days and weeks in
/// India Standard Time (UTC+5:30, no daylight saving), so a gym's "today"
/// is the same on every phone and on the server (server/src/clock.ts).
abstract final class GymClock {
  static const ist = Duration(hours: 5, minutes: 30);

  static DateTime _inIst(DateTime t) => t.toUtc().add(ist);

  /// The IST calendar day, as YYYY-MM-DD.
  static String day(DateTime t) {
    final d = _inIst(t);
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  /// 0 = Monday … 6 = Sunday, in IST.
  static int weekday(DateTime t) => _inIst(t).weekday - 1;

  /// The Monday that starts the IST week holding [t], as YYYY-MM-DD.
  static String weekStart(DateTime t) => day(t.subtract(Duration(days: weekday(t))));

  static String toWire(DateTime t) => t.toUtc().toIso8601String();
  static DateTime fromWire(String s) => DateTime.parse(s).toUtc();
}
