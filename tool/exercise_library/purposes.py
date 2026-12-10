"""Training purposes: what each goal needs, dosed per level, and the exercises
that serve it best. Names must exist in data.RAW (checked at build time)."""

# Extra exercises that power and mobility need. Same format as data.RAW.
EXTRA = r"""
Box jump|Plyo box|Power|Quads,Glutes,Calves|B|2|Jump up, land softly in a half squat, step down. Low box first.|14
Broad jump|Bodyweight & mat|Power|Glutes,Quads,Hamstrings|I|2|Swing the arms, jump far, stick the landing for a second.|14
Medicine ball slam|Medicine ball|Power|Core,Back,Shoulders|B|1|Reach tall, slam through the floor with the whole body.|
Medicine ball chest pass|Medicine ball|Power|Chest,Triceps,Core|B|1|Explosive throw to a wall from the chest; catch and repeat.|
Push press|Barbell & rack|Power|Shoulders,Triceps,Quads|I|2|Short dip, drive with the legs, press the bar overhead.|13
Barbell jump squat|Barbell & rack|Power|Quads,Glutes,Calves|A|2|About 30% of your squat max; jump as high as possible.|13
Hang power clean|Barbell & rack|Power|Traps,Glutes,Hamstrings,Back|A|3|Bar from mid-thigh, explosive hip snap, catch on the shoulders.|13
Depth jump|Plyo box|Power|Quads,Calves,Glutes|A|2|Step off a low box, rebound up instantly; very high impact.|14
Cossack squat|Bodyweight & mat|Mobility|Adductors,Quads,Glutes|I|1|Side lunge deep into one hip, other leg straight, heel down.|15
"""

