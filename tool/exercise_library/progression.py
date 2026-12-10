"""The progression path: 3 levels x 3 stages, movement ladders with small
bridges, a sample week per stage, medical-condition guidance and the four
routines (warm-up, stretching, mobility, yoga).

Every exercise name used here is validated against the library at build time.
"""
from urllib.parse import quote_plus

# Bridge exercises that make each step on a ladder small. Same format as data.RAW.
BRIDGES = r"""
Incline push-up|Bodyweight & mat|Chest|Triceps,Core|B|1|Hands on a bench or bar; lower the bar each week until the floor.|
Split squat|Dumbbells|Quads|Glutes|B|2|Feet stay planted; drop the back knee straight down. Before lunges.|
Negative pull-up|Pull-up & dip station|Back|Biceps|B|2|Jump or step to the top, lower yourself over 3-5 s. The bridge to pull-ups.|
Box squat|Barbell & rack|Quads|Glutes,Hamstrings|I|2|Sit back to a box at parallel, pause, stand. Teaches barbell squat depth.|
Trap bar deadlift|Trap bar|Glutes|Quads,Hamstrings,Back,Traps|I|3|Stand inside the bar; more upright and easier to learn than a straight-bar deadlift.|
"""

STAGES = [
    # code, name, weeks, days/week, split, sets x reps, effort (reps in reserve), weekly sets/muscle, cardio, move up when
    ('B1', 'Foundations', '1-4', '2', 'Full body', '1-2 x 12-15', '3-4 left', '3-4',
     '2 x 20 min easy', 'You have trained 8 sessions and every move feels controlled.'),
    ('B2', 'Habit', '5-8', '3', 'Full body', '2 x 10-12', '2-3 left', '6-8',
     '2 x 20-25 min', 'Three sessions a week for 4 weeks; weights rising most sessions.'),
    ('B3', 'First free weights', '9-14', '3', 'Full body A / B', '2-3 x 8-12', '2 left', '8-10',
     '2-3 x 25 min', 'Goblet squat and dumbbell bench with good form at about 1/3 of body weight per hand (bench) and per bell (squat).'),
    ('I1', 'Lower intermediate', 'month 4-5', '3-4', 'Upper / lower', '3 x 8-12', '1-2 left', '10-12',
     '2 x 25-30 min', 'Barbell squat and bench learned; 3 negative pull-ups of 5 s each.'),
    ('I2', 'Intermediate', 'month 6-8', '4', 'Upper / lower', 'Main lift 4 x 5-8, rest 3 x 8-12', '1-2 left', '12-14',
     '2 x 30 min, 1 interval session', 'First strict pull-up; squat about body weight for 5.'),
    ('I3', 'Upper intermediate', 'month 9-12', '4-5', 'Upper / lower + weak-point day', '3-4 x 6-12, double progression', '0-2 left', '14-16',
     '2-3 sessions', 'Progress has slowed to monthly; you recover from 5 days a week.'),
    ('A1', 'Lower advanced', 'year 2', '5', 'Push / pull / legs + upper / lower', 'Heavy 4 x 4-6, volume 3 x 8-15', '0-2 left', '14-18',
     '2-3 sessions', 'Deadlift learned with a coach; planned 4-week blocks completed.'),
    ('A2', 'Advanced', 'year 2-3', '6', 'Push / pull / legs x 2', 'Heavy 5 x 3-5, volume 3-4 x 8-15', '0-1 left on isolation', '16-20',
     '2-3 sessions, 1 interval', 'Several block cycles with steady, small gains.'),
    ('A3', 'Upper advanced', 'year 3+', '5-6', 'Block periodisation', '1-5 RM blocks + volume blocks', 'Planned per block', '12-20 (varies by block)',
     'As the goal needs', 'This is the top stage: keep cycling blocks and deloads.'),
]

