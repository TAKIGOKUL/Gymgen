"""GymGen exercise library data. One row per exercise; every section of the
PDF (equipment, muscle groups, levels, workout days) is derived from this.

Fields: name | equipment | primary | secondary (comma) | level B/I/A | gains 1-3 | cue | refs
gains: 3 = top pick (best evidence for growth/strength in that muscle),
       2 = solid choice, 1 = accessory or skill/conditioning value.
"""

RAW = r"""
Barbell bench press|Barbell & rack|Chest|Triceps,Front delts|I|3|Shoulder blades pinned, bar to lower chest, feet driving.|5
Incline barbell bench press|Barbell & rack|Chest|Front delts,Triceps|I|3|30-45 degree bench; bar to upper chest.|
Dumbbell bench press|Dumbbells|Chest|Triceps,Front delts|B|3|Lower until a deep stretch at the chest; press up and slightly in.|
Incline dumbbell press|Dumbbells|Chest|Front delts,Triceps|B|3|Upper-chest bias; elbows about 45 degrees from the body.|
Dumbbell fly|Dumbbells|Chest|Front delts|I|2|Soft elbows, wide arc, stop at a comfortable stretch.|11
Machine chest press|Chest press machine|Chest|Triceps,Front delts|B|2|Seat so handles line up with mid-chest; machines grow muscle as well as free weights.|30
Pec deck fly|Pec deck|Chest|Front delts|B|3|Squeeze hands together, chest up; scored 98% of bench press activation.|5
Bent-forward cable crossover|Cable station|Chest|Front delts|I|3|Hinge slightly forward, hands meet below the chest; 93% of bench.|5
Low-to-high cable fly|Cable station|Chest|Front delts|B|2|Pulleys low, sweep up to eye level for the upper chest.|
Smith machine incline press|Smith machine|Chest|Front delts,Triceps|B|2|Fixed bar path makes heavy incline work safe without a spotter.|
Push-up|Bodyweight & mat|Chest|Triceps,Core|B|1|Body in one line; lowest chest activation of the ACE nine.|5
Deficit push-up|Bodyweight & mat|Chest|Triceps,Core|I|2|Hands on plates for a deeper stretch than the floor allows.|11
Weighted dip (chest lean)|Pull-up & dip station|Chest|Triceps,Front delts|A|2|Lean forward, elbows out; only when unweighted dips are easy.|
Pull-up|Pull-up & dip station|Back|Biceps,Rear delts|I|3|Full hang to chin over bar; drive elbows to the ribs.|
Chin-up|Pull-up & dip station|Back|Biceps|I|3|Palms toward you; more biceps, often easier than pull-ups.|
Weighted pull-up|Pull-up & dip station|Back|Biceps,Rear delts|A|3|Belt or dumbbell between feet once 10+ clean reps are possible.|
Assisted pull-up|Assisted pull-up machine|Back|Biceps|B|2|Use the least assistance that still allows full range.|
Wide-grip lat pulldown|Lat pulldown|Back|Biceps,Rear delts|B|3|Chest up, pull to the collarbone, full stretch at the top.|
Neutral-grip lat pulldown|Lat pulldown|Back|Biceps|B|2|Palms facing; elbows travel down and back.|
Single-arm cable pulldown|Cable station|Back|Biceps|I|2|Kneel side-on; long stretch overhead, elbow to hip.|11
Straight-arm cable pulldown|Cable station|Back|Rear delts,Core|I|2|Arms nearly straight; isolates the lats without biceps.|
Seated cable row|Cable station|Back|Biceps,Rear delts|B|3|Tall chest, reach forward for the stretch, row to the belly.|
Chest-supported machine row|Row machine|Back|Rear delts,Biceps|B|3|Chest on the pad removes lower-back strain.|
One-arm dumbbell row|Dumbbells|Back|Biceps,Rear delts|B|3|Knee and hand on the bench; pull the elbow toward the hip.|
Chest-supported dumbbell row|Dumbbells|Back|Rear delts,Biceps|B|2|Lie face down on an incline bench; row both dumbbells.|
Barbell bent-over row|Barbell & rack|Back|Lower back,Biceps,Rear delts|I|3|Hinge to about 45 degrees, flat back, bar to the navel.|
Pendlay row|Barbell & rack|Back|Lower back,Rear delts|A|2|Bar returns to the floor each rep; explosive pull.|
T-bar row|Landmine / T-bar|Back|Biceps,Rear delts|I|2|Close grip handle; keep the chest proud.|
Inverted row|Smith machine|Back|Biceps,Rear delts,Core|B|1|Bar at hip height, body straight; feet forward to make it harder.|
Conventional deadlift|Barbell & rack|Back|Glutes,Hamstrings,Traps,Forearms|A|3|Bar over mid-foot, brace hard, push the floor away.|1
Rack pull|Barbell & rack|Back|Traps,Glutes,Forearms|A|1|Partial deadlift from knee height for upper-back strength.|
Back extension (45 degree)|Back extension bench|Lower back|Glutes,Hamstrings|B|2|Hinge at the hips; round slightly for lower back, flat for glutes.|
Barbell shrug|Barbell & rack|Traps|Forearms|B|2|Straight up, pause at the top; no rolling.|
Dumbbell shrug|Dumbbells|Traps|Forearms|B|2|Dumbbells at the sides allow a freer path than a bar.|
Seated dumbbell shoulder press|Dumbbells|Shoulders|Triceps|B|3|Top front-delt pick in the ACE shoulder study.|6
Standing barbell overhead press|Barbell & rack|Shoulders|Triceps,Core,Traps|I|3|Glutes tight, bar path close to the face, head through at the top.|
Machine shoulder press|Shoulder press machine|Shoulders|Triceps|B|2|Handles start at shoulder height; press without arching.|
Arnold press|Dumbbells|Shoulders|Triceps|I|2|Rotate palms from facing you to facing forward as you press.|
Dumbbell lateral raise|Dumbbells|Shoulders|Traps|B|3|Lead with the elbows, raise to shoulder height, light weight.|
Cable lateral raise|Cable station|Shoulders||I|3|Cable behind the body keeps tension at the bottom stretch.|11
Machine lateral raise|Lateral raise machine|Shoulders||B|2|Pads on the forearms; easy to learn, easy to load.|
Seated bent-over rear delt raise|Dumbbells|Rear delts|Traps|B|2|One of the two top rear-delt picks in the ACE study.|6
45 degree incline row|Dumbbells|Rear delts|Back,Traps|I|2|Chest on an incline bench, elbows wide; top rear-delt pick.|6
Reverse pec deck|Pec deck|Rear delts|Traps|B|3|Face the pad, arms wide, sweep back without shrugging.|
Face pull|Cable station|Rear delts|Traps,Rotator cuff|B|2|Rope to the forehead, thumbs back; healthy-shoulder staple.|
Landmine press|Landmine / T-bar|Shoulders|Chest,Triceps,Core|I|2|Shoulder-friendly angled press, one arm at a time.|
Handstand push-up|Bodyweight & mat|Shoulders|Triceps,Core|A|2|Against a wall; requires strict overhead strength and balance.|
EZ-bar curl|EZ bar|Biceps|Forearms|B|3|Elbows pinned at the sides; the angled grip is easy on wrists.|
Barbell curl|Barbell & rack|Biceps|Forearms|B|2|Strict, no swinging; full lockout at the bottom.|
Dumbbell curl|Dumbbells|Biceps|Forearms|B|2|Turn the palm up as you lift.|
Incline dumbbell curl|Dumbbells|Biceps||I|3|Arms hang behind the body: biceps loaded in a long stretch.|11
Hammer curl|Dumbbells|Biceps|Forearms|B|2|Neutral grip builds the brachialis and brachioradialis.|
Preacher curl|EZ bar|Biceps||B|3|Arm on the pad stops cheating; slow at the bottom.|
Concentration curl|Dumbbells|Biceps||B|2|Highest biceps activation in the ACE biceps study.|8
Cable curl|Cable station|Biceps|Forearms|B|2|Constant tension through the whole range.|
Bayesian cable curl|Cable station|Biceps||I|3|Face away from the pulley; arm behind you for a loaded stretch.|11
Overhead cable triceps extension|Cable station|Triceps||I|3|Overhead position grew the triceps more than pushdowns.|10
Overhead dumbbell extension|Dumbbells|Triceps||B|3|One dumbbell held in both hands behind the head.|10
Rope pushdown|Cable station|Triceps||B|2|Elbows still; spread the rope at the bottom.|
Diamond push-up|Bodyweight & mat|Triceps|Chest|I|2|Top triceps exercise in the ACE triceps study.|7
Skull crusher|EZ bar|Triceps||I|3|Lower the bar behind the head for a bigger stretch.|
Close-grip bench press|Barbell & rack|Triceps|Chest,Front delts|I|2|Shoulder-width grip, elbows tucked.|
Bench dip|Bodyweight & mat|Triceps|Chest|B|1|Hands on a bench; stop if the front of the shoulder pinches.|
Upright dip|Pull-up & dip station|Triceps|Chest,Front delts|I|2|Torso upright to bias the triceps.|
Dumbbell kickback|Dumbbells|Triceps||B|1|High activation in ACE, but a short loaded range.|7
Back squat|Barbell & rack|Quads|Glutes,Adductors,Core|I|3|Brace, sit between the hips, depth at least to parallel; grows glutes as well as hip thrusts.|1,31
Front squat|Barbell & rack|Quads|Glutes,Core|A|3|Elbows high, upright torso; needs wrist and ankle mobility.|
Goblet squat|Dumbbells|Quads|Glutes,Core|B|2|Dumbbell at the chest teaches squat depth and posture.|
Leg press|Leg press|Quads|Glutes,Adductors|B|3|Lower until hips start to tuck; never lock the knees.|
Hack squat|Hack squat machine|Quads|Glutes|B|3|Deep, guided squat; the best quad builder for many lifters.|
Smith machine squat|Smith machine|Quads|Glutes|B|2|Feet slightly forward; fixed path, no balance demand.|
Leg extension|Leg extension machine|Quads||B|3|Full range, slow at the bottom; the deep-bend half grows the quads most.|11,33
Bulgarian split squat|Dumbbells|Quads|Glutes,Adductors|I|3|Rear foot on a bench; long stride for glutes, short for quads.|
Walking lunge|Dumbbells|Quads|Glutes|I|2|Long steps, back knee kisses the floor.|
Step-up|Dumbbells|Quads|Glutes|B|2|Box at knee height; drive through the front heel.|
Sissy squat|Bodyweight & mat|Quads||A|2|Knees forward, hips straight; huge quad stretch.|
Pistol squat|Bodyweight & mat|Quads|Glutes,Core|A|1|Single-leg squat to full depth; strength and balance skill.|
Romanian deadlift|Barbell & rack|Hamstrings|Glutes,Lower back|I|3|Push hips back, soft knees, bar slides down the thighs.|
Dumbbell Romanian deadlift|Dumbbells|Hamstrings|Glutes,Lower back|B|3|Same hinge with lighter, easier-to-learn loading.|
Seated leg curl|Leg curl machine|Hamstrings||B|3|Hips flexed stretch the hamstrings: more growth than lying curls.|9
Lying leg curl|Leg curl machine|Hamstrings|Calves|B|2|Hips pressed into the pad, curl to the glutes.|9
Nordic hamstring curl|Bodyweight & mat|Hamstrings||A|3|Lower slowly from kneeling; very strong, injury-protective eccentric.|
Good morning|Barbell & rack|Hamstrings|Lower back,Glutes|A|2|Bar on the back, hinge with a flat spine.|
Kettlebell swing|Kettlebell|Glutes|Hamstrings,Core,Lower back|I|1|Explosive hip snap; power and conditioning more than size.|
Barbell hip thrust|Barbell & rack|Glutes|Hamstrings|I|3|Upper back on the bench, chin tucked, full lockout. Squats grow glutes about as well.|31
Machine hip thrust|Hip thrust machine|Glutes|Hamstrings|B|2|Same pattern without setting up a barbell.|
Glute bridge|Bodyweight & mat|Glutes|Hamstrings|B|1|Floor version to learn hip extension.|
Hip abduction machine|Hip abduction machine|Glutes||B|2|Lean forward slightly to target the upper glutes.|
Cable glute kickback|Cable station|Glutes|Hamstrings|B|1|Ankle strap; kick back without arching the lower back.|
Sumo deadlift|Barbell & rack|Glutes|Quads,Adductors,Back|A|2|Wide stance, knees out, chest up.|
Standing calf raise|Calf raise machine|Calves||B|3|Pause in the deep stretch; reps in the stretched half grew calves about twice as much.|11,34
Seated calf raise|Seated calf machine|Calves||B|2|Bent knee shifts work to the soleus.|
Leg press calf raise|Leg press|Calves||B|2|Balls of the feet on the plate edge.|
Single-leg dumbbell calf raise|Dumbbells|Calves||B|2|On a step, one leg, full range.|
Hip adduction machine|Hip adduction machine|Adductors||B|2|Controlled squeeze; helps squat and lunge strength.|
Copenhagen plank|Bodyweight & mat|Adductors|Core|I|1|Top leg on a bench; protects against groin strains.|
Cable crunch|Cable station|Core||B|3|Kneel, round the spine down; loadable like any muscle.|
Plank|Bodyweight & mat|Core|Shoulders|B|1|Glutes and abs tight; quality over time.|
Side plank|Bodyweight & mat|Core|Glutes|B|1|Obliques and lateral stability.|
Dead bug|Bodyweight & mat|Core||B|1|Lower back pressed down while limbs move.|
Pallof press|Cable station|Core||B|2|Press out and resist the cable pulling you round.|
Hanging knee raise|Pull-up & dip station|Core|Forearms|I|2|Curl the pelvis up; no swinging.|
Hanging leg raise|Pull-up & dip station|Core|Forearms|A|3|Straight legs to the bar or above parallel.|
Ab wheel rollout|Bodyweight & mat|Core|Back,Shoulders|I|3|Roll out with a hollow body; only as far as you can control.|
Decline sit-up|Adjustable bench|Core||I|2|Hold a plate across the chest to add load.|
Dragon flag|Adjustable bench|Core||A|2|Whole body rigid, lowered from the shoulders.|
Farmer's carry|Dumbbells|Forearms|Traps,Core|B|2|Heavy dumbbells, tall posture, short quick steps.|
Wrist curl|Dumbbells|Forearms||B|1|Forearms on the bench, curl the wrists up.|
Rowing machine intervals|Rowing machine|Conditioning|Back,Quads|B|1|Legs, then back, then arms; 250 m hard, 1 min easy.|
Assault bike sprints|Air bike|Conditioning|Quads|I|1|10-20 s all-out, long easy recovery.|
Sled push|Sled|Conditioning|Quads,Glutes,Calves|I|2|Low body angle, drive the legs; no eccentric soreness.|
Battle ropes|Battle ropes|Conditioning|Shoulders,Core|B|1|Alternating waves for 20-30 s.|
"""

