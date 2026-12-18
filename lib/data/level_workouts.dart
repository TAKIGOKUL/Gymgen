/// Workouts and programs for each of the six levels, built from that level's
/// own exercises in the library. Each level gets different moves, and sets,
/// reps and rest that grow with it, so Rookie to Beast is a clear climb.
library;

import '../logic/levels.dart';
import '../models/models.dart';
import 'library.dart';

/// The body map's six groups for a library muscle, or null for conditioning,
/// power and mobility work, which stay out of the strength sessions.
String? groupOf(String muscle) => switch (muscle) {
  'Chest' => 'Chest',
  'Back' || 'Lower back' || 'Traps' => 'Back',
  'Shoulders' || 'Rear delts' || 'Rotator cuff' || 'Neck' => 'Shoulders',
  'Biceps' || 'Triceps' || 'Forearms' => 'Arms',
  'Core' || 'Obliques' || 'Hip flexors' => 'Core',
  'Quads' || 'Hamstrings' || 'Glutes' || 'Calves' || 'Adductors' || 'Shins' => 'Legs',
  _ => null,
};

/// Rest between sets, in seconds: heavier levels rest longer.
const restFor = [60, 60, 75, 90, 105, 120];

/// The slots a session fills, in order. A slot is a library muscle, or a
/// body map group when any muscle of that group will do.
const _plans = {
  'full': ['Quads', 'Chest', 'Back', 'Shoulders', 'Glutes', 'Core', 'Arms'],
  'upper': ['Chest', 'Back', 'Shoulders', 'Chest', 'Back', 'Arms', 'Arms'],
  'lower': ['Quads', 'Hamstrings', 'Glutes', 'Quads', 'Calves', 'Core', 'Core'],
  'quick': ['Quads', 'Chest', 'Back', 'Core'],
};

const _titles = {'full': 'Full body', 'upper': 'Upper body', 'lower': 'Lower body\nand core', 'quick': 'Twenty-minute\nrescue'};

const _blurbs = {
  'full': 'Every major muscle once. The base of your week.',
  'upper': 'Chest, back, shoulders and arms.',
  'lower': 'Legs, glutes and a strong middle.',
  'quick': 'For days you nearly stayed home. It still counts.',
};

/// The sessions each level uses.
List<String> kindsFor(Level l) => l.index < 2 ? const ['full', 'upper', 'lower', 'quick'] : const ['full', 'upper', 'lower'];

bool _fits(LibExercise e, String slot) => e.muscle == slot || groupOf(e.muscle) == slot;

/// The exercises for [slot] at [l], A to Z; borrows from the level below only
/// when this level has none for it.
List<LibExercise> _pool(Level l, String slot) {
  for (var i = l.index; i >= 0; i--) {
    final p = library.where((e) => e.level == Level.values[i] && _fits(e, slot)).toList()..sort((a, b) => a.name.compareTo(b.name));
    if (p.isNotEmpty) return p;
  }
  return const [];
}

/// One session of [kind] at level [l] for someone training for [aim].
Workout levelWorkout(Level l, String kind, String aim) {
  final (sets, reps) = prescription(aim, l);
  final rest = restFor[l.index];
  final slots = _plans[kind]!;
  final n = kind == 'quick' ? 4 : (l.minExercises > 4 ? l.minExercises : 5).clamp(4, slots.length);
  final picked = <LibExercise>[];
  final seen = <String, int>{};
  // Different sessions start at different points in each pool, so they share few moves.
  final shift = kindsFor(l).indexOf(kind);
  for (final slot in slots.take(n)) {
    final pool = _pool(l, slot).where((e) => !picked.contains(e)).toList();
    if (pool.isEmpty) continue;
    final k = seen[slot] = (seen[slot] ?? -1) + 1;
    picked.add(pool[(shift + k) % pool.length]);
  }
  final quickSets = kind == 'quick' ? (sets - 1).clamp(2, 5) : sets;
  final moves = [for (final e in picked) Exercise(e.name, groupOf(e.muscle) ?? e.muscle, quickSets, reps, kind == 'quick' ? 45 : rest, e.cue)];
  final secs = moves.fold(0, (a, m) => a + m.sets * (m.reps * 3 + m.rest));
  final minutes = ((secs / 60 / 5).round() * 5).clamp(15, 120);
  return Workout(
    '${l.name}-$kind',
    _titles[kind]!,
    l.label,
    minutes,
    l.index * 4 + kindsFor(l).indexOf(kind),
    _blurbs[kind]!,
    moves,
    helps: l.index < 2 && kind != 'upper' ? const {'Diabetes', 'High cholesterol', 'High blood pressure', 'Thyroid'} : const {},
    avoid: {
      if (l.index >= 4) ...['Heart condition', 'High blood pressure', 'Recent surgery', 'Pregnancy'],
      if (l.index >= 2 && kind == 'lower') 'Joint or back pain',
    },
  );
}

/// Every session at [l].
List<Workout> levelWorkouts(Level l, String aim) => [for (final k in kindsFor(l)) levelWorkout(l, k, aim)];

/// A workout by id, from any level, or null.
Workout? workoutById(String id, String aim) {
  final i = id.indexOf('-');
  if (i < 0) return null;
  final l = Level.values.where((x) => x.name == id.substring(0, i)).firstOrNull;
  final kind = id.substring(i + 1);
  if (l == null || !kindsFor(l).contains(kind)) return null;
  return levelWorkout(l, kind, aim);
}

/// The program for each level: longer and more days a week as you climb.
Program levelProgram(Level l) => switch (l) {
  Level.rookie => Program('Rookie foundations', l.label, 4, 3, 0, 'Learn the moves and build the habit.', ['rookie-full', 'rookie-quick', 'rookie-full']),
  Level.sprinter => Program('Sprinter split', l.label, 6, 3, 1, 'Upper, lower, full: every muscle each week.', ['sprinter-upper', 'sprinter-lower', 'sprinter-full']),
  Level.veteran => Program('Veteran builder', l.label, 8, 4, 2, 'Four days, more moves, longer rests.', ['veteran-upper', 'veteran-lower', 'veteran-upper', 'veteran-lower']),
  Level.pro => Program('Pro volume', l.label, 8, 4, 3, 'More sets for size and strength.', ['pro-upper', 'pro-lower', 'pro-full', 'pro-upper']),
  Level.elite => Program('Elite strength', l.label, 10, 5, 4, 'Five days of heavy, planned work.', ['elite-upper', 'elite-lower', 'elite-full', 'elite-upper', 'elite-lower']),
  Level.beast => Program('Beast mode', l.label, 12, 5, 5, 'The top of the climb. Recover like it.', ['beast-upper', 'beast-lower', 'beast-full', 'beast-upper', 'beast-lower']),
};
