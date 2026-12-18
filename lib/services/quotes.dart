/// Motivational quotes from the quotes API (the motivational-codes project).
///
/// The full list is small (hundreds of lines), so it is downloaded whole and
/// kept on the phone; it is fetched again only when the server's data version
/// changes, so new quotes appear without an app update and the app works
/// offline. A few built-in quotes cover the very first launch.
library;

import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class Quote {
  final int id;
  final String text, author, kind, source;
  final Set<String> moments, tags;
  const Quote(this.id, this.text, this.author, {this.kind = 'person', this.source = '', this.moments = const {}, this.tags = const {}});

  factory Quote.fromJson(Map<String, dynamic> j) => Quote(
    (j['id'] as num).toInt(),
    '${j['text']}',
    '${j['author']}',
    kind: '${j['kind'] ?? 'person'}',
    source: '${j['source'] ?? ''}',
    moments: {for (final m in (j['moments'] as List? ?? const [])) '$m'},
    tags: {for (final t in (j['tags'] as List? ?? const [])) '$t'},
  );
  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'author': author, 'kind': kind, 'source': source, 'moments': [...moments], 'tags': [...tags]};

  /// "“text” — author", for notification bodies.
  String get line => '“$text” — $author';
}

/// Moments the server tags quotes with (see /v1/meta).
abstract final class Moment {
  static const morning = 'morning', gymDay = 'gym_day', streakRisk = 'streak_risk', missedDay = 'missed_day', comeback = 'comeback';
  static const finishWorkout = 'finish_workout', personalBest = 'personal_best', restDay = 'rest_day', weekStart = 'week_start', goalDone = 'goal_done';
}

class Quotes {
  static const base = String.fromEnvironment('QUOTES_URL', defaultValue: 'https://br-autumn-base-biyie59c-quotes.compute.c-5.ap-southeast-1.aws.neon.tech');
  static const _key = 'gymgen.quotes', _verKey = 'gymgen.quotes.v', _seenKey = 'gymgen.quotes.seen';

  static List<Quote> _all = _builtIn;
  static List<int> _seen = [];
  static SharedPreferences? _prefs;

  static List<Quote> get all => _all;

  /// Loads the saved list, then refreshes from the server in the background.
  static Future<void> start(SharedPreferences prefs) async {
    _prefs = prefs;
    try {
      final raw = prefs.getString(_key);
      if (raw != null) _all = [for (final j in jsonDecode(raw) as List) Quote.fromJson(Map<String, dynamic>.from(j))];
      _seen = [for (final s in prefs.getStringList(_seenKey) ?? const <String>[]) int.tryParse(s) ?? 0];
    } catch (_) {}
    refresh();
  }

  /// Downloads the list again only if the server says it changed.
  static Future<void> refresh({http.Client? client}) async {
    final c = client ?? http.Client();
    try {
      final meta = jsonDecode((await c.get(Uri.parse('$base/v1/meta')).timeout(const Duration(seconds: 10))).body) as Map;
      final ver = '${meta['version']}';
      if (ver == _prefs?.getString(_verKey) && _all != _builtIn) return;
      final out = <Quote>[];
      for (var off = 0; off < 5000; off += 1000) {
        final page = jsonDecode((await c.get(Uri.parse('$base/v1/quotes?limit=1000&offset=$off')).timeout(const Duration(seconds: 15))).body) as Map;
        final list = page['quotes'] as List;
        out.addAll([for (final j in list) Quote.fromJson(Map<String, dynamic>.from(j))]);
        if (list.length < 1000) break;
      }
      if (out.isEmpty) return;
      _all = out;
      await _prefs?.setString(_key, jsonEncode([for (final q in out) q.toJson()]));
      await _prefs?.setString(_verKey, ver);
    } catch (_) {
      // Offline or server down: keep what we have.
    } finally {
      if (client == null) c.close();
    }
  }

  /// A quote for [moment] the person has not seen lately. With [seed] the
  /// pick is fixed (same quote for the same reminder); without it, random.
  static Quote pick(String moment, {int? seed, bool remember = true}) {
    final fits = _all.where((q) => q.moments.contains(moment)).toList();
    final pool = fits.isEmpty ? _all : fits;
    final fresh = pool.where((q) => !_seen.contains(q.id)).toList();
    final from = fresh.isEmpty ? pool : fresh;
    final q = from[(seed == null ? Random() : Random(seed)).nextInt(from.length)];
    if (remember) {
      _seen = [..._seen.where((id) => id != q.id), q.id];
      if (_seen.length > 120) _seen = _seen.sublist(_seen.length - 120);
      _prefs?.setStringList(_seenKey, [for (final id in _seen) '$id']);
    }
    return q;
  }

  /// The same quote all day (for a line on screen), per moment.
  static Quote ofTheDay(String moment, DateTime day) =>
      pick(moment, seed: DateTime(day.year, day.month, day.day).millisecondsSinceEpoch ~/ 86400000 + moment.hashCode, remember: false);

  /// For tests.
  static void use(List<Quote> list) {
    _all = list;
    _seen = [];
  }

  static const _builtIn = [
    Quote(-1, "I hated every minute of training, but I said, 'Don't quit. Suffer now and live the rest of your life as a champion.'", 'Muhammad Ali',
        kind: 'athlete', source: 'boxing', moments: {Moment.gymDay, Moment.streakRisk}),
    Quote(-2, "It ain't about how hard you hit. It's about how hard you can get hit and keep moving forward.", 'Rocky Balboa',
        kind: 'character', source: 'Rocky Balboa (2006)', moments: {Moment.comeback, Moment.missedDay}),
    Quote(-3, 'Do or do not. There is no try.', 'Yoda', kind: 'character', source: 'The Empire Strikes Back (1980)', moments: {Moment.gymDay, Moment.weekStart}),
    Quote(-4, 'Arise, awake, and stop not till the goal is reached.', 'Swami Vivekananda', moments: {Moment.morning, Moment.weekStart}),
  ];
}
