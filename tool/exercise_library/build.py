import json
import os
import sys
from collections import OrderedDict

from reportlab.lib.colors import HexColor, white
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (BaseDocTemplate, CondPageBreak, Flowable, Frame, KeepTogether, NextPageTemplate,
                                PageBreak, PageTemplate, Paragraph, Spacer, Table, TableStyle)

sys.path.insert(0, os.path.dirname(__file__))
from data import MUSCLE_ORDER, REFS, load  # noqa: E402
from plans import GUIDE, PLANS  # noqa: E402
from purposes import PURPOSES, REFS as PREFS  # noqa: E402
from expansion import REFS as XREFS  # noqa: E402

REFS = {**REFS, **PREFS, **XREFS}

# Usage: python3 tool/exercise_library/build.py OUT.pdf OUT.json   (needs: pip install reportlab)
# Fonts are static Archivo instances (OFL) named uniquely so PDF viewers keep the weights apart.
T = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'fonts')
pdfmetrics.registerFont(TTFont('A', f'{T}/archivo-r.ttf'))
pdfmetrics.registerFont(TTFont('AS', f'{T}/archivo-s.ttf'))
pdfmetrics.registerFont(TTFont('AB', f'{T}/archivo-b.ttf'))

INK, MUTED = HexColor('#12251A'), HexColor('#55655A')
LEAF, SIG, BASE, NIGHT, ABYSS = HexColor('#2C6B20'), HexColor('#66E048'), HexColor('#0E3A12'), HexColor('#080D09'), HexColor('#060906')
PAGE, SURF, MIST, CREAM = HexColor('#EDF5E8'), HexColor('#DCEBD3'), HexColor('#D6F2CB'), HexColor('#EEF6EA')
LV = {'Beginner': (HexColor('#D6F2CB'), HexColor('#2C6B20')),
      'Intermediate': (HexColor('#FFEED2'), HexColor('#85500A')),
      'Advanced': (HexColor('#FFE3DD'), HexColor('#A8200D'))}

W, H = A4
M = 16 * mm
EX = load()
BY = {e['name']: e for e in EX}


def st(name, font='A', size=9, lead=None, color=INK, **kw):
    return ParagraphStyle(name, fontName=font, fontSize=size, leading=lead or size * 1.3, textColor=color, **kw)


H1 = st('h1', 'AB', 24, 28, spaceAfter=4)
H2 = st('h2', 'AB', 14, 18, LEAF, spaceBefore=10, spaceAfter=5)
H3 = st('h3', 'AS', 11, 14, spaceBefore=6, spaceAfter=3)
BODY = st('b', 'A', 9.5, 13.5)
SMALL = st('s', 'A', 8, 10.5, MUTED)
CELL = st('c', 'A', 8, 10.2)
CELLB = st('cb', 'AS', 8.4, 10.5)
CELLM = st('cm', 'A', 7.4, 9.4, MUTED)
HEAD = st('hd', 'AS', 7.6, 9.5, white)


class Pill(Flowable):
    def __init__(self, level):
        super().__init__()
        self.level = level
        self.w, self.h = 19 * mm, 4.6 * mm

    def wrap(self, *_):
        return self.w, self.h

    def draw(self):
        bg, fg = LV[self.level]
        c = self.canv
        c.setFillColor(bg)
        c.roundRect(0, 0, self.w, self.h, self.h / 2, stroke=0, fill=1)
        c.setFillColor(fg)
        c.setFont('AS', 6.6)
        c.drawCentredString(self.w / 2, 1.45 * mm, self.level)


class Dots(Flowable):
    def __init__(self, n):
        super().__init__()
        self.n = n

    def wrap(self, *_):
        return 12 * mm, 3.4 * mm

    def draw(self):
        c = self.canv
        for i in range(3):
            c.setFillColor(LEAF if i < self.n else SURF)
            c.circle(1.5 * mm + i * 3.6 * mm, 1.7 * mm, 1.35 * mm, stroke=0, fill=1)