PURPOSES = [
    dict(
        key='Build muscle', icon='Hypertrophy',
        aim='Bigger muscles. Volume and effort matter most; load can be light or heavy.',
        rule='Any load from about 6 to 30 reps grows muscle if sets end close to failure (0-3 reps left) [12]. 10-20 hard sets per muscle a week [3, 4], each muscle twice a week [2]. Favour exercises that load the muscle stretched [9-11].',
        dose={'Beginner': '2-3 sets x 8-12, 2 reps in reserve, 60-90 s rest, 6-10 sets/muscle/week',
              'Intermediate': '3-4 sets x 6-15, 1-2 reps in reserve, 90 s - 2 min rest, 10-16 sets/muscle/week',
              'Advanced': '3-5 sets x 5-30, 0-1 reps in reserve on isolation, 2-3 min rest on compounds, 12-20 sets/muscle/week'},
        names=['Incline dumbbell press', 'Dumbbell bench press', 'Pec deck fly', 'Barbell bench press', 'Bent-forward cable crossover',
               'Wide-grip lat pulldown', 'Seated cable row', 'Chest-supported machine row', 'One-arm dumbbell row', 'Pull-up', 'Barbell bent-over row',
               'Seated dumbbell shoulder press', 'Dumbbell lateral raise', 'Cable lateral raise', 'Reverse pec deck',
               'EZ-bar curl', 'Preacher curl', 'Incline dumbbell curl', 'Bayesian cable curl',
               'Overhead dumbbell extension', 'Overhead cable triceps extension', 'Skull crusher',
               'Leg press', 'Hack squat', 'Leg extension', 'Back squat', 'Bulgarian split squat',
               'Seated leg curl', 'Dumbbell Romanian deadlift', 'Romanian deadlift', 'Barbell hip thrust',
               'Standing calf raise', 'Cable crunch', 'Front squat', 'Nordic hamstring curl'],
    ),
    dict(
        key='Get stronger', icon='Strength',
        aim='Lift more weight. Heavy sets on the same lifts you want to be strong in.',
        rule='Heavy loads (about 80-100% of max, 1-6 reps) build maximal strength best, especially on the lift you test [12]; ACSM places this after a moderate-load base [1]. Long rests keep every set heavy.',
        dose={'Beginner': '3 sets x 6-8 on machines and dumbbells, add weight every session, 2 min rest',
              'Intermediate': '3-5 sets x 4-6 on the main lift, then 2-3 accessory sets x 8-10, 2-3 min rest',
              'Advanced': '3-6 sets x 1-5 at 80-95% of max, periodised in blocks, 3-5 min rest'},
        names=['Machine chest press', 'Dumbbell bench press', 'Wide-grip lat pulldown', 'Leg press', 'Hack squat', 'Goblet squat',
               'Seated dumbbell shoulder press', 'Dumbbell Romanian deadlift',
               'Barbell bench press', 'Incline barbell bench press', 'Close-grip bench press', 'Back squat', 'Standing barbell overhead press',
               'Romanian deadlift', 'Barbell bent-over row', 'Pull-up', 'Chin-up', 'Barbell hip thrust',
               'Conventional deadlift', 'Sumo deadlift', 'Front squat', 'Weighted pull-up', 'Weighted dip (chest lean)', 'Pendlay row'],
    ),
    dict(
        key='Lose fat', icon='Fat loss',
        aim='Less fat, keep the muscle. Eating less does the losing; training decides what is lost.',
        rule='Aerobic and combined training cut fat mass more than lifting alone, while lifting is what keeps or adds lean mass [16]; calorie restriction plus exercise ranks best overall [17]. So: keep lifting heavy-ish, add cardio, eat in a small deficit.',
        dose={'Beginner': '3 full-body sessions of 6-8 big moves, 2-3 sets x 10-12, plus 2-3 x 20-30 min brisk cardio',
              'Intermediate': '4 lifting days in supersets (60 s rest), plus 2 interval sessions (8-10 x 30 s hard / 60 s easy)',
              'Advanced': 'Keep the strength programme, cut 1/3 of accessory volume, add 3-4 cardio sessions, 1-2 of them intervals'},
        names=['Goblet squat', 'Leg press', 'Dumbbell bench press', 'Seated cable row', 'Wide-grip lat pulldown', 'Dumbbell Romanian deadlift',
               'Step-up', "Farmer's carry", 'Rowing machine intervals', 'Battle ropes', 'Medicine ball slam',
               'Walking lunge', 'Bulgarian split squat', 'Kettlebell swing', 'Sled push', 'Assault bike sprints', 'Back squat', 'Pull-up',
               'Conventional deadlift', 'Barbell jump squat'],
    ),
    dict(
        key='Muscular endurance', icon='Endurance',
        aim='Keep going longer: more reps, less rest, without the muscle giving out.',
        rule='Light loads for high reps (15-25+) with short rests build local endurance; the evidence suggests time under fatigue, not a magic rep count, drives it [12].',
        dose={'Beginner': '2-3 sets x 15-20, 30-60 s rest, circuits of 4-6 moves',
              'Intermediate': '3 sets x 15-25 or 40-60 s timed sets, 30 s rest, density blocks',
              'Advanced': 'EMOM and AMRAP circuits, 20-30+ reps, minimal rest, mixed with conditioning'},
        names=['Push-up', 'Inverted row', 'Goblet squat', 'Leg press', 'Wide-grip lat pulldown', 'Seated cable row', 'Step-up', 'Plank', 'Side plank',
               'Dead bug', 'Face pull', 'Dumbbell lateral raise', 'Cable crunch', 'Single-leg dumbbell calf raise', 'Rowing machine intervals', 'Battle ropes',
               'Walking lunge', 'Kettlebell swing', 'Sled push', 'Diamond push-up', 'Hanging knee raise', 'Copenhagen plank',
               'Pistol squat', 'Hanging leg raise', 'Handstand push-up'],
    ),
    dict(
        key='Power & athleticism', icon='Power',
        aim='Fast and explosive: jump higher, sprint faster, hit harder.',
        rule='Weightlifting and plyometrics improve jump, sprint and power about equally [13]; optimal load is exercise-specific: light (about 30% of max) for jump squats, heavy (70%+) for cleans [13]. Jump programmes work best past 10 weeks and 20 sessions [14]. Always fresh, never to failure.',
        dose={'Beginner': '3-4 sets x 3-5 explosive reps at the start of a session, 2 min rest; 40-60 low jumps a week',
              'Intermediate': '4-5 sets x 3 (push press, broad jumps), full rest; pair a heavy lift with a jump (complex training)',
              'Advanced': '5-6 sets x 1-3 cleans at 70-85%, jump squats at about 30%, depth jumps 3 x 5, 2-3 min rest'},
        names=['Box jump', 'Medicine ball slam', 'Medicine ball chest pass', 'Broad jump', 'Push press', 'Kettlebell swing', 'Sled push',
               'Hang power clean', 'Barbell jump squat', 'Depth jump', 'Pendlay row'],
    ),
    dict(
        key='Mobility & joint health', icon='Mobility',
        aim='Move freely and stay injury-free. Strength through full range is mobility.',
        rule='Full-range strength training improves range of motion as much as stretching does [15]. Slow lowering into deep positions, plus anti-rotation core work and rotator-cuff and hamstring prehab, protects joints [9].',
        dose={'Beginner': '2 sets x 10-12 slow reps (3 s down) through full range, as a warm-up or finisher',
              'Intermediate': '2-3 sets x 8-12 with a 2 s pause at the deepest point',
              'Advanced': 'Loaded stretches and eccentrics (Nordics, sissy squats), 2-3 sets x 5-8, twice a week'},
        names=['Goblet squat', 'Dumbbell Romanian deadlift', 'Face pull', 'Dead bug', 'Pallof press', 'Back extension (45 degree)', 'Side plank',
               'Glute bridge', 'Hip adduction machine', 'Step-up',
               'Deficit push-up', 'Cossack squat', 'Copenhagen plank', 'Bulgarian split squat', 'Incline dumbbell curl', 'Overhead dumbbell extension',
               'Nordic hamstring curl', 'Sissy squat', 'Pistol squat', 'Front squat'],
    ),
]

REFS = {
    12: 'Schoenfeld BJ, Grgic J, Van Every DW, Plotkin DL (2021). Loading recommendations for muscle strength, hypertrophy, and local endurance: a re-examination of the repetition continuum. Sports 9(2):32. ncbi.nlm.nih.gov/pmc/articles/PMC7927075',
    13: 'Weightlifting vs traditional resistance and plyometric training: systematic review and meta-analysis (2022), and peak-power load meta-analysis, Sports Med (2015). link.springer.com/article/10.1007/s40279-021-01627-2',
    14: 'de Villarreal ES, Kellis E, Kraemer WJ, Izquierdo M (2009). Determining variables of plyometric training for improving vertical jump height performance: a meta-analysis. J Strength Cond Res 23(2):495-506. pubmed.ncbi.nlm.nih.gov/19197203',
    15: 'Afonso J, et al. (2021). Strength training versus stretching for improving range of motion: a systematic review and meta-analysis. Healthcare 9(4):427. pubmed.ncbi.nlm.nih.gov/33917036',
    16: 'Comparison of concurrent, resistance, or aerobic training on body fat loss: a systematic review and meta-analysis (2023). ncbi.nlm.nih.gov/pmc/articles/PMC12107660',
    17: 'Network meta-analysis of 78 trials: calorie restriction plus exercise most effective for weight and fat loss while keeping lean mass (2024). pubmed.ncbi.nlm.nih.gov/39275322',
}