# Movement ladders: (exercise, stage it unlocks at). Each step is small.
LADDERS = {
    'Squat': [('Leg press', 'B1'), ('Goblet squat', 'B2'), ('Smith machine squat', 'B3'), ('Box squat', 'I1'), ('Back squat', 'I2'),
              ('Belt squat', 'B3'), ('Pendulum squat', 'I1'), ('Hack squat', 'I2'), ('Front squat', 'A1'), ('Barbell jump squat', 'A3')],
    'Hinge': [('Back extension (45 degree)', 'B1'), ('Glute bridge', 'B1'), ('Kettlebell deadlift', 'B1'), ('Cable pull-through', 'B2'),
              ('Dumbbell Romanian deadlift', 'B2'), ('Machine hip thrust', 'B3'), ('Single-leg Romanian deadlift', 'I1'), ('Glute-ham raise', 'A2'),
              ('Romanian deadlift', 'I1'), ('Trap bar deadlift', 'I2'), ('Barbell hip thrust', 'I2'), ('Conventional deadlift', 'A1'),
              ('Good morning', 'A2'), ('Hang power clean', 'A3')],
    'Single leg': [('Step-up', 'B2'), ('Split squat', 'B2'), ('Reverse lunge', 'B3'), ('Walking lunge', 'I1'), ('Bulgarian split squat', 'I1'), ('Cossack squat', 'I3'),
                   ('Sissy squat', 'A2'), ('Pistol squat', 'A3')],
    'Push (horizontal)': [('Machine chest press', 'B1'), ('Incline push-up', 'B1'), ('Dumbbell bench press', 'B2'), ('Push-up', 'B3'),
                          ('Incline dumbbell press', 'B3'), ('Barbell bench press', 'I1'), ('Incline barbell bench press', 'I2'),
                          ('Close-grip bench press', 'I3'), ('Weighted dip (chest lean)', 'A1'), ('Deficit push-up', 'A1')],
    'Push (vertical)': [('Machine shoulder press', 'B1'), ('Seated dumbbell shoulder press', 'B2'), ('Landmine press', 'I1'), ('Arnold press', 'I1'),
                        ('Pike push-up', 'I2'), ('Standing barbell overhead press', 'I2'), ('Push press', 'I3'), ('Handstand push-up', 'A3')],
    'Pull (horizontal)': [('Chest-supported machine row', 'B1'), ('Seated cable row', 'B1'), ('Suspension row', 'B2'), ('One-arm dumbbell row', 'B2'), ('Inverted row', 'B3'),
                          ('T-bar row', 'I1'), ('Barbell bent-over row', 'I2'), ('Pendlay row', 'A1')],
    'Pull (vertical)': [('Wide-grip lat pulldown', 'B1'), ('Assisted pull-up', 'B2'), ('Negative pull-up', 'B3'), ('Chin-up', 'I1'),
                        ('Pull-up', 'I2'), ('Weighted pull-up', 'A1'), ('Muscle-up', 'A3')],
    'Core': [('Dead bug', 'B1'), ('Bird dog', 'B1'), ('Plank', 'B1'), ('Pallof press', 'B2'), ('Side plank', 'B2'), ('Cable crunch', 'B3'), ('Hanging knee raise', 'I1'),
             ('Hollow body hold', 'I1'), ('Ab wheel rollout', 'I2'), ('Hanging leg raise', 'A1'), ('L-sit', 'A2'), ('Dragon flag', 'A3')],
    'Rotation': [('Suitcase carry', 'B2'), ('Cable woodchop', 'B3'), ('Landmine rotation', 'I2'), ('Hanging oblique knee raise', 'I2'),
                 ('Medicine ball rotational throw', 'I3')],
    'Shoulder health': [('Band pull-apart', 'B1'), ('Side-lying external rotation', 'B1'), ('Face pull', 'B2'), ('Cable external rotation', 'B2'),
                        ('Incline Y-raise', 'B3'), ('Cuban press', 'I2')],
    'Power': [('Medicine ball slam', 'B3'), ('Box jump', 'I1'), ('Kettlebell swing', 'I1'), ('Kettlebell clean', 'I2'), ('Broad jump', 'I2'), ('Push press', 'I3'),
              ('Kettlebell snatch', 'A2'),
              ('Hang power clean', 'A3'), ('Depth jump', 'A3')],
    'Carry & conditioning': [('Incline treadmill walk', 'B1'), ('Elliptical', 'B1'), ('Rowing machine intervals', 'B1'), ("Farmer's carry", 'B2'),
                             ('Stair climber', 'B2'), ('Jump rope', 'B3'), ('Battle ropes', 'B3'), ('Sled push', 'I1'),
                             ('Assault bike sprints', 'I2'), ('Treadmill sprints', 'A1')],
}