def grad(c, x0, y0, x1, y1, cols, stops=None):
    c.saveState()
    p = c.beginPath()
    p.rect(min(x0, x1), min(y0, y1), abs(x1 - x0) or W, abs(y1 - y0) or H)
    c.linearGradient(x0, y0, x1, y1, cols, stops, extend=True)
    c.restoreState()


def page_bg(c, doc):
    c.saveState()
    c.setFillColor(PAGE)
    c.rect(0, 0, W, H, stroke=0, fill=1)
    # Soft lime haze from the top right, mint from the bottom left.
    c.radialGradient(W, H, 140 * mm, [HexColor('#CBEABB'), PAGE], extend=False)
    c.restoreState()
    c.saveState()
    # Header band: hub green sinking into black.
    p = c.beginPath()
    p.rect(0, H - 11 * mm, W, 11 * mm)
    c.clipPath(p, stroke=0, fill=0)
    c.linearGradient(0, H, W, H - 11 * mm, [LEAF, BASE, ABYSS], [0, 0.55, 1])
    c.restoreState()


def page_text(c, doc):
    """Drawn after the page's content, so the section name is current."""
    c.setFillColor(CREAM)
    c.setFont('AB', 9)
    c.drawString(M, H - 7 * mm, 'GymGen')
    c.setFont('A', 8)
    c.setFillColor(HexColor('#A9C9A0'))
    c.drawString(M + 15 * mm, H - 7 * mm, getattr(doc, 'label', 'Exercise Library'))
    c.drawRightString(W - M, H - 7 * mm, getattr(doc, 'section', ''))
    c.setFillColor(MUTED)
    c.setFont('A', 7.5)
    c.drawRightString(W - M, 8 * mm, str(doc.page))
    c.drawString(M, 8 * mm, getattr(doc, 'footer', 'Education only - not medical advice. Learn new lifts with a coach.'))


def cover_bg(c):
    """Primary green sinking through the hub into oily black."""
    c.saveState()
    c.linearGradient(0, H, W, 0, [HexColor('#2E7D1F'), BASE, NIGHT, ABYSS], [0, 0.35, 0.7, 1], extend=True)
    c.restoreState()


def cover(c, doc):
    cover_bg(c)
    # The plate, as on the welcome screen.
    cx, cy = W * 0.72, H * 0.66
    groove = HexColor('#36852A')
    for r, col in [(78, SIG), (67, groove), (64.5, SIG), (47, groove), (44.5, SIG), (24, BASE), (12.5, HexColor('#4CAE38'))]:
        c.setFillColor(col)
        c.circle(cx, cy, r * mm, stroke=0, fill=1)
    c.setFillColor(CREAM)
    c.setFont('AB', 13)
    c.drawString(M + 4, H * 0.36, 'GymGen')
    c.setFont('AB', 46)
    c.drawString(M, H * 0.36 - 20 * mm, 'Exercise')
    c.drawString(M, H * 0.36 - 37 * mm, 'Library')
    c.setFont('A', 12)
    c.setFillColor(HexColor('#BFD8B6'))
    c.drawString(M + 2, H * 0.36 - 50 * mm, 'Equipment, muscle groups, purposes, workout days')
    c.drawString(M + 2, H * 0.36 - 56 * mm, 'and levels, ranked by the evidence for gains.')
    eq = len({e['equipment'] for e in EX})
    stats = [(str(len(EX)), 'exercises'), (str(eq), 'equipment types'), (str(len(PURPOSES)), 'purposes'), ('3', 'programmes')]
    x = M + 2
    for n, label in stats:
        c.setFillColor(SIG)
        c.setFont('AB', 22)
        c.drawString(x, 30 * mm, n)
        c.setFillColor(HexColor('#BFD8B6'))
        c.setFont('A', 9)
        c.drawString(x, 24 * mm, label)
        x += 44 * mm


class Doc(BaseDocTemplate):
    def __init__(self, path):
        super().__init__(path, pagesize=A4, leftMargin=M, rightMargin=M, topMargin=18 * mm, bottomMargin=15 * mm,
                         title='GymGen Exercise Library', author='GymGen')
        fr = Frame(M, 15 * mm, W - 2 * M, H - 33 * mm, id='f', leftPadding=0, rightPadding=0, topPadding=0, bottomPadding=0)
        self.addPageTemplates([PageTemplate('cover', [Frame(0, 0, W, H)], onPage=cover),
                               PageTemplate('body', [fr], onPage=page_bg, onPageEnd=page_text)])
        self.section = ''

    def afterFlowable(self, f):
        if isinstance(f, Section):
            self.section = f.title