LEVEL = {'B': 'Beginner', 'I': 'Intermediate', 'A': 'Advanced'}

# Muscle -> day types it belongs to.
DAYS = {
    'Chest': ['Push', 'Upper'], 'Shoulders': ['Push', 'Upper'], 'Triceps': ['Push', 'Upper'],
    'Back': ['Pull', 'Upper'], 'Rear delts': ['Pull', 'Upper'], 'Biceps': ['Pull', 'Upper'], 'Traps': ['Pull', 'Upper'],
    'Forearms': ['Pull', 'Upper'], 'Lower back': ['Pull', 'Lower'],
    'Quads': ['Legs', 'Lower'], 'Hamstrings': ['Legs', 'Lower'], 'Glutes': ['Legs', 'Lower'],
    'Calves': ['Legs', 'Lower'], 'Adductors': ['Legs', 'Lower'],
    'Core': ['Any day'], 'Conditioning': ['Any day'], 'Power': ['Any day'], 'Mobility': ['Any day'],
}
from expansion import GROUPS as _G  # noqa: E402
DAYS.update(_G)

MUSCLE_ORDER = ['Chest', 'Back', 'Lower back', 'Traps', 'Shoulders', 'Rear delts', 'Rotator cuff', 'Biceps', 'Triceps', 'Forearms', 'Neck',
                'Quads', 'Hamstrings', 'Glutes', 'Adductors', 'Hip flexors', 'Calves', 'Shins', 'Core', 'Obliques', 'Power', 'Mobility', 'Conditioning']


