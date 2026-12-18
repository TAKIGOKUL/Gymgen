/// Weekly classes (yoga, HIIT, Zumba) with a seat limit and a waitlist.
library;

class GymClass {
  final String id, gymId, title;

  /// 1 Monday to 7 Sunday.
  final int weekday;

  /// Minutes after midnight.
  final int start, minutes, cap;

  /// Set when the owner removes it; kept so every phone hears about it.
  bool off;
  GymClass(this.id, this.gymId, this.title, this.weekday, this.start, this.minutes, this.cap, {this.off = false});

  String get time => '${(start ~/ 60).toString().padLeft(2, '0')}:${(start % 60).toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {'id': id, 'g': gymId, 't': title, 'wd': weekday, 's': start, 'm': minutes, 'c': cap, if (off) 'off': true};
  factory GymClass.fromJson(Map<String, dynamic> j) =>
      GymClass(j['id'], j['g'], j['t'], j['wd'], j['s'], j['m'], j['c'], off: j['off'] == true);
}