class Section(Flowable):
    """Invisible marker: names the section in the running header."""
    def __init__(self, title):
        super().__init__()
        self.title = title

    def wrap(self, *_):
        return 0, 0

    def draw(self):
        pass


def table(rows, widths, header=True, zebra=True, extra=None):
    t = Table(rows, colWidths=widths, repeatRows=1 if header else 0)
    s = [('VALIGN', (0, 0), (-1, -1), 'MIDDLE'), ('LEFTPADDING', (0, 0), (-1, -1), 5), ('RIGHTPADDING', (0, 0), (-1, -1), 4),
         ('TOPPADDING', (0, 0), (-1, -1), 3.2), ('BOTTOMPADDING', (0, 0), (-1, -1), 3.2)]
    if header:
        s += [('BACKGROUND', (0, 0), (-1, 0), BASE), ('TOPPADDING', (0, 0), (-1, 0), 4), ('BOTTOMPADDING', (0, 0), (-1, 0), 4)]
    for i in range(1 if header else 0, len(rows)):
        s.append(('BACKGROUND', (0, i), (-1, i), white if (i % 2 or not zebra) else HexColor('#F5FAF2')))
    s.append(('LINEBELOW', (0, 1 if header else 0), (-1, -1), 0.3, HexColor('#D3E3CB')))
    s += extra or []
    t.setStyle(TableStyle(s))
    return t


def P(text, style=CELL):
    return Paragraph(text, style)


def refs(e):
    return (' <font color="#2C6B20">[' + ', '.join(map(str, e['refs'])) + ']</font>') if e['refs'] else ''


def intro(story):
    story += [Section('How to use'), Paragraph('How to read this library', H1),
              Paragraph('Every exercise below is one row of the same data set, viewed five ways: by the <b>equipment</b> it needs, by the '
                        '<b>muscle group</b> it trains (an exercise can appear in several groups: its primary muscle and what it also works), '
                        'by the <b>purpose</b> it serves, by the <b>workout days</b> it fits, by <b>level</b>, and inside three ready programmes. Studies are cited in brackets '
                        'and listed at the end.', BODY), Spacer(1, 6)]
    story.append(Paragraph('Levels', H2))
    lv = [[P('Level', HEAD), P('What it means', HEAD), P('Typical examples', HEAD)],
          [Pill('Beginner'), P('Machines and stable free weights. Little balance or coordination needed; the movement is guided or '
                               'self-limiting, so a missed rep is safe. Learnable in one session.'), P('Leg press, lat pulldown, dumbbell bench, seated leg curl')],
          [Pill('Intermediate'), P('Free-weight compounds that need bracing and a learned technique, bodyweight moves that need a strength base, '
                                   'and deep loaded stretches. Best after about 6 months of steady training [1].'), P('Back squat, bench press, pull-up, Romanian deadlift')],
          [Pill('Advanced'), P('High skill, high spinal load or high relative strength: heavy pulls from the floor, Olympic-style positions, '
                               'weighted calisthenics and eccentric-only work. Coach first.'), P('Deadlift, front squat, Nordic curl, weighted pull-up')]]
    story.append(table(lv, [24 * mm, 100 * mm, 54 * mm]))
    story.append(Paragraph('Gains rating', H2))
    g = [[P('Rating', HEAD), P('Meaning', HEAD)],
         [Dots(3), P('<b>Top pick.</b> Highest muscle activation in EMG comparisons [5-8], or the best measured growth in training studies, usually because '
                     'the muscle is loaded in a long, stretched position [9-11]; easy to overload progressively.')],
         [Dots(2), P('<b>Solid.</b> Trains the muscle well; a good swap when equipment is busy or a top pick does not suit your joints.')],
         [Dots(1), P('<b>Accessory.</b> Useful for warm-ups, skill, conditioning or joint health, but a weaker driver of size or strength on its own.')]]
    story.append(table(g, [24 * mm, 154 * mm]))
    story.append(Paragraph('How much, how often', H2))
    rows = [[P(h, HEAD) for h in ('Level', 'Days / week', 'Reps', 'Hard sets / muscle / week', 'Rest', 'Progression')]]
    for r in GUIDE:
        rows.append([Pill(r[0])] + [P(x) for x in r[1:]])
    story.append(table(rows, [24 * mm, 24 * mm, 34 * mm, 30 * mm, 22 * mm, 44 * mm]))
    story.append(Spacer(1, 5))
    story.append(Paragraph('Days and loads follow the ACSM progression model [1]. Training each muscle at least twice a week grows it more than once [2]; '
                           'growth rises with weekly sets [3], with 12-20 sets suggested for trained lifters [4]. Count a set as "hard" when it ends within '
                           'about 3 reps of failure; going all the way to failure adds no extra growth [32]. Rest more than 60 s between sets (no extra benefit past about 90 s) [36]. '
                           'Machines grow muscle as well as free weights, so beginners lose nothing by starting on them [30]. Loading a muscle in its stretched '
                           'position, with full range or lengthened partials, appears to add growth [9-11, 33, 34].', SMALL))


