/// Placeholder coaching lines for the workout player. To be replaced by the
/// tips and notification engine later.
library;

/// Form tips by muscle; [tipFor] falls back to [_general].
const _byMuscle = {
  'chest': ['Squeeze your shoulder blades together before every rep.', 'Lower slowly: two seconds down, one second up.', 'Keep your wrists stacked over your elbows.'],
  'back': ['Pull with your elbows, not your hands.', 'Pause one second with the weight at your ribs.', 'Keep your chest proud and your neck long.'],
  'legs': ['Push the floor away through your whole foot.', 'Knees track over your toes, all the way down.', 'Brace your belly before you bend.'],
  'quads': ['Sit back and down, like into a low chair.', 'Drive up through the middle of your foot.'],
  'hamstrings': ['Hinge at the hips and keep a soft bend in the knees.', 'Feel the stretch, then squeeze to stand.'],
  'glutes': ['Squeeze hard at the top for a full second.', 'Keep your ribs down; do not arch your lower back.'],
  'shoulders': ['Press up and slightly back, over your ears.', 'Stop just short of locking your elbows.'],
  'arms': ['Keep your elbows pinned to your sides.', 'Lower all the way; half reps build half the arm.'],
  'biceps': ['No swinging: if you have to rock, go lighter.', 'Turn your little finger up at the top.'],
  'triceps': ['Only your forearms should move.', 'Lock out fully and squeeze at the end.'],
  'core': ['Breathe out as you brace.', 'Slow and steady beats fast and floppy.'],
};

const _general = [
  'Breathe out on the hard part of every rep.',
  'Quality first: stop the set when your form slips.',
  'Sip some water now; small sips, not gulps.',
  'Shake out your arms and roll your shoulders.',
  'Pick one cue for the next set and focus only on it.',
  'Last set felt easy? Add 2 kg or 2 reps next time.',
];

String tipFor(String muscle, int seed) {
  final m = muscle.toLowerCase();
  final list = [
    for (final e in _byMuscle.entries)
      if (m.contains(e.key)) ...e.value,
    ..._general,
  ];
  return list[seed % list.length];
}

/// Looking back at the set just done: reps against the target, and what to change.
String lookBack({required String name, required int done, required int target, required int kg, required bool timed}) {
  final unit = timed ? 'seconds' : 'reps';
  if (done < target - 2) {
    return kg > 0
        ? '$done of $target $unit. Drop 2 to 5 kg so every rep of $name stays clean.'
        : '$done of $target $unit. Slow down and rest the full time; quality beats count.';
  }
  if (done < target) return '$done of $target. Close. Same weight, and own the last two reps.';
  if (done > target + 1) return kg > 0 ? '$done $unit, more than asked. Add 2 kg next set.' : '$done $unit, more than asked. Slow the lowering to make it harder.';
  return '$done of $target, right on target. Keep this weight for the next set.';
}

/// Looking ahead: a cue for the next set, aware of where you are in the workout.
String lookAhead({required String name, required String cue, required int set, required int sets, required bool newExercise}) {
  if (newExercise) return 'New move: $name. $cue';
  if (set == sets) return 'Last set of $name. Leave nothing; finish strong but clean.';
  if (set == 1) return 'First set of $name sets the pace. $cue';
  return cue;
}

/// Something to do during the rest itself.
const restCues = [
  'Breathe in for 4, out for 6. Your heart settles faster.',
  'Sip water: small sips, not gulps.',
  'Stand up and walk; sitting makes the next set feel heavier.',
  'Shake out the muscle you just worked.',
  'Picture the next set done perfectly before you start it.',
];

const quotes = [
  ('The weight does not care how you feel today. Lift it anyway.', 'GymGen'),
  ('Strong is built one ordinary set at a time.', 'GymGen'),
  ('You are one workout away from a better mood.', 'GymGen'),
  ('Discipline is remembering what you want.', 'GymGen'),
  ('Rest is part of the program. Use it well.', 'GymGen'),
  ('Every rep you finish is a promise you kept.', 'GymGen'),
  ('Slow progress is still progress. Quitting is the only zero.', 'GymGen'),
  ('The hardest part was showing up. You already did it.', 'GymGen'),
  ('Your future self is watching. Make them proud.', 'GymGen'),
  ('Champions are made in the sets nobody sees.', 'GymGen'),
  ('Do it for the person who almost stayed home.', 'GymGen'),
  ('Sore today, strong tomorrow.', 'GymGen'),
];

const praise = [
  ('Beast mode: complete.', 'You showed up and finished every single set. That is what champions do.'),
  ('You crushed it.', 'Every rep counted. Future you is already thanking you.'),
  ('Unstoppable.', 'Most people quit halfway. You did not. Be proud of that.'),
  ('That was serious work.', 'You pushed through every set. This is how strong is built.'),
  ('Legend behaviour.', 'Another workout in the bank. Keep this streak alive.'),
];
