"""GymGen Progression Path PDF: 3 levels x 3 stages, ladders, sample weeks,
medical guidance and routines, with a demo-video link for every move.

Usage: python3 tool/exercise_library/build_path.py OUT.pdf OUT.json   (needs reportlab)
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build as B  # noqa: E402  (fonts, styles, tables, the library)
from progression import LADDERS, MEDICAL, REFS, ROUTINES, STAGE_ORDER, STAGES, WEEKS, stage_of, video  # noqa: E402
from reportlab.lib.colors import HexColor  # noqa: E402
from reportlab.lib.units import mm  # noqa: E402
from reportlab.platypus import CondPageBreak, Flowable, KeepTogether, NextPageTemplate, PageBreak, Paragraph, Spacer  # noqa: E402

P, table, HEAD, CELL, CELLB, CELLM, BODY, SMALL, H1, H2 = B.P, B.table, B.HEAD, B.CELL, B.CELLB, B.CELLM, B.BODY, B.SMALL, B.H1, B.H2
EX, BY = B.EX, B.BY
ALL_REFS = {**REFS, **B.REFS}
LEVEL_OF = {'B': 'Beginner', 'I': 'Intermediate', 'A': 'Advanced'}

RUNG = {}
for ladder in LADDERS.values():
    for name, st in ladder:
        RUNG.setdefault(name, st)
STAGE = {e['name']: stage_of(e, RUNG) for e in EX}
INFO = {s[0]: s for s in STAGES}


class Chip(Flowable):
    """Stage code, coloured by level, darker as the stage rises inside it."""
    def __init__(self, code):
        super().__init__()
        self.code = code

    def wrap(self, *_):
        return 11 * mm, 4.8 * mm

    def draw(self):
        bg, fg = B.LV[LEVEL_OF[self.code[0]]]
        c = self.canv
        c.setFillColor(bg)
        c.roundRect(0, 0, 11 * mm, 4.8 * mm, 2.4 * mm, stroke=0, fill=1)
        # Three pips: how far into the level this stage is.
        for i in range(3):
            c.setFillColor(fg if i < int(self.code[1]) else HexColor('#FFFFFF'))
            c.circle(7.0 * mm + i * 1.35 * mm, 2.4 * mm, 0.5 * mm, stroke=0, fill=1)
        c.setFillColor(fg)
        c.setFont('AB', 7.2)
        c.drawString(1.6 * mm, 1.6 * mm, self.code)


def watch(name, kind='exercise'):
    return P(f'<a href="{video(name, kind)}" color="#2C6B20"><u>Watch</u></a>', CELL)


def cover(c, doc):
    B.cover_bg(c)
    cx, cy = B.W * 0.72, B.H * 0.66
    # Nine rings: one per stage.
    shades = ['#0E3A12', '#17561B', '#22601F', '#2E7D1F', '#367C28', '#4CAE38', '#66E048', '#8BEA73', '#BDF3AE']
    for i, code in enumerate(reversed(STAGE_ORDER)):
        r = (78 - i * 7.6) * mm
        c.setFillColor(HexColor(shades[i]))
        c.circle(cx, cy, r, stroke=0, fill=1)
    c.setFillColor(B.SIG)
    c.circle(cx, cy, 9 * mm, stroke=0, fill=1)
    c.setFillColor(B.CREAM)
    c.setFont('AB', 13)
    c.drawString(B.M + 4, B.H * 0.36, 'GymGen')
    c.setFont('AB', 44)
    c.drawString(B.M, B.H * 0.36 - 20 * mm, 'Progression')
    c.drawString(B.M, B.H * 0.36 - 36 * mm, 'Path')
    c.setFont('A', 12)
    c.setFillColor(HexColor('#BFD8B6'))
    c.drawString(B.M + 2, B.H * 0.36 - 49 * mm, 'Beginner to advanced in nine small steps, with medical')
    c.drawString(B.M + 2, B.H * 0.36 - 55 * mm, 'guidance, demo videos and warm-up, stretch, mobility and yoga.')
    stats = [('9', 'stages'), (str(len(LADDERS)), 'movement ladders'), (str(len(EX)), 'exercises'), (str(len(ROUTINES)), 'routines')]
    x = B.M + 2
    for n, label in stats:
        c.setFillColor(B.SIG)
        c.setFont('AB', 22)
        c.drawString(x, 30 * mm, n)
        c.setFillColor(HexColor('#BFD8B6'))
        c.setFont('A', 9)
        c.drawString(x, 24 * mm, label)
        x += 44 * mm


def overview(story):
    story += [B.Section('The path'), Paragraph('Nine small steps', H1),
              Paragraph('Beginner, intermediate and advanced are each split into three stages, so no jump is big. From one stage to the next '
                        'only one or two things change: a day a week, a set per muscle, a slightly heavier rep range, or a few new exercises on '
                        'each movement ladder. Members move up when they meet the stage\'s check, not by the calendar.', BODY), Spacer(1, 6)]
    rows = [[P(h, HEAD) for h in ('Stage', 'Weeks', 'Days', 'Split', 'Sets x reps', 'Effort', 'Sets / muscle / wk', 'Cardio')]]
    for code, name, weeks, days, split, sr, eff, vol, cardio, _ in STAGES:
        rows.append([Chip(code), P(f'<b>{name}</b><br/><font size="6.8" color="#55655A">{weeks}</font>', CELL), P(days), P(split, CELLM),
                     P(sr, CELLM), P(eff, CELLM), P(vol), P(cardio, CELLM)])
    story.append(table(rows, [14 * mm, 30 * mm, 10 * mm, 28 * mm, 30 * mm, 20 * mm, 20 * mm, 26 * mm]))
    story += [Spacer(1, 6), Paragraph('Rules that keep the steps small', B.H3)]
    for t in ['<b>One change at a time.</b> When a stage adds a training day, sets per muscle rise only a little; when exercises get harder, reps stay the same.',
              '<b>Double progression.</b> Work inside the rep range; when every set reaches the top, add the smallest weight step (about 2-5% upper body, 5-10% lower body) [1].',
              '<b>New moves start light.</b> A new rung on a ladder starts at the easy end of its range for two weeks, alongside the move it replaces.',
              '<b>Step down when needed.</b> After two or more weeks off, illness or injury, return one stage lower for two weeks.',
              '<b>Deloads from I3 on.</b> Every 5th-6th week, halve the sets and keep the weights.',
              '<b>Effort, not exhaustion.</b> "2 left" means you could have done two more clean reps. Beginners stay further from failure while they learn.']:
        story.append(Paragraph('• ' + t, BODY))
    story += [Spacer(1, 4), Paragraph('<b>Moving up</b>', B.H3)]
    rows = [[P('From', HEAD), P('Move up when', HEAD)]]
    for code, name, *_rest in STAGES[:-1]:
        rows.append([Chip(code), P(INFO[code][9])])
    story.append(table(rows, [16 * mm, 162 * mm]))


def ladders(story):
    story += [PageBreak(), B.Section('Ladders'), Paragraph('Movement ladders', H1),
              Paragraph('Every movement pattern climbs one rung at a time. Bridge exercises such as the incline push-up, split squat, '
                        'negative pull-up, box squat and trap bar deadlift sit between the big jumps. A member can use any rung up to '
                        'their current stage.', BODY), Spacer(1, 4)]
    for pat, rungs in LADDERS.items():
        rows = [[P(f'<b>{pat}</b>', HEAD), P('Stage', HEAD), P('Muscle', HEAD), P('Level', HEAD), P('Demo', HEAD)]]
        for name, st in sorted(rungs, key=lambda r: STAGE_ORDER.index(r[1])):
            e = BY[name]
            rows.append([P(name, CELLB), Chip(st), P(e['primary']), B.Pill(e['level']), watch(name)])
        story.append(KeepTogether([table(rows, [72 * mm, 18 * mm, 36 * mm, 30 * mm, 22 * mm]), Spacer(1, 6)]))


def order(story):
    story += [PageBreak(), B.Section('The order'), Paragraph('Every exercise in order', H1),
              Paragraph('The whole library sorted by the stage each exercise unlocks at: beginner first, then lower to upper intermediate, '
                        'then advanced. Within a stage, the best-return exercises come first.', BODY), Spacer(1, 4)]
    for code in STAGE_ORDER:
        xs = sorted([e for e in EX if STAGE[e['name']] == code], key=lambda e: (-e['gains'], B.MUSCLE_ORDER.index(e['primary'])))
        rows = [[P(f'<b>{code}  {INFO[code][1]}</b>  <font size="7" color="#CFE6C6">{len(xs)} exercises unlock</font>', HEAD), '', '', '', '']]
        for e in xs:
            rows.append([P(e['name'], CELLB), P(e['primary']), P(e['equipment'], CELLM), B.Dots(e['gains']), watch(e['name'])])
        story += [CondPageBreak(40 * mm), table(rows, [62 * mm, 30 * mm, 46 * mm, 18 * mm, 22 * mm], extra=[('SPAN', (0, 0), (-1, 0))]), Spacer(1, 6)]


def weeks(story):
    for code in STAGE_ORDER:
        _, name, wk, days, split, sr, eff, vol, cardio, up = INFO[code]
        story += [PageBreak(), B.Section(f'Stage {code}'),
                  Paragraph(f'{code} · {name}', H1),
                  Paragraph(f'<b>When:</b> {wk} · <b>Days:</b> {days} a week · <b>Split:</b> {split} · <b>Sets x reps:</b> {sr} · '
                            f'<b>Stop with:</b> {eff} · <b>Sets per muscle per week:</b> {vol} · <b>Cardio:</b> {cardio}', BODY),
                  Paragraph(f'<b>Move up when:</b> {up}', SMALL), Spacer(1, 6)]
        new = [n for n, s in STAGE.items() if s == code]
        if new:
            story.append(Paragraph('<b>New at this stage:</b> ' + ', '.join(sorted(new)), SMALL))
            story.append(Spacer(1, 4))
        for day, items in WEEKS[code]:
            rows = [[P(f'<b>{day}</b>', HEAD), P('Sets x reps', HEAD), P('Muscle', HEAD), P('Stage', HEAD), P('Demo', HEAD)]]
            for n, rx in items:
                rows.append([P(n, CELLB), P(rx, CELLM), P(BY[n]['primary']), Chip(STAGE[n]), watch(n)])
            story.append(KeepTogether([table(rows, [66 * mm, 40 * mm, 30 * mm, 20 * mm, 22 * mm]), Spacer(1, 5)]))
        story.append(Paragraph('Start every session with the RAMP warm-up and finish with the stretching routine (see Routines).', SMALL))


def medical(story):
    story += [PageBreak(), B.Section('Medical'), Paragraph('Medical conditions', H1),
              Paragraph('General guidance for common conditions, from clinical guidelines and reviews. It does not replace a doctor or '
                        'physiotherapist: anyone with a diagnosed condition should get clearance and, where noted, a supervised plan.', BODY), Spacer(1, 4)]
    rows = [[P(h, HEAD) for h in ('Condition', 'What helps', 'Avoid or change', 'Good swaps')]]
    for cond, helps, avoid, swaps, refs in MEDICAL:
        r = ' <font color="#2C6B20">[' + ', '.join(map(str, refs)) + ']</font>'
        rows.append([P(f'<b>{cond}</b>', CELL), P(helps + r, CELLM), P(avoid, CELLM), P(swaps, CELLM)])
    story.append(table(rows, [30 * mm, 56 * mm, 50 * mm, 42 * mm]))


def routines(story):
    story += [PageBreak(), B.Section('Routines'), Paragraph('Routines', H1),
              Paragraph('Four separate playlists. Each step links to a demo video.', BODY)]
    for r in ROUTINES:
        kind = 'yoga' if r['name'].startswith('Yoga') else 'exercise'
        rows = [[P(h, HEAD) for h in ('Part', 'Move', 'Dose', 'Demo')]]
        for part, move, dose in r['steps']:
            rows.append([P(part, CELLM), P(move, CELLB), P(dose, CELLM), watch(move, kind)])
        story += [CondPageBreak(70 * mm), Paragraph(r['name'], H2), Paragraph(r['why'], SMALL), Spacer(1, 3),
                  table(rows, [28 * mm, 70 * mm, 58 * mm, 22 * mm])]


def references(story):
    story += [PageBreak(), B.Section('References'), Paragraph('References', H1),
              Paragraph('Demo links open a YouTube search for the move, so they never go stale; the gym can replace any of them with a '
                        'video it has checked. References [1]-[17] are shared with the Exercise Library.', BODY), Spacer(1, 6)]
    for k in sorted(ALL_REFS):
        story.append(Paragraph(f'<b>[{k}]</b>  {ALL_REFS[k]}', B.st(f'r{k}', 'A', 8.3, 11.6, leftIndent=14, firstLineIndent=-14, spaceAfter=4)))


def check():
    names = set(BY)
    for pat, rungs in LADDERS.items():
        for n, _ in rungs:
            assert n in names, (pat, n)
    for code, days in WEEKS.items():
        for day, items in days:
            for n, _ in items:
                assert n in names, (code, n)
                assert STAGE_ORDER.index(STAGE[n]) <= STAGE_ORDER.index(code), f'{n} is {STAGE[n]}, used in {code}'


def main(out_pdf, out_json):
    check()
    story = [NextPageTemplate('body'), PageBreak()]
    overview(story)
    ladders(story)
    order(story)
    weeks(story)
    medical(story)
    routines(story)
    references(story)
    doc = B.Doc(out_pdf)
    doc.title = 'GymGen Progression Path'
    doc.label = 'Progression Path'
    doc.pageTemplates[0].onPage = cover
    doc.build(story)
    data = dict(
        stages=[dict(zip(('code', 'name', 'weeks', 'days', 'split', 'setsReps', 'effort', 'setsPerMuscle', 'cardio', 'moveUpWhen'), s)) for s in STAGES],
        exercises=[dict(e, stage=STAGE[e['name']], video=video(e['name'])) for e in EX],
        ladders={k: [dict(name=n, stage=s) for n, s in v] for k, v in LADDERS.items()},
        weeks={k: [dict(day=d, items=[dict(name=n, dose=x) for n, x in it]) for d, it in v] for k, v in WEEKS.items()},
        medical=[dict(condition=a, helps=b, avoid=c, swaps=d, refs=r) for a, b, c, d, r in MEDICAL],
        routines=[dict(r, steps=[dict(part=p, move=m, dose=d, video=video(m, 'yoga' if r['name'].startswith('Yoga') else 'exercise')) for p, m, d in r['steps']]) for r in ROUTINES],
        references=ALL_REFS,
    )
    json.dump(data, open(out_json, 'w'), indent=1)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