def top_picks(story):
    story += [PageBreak(), Section('Most gains'), Paragraph('Most gains for each muscle', H1),
              Paragraph('The top-rated exercises for each muscle group, plus the best place for a beginner to start. '
                        'Build every session around these, then add from the full tables.', BODY), Spacer(1, 6)]
    rows = [[P(h, HEAD) for h in ('Muscle', 'Top picks', 'Best beginner start')]]
    for m in MUSCLE_ORDER:
        if m == 'Conditioning':
            continue
        xs = [e for e in EX if e['primary'] == m]
        best = sorted([e for e in xs if e['gains'] == 3], key=lambda e: 'BIA'.index(e['level'][0]))
        if not best:
            best = sorted(xs, key=lambda e: -e['gains'])[:2]
        beg = sorted([e for e in xs if e['level'] == 'Beginner'], key=lambda e: -e['gains'])
        rows.append([P(m, CELLB), P(', '.join(e['name'] + f' <font color="#55655A" size="6.5">({e["level"][0]})</font>' for e in best)),
                     P(beg[0]['name'] if beg else '-')])
    story.append(table(rows, [28 * mm, 102 * mm, 48 * mm]))
    story.append(Spacer(1, 3))
    story.append(Paragraph('(B) beginner, (I) intermediate, (A) advanced.', SMALL))


def by_purpose(story):
    story += [PageBreak(), Section('Purposes'), Paragraph('Train for your purpose', H1),
              Paragraph('The same exercise does different jobs depending on how it is dosed. Pick your main purpose, find your level, '
                        'and use that row: it sets reps, rest and weekly work. The exercises listed for each purpose are the best fits, '
                        'grouped by level so you can start where you are.', BODY), Spacer(1, 6)]
    rows = [[P('Purpose', HEAD)] + [Pill(l) for l in ('Beginner', 'Intermediate', 'Advanced')]]
    for p in PURPOSES:
        rows.append([P(f'<b>{p["key"]}</b><br/><font size="7" color="#55655A">{p["aim"]}</font>', CELL)] + [P(p['dose'][l], CELLM) for l in ('Beginner', 'Intermediate', 'Advanced')])
    story.append(table(rows, [44 * mm, 44 * mm, 45 * mm, 45 * mm], extra=[('BACKGROUND', (1, 0), (-1, 0), BASE)]))
    story.append(Spacer(1, 4))
    story.append(Paragraph('Most people mix purposes: build muscle and get stronger share most exercises; add a purpose-specific block '
                           '(power at the start of a session, endurance or conditioning at the end).', SMALL))
    for p in PURPOSES:
        xs = [BY[n] for n in p['names']]
        block = [CondPageBreak(90 * mm), Paragraph(p['key'], H2), Paragraph(f'<b>Goal:</b> {p["aim"]}', BODY),
                 Paragraph(f'<b>What the evidence says:</b> {p["rule"]}', SMALL), Spacer(1, 4)]
        rows = [[P(h, HEAD) for h in ('Level', 'Exercise', 'Muscle', 'Equipment', 'Gains')]]
        for lvl in ('Beginner', 'Intermediate', 'Advanced'):
            group = sorted([e for e in xs if e['level'] == lvl], key=lambda e: (MUSCLE_ORDER.index(e['primary']), -e['gains']))
            for k, e in enumerate(group):
                # The level label heads its group; doses are in the overview table.
                rows.append([Pill(lvl) if k == 0 else '', P(e['name'], CELLB), P(e['primary']), P(e['equipment'], CELLM), Dots(e['gains'])])
        story += block + [table(rows, [40 * mm, 52 * mm, 28 * mm, 38 * mm, 20 * mm], extra=[('VALIGN', (0, 1), (0, -1), 'TOP')])]