# A sample week per stage. (day, [(exercise, prescription)]).
WEEKS = {
    'B1': [('Day 1 and Day 2 (same session)', [('Leg press', '2 x 12-15'), ('Machine chest press', '2 x 12-15'), ('Wide-grip lat pulldown', '2 x 12-15'),
                                                ('Back extension (45 degree)', '1 x 12-15'), ('Machine shoulder press', '1 x 12-15'), ('Dead bug', '2 x 8 / side')])],
    'B2': [('Day A', [('Goblet squat', '2 x 10-12'), ('Dumbbell bench press', '2 x 10-12'), ('Seated cable row', '2 x 10-12'),
                      ('Dumbbell Romanian deadlift', '2 x 10-12'), ('Pallof press', '2 x 10 / side')]),
           ('Day B', [('Leg press', '2 x 10-12'), ('Seated dumbbell shoulder press', '2 x 10-12'), ('Assisted pull-up', '2 x 8-10'),
                      ('Step-up', '2 x 10 / leg'), ('Side plank', '2 x 20 s / side')])],
    'B3': [('Day A', [('Smith machine squat', '3 x 8-10'), ('Dumbbell bench press', '3 x 8-12'), ('One-arm dumbbell row', '3 x 10'),
                      ('Machine hip thrust', '2 x 10-12'), ('Dumbbell lateral raise', '2 x 12-15'), ('Cable crunch', '2 x 12')]),
           ('Day B', [('Goblet squat', '3 x 10'), ('Incline dumbbell press', '3 x 8-12'), ('Negative pull-up', '3 x 3 (5 s down)'),
                      ('Dumbbell Romanian deadlift', '3 x 10'), ('Split squat', '2 x 10 / leg'), ('Medicine ball slam', '3 x 5')])],
    'I1': [('Upper A', [('Barbell bench press', '3 x 8-10'), ('T-bar row', '3 x 10'), ('Seated dumbbell shoulder press', '3 x 10'),
                        ('Chin-up', '3 x 3-6 (assist if needed)'), ('EZ-bar curl', '2 x 12'), ('Rope pushdown', '2 x 12')]),
           ('Lower A', [('Box squat', '3 x 8'), ('Romanian deadlift', '3 x 8-10'), ('Walking lunge', '2 x 10 / leg'),
                        ('Seated leg curl', '3 x 12'), ('Standing calf raise', '3 x 12'), ('Hanging knee raise', '3 x 10')]),
           ('Upper B (optional 4th day)', [('Incline dumbbell press', '3 x 10'), ('Seated cable row', '3 x 10'), ('Landmine press', '3 x 10 / arm'),
                                           ('Wide-grip lat pulldown', '3 x 10'), ('Face pull', '2 x 15')])],
    'I2': [('Upper A', [('Barbell bench press', '4 x 5-8'), ('Barbell bent-over row', '3 x 8'), ('Standing barbell overhead press', '3 x 6-8'),
                        ('Pull-up', '3 x max (3-8)'), ('Incline dumbbell curl', '2 x 12'), ('Overhead dumbbell extension', '2 x 12')]),
           ('Lower A', [('Back squat', '4 x 5-8'), ('Romanian deadlift', '3 x 8'), ('Bulgarian split squat', '2 x 10 / leg'),
                        ('Seated leg curl', '3 x 12'), ('Standing calf raise', '3 x 12'), ('Ab wheel rollout', '3 x 8')]),
           ('Upper B', [('Incline barbell bench press', '3 x 8-10'), ('Chest-supported machine row', '3 x 10'), ('Cable lateral raise', '3 x 15'),
                        ('Chin-up', '3 x 6-8'), ('Bent-forward cable crossover', '2 x 12'), ('Rope pushdown', '2 x 12')]),
           ('Lower B', [('Trap bar deadlift', '4 x 5'), ('Hack squat', '3 x 10'), ('Barbell hip thrust', '3 x 8-10'),
                        ('Lying leg curl', '3 x 12'), ('Box jump', '3 x 4'), ('Pallof press', '2 x 10 / side')])],
    'I3': [('Upper A', [('Barbell bench press', '4 x 5-6'), ('Pull-up', '4 x 6-8'), ('Push press', '3 x 5'), ('Barbell bent-over row', '3 x 8'),
                        ('Bayesian cable curl', '3 x 12'), ('Skull crusher', '3 x 10')]),
           ('Lower A', [('Back squat', '4 x 5-6'), ('Romanian deadlift', '3 x 8'), ('Leg extension', '3 x 12'), ('Seated leg curl', '3 x 12'),
                        ('Standing calf raise', '4 x 10'), ('Hanging knee raise', '3 x 12')]),
           ('Upper B', [('Incline barbell bench press', '3 x 8'), ('Close-grip bench press', '3 x 8'), ('Seated cable row', '3 x 10'),
                        ('Cable lateral raise', '4 x 15'), ('Reverse pec deck', '3 x 15'), ('Overhead cable triceps extension', '3 x 12')]),
           ('Lower B', [('Trap bar deadlift', '4 x 4-5'), ('Bulgarian split squat', '3 x 8 / leg'), ('Barbell hip thrust', '3 x 8'),
                        ('Cossack squat', '2 x 8 / side'), ('Broad jump', '3 x 3'), ('Ab wheel rollout', '3 x 10')]),
           ('Weak-point day (optional)', [('Incline dumbbell curl', '3 x 12'), ('Overhead dumbbell extension', '3 x 12'),
                                          ('Dumbbell lateral raise', '3 x 15'), ('Seated calf raise', '3 x 15'), ("Farmer's carry", '3 x 30 m')])],
    'A1': [('Push (heavy)', [('Barbell bench press', '4 x 4-6'), ('Standing barbell overhead press', '3 x 6'), ('Weighted dip (chest lean)', '3 x 6-8'),
                             ('Cable lateral raise', '4 x 12-15'), ('Skull crusher', '3 x 10')]),
           ('Pull (heavy)', [('Conventional deadlift', '3 x 3-5 (coach)'), ('Weighted pull-up', '4 x 5'), ('Pendlay row', '3 x 6'),
                             ('Face pull', '3 x 15'), ('Barbell curl', '3 x 8')]),
           ('Legs (heavy)', [('Back squat', '4 x 4-6'), ('Romanian deadlift', '3 x 8'), ('Leg press', '3 x 12'), ('Seated leg curl', '3 x 12'),
                             ('Hanging leg raise', '3 x 8')]),
           ('Upper (volume)', [('Incline dumbbell press', '3 x 10'), ('Chest-supported machine row', '3 x 12'), ('Deficit push-up', '3 x 12'),
                               ('Wide-grip lat pulldown', '3 x 12'), ('Incline dumbbell curl', '3 x 12'), ('Overhead cable triceps extension', '3 x 12')]),
           ('Lower (volume)', [('Front squat', '3 x 6-8 (learn)'), ('Barbell hip thrust', '3 x 10'), ('Bulgarian split squat', '3 x 10 / leg'),
                               ('Lying leg curl', '3 x 12'), ('Standing calf raise', '4 x 12')])],
    'A2': [('Push 1 (heavy)', [('Barbell bench press', '5 x 3-5'), ('Standing barbell overhead press', '4 x 5'), ('Incline dumbbell press', '3 x 8-10'),
                               ('Cable lateral raise', '4 x 15'), ('Skull crusher', '3 x 10')]),
           ('Pull 1 (heavy)', [('Conventional deadlift', '4 x 3-5'), ('Weighted pull-up', '4 x 5'), ('Barbell bent-over row', '3 x 8'),
                               ('Reverse pec deck', '3 x 15'), ('Hammer curl', '3 x 12')]),
           ('Legs 1 (heavy)', [('Back squat', '5 x 3-5'), ('Romanian deadlift', '4 x 6-8'), ('Sissy squat', '3 x 10'), ('Seated leg curl', '3 x 12'),
                               ('Standing calf raise', '4 x 10')]),
           ('Push 2 (volume)', [('Incline barbell bench press', '4 x 8'), ('Weighted dip (chest lean)', '3 x 8-10'), ('Pec deck fly', '3 x 15'),
                                ('Dumbbell lateral raise', '4 x 15'), ('Overhead dumbbell extension', '3 x 12')]),
           ('Pull 2 (volume)', [('Single-arm cable pulldown', '3 x 12'), ('Chest-supported machine row', '4 x 10'), ('Face pull', '3 x 15'),
                                ('Bayesian cable curl', '3 x 12'), ('Hanging leg raise', '3 x 10')]),
           ('Legs 2 (volume)', [('Front squat', '4 x 6'), ('Hack squat', '3 x 10'), ('Good morning', '3 x 8'), ('Nordic hamstring curl', '3 x 5'),
                                ('Seated calf raise', '4 x 15')])],
    'A3': [('Strength block day (x2 a week)', [('Back squat', '5 x 2-3 at 85-90%'), ('Barbell bench press', '5 x 2-3 at 85-90%'),
                                               ('Weighted pull-up', '4 x 3-5'), ('Hang power clean', '5 x 2 at 70-80%')]),
           ('Volume block day (x2 a week)', [('Front squat', '4 x 8'), ('Incline dumbbell press', '4 x 10'), ('Pendlay row', '4 x 8'),
                                             ('Nordic hamstring curl', '3 x 6'), ('Dragon flag', '3 x 5')]),
           ('Power day (x1-2 a week)', [('Depth jump', '3 x 5'), ('Barbell jump squat', '4 x 3 at about 30%'), ('Push press', '4 x 3'),
                                        ('Handstand push-up', '3 x 5'), ('Pistol squat', '3 x 5 / leg')])],
}

