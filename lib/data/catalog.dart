import '../models/models.dart';

const muscles = ['Chest', 'Back', 'Shoulders', 'Arms', 'Core', 'Legs'];

/// What a member trains for, chosen at sign-up.
const aims = ['Lean', 'Bulk', 'Fit'];
const aimWords = {'Lean': 'Lose fat', 'Bulk': 'Build muscle', 'Fit': 'Stay fit'};

/// Workout levels, easiest first.
const levels = ['Beginner', 'Intermediate', 'Advanced'];

/// Health conditions common across all members.
const commonConditions = [
  'High cholesterol',
  'Diabetes',
  'Heart condition',
  'High blood pressure',
  'Asthma',
  'Thyroid',
  'Joint or back pain',
  'Recent surgery',
];

const femaleConditions = ['Pregnancy', 'PCOS / Hormonal', 'Postnatal recovery'];
const maleConditions = ['Hernia', 'Pelvic / Prostate issue'];
const otherConditions = ['Pregnancy', 'Hormonal / Endocrine'];

/// Health conditions shown for [gender] (never shows pregnancy for Male).
List<String> conditionsFor(String gender) => switch (gender) {
  'Female' => [...commonConditions, ...femaleConditions],
  'Male' => [...commonConditions, ...maleConditions],
  'Other' => [...commonConditions, ...otherConditions],
  _ => commonConditions,
};

/// All built-in health conditions.
const conditions = [
  ...commonConditions,
  'Pregnancy',
  'PCOS / Hormonal',
  'Postnatal recovery',
  'Hernia',
  'Pelvic / Prostate issue',
  'Hormonal / Endocrine',
];
const genders = ['Female', 'Male', 'Other'];

const _bench = Exercise('Bench press', 'Chest', 4, 8, 90, 'Shoulder blades tucked, feet planted, bar to mid-chest.');
const _incline = Exercise('Incline dumbbell press', 'Chest', 3, 10, 75, 'Stop when your elbows are just below the bench.');
const _pushup = Exercise('Push-up', 'Chest', 3, 12, 45, 'One straight line from head to heel.');
const _ohp = Exercise('Overhead press', 'Shoulders', 3, 8, 90, 'Squeeze your glutes so your lower back stays still.');
const _lateral = Exercise('Lateral raise', 'Shoulders', 3, 12, 45, 'Lead with the elbows and stop at shoulder height.');
const _dip = Exercise('Triceps pushdown', 'Arms', 3, 12, 45, 'Pin your elbows to your sides.');
const _curl = Exercise('Dumbbell curl', 'Arms', 3, 12, 45, 'Lower slowly for three counts.');
const _row = Exercise('Seated cable row', 'Back', 4, 10, 75, 'Pull with the elbows and pause at your ribs.');
const _pulldown = Exercise('Lat pulldown', 'Back', 3, 10, 75, 'Bring the bar to your collarbone, not behind your neck.');
const _deadlift = Exercise('Romanian deadlift', 'Legs', 3, 8, 90, 'Push your hips back and keep the bar on your thighs.');
const _squat = Exercise('Back squat', 'Legs', 4, 8, 120, 'Knees follow your toes. Brace before each rep.');
const _lunge = Exercise('Walking lunge', 'Legs', 3, 10, 60, 'Take a long step and drop the back knee straight down.');
const _plank = Exercise('Plank', 'Core', 3, 30, 45, 'Count seconds. Stop when your hips sag.');
const _deadbug = Exercise('Dead bug', 'Core', 3, 10, 45, 'Keep your lower back pressed to the floor.');

const exercises = [_bench, _incline, _pushup, _ohp, _lateral, _dip, _curl, _row, _pulldown, _deadlift, _squat, _lunge, _plank, _deadbug];