def by_equipment(story):
    story += [PageBreak(), Section('Equipment'), Paragraph('Equipment and what it trains', H1),
              Paragraph('Every typical piece of gym equipment and all the exercises in this library it makes possible. '
                        'Equipment is ordered by how many exercises it supports.', BODY), Spacer(1, 6)]
    eqs = OrderedDict()
    for e in EX:
        eqs.setdefault(e['equipment'], []).append(e)
    for eq, xs in sorted(eqs.items(), key=lambda kv: -len(kv[1])):
        muscles = sorted({e['primary'] for e in xs}, key=MUSCLE_ORDER.index)
        rows = [[P(f'<b>{eq}</b>  <font size="7" color="#CFE6C6">{len(xs)} exercise{"s" if len(xs) > 1 else ""} - {", ".join(muscles)}</font>', HEAD), '', '', '']]
        for e in sorted(xs, key=lambda e: (MUSCLE_ORDER.index(e['primary']), 'BIA'.index(e['level'][0]))):
            rows.append([P(e['name'], CELLB), P(e['primary']), Pill(e['level']), Dots(e['gains'])])
        story.append(KeepTogether([table(rows, [78 * mm, 44 * mm, 26 * mm, 30 * mm], extra=[('SPAN', (0, 0), (-1, 0))]), Spacer(1, 7)]))


def by_muscle(story):
    story += [PageBreak(), Section('Muscle groups'), Paragraph('Exercises by muscle group', H1),
              Paragraph('Primary exercises first, ordered by gains and then level. "Also trains" lists exercises from other groups that '
                        'work this muscle as a secondary mover, so each exercise can belong to several groups.', BODY)]
    for m in MUSCLE_ORDER:
        xs = sorted([e for e in EX if e['primary'] == m], key=lambda e: (-e['gains'], 'BIA'.index(e['level'][0])))
        also = [e['name'] for e in EX if m in e['secondary']]
        rows = [[P(h, HEAD) for h in ('Exercise', 'Equipment', 'Level', 'Gains', 'How to do it well')]]
        for e in xs:
            sec = (' <font color="#55655A">Also: ' + ', '.join(e['secondary']) + '</font>') if e['secondary'] else ''
            ev = f' <font size="6.4" color="#2C6B20">Evidence: {e["evidence"]}.</font>'
            rows.append([P(e['name'], CELLB), P(e['equipment'], CELLM), Pill(e['level']), Dots(e['gains']), P(e['cue'] + refs(e) + ev + sec)])
        days = ', '.join(xs[0]['days']) if xs else ''
        block = [CondPageBreak(60 * mm), Paragraph(f'{m} <font size="8" color="#55655A">  {len(xs)} exercises - fits {days}</font>', H2),
                 table(rows, [40 * mm, 30 * mm, 21 * mm, 14 * mm, 73 * mm])]
        if also:
            block.append(Spacer(1, 3))
            block.append(Paragraph('<b>Also trains ' + m.lower() + ':</b> ' + ', '.join(also), SMALL))
        story += block