def load():
    from expansion import EMG, MORE, PURPOSE_ADD, TRAINING, WEAK
    from progression import BRIDGES
    from purposes import EXTRA, PURPOSES
    out = []
    for line in (RAW.strip() + '\n' + EXTRA.strip() + '\n' + BRIDGES.strip() + '\n' + MORE.strip()).splitlines():
        name, eq, prim, sec, lvl, gains, cue, refs = line.split('|')
        days = list(DAYS[prim])
        if name in ('Conventional deadlift', 'Rack pull'):
            days = ['Pull', 'Legs', 'Lower']
        if name == 'Sumo deadlift':
            days = ['Legs', 'Lower', 'Pull']
        if prim not in ('Core', 'Conditioning', 'Power', 'Mobility', 'Obliques'):
            days.append('Full body')
        out.append(dict(name=name, equipment=eq, primary=prim, secondary=[s for s in sec.split(',') if s],
                        level=LEVEL[lvl], gains=int(gains), cue=cue, refs=[int(r) for r in refs.split(',') if r], days=days))
    names = {e['name'] for e in out}
    for e in out:
        e['purposes'] = [p['key'] for p in PURPOSES if e['name'] in p['names'] or e['name'] in PURPOSE_ADD.get(p['key'], [])]
        r = set(e['refs'])
        e['evidence'] = 'Training study' if r & TRAINING else 'Activation (EMG)' if r & EMG else 'Weak / sponsored' if r & WEAK else 'Coaching practice'
        # Any solid lift builds muscle too, even when it is not a top pick.
        if not e['purposes'] and e['gains'] >= 2 and e['primary'] not in ('Power', 'Mobility', 'Conditioning'):
            e['purposes'] = ['Build muscle']
    for p in PURPOSES:
        missing = [n for n in p['names'] + PURPOSE_ADD.get(p['key'], []) if n not in names]
        assert not missing, (p['key'], missing)
    return out