STAGE_ORDER = [s[0] for s in STAGES]

MEDICAL = [
    # condition, what helps, avoid or modify, good swaps, refs
    ('Before anything', 'Fill in a PAR-Q (Physical Activity Readiness Questionnaire) at joining. Anyone with a heart, lung or metabolic condition, '
     'or symptoms, gets doctor clearance first.',
     'Stop at once and seek help for chest pain, unusual breathlessness, dizziness, fainting or palpitations.', 'Start at B1 regardless of fitness.', [18]),
    ('High blood pressure', 'Cardio 5-7 days a week plus lifting 2-3 days (2-4 sets x 8-12 of each major muscle). Lifting lowers blood pressure about as much as cardio.',
     'No breath-holding (Valsalva): breathe out on the effort. Avoid max-effort singles and long isometric holds if pressure is uncontrolled.',
     'Machines and dumbbells at 8-12 reps instead of heavy barbell singles.', [19]),
    ('Type 2 diabetes', 'Cardio plus lifting lowers blood sugar (A1C) more than either alone; lifting improves insulin sensitivity. Supervised training helps adherence.',
     'Drink well and avoid training in heat. Check blood sugar before and after hard intervals; carry fast sugar if on insulin. Check feet if neuropathy.',
     'Seated or chest-supported machines if feet are numb; cycling or rowing instead of running.', [20]),
    ('Low back pain (chronic)', 'Exercise helps; strengthening the back of the body (hips, glutes, back extensors) beat general exercise for pain and function over 12-16 weeks.',
     'Avoid sudden heavy loading and long rounded-back flexion while it is irritable. Progress load slowly; mild discomfort that settles in 24 h is fine.',
     'Back extension (45 degree), hip thrust, Romanian deadlift (light), dead bug, Pallof press, chest-supported rows.', [21, 22]),
    ('Knee pain / osteoarthritis', 'Guidelines treat strength training as core treatment for knee osteoarthritis; the best dose is not settled, so steady progression matters most.',
     'Skip deep loaded knee bends and jumping while painful; keep pain at 3/10 or below during and after.',
     'Leg press (short range), box squat to a high box, step-up to a low box, leg extension, seated leg curl, bike.', [23]),
    ('Shoulder impingement / pain', 'Rotator-cuff and shoulder-blade strengthening is recommended; it should not be "no pain, no gain".',
     'Avoid painful overhead pressing, behind-the-neck work and upright rows; limit wide-grip dips.',
     'Landmine press, face pull, chest-supported row, neutral-grip pulldown, push-up on handles.', [24]),
    ('Osteoporosis / low bone density', 'Weight-bearing, resistance, posture and balance work, built up gradually; a physiotherapist should design the plan.',
     'Avoid loaded forward spinal bending and twisting (sit-ups, toe touches, heavy good mornings) and max-effort tests.',
     'Leg press, goblet squat (shallow), wall push-up, chest-supported row, back extension, side plank.', [25]),
    ('Pregnancy', 'Walking, cycling, resistance training and stretching are considered safe and beneficial in an uncomplicated pregnancy, with medical approval.',
     'Limit long flat-on-the-back exercise after the first trimester, contact and fall-risk activities, and very heavy lifting. Stop with bleeding, pain or dizziness.',
     'Incline bench instead of flat, seated machines, side-lying and standing work, bike.', [26]),
    ('Overweight / obesity', 'Calorie control plus exercise works best; cardio cuts fat, lifting keeps muscle. Joint-friendly cardio first.',
     'Limit jumping and long runs early; protect knees and back with machines.',
     'Bike, rower, sled push, leg press, machine chest press, lat pulldown.', [16, 17]),
]