def by_day(story):
    story += [PageBreak(), Section('Workout days'), Paragraph('Workout days', H1),
              Paragraph('Each muscle group belongs to day types. Pick a split that matches how many days you train, then fill each day '
                        'from its muscle groups: one or two compound lifts first, then isolation work.', BODY), Spacer(1, 6)]
    types = [('Full body', 'All major groups, 1 exercise each', '2-3 days', 'Beginners, busy weeks'),
             ('Upper', 'Chest, back, shoulders, rear delts, arms', '4 days with Lower', 'Intermediates'),
             ('Lower', 'Quads, hamstrings, glutes, calves, adductors, lower back', '4 days with Upper', 'Intermediates'),
             ('Push', 'Chest, shoulders, triceps', '3 or 6 days (PPL)', 'Intermediate to advanced'),
             ('Pull', 'Back, rear delts, biceps, traps, forearms', '3 or 6 days (PPL)', 'Intermediate to advanced'),
             ('Legs', 'Quads, hamstrings, glutes, calves, adductors', '3 or 6 days (PPL)', 'Intermediate to advanced'),
             ('Any day', 'Core and conditioning: add 2-3 sets at the end', 'Every split', 'Everyone')]
    rows = [[P(h, HEAD) for h in ('Day type', 'Muscle groups', 'Used in', 'Best for')]]
    for d, mus, used, who in types:
        n = sum(1 for e in EX if d in e['days'])
        rows.append([P(f'<b>{d}</b> <font size="6.5" color="#55655A">{n} ex.</font>', CELL), P(mus), P(used), P(who)])
    story.append(table(rows, [26 * mm, 74 * mm, 40 * mm, 38 * mm]))
    for plan in PLANS:
        story += [PageBreak() if plan is not PLANS[0] else Spacer(1, 10), Paragraph(plan['title'], H2),
                  Paragraph(f'<b>For:</b> {plan["who"]}', BODY), Paragraph(f'<b>Week:</b> {plan["week"]}', BODY),
                  Paragraph(f'<b>Why:</b> {plan["why"]}', SMALL), Spacer(1, 4)]
        for day, items in plan['days']:
            rows = [[P(f'<b>{day}</b>', HEAD), P('Sets x reps', HEAD), P('Muscle', HEAD), P('Level', HEAD), P('Gains', HEAD)]]
            for name, rx in items:
                e = BY[name]
                rows.append([P(name, CELLB), P(rx), P(e['primary']), Pill(e['level']), Dots(e['gains'])])
            story.append(KeepTogether([table(rows, [70 * mm, 26 * mm, 34 * mm, 26 * mm, 22 * mm]), Spacer(1, 5)]))
        story.append(Paragraph(f'<b>Rules:</b> {plan["rules"]}', SMALL))


def by_level(story):
    for lvl in ('Beginner', 'Intermediate', 'Advanced'):
        xs = sorted([e for e in EX if e['level'] == lvl], key=lambda e: (MUSCLE_ORDER.index(e['primary']), -e['gains']))
        story += [PageBreak(), Section(f'{lvl} list'), Paragraph(f'{lvl} exercises', H1),
                  Paragraph(f'{len(xs)} exercises. ' + {
                      'Beginner': 'Start here. Everything on this list is safe to learn alone with light weights.',
                      'Intermediate': 'Add these after about six months, or once the beginner versions feel easy and controlled.',
                      'Advanced': 'Heavy, technical or strength-demanding. Learn with a coach and build up slowly.'}[lvl], BODY), Spacer(1, 6)]
        rows = [[P(h, HEAD) for h in ('Exercise', 'Muscle', 'Also works', 'Equipment', 'Purposes', 'Gains')]]
        for e in xs:
            rows.append([P(e['name'], CELLB), P(e['primary']), P(', '.join(e['secondary']) or '-', CELLM), P(e['equipment'], CELLM),
                         P(', '.join(e['purposes']) or '-', CELLM), Dots(e['gains'])])
        story.append(table(rows, [44 * mm, 22 * mm, 36 * mm, 32 * mm, 28 * mm, 16 * mm]))