const workouts = [
  Workout(
    'first',
    'First week\nfull body',
    'Beginner',
    30,
    0,
    'Four simple moves. Leave feeling you could do more.',
    [_squat, _pushup, _row, _plank],
    aims: {'Lean', 'Fit'},
    helps: {'Diabetes', 'High cholesterol', 'High blood pressure'},
  ),
  Workout(
    'push',
    'Push day',
    'Intermediate',
    45,
    1,
    'Chest, shoulders and triceps, heavy to light.',
    [_bench, _ohp, _incline, _lateral, _dip],
    aims: {'Bulk', 'Fit'},
    avoid: {'Heart condition', 'High blood pressure', 'Recent surgery', 'Pregnancy'},
  ),
  Workout(
    'pull',
    'Pull day',
    'Intermediate',
    45,
    2,
    'Back and biceps with slow lowering.',
    [_pulldown, _row, _curl, _deadbug],
    aims: {'Bulk', 'Fit'},
    avoid: {'Recent surgery'},
  ),
  Workout(
    'legs',
    'Leg day',
    'Intermediate',
    50,
    3,
    'Squat, hinge and lunge. Warm up properly.',
    [_squat, _deadlift, _lunge, _plank],
    aims: {'Bulk', 'Lean'},
    avoid: {'Joint or back pain', 'Recent surgery', 'Pregnancy'},
  ),
  Workout(
    'short',
    'Twenty-minute\nrescue',
    'Beginner',
    20,
    4,
    'For days you nearly stayed home. It still counts.',
    [_pushup, _lunge, _plank],
    aims: {'Lean', 'Fit'},
    helps: {'Diabetes', 'High cholesterol', 'Thyroid'},
  ),
  Workout(
    'strong',
    'Heavy five',
    'Advanced',
    60,
    5,
    'Big lifts with long rests. Use a spotter.',
    [_squat, _bench, _deadlift, _ohp, _row],
    aims: {'Bulk'},
    avoid: {'Heart condition', 'High blood pressure', 'Joint or back pain', 'Recent surgery', 'Pregnancy', 'Asthma'},
  ),
];

const programs = [
  Program('Start strong', 'Beginner', 4, 3, 0, 'Learn the basic lifts and build the habit first.', ['first', 'short', 'first']),
  Program('Push pull legs', 'Intermediate', 8, 3, 1, 'One focus a day, every muscle every week.', ['push', 'pull', 'legs']),
  Program('Strength base', 'Advanced', 12, 4, 5, 'Heavy compound lifts with planned easy weeks.', ['strong', 'pull', 'legs', 'push']),
];

const techniques = [
  Technique('Squat depth', 'Beginner', 'Legs', [
    'Feet shoulder-width, toes slightly out.',
    'Breathe in and brace your stomach.',
    'Sit between your hips until thighs are level.',
    'Push the floor away to stand.',
  ], 'Heels lifting. Widen your stance or lower the weight.'),
  Technique('Bracing your core', 'Beginner', 'Core', [
    'Breathe into your belly, not your chest.',
    'Tighten as if about to be poked.',
    'Hold through the hard part of the rep.',
    'Breathe out at the top.',
  ], 'Sucking the stomach in. Push outward instead.'),
  Technique('Pull-up from zero', 'Intermediate', 'Back', [
    'Hang for 30 seconds.',
    'Pull your shoulders down without bending your arms.',
    'Jump up and lower for five seconds.',
    'Use a light band for full reps.',
  ], 'Kicking. Slow reps build the strength you need.'),
  Technique('Hip hinge', 'Intermediate', 'Legs', [
    'Soften your knees.',
    'Push your hips to the wall behind you.',
    'Stop when your hamstrings feel tight.',
    'Drive your hips forward.',
  ], 'Rounding the back. Shorten the movement.'),
];

const tips = [
  ('Add one rep before you add weight.', 'Small steps are easier to repeat.'),
  ('Warm up with the lift you are about to do.', 'Two light sets beat ten minutes of random stretching.'),
  ('Rest days are part of the plan.', 'Your weekly streak already allows for them.'),
  ('Pack your bag tonight.', 'Fewer decisions tomorrow makes turning up easier.'),
  ('Write down your last set.', 'Next week you will know exactly what to beat.'),
  ('A short session still counts.', 'Twenty minutes keeps the habit alive.'),
  ('Pain is not progress.', 'Stop if a joint hurts and ask your trainer.'),
];

/// Sample deals: product id to its usual price. The product price is the deal price.
const deals = {'p1': 2999, 'w6': 3499, 'g2': 2799, 'r1': 1199, 'e3': 1399};

const categories = ['Gym wear', 'Equipment', 'Weights', 'Safety & support', 'Nutrition', 'Supplements', 'Recovery & relief'];

