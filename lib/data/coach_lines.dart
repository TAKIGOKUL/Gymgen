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

const quotes = [
  ('The only bad workout is the one that did not happen.', 'Gym wisdom'),
  ('Strength does not come from what you can do. It comes from overcoming what you once could not.', 'Gym wisdom'),
  ('Discipline is choosing between what you want now and what you want most.', 'Gym wisdom'),
  ('Small steps every day add up to big results.', 'GymGen'),
  ('You do not have to be extreme, just consistent.', 'GymGen'),
  ('Sweat is just fat crying.', 'Gym wisdom'),
  ('Your body can stand almost anything. It is your mind you have to convince.', 'Gym wisdom'),
  ('One more rep. One more set. One more day.', 'GymGen'),
  ('Fall in love with taking care of yourself.', 'GymGen'),
  ('Progress, not perfection.', 'Gym wisdom'),
];

const praise = [
  ('Beast mode: complete.', 'You showed up and finished every single set. That is what champions do.'),
  ('You crushed it.', 'Every rep counted. Future you is already thanking you.'),
  ('Unstoppable.', 'Most people quit halfway. You did not. Be proud of that.'),
  ('That was serious work.', 'You pushed through every set. This is how strong is built.'),
  ('Legend behaviour.', 'Another workout in the bank. Keep this streak alive.'),
];