ROUTINES = [
    dict(name='Warm-up (RAMP, 8-10 min)', why='Raise, Activate, Mobilise, Potentiate. Dynamic moves before training improve range, force and power; '
         'long static stretches beforehand slightly reduce strength and power, so keep holds short [27, 28].',
         steps=[('Raise', 'Bike, rower or brisk walk', '3 min easy to moderate'), ('Activate', 'Glute bridge', '1 x 12'),
                ('Activate', 'Band pull-apart', '1 x 15'), ('Mobilise', "World's greatest stretch", '4 / side'),
                ('Mobilise', 'Leg swings (front and side)', '10 / direction'), ('Mobilise', 'Arm circles', '10 / direction'),
                ('Potentiate', 'Ramp-up sets of the first lift', '2-3 lighter sets: 50%, 70%, 85%'),
                ('Potentiate', 'Box jump or medicine ball slam (power days)', '2 x 3')]),
    dict(name='Stretching (after training, 6-8 min)', why='Static stretching after training, or on its own, builds flexibility. '
         'Strength training through full range builds it about as well [15].',
         steps=[('Lower', 'Standing quad stretch', '30 s / side'), ('Lower', 'Kneeling hip flexor stretch', '30 s / side'),
                ('Lower', 'Seated hamstring stretch', '30 s / side'), ('Lower', 'Figure-4 glute stretch', '30 s / side'),
                ('Lower', 'Calf stretch against a wall', '30 s / side'), ('Upper', 'Doorway chest stretch', '30 s'),
                ('Upper', 'Cross-body shoulder stretch', '30 s / side'), ('Upper', 'Overhead triceps stretch', '30 s / side')]),
    dict(name='Mobility flow (10 min, any day)', why='Moves each joint through its full range with control. Pair with full-range lifting [15].',
         steps=[('Spine', 'Cat-cow', '10 slow reps'), ('Spine', 'Thoracic open book', '8 / side'), ('Hips', '90/90 hip switch', '8 / side'),
                ('Hips', 'Deep squat hold', '3 x 20 s'), ('Ankles', 'Knee-to-wall ankle rocks', '10 / side'),
                ('Shoulders', 'Wall slides', '10'), ('Shoulders', 'Band dislocates', '10'), ('Whole body', "World's greatest stretch", '4 / side')]),
    dict(name='Yoga (20 min beginner flow)', why='Yoga gives modest short-term relief of back pain and disability and helps flexibility and balance; '
         'evidence quality is low to moderate, so use it alongside strength training, not instead [29].',
         steps=[('Centre', "Child's pose", '1 min'), ('Centre', 'Cat-cow', '1 min'), ('Flow', 'Sun salutation A', '3 rounds'),
                ('Standing', 'Warrior I', '30 s / side'), ('Standing', 'Warrior II', '30 s / side'), ('Standing', 'Triangle pose', '30 s / side'),
                ('Standing', 'Tree pose', '30 s / side'), ('Floor', 'Downward-facing dog', '1 min'), ('Floor', 'Cobra pose', '3 x 15 s'),
                ('Floor', 'Bridge pose', '3 x 20 s'), ('Floor', 'Supine spinal twist', '1 min / side'), ('Rest', 'Savasana', '3 min')]),
]