/// Sample catalogue. Brands are invented and no lab results are claimed.
const products = [
  Product(
    'w1',
    'Training tee',
    'Sample Wear Co',
    'Gym wear',
    799,
    'Flat seams and a longer back that stays down on pull-ups.',
    'Everyday training',
    'Nothing to note',
  ),
  Product('w2', 'Lifting shorts', 'Northlane', 'Gym wear', 999, 'Stretch panel that does not bind at the bottom of a squat.', 'Leg days', 'Nothing to note'),
  Product(
    'e1',
    'Resistance band set',
    'Gripline',
    'Equipment',
    1199,
    'Five clear steps, so you can progress pull-ups slowly.',
    'Home and warm-ups',
    'Latex allergy',
  ),
  Product('e2', 'Skipping rope', 'Gripline', 'Equipment', 449, 'Adjustable length and a smooth bearing.', 'Warm-ups', 'Knee or ankle pain'),
  Product(
    'e3',
    'Exercise mat 8 mm',
    'Northlane',
    'Equipment',
    1099,
    'Firm enough for planks, thick enough for knees.',
    'Core and stretching',
    'Nothing to note',
  ),
  Product(
    'g1',
    'Hex dumbbell pair 5 kg',
    'Plateworks',
    'Weights',
    1899,
    'Hex ends do not roll and the handle is not slippery.',
    'Beginners at home',
    'Nothing to note',
  ),
  Product('g2', 'Kettlebell 12 kg', 'Plateworks', 'Weights', 2299, 'One-piece casting with a wide handle.', 'Swings and carries', 'Learn the hinge first'),
  Product(
    's1',
    'Lifting belt',
    'Holdfast',
    'Safety & support',
    1799,
    'Same width all round, which supports your brace evenly.',
    'Heavy squats and deadlifts',
    'High blood pressure: ask a doctor',
  ),
  Product(
    's2',
    'Wrist wraps',
    'Holdfast',
    'Safety & support',
    599,
    'Stiff enough to help, short enough to put on fast.',
    'Pressing',
    'Not a fix for wrist pain',
  ),
  Product(
    's3',
    'Knee sleeves',
    'Holdfast',
    'Safety & support',
    1499,
    'Warmth and light compression without slipping.',
    'Squats and lunges',
    'Recent knee injury: ask first',
  ),
  Product('n1', 'Peanut butter 1 kg', 'Plainly', 'Nutrition', 549, 'Peanuts only, with no added sugar or oil.', 'Easy calories', 'Peanut allergy'),
  Product('n2', 'Rolled oats 2 kg', 'Plainly', 'Nutrition', 399, 'Simple, filling and cheap per meal.', 'Breakfast', 'Coeliac disease'),
  Product(
    'p1',
    'Whey protein 1 kg',
    'Plainly',
    'Supplements',
    2499,
    'Short ingredient list. Batch test report to be added before launch.',
    'Missing protein from food',
    'Milk allergy or kidney disease',
  ),
  Product(
    'p2',
    'Creatine monohydrate 250 g',
    'Plainly',
    'Supplements',
    899,
    'Single ingredient, no blend. Batch test report to be added before launch.',
    'Regular strength training',
    'Kidney disease or under 18: ask a doctor',
  ),
  Product(
    'r1',
    'Foam roller',
    'Northlane',
    'Recovery & relief',
    899,
    'Medium firmness, which most people will keep using.',
    'Tight legs and back',
    'Do not roll on an injury',
  ),
  Product(
    'r2',
    'Hot and cold pack',
    'Holdfast',
    'Recovery & relief',
    349,
    'Reusable, with a cover so it never touches bare skin.',
    'Sore muscles',
    'Poor circulation or numb skin',
  ),
  Product(
    'r3',
    'Sports tape',
    'Holdfast',
    'Recovery & relief',
    299,
    'Tears by hand and peels off cleanly.',
    'Finger and wrist support',
    'Broken or sensitive skin',
  ),
  Product(
    'w3',
    'Training joggers',
    'Northlane',
    'Gym wear',
    1299,
    'Tapered leg that stays clear of pedals and plates.',
    'Warm-ups and travel',
    'Nothing to note',
  ),
  Product(
    'w4',
    'Support sports top',
    'Sample Wear Co',
    'Gym wear',
    1099,
    'Wide straps and firm support without underwire.',
    'High-impact sessions',
    'Check the size guide',
  ),
  Product('w5', 'Crew socks, 3 pairs', 'Northlane', 'Gym wear', 399, 'Padded heel and a cuff that does not slide.', 'Every day', 'Nothing to note'),
  Product('w6', 'Flat lifting shoes', 'Sample Wear Co', 'Gym wear', 2799, 'Thin, hard sole for a steady base.', 'Squats and deadlifts', 'Not for running'),
  Product(
    'e4',
    'Doorway pull-up bar',
    'Gripline',
    'Equipment',
    1499,
    'Wide contact pads spread the load on the frame.',
    'Home pull-ups',
    'Check your door frame first',
  ),
  Product('e5', 'Ab wheel', 'Gripline', 'Equipment', 599, 'Double wheel, so it does not tip sideways.', 'Core strength', 'Lower back pain'),
  Product('e6', 'Push-up handles', 'Northlane', 'Equipment', 549, 'Keeps wrists straight and grips on tiles.', 'Home chest work', 'Nothing to note'),
  Product(
    'g3',
    'Hex dumbbell pair 10 kg',
    'Plateworks',
    'Weights',
    3599,
    'Same handle as the 5 kg pair, so moving up feels familiar.',
    'Presses and rows',
    'Build up slowly',
  ),
  Product('g4', 'Weight plate 5 kg', 'Plateworks', 'Weights', 949, 'Rubber edge that is kinder to floors.', 'Home barbells', 'Check the bar diameter'),
  Product('g5', 'Adjustable ankle weights', 'Plateworks', 'Weights', 1199, 'Small steps, with straps that stay closed.', 'Leg raises', 'Not for running'),
  Product(
    's4',
    'Lifting straps',
    'Holdfast',
    'Safety & support',
    449,
    'Cotton that grips without cutting in.',
    'Heavy pulls',
    'Train your grip without them too',
  ),
  Product('s5', 'Training gloves', 'Holdfast', 'Safety & support', 699, 'Thin palm, so you still feel the bar.', 'Sore or sweaty hands', 'Nothing to note'),
  Product('s6', 'Barbell collars, pair', 'Plateworks', 'Safety & support', 499, 'One-hand lock that does not creep.', 'Any barbell work', 'Nothing to note'),
  Product('n3', 'Roasted chana 1 kg', 'Plainly', 'Nutrition', 299, 'Cheap protein and fibre that travels well.', 'Snacks', 'Nothing to note'),
  Product('n4', 'Mixed seeds 500 g', 'Plainly', 'Nutrition', 449, 'Unsalted and unroasted.', 'Breakfast bowls', 'Seed allergy'),
  Product('n5', 'Muesli, no added sugar 1 kg', 'Plainly', 'Nutrition', 599, 'Sweetened only by the fruit in it.', 'Quick breakfasts', 'Nut allergy'),
  Product(
    'p3',
    'Plant protein 1 kg',
    'Plainly',
    'Supplements',
    2299,
    'Pea and rice blend. Batch test report to be added before launch.',
    'Dairy-free diets',
    'Kidney disease: ask a doctor',
  ),
  Product(
    'p4',
    'Electrolyte sachets, 20',
    'Plainly',
    'Supplements',
    399,
    'Clear sodium amount on the front.',
    'Long, sweaty sessions',
    'High blood pressure: ask a doctor',
  ),
  Product('p5', 'Shaker bottle 700 ml', 'Gripline', 'Supplements', 349, 'Seals properly and comes apart for washing.', 'Daily use', 'Nothing to note'),
  Product('r4', 'Massage ball', 'Northlane', 'Recovery & relief', 249, 'Small and firm for feet and shoulders.', 'Tight spots', 'Do not press on an injury'),
  Product(
    'r5',
    'Warming balm',
    'Holdfast',
    'Recovery & relief',
    199,
    'Simple formula. Full ingredient list to be added before launch.',
    'Stiff muscles',
    'Broken or sensitive skin',
  ),
  Product(
    'r6',
    'Stretching strap',
    'Northlane',
    'Recovery & relief',
    399,
    'Loops let you ease into a stretch alone.',
    'Hamstrings and hips',
    'Nothing to note',
  ),
];
