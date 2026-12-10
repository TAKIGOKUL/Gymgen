"""Workout-day programmes built only from the library. (exercise, prescription)."""

PLANS = [
    dict(
        title='Beginner: full body, 3 days',
        level='Beginner',
        who='0-6 months of training, or back after a long break.',
        week='Mon: Day A  |  Wed: Day B  |  Fri: Day A  -  next week start with Day B',
        why='ACSM recommends 2-3 full-body sessions a week at 8-12 reps for novices [1]; training each muscle at least twice a week beats once [2]. Every exercise is a machine or a stable free weight, so form is learned safely while weights climb fast.',
        days=[
            ('Day A', [('Leg press', '3 x 10'), ('Dumbbell bench press', '3 x 10'), ('Wide-grip lat pulldown', '3 x 10'),
                       ('Seated leg curl', '2 x 12'), ('Seated dumbbell shoulder press', '2 x 10'), ('Cable crunch', '2 x 12')]),
            ('Day B', [('Goblet squat', '3 x 10'), ('Chest-supported machine row', '3 x 10'), ('Incline dumbbell press', '3 x 10'),
                       ('Dumbbell Romanian deadlift', '3 x 10'), ('Dumbbell lateral raise', '2 x 12'), ('Plank', '2 x 30 s')]),
        ],
        rules='Rest 90 s. When every set reaches the top of the rep range, add the smallest weight step next session.',
    ),
    dict(
        title='Intermediate: upper / lower, 4 days',
        level='Intermediate',
        who='About 6+ months of consistent training; beginner gains are slowing.',
        week='Mon: Upper A  |  Tue: Lower A  |  Thu: Upper B  |  Fri: Lower B',
        why='ACSM moves intermediates to 3-4 days with a wider rep range [1]. Each muscle is hit twice a week [2] for about 10-16 hard sets, in the range where hypertrophy keeps rising with volume [3, 4]. Barbell lifts enter for strength; stretch-biased picks for growth [9-11].',
        days=[
            ('Upper A', [('Barbell bench press', '4 x 6-8'), ('Barbell bent-over row', '4 x 8'), ('Seated dumbbell shoulder press', '3 x 10'),
                         ('Wide-grip lat pulldown', '3 x 10'), ('Incline dumbbell curl', '3 x 12'), ('Overhead cable triceps extension', '3 x 12')]),
            ('Lower A', [('Back squat', '4 x 6-8'), ('Romanian deadlift', '3 x 8'), ('Leg extension', '3 x 12'),
                         ('Seated leg curl', '3 x 12'), ('Standing calf raise', '4 x 10'), ('Hanging knee raise', '3 x 12')]),
            ('Upper B', [('Incline dumbbell press', '4 x 8-10'), ('Pull-up', '4 x 6-10'), ('Seated cable row', '3 x 10'),
                         ('Cable lateral raise', '3 x 15'), ('Bent-forward cable crossover', '3 x 12'), ('EZ-bar curl', '3 x 10'), ('Rope pushdown', '3 x 12')]),
            ('Lower B', [('Bulgarian split squat', '3 x 10'), ('Barbell hip thrust', '4 x 8-10'), ('Leg press', '3 x 12'),
                         ('Lying leg curl', '3 x 12'), ('Seated calf raise', '3 x 15'), ('Ab wheel rollout', '3 x 8')]),
        ],
        rules='Rest 2-3 min on the first lift, 90 s after. Stop 1-2 reps short of failure on barbell lifts; machines can go closer.',
    ),
    dict(
        title='Advanced: push / pull / legs, 6 days',
        level='Advanced',
        who='Years of training; needs more volume and periodised loading.',
        week='Mon: Push 1  |  Tue: Pull 1  |  Wed: Legs 1  |  Thu: Push 2  |  Fri: Pull 2  |  Sat: Legs 2  |  Sun: rest',
        why='ACSM places advanced lifters at 4-6 days with heavy (1-6 RM) work periodised alongside moderate loads [1]. Each muscle gets two sessions and 12-20 weekly sets, the range suggested for trained lifters [4]. Day 1 of each pair is heavy, day 2 is volume.',
        days=[
            ('Push 1 (heavy)', [('Barbell bench press', '5 x 5'), ('Standing barbell overhead press', '4 x 6'), ('Incline dumbbell press', '3 x 8-10'),
                                ('Cable lateral raise', '4 x 12-15'), ('Skull crusher', '3 x 10'), ('Overhead cable triceps extension', '3 x 12')]),
            ('Pull 1 (heavy)', [('Conventional deadlift', '4 x 3-5'), ('Weighted pull-up', '4 x 6'), ('Barbell bent-over row', '3 x 8'),
                                ('Reverse pec deck', '3 x 15'), ('Barbell curl', '3 x 8'), ('Hammer curl', '3 x 12')]),
            ('Legs 1 (heavy)', [('Back squat', '5 x 5'), ('Romanian deadlift', '4 x 8'), ('Leg press', '3 x 12'),
                                ('Seated leg curl', '3 x 12'), ('Standing calf raise', '4 x 10'), ('Hanging leg raise', '3 x 10')]),
            ('Push 2 (volume)', [('Incline barbell bench press', '4 x 8'), ('Seated dumbbell shoulder press', '3 x 10'), ('Pec deck fly', '3 x 12-15'),
                                 ('Weighted dip (chest lean)', '3 x 8'), ('Dumbbell lateral raise', '4 x 15'), ('Overhead dumbbell extension', '3 x 12')]),
            ('Pull 2 (volume)', [('Chest-supported machine row', '4 x 10'), ('Single-arm cable pulldown', '3 x 12'), ('Seated cable row', '3 x 12'),
                                 ('Face pull', '3 x 15'), ('Incline dumbbell curl', '3 x 12'), ('Bayesian cable curl', '3 x 12')]),
            ('Legs 2 (volume)', [('Front squat', '4 x 6'), ('Hack squat', '3 x 10'), ('Barbell hip thrust', '4 x 8'),
                                 ('Nordic hamstring curl', '3 x 5'), ('Leg extension', '3 x 15'), ('Seated calf raise', '4 x 15'), ('Ab wheel rollout', '3 x 10')]),
        ],
        rules='Every 4-6 weeks take a lighter week (half the sets). Rotate heavy lifts for variants when progress stalls.',
    ),
]

GUIDE = [
    # level, days/week, load, sets per muscle per week, rest, progression
    ('Beginner', '2-3 full-body', '8-12 reps (8-12 RM)', '6-10', '90 s - 2 min', 'Add weight whenever all sets hit the top of the range'),
    ('Intermediate', '3-4 (split)', '6-12 reps, some heavier', '10-16', '90 s - 2 min', 'Double progression; small weekly jumps'),
    ('Advanced', '4-6 (split)', '1-6 RM heavy + 6-15 volume', '12-20', '2-3 min heavy', 'Periodised blocks and planned lighter weeks'),
]