def limits(story):
    from collections import Counter
    n = Counter(e['evidence'] for e in EX)
    story += [PageBreak(), Section('Method and limits'), Paragraph('How this was researched, and its limits', H1),
              Paragraph('The first version of this library was reviewed for weaknesses and strengthened. What changed, and what is still uncertain:', BODY), Spacer(1, 6)]
    rows = [[P(h, HEAD) for h in ('Weakness found', 'What was done')]]
    for w, d in [
        ('Gains ratings leaned on EMG (how hard a muscle works), which does not measure growth.',
         'Added long-term training studies that measured growth by MRI or ultrasound [30, 31, 33, 34] and labelled every exercise with the kind of evidence behind it.'),
        ('Beginner stages built on machines without evidence that this costs nothing.',
         'A 13-study meta-analysis found machines and free weights grow muscle equally; strength gains are specific to the tool you test on [30].'),
        ('Rest and effort advice was rule-of-thumb.',
         'Updated from meta-analyses: rest over 60 s (no extra benefit past about 90 s) [36]; training to failure is not needed for growth [32].'),
        ('Glute advice favoured hip thrusts from activation data.',
         'An MRI trial found squats grow the glutes as well as hip thrusts, and the thighs more [31]; cues now say so.'),
        ('Missing muscle groups and equipment.',
         f'Added rotator cuff, obliques, hip flexors, shins and neck; kettlebell, band, suspension, bodyweight-skill, cardio-machine and mobility moves. Now {len(EX)} exercises, {len(MUSCLE_ORDER)} groups.'),
        ('Rotator-cuff choices were guesses.', 'Side-lying and cable external rotation chosen from EMG work showing the highest cuff activation [35].'),
        ('Kettlebell and suspension training were treated like any other tool.',
         'Their evidence is weak (scoping review rated it low to very low [37]; the only suspension study found was industry-sponsored [38]), so none is rated a top pick.'),
    ]:
        rows.append([P(w, CELL), P(d, CELLM)])
    story.append(table(rows, [70 * mm, 108 * mm]))
    story += [Spacer(1, 8), Paragraph('Evidence behind each exercise', H2)]
    rows = [[P(h, HEAD) for h in ('Label', 'Exercises', 'What it means')]]
    for lab, mean in [('Training study', 'Growth or strength measured over weeks in a trial: the strongest kind of evidence here.'),
                      ('Activation (EMG)', 'How hard the muscle works in one session. Useful for choosing, but not proof of growth.'),
                      ('Weak / sponsored', 'Low-quality or industry-funded evidence only.'),
                      ('Coaching practice', 'Standard, widely taught exercise without a head-to-head study; rated by mechanics (range, stretch, loadability).')]:
        rows.append([P(f'<b>{lab}</b>', CELL), P(str(n.get(lab, 0))), P(mean, CELLM)])
    story.append(table(rows, [38 * mm, 22 * mm, 118 * mm]))
    story += [Spacer(1, 6), Paragraph('Still uncertain: most studies are short (6-12 weeks), small, and in young or untrained people; levels '
                                      '(beginner to advanced) are expert judgement based on skill, load and risk, not a validated scale.', SMALL)]


def references(story):
    story += [PageBreak(), Section('References'), Paragraph('References', H1),
              Paragraph('Levels and gains ratings combine these studies with standard coaching practice. EMG scores show how hard a muscle '
                        'works in an exercise, not growth directly; long-term training studies [2-4, 9-11] carry more weight where they exist.', BODY), Spacer(1, 6)]
    for k, v in REFS.items():
        story.append(Paragraph(f'<b>[{k}]</b>  {v}', st(f'r{k}', 'A', 8.5, 12, leftIndent=14, firstLineIndent=-14, spaceAfter=5)))


def main(out_pdf, out_json):
    names = {e['name'] for e in EX}
    for plan in PLANS:
        for _, items in plan['days']:
            for n, _ in items:
                assert n in names, n
                assert 'BIA'.index(BY[n]['level'][0]) <= 'BIA'.index(plan['level'][0]), (plan['level'], n)
    story = [NextPageTemplate('body'), PageBreak()]
    intro(story)
    top_picks(story)
    by_purpose(story)
    by_equipment(story)
    by_muscle(story)
    by_day(story)
    by_level(story)
    limits(story)
    references(story)
    Doc(out_pdf).build(story)
    json.dump(dict(exercises=EX, plans=PLANS, references=REFS), open(out_json, 'w'), indent=1)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