REFS = {
    18: 'Warburton DER, et al. The PAR-Q+ and ePARmed-X+: evidence-based physical activity readiness screening (2011). eparmedx.com',
    19: 'American College of Sports Medicine. Exercise for the prevention and treatment of hypertension (Pescatello et al.; ACSM Pronouncement 2019). acsm.org/exercise-hypertension',
    20: 'Kanaley JA, et al. (2022). Exercise/physical activity in individuals with type 2 diabetes: a consensus statement from the ACSM. Med Sci Sports Exerc 54(2):353-368. acsm.org/exercise-recommendations-type-2-diabetes',
    21: 'Hayden JA, et al. (2021). Exercise therapy for chronic low back pain. Cochrane Database Syst Rev. pubmed.ncbi.nlm.nih.gov/34580864',
    22: 'Fernandez-Rodriguez R, et al. / Posterior-chain resistance training compared to general exercise and walking for chronic low back pain: systematic review and meta-analysis (2021). Sports Med Open. ncbi.nlm.nih.gov/pmc/articles/PMC7940464',
    23: 'Resistance training for knee osteoarthritis: network meta-analysis (2025) and dose meta-regression (2025). ncbi.nlm.nih.gov/pmc/articles/PMC12821314 ; PMC12050247',
    24: 'Hospital for Special Surgery. Rehabilitation clinical guidelines: shoulder impingement (non-operative); Harvard Health, How to treat shoulder impingement. hss.edu ; health.harvard.edu',
    25: 'New Jersey Department of Human Services. Osteoporosis exercise guide (safe exercise for bone health). nj.gov/humanservices/doas/documents/OsteoExercise.pdf',
    26: 'American College of Obstetricians and Gynecologists (2020). Physical activity and exercise during pregnancy and the postpartum period. Committee Opinion No. 804. acog.org',
    27: 'Behm DG, Chaouachi A (2011). A review of the acute effects of static and dynamic stretching on performance. Eur J Appl Physiol. pubmed.ncbi.nlm.nih.gov/21373870 ; Simic L, et al. (2013) meta-analysis, pubmed.ncbi.nlm.nih.gov/22316148',
    28: 'Opplert J, Babault N (2018). Acute effects of dynamic stretching on muscle flexibility and performance. Sports Med. pubmed.ncbi.nlm.nih.gov/29063454',
    29: 'Cramer H, et al. (2013). A systematic review and meta-analysis of yoga for low back pain. Clin J Pain. pubmed.ncbi.nlm.nih.gov/23246998 ; Wieland LS, et al. (2022) Cochrane review, pubmed.ncbi.nlm.nih.gov/36398843',
}