REFS = {
    1: 'American College of Sports Medicine (2009). Progression models in resistance training for healthy adults. Med Sci Sports Exerc 41(3):687-708. pubmed.ncbi.nlm.nih.gov/19204579',
    2: 'Schoenfeld BJ, Ogborn D, Krieger JW (2016). Effects of resistance training frequency on measures of muscle hypertrophy: a systematic review and meta-analysis. Sports Med 46:1689-1697. pubmed.ncbi.nlm.nih.gov/27102172',
    3: 'Schoenfeld BJ, Ogborn D, Krieger JW (2017). Dose-response relationship between weekly resistance training volume and increases in muscle mass. J Sports Sci 35(11):1073-1082.',
    4: 'Baz-Valle E, et al. (2022). A systematic review of the effects of different resistance training volumes on muscle hypertrophy. J Hum Kinet 81:199-210. pubmed.ncbi.nlm.nih.gov/35291645',
    5: 'American Council on Exercise (2012). ACE-sponsored research: top 3 most effective chest exercises (EMG, University of Wisconsin-La Crosse). acefitness.org',
    6: 'American Council on Exercise (2015). Dynamite delts: ACE research identifies top shoulder exercises. acefitness.org',
    7: 'American Council on Exercise. ACE study reveals best triceps exercises (EMG). acefitness.org',
    8: 'American Council on Exercise (2009). ACE study reveals best biceps exercises (EMG). acefitness.org',
    9: 'Maeo S, et al. (2021). Greater hamstrings muscle hypertrophy but similar damage protection after training at long versus short muscle lengths. Med Sci Sports Exerc 53(4):825-837.',
    10: 'Maeo S, et al. (2023). Triceps brachii hypertrophy is substantially greater after elbow extension training performed in the overhead versus neutral arm position. Eur J Sport Sci 23(7):1240-1250.',
    11: 'Wolf M, et al. (2023). Partial vs full range of motion resistance training: a systematic review and meta-analysis; and Stronger by Science review of stretch-mediated hypertrophy. strongerbyscience.com/stretch-mediated-hypertrophy',
}