def video(name, kind='exercise'):
    """A YouTube search for a form demo. Search links never go stale; the
    gym can swap in its own chosen video later."""
    q = f'{name} yoga pose how to' if kind == 'yoga' else f'how to do {name} proper form'
    return 'https://www.youtube.com/results?search_query=' + quote_plus(q)


def stage_of(e, ladder_stage):
    """Each exercise's stage: its ladder rung if it has one, else by level and equipment."""
    if e['name'] in ladder_stage:
        return ladder_stage[e['name']]
    eq, lvl = e['equipment'].lower(), e['level']
    machine = any(k in eq for k in ('machine', 'leg press', 'pec deck', 'lat pulldown', 'cable'))
    if lvl == 'Beginner':
        return 'B1' if machine and 'cable' not in eq else ('B2' if machine or 'dumbbell' in eq else 'B3')
    if lvl == 'Intermediate':
        if e['primary'] in ('Power', 'Conditioning', 'Mobility') or e['gains'] == 1:
            return 'I3'
        return 'I2' if 'barbell' in eq or 'ez bar' in eq else 'I1'
    if e['primary'] in ('Power',) or e['name'] in ('Dragon flag', 'Handstand push-up', 'Pistol squat'):
        return 'A3'
    return 'A2' if e['name'] in ('Front squat', 'Nordic hamstring curl', 'Sissy squat', 'Good morning', 'Sumo deadlift') else 'A1'
