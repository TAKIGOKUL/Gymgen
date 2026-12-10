"""Renders the GymGen colour system as review strips.

One source of truth for the palette: four hues (green, neutral, amber, red)
plus the lime signature, each as a 12-step scale in light and dark, then the
semantic roles the app uses, with WCAG contrast checked for every text pair.

Usage: python3 tool/palette.py OUT_DIR
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

FONT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'fonts', 'Archivo.ttf')


def font(size):
    return ImageFont.truetype(FONT, size)


# ---------------------------------------------------------------- scales
# Steps follow the common 12-step convention (Radix): 1-2 app backgrounds,
# 3-5 component fills and states, 6-8 borders, 9-10 solid fills, 11-12 text.
SCALES = {
    'Green · light': ['#F6FBF3', '#EDF6E8', '#DFF0D6', '#CFE7C2', '#BADCA9', '#A0CD8B',
                      '#7DB866', '#4E9C37', '#1F7A14', '#17690F', '#2B6B1F', '#0F2E14'],
    'Green · dark': ['#0A130C', '#0E1B11', '#122A17', '#16351C', '#1B4122', '#224E29',
                     '#2B6033', '#357A3D', '#66FF44', '#7BFF5C', '#A8F29A', '#DFF7D7'],
    'Stone · light': ['#FBFAF7', '#F6F4EF', '#EFECE5', '#E7E3DA', '#DFDAD0', '#D5CFC3',
                      '#C4BDAF', '#A9A193', '#8B8476', '#7A7366', '#5E5A51', '#17221A'],
    'Night · dark': ['#08130B', '#0D1A10', '#12251A', '#172C1F', '#1C3526', '#23402E',
                     '#2E4F3A', '#46644F', '#6E8574', '#84998A', '#A9B8AC', '#EEF5EA'],
    'Amber · light': ['#FFFBF2', '#FFF6E3', '#FFF1D6', '#FFE7BA', '#FFDA97', '#F8CB7C',
                      '#F2C46B', '#E5A93F', '#F5A524', '#E8961A', '#8A5300', '#4A2E05'],
    'Amber · dark': ['#17110A', '#1E170C', '#2C210F', '#3A2C12', '#463516', '#55411B',
                     '#6B4E1A', '#8A6524', '#FFC15A', '#FFCB72', '#FFD58A', '#FFEBC7'],
    'Red · light': ['#FFFAF9', '#FFF1EE', '#FDE8E4', '#FBD7D0', '#F7C3B9', '#F4B3A6',
                    '#F2A99C', '#E8826F', '#D93A26', '#C8301D', '#A1200F', '#4F120A'],
    'Red · dark': ['#1A0E0C', '#22110E', '#331711', '#4A1D15', '#5A2419', '#6A2C1F',
                   '#7A3426', '#9A4535', '#FF7A63', '#FF8D79', '#FFA996', '#FFDCD4'],
}
STEP_USE = ['App bg', 'Subtle bg', 'Fill', 'Hover', 'Pressed', 'Line',
            'Border', 'Strong border', 'Solid', 'Solid hover', 'Soft text', 'Text']

# ---------------------------------------------------------------- brand
LIME = '#66FF44'
ON_LIME = '#062A09'
BRAND = [  # the 4 core hues + the signature
    ('Lime', LIME, 'Signature. Main action button, check-in, live rings. Always with dark text.'),
    ('Green', '#1F7A14', 'Primary. Links, selected states, success, the hero card.'),
    ('Stone / Night', '#F6F4EF', 'Neutral. Pages, cards, lines and text. Warm stone in light, green-black in dark.'),
    ('Amber', '#F5A524', 'Secondary. Streaks, energy, rewards, gentle warnings.'),
    ('Red', '#D93A26', 'Danger only. Overdue fees, errors, delete.'),
]
HERO = ['#1F7A14', '#105008', '#0B2A0F']

# ---------------------------------------------------------------- roles
ROLES = {
    'light': {
        'bg': '#F6F4EF', 'card': '#FFFFFF', 'surface': '#EFECE5', 'line': '#D5CFC3', 'outline': '#8B8476',
        'ink': '#17221A', 'muted': '#5E5A51', 'primary': '#1F7A14', 'onPrimary': '#FFFFFF',
        'primaryText': '#2B6B1F', 'primaryTint': '#DFF0D6', 'lime': LIME, 'onLime': ON_LIME,
        'amber': '#8A5300', 'amberTint': '#FFF1D6', 'red': '#A1200F', 'redTint': '#FDE8E4',
    },
    'light-grey': {
        'bg': '#F3F4F2', 'card': '#FFFFFF', 'surface': '#E8EAE6', 'line': '#D3D7D1', 'outline': '#878E86',
        'ink': '#17221A', 'muted': '#575E58', 'primary': '#1F7A14', 'onPrimary': '#FFFFFF',
        'primaryText': '#2B6B1F', 'primaryTint': '#DFF0D6', 'lime': LIME, 'onLime': ON_LIME,
        'amber': '#8A5300', 'amberTint': '#FFF1D6', 'red': '#A1200F', 'redTint': '#FDE8E4',
    },
    'dark': {
        'bg': '#08130B', 'card': '#12251A', 'surface': '#1C3526', 'line': '#23402E', 'outline': '#5F7D67',
        'ink': '#EEF5EA', 'muted': '#A9B8AC', 'primary': '#A8F29A', 'onPrimary': '#08130B',
        'primaryText': '#A8F29A', 'primaryTint': '#16351C', 'lime': LIME, 'onLime': ON_LIME,
        'amber': '#FFC15A', 'amberTint': '#3A2C12', 'red': '#FFA996', 'redTint': '#4A1D15',
    },
}
ROLE_NOTE = {
    'bg': 'Page background', 'card': 'Cards, sheets', 'surface': 'Chips, inputs, segments',
    'line': 'Dividers', 'outline': 'Input and button borders', 'ink': 'Main text, icons',
    'muted': 'Secondary text', 'primary': 'Selected, links, success', 'onPrimary': 'Text on primary',
    'primaryText': 'Green text', 'primaryTint': 'Green badges, selected rows', 'lime': 'Main button',
    'onLime': 'Text on lime', 'amber': 'Streak text', 'amberTint': 'Streak badges',
    'red': 'Danger text', 'redTint': 'Danger badges',
}
# Text pairs that must be readable: (text role, background role, minimum ratio).
PAIRS = [
    ('ink', 'bg', 4.5), ('ink', 'card', 4.5), ('muted', 'bg', 4.5), ('muted', 'card', 4.5),
    ('primaryText', 'bg', 4.5), ('primaryText', 'primaryTint', 4.5), ('onPrimary', 'primary', 4.5),
    ('onLime', 'lime', 4.5), ('amber', 'amberTint', 4.5), ('red', 'redTint', 4.5),
    ('outline', 'bg', 3.0),
]


# ---------------------------------------------------------------- helpers
def rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def lum(h):
    def ch(c):
        c /= 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (ch(c) for c in rgb(h))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    la, lb = sorted((lum(a), lum(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def text_on(h):
    return '#FFFFFF' if lum(h) < 0.35 else '#111111'


def rounded(d, box, r, fill, outline=None, width=1):
    d.rounded_rectangle(box, r, fill=fill, outline=outline, width=width)


# ---------------------------------------------------------------- strips
def strip_core(out):
    w, h = 1800, 760
    im = Image.new('RGB', (w, h), '#FFFFFF')
    d = ImageDraw.Draw(im)
    d.text((60, 46), 'GymGen colour system · core', font=font(44), fill='#17221A')
    d.text((60, 104), 'Four hues and one signature. Every colour in the app comes from these.', font=font(24), fill='#5E5A51')
    x, cw = 60, 316
    for name, hx, use in BRAND:
        if name == 'Stone / Night':
            sw, sh = cw - 20, 300
            tile = Image.new('RGB', (sw, sh), '#F6F4EF')
            ImageDraw.Draw(tile).rectangle((sw // 2, 0, sw, sh), fill='#08130B')
            m = Image.new('L', (sw, sh), 0)
            ImageDraw.Draw(m).rounded_rectangle((0, 0, sw - 1, sh - 1), 28, fill=255)
            im.paste(tile, (x, 170), m)
            d.rounded_rectangle((x, 170, x + sw - 1, 470 - 1), 28, outline='#D5CFC3', width=2)
            d.text((x + 24, 420), '#F6F4EF', font=font(22), fill='#17221A')
            d.text((x + sw // 2 + 20, 420), '#08130B', font=font(22), fill='#EEF5EA')
        else:
            rounded(d, (x, 170, x + cw - 20, 470), 28, hx)
            d.text((x + 24, 420), hx, font=font(24), fill=ON_LIME if hx == LIME else text_on(hx))
        d.text((x, 492), name, font=font(30), fill='#17221A')
        words, line, y = use.split(), '', 536
        for wd in words:
            t = (line + ' ' + wd).strip()
            if d.textlength(t, font=font(20)) > cw - 30:
                d.text((x, y), line, font=font(20), fill='#5E5A51')
                y, line = y + 28, wd
            else:
                line = t
        d.text((x, y), line, font=font(20), fill='#5E5A51')
        x += cw + 24
    # Hero gradient
    gx0, gy0, gx1, gy1 = 60, 650, w - 60, 720
    grad = Image.new('RGB', (gx1 - gx0, gy1 - gy0))
    gd = ImageDraw.Draw(grad)
    stops = [rgb(c) for c in HERO]
    for i in range(gx1 - gx0):
        t = i / (gx1 - gx0 - 1) * 2
        a, b = stops[min(int(t), 1)], stops[min(int(t), 1) + 1]
        f = t - min(int(t), 1)
        gd.line([(i, 0), (i, gy1 - gy0)], fill=tuple(round(a[k] + (b[k] - a[k]) * f) for k in range(3)))
    mask = Image.new('L', grad.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, *grad.size), 22, fill=255)
    im.paste(grad, (gx0, gy0), mask)
    d.text((gx0 + 24, gy0 + 20), 'Hero gradient (streak card, plate art): ' + ' → '.join(HERO), font=font(22), fill='#EEF5EA')
    im.save(os.path.join(out, '01-core.png'))


def strip_scales(out):
    names = list(SCALES)
    w, rowh = 1800, 120
    h = 190 + rowh * len(names) + 40
    im = Image.new('RGB', (w, h), '#FFFFFF')
    d = ImageDraw.Draw(im)
    d.text((60, 46), 'Scales · 12 steps each', font=font(44), fill='#17221A')
    d.text((60, 104), 'Each step has one job, the same in every hue. Pick by step, never by eye.', font=font(24), fill='#5E5A51')
    left, cw = 300, (w - 300 - 60) // 12
    for i, u in enumerate(STEP_USE):
        d.text((left + i * cw + 6, 150), f'{i + 1}', font=font(20), fill='#17221A')
        d.text((left + i * cw + 30, 152), u, font=font(14), fill='#5E5A51')
    y = 190
    for n in names:
        d.text((60, y + 38), n, font=font(24), fill='#17221A')
        for i, c in enumerate(SCALES[n]):
            rounded(d, (left + i * cw + 3, y, left + (i + 1) * cw - 3, y + rowh - 14), 14, c,
                    '#E2DED5' if lum(c) > 0.9 else None, 1)
            d.text((left + i * cw + 12, y + rowh - 44), c, font=font(14), fill=text_on(c))
        y += rowh
    im.save(os.path.join(out, '02-scales.png'))


def strip_roles(out, mode, title, fname):
    r = ROLES[mode]
    w = 1800
    keys = list(r)
    cols, cw, chh = 6, 278, 150
    rows = (len(keys) + cols - 1) // cols
    h = 200 + rows * (chh + 70) + 90 + len(PAIRS) * 44 + 60
    page = r['bg']
    im = Image.new('RGB', (w, h), page)
    d = ImageDraw.Draw(im)
    ink, muted = r['ink'], r['muted']
    d.text((60, 46), title, font=font(44), fill=ink)
    d.text((60, 104), 'The roles components use. Screens never pick a hex code directly.', font=font(24), fill=muted)
    for i, k in enumerate(keys):
        cx, cy = 60 + (i % cols) * (cw + 12), 170 + (i // cols) * (chh + 70)
        rounded(d, (cx, cy, cx + cw, cy + chh), 22, r[k], r['line'], 2)
        d.text((cx + 18, cy + chh - 40), r[k], font=font(20), fill=ON_LIME if r[k] == LIME else text_on(r[k]))
        d.text((cx, cy + chh + 10), k, font=font(22), fill=ink)
        d.text((cx, cy + chh + 38), ROLE_NOTE[k], font=font(17), fill=muted)
    y = 170 + rows * (chh + 70) + 20
    d.text((60, y), 'Contrast (WCAG 2.1: 4.5 for text, 3.0 for borders and large shapes)', font=font(26), fill=ink)
    y += 50
    for fg, bgk, need in PAIRS:
        ratio = contrast(r[fg], r[bgk])
        ok = ratio >= need
        rounded(d, (60, y, 560, y + 36), 10, r[bgk], r['line'], 1)
        d.text((76, y + 6), f'{fg} on {bgk}', font=font(20), fill=r[fg])
        d.text((590, y + 6), f'{ratio:4.1f} : 1', font=font(20), fill=ink)
        rounded(d, (720, y + 2, 830, y + 34), 16, '#DFF0D6' if ok else '#FDE8E4')
        d.text((742, y + 6), 'Pass' if ok else 'Fail', font=font(18), fill='#1F5E15' if ok else '#A1200F')
        y += 44
    im.save(os.path.join(out, fname))
    return [(fg, bgk, contrast(r[fg], r[bgk]), need) for fg, bgk, need in PAIRS]


def phone(d, x, y, r, label):
    """A small mock screen drawn only from roles, to judge the feel."""
    W, H = 520, 1000
    rounded(d, (x, y, x + W, y + H), 56, r['bg'], '#2A2A2A', 10)
    p = x + 34
    d.text((p, y + 60), 'Hi', font=font(42), fill=r['ink'])
    d.text((p + 66, y + 60), 'Asha', font=font(42), fill=r['primaryText'])
    rounded(d, (x + W - 100, y + 58, x + W - 40, y + 118), 18, r['surface'])
    # hero card
    rounded(d, (p, y + 150, x + W - 34, y + 390), 30, HERO[0])
    d.rounded_rectangle((p, y + 150, x + W - 34, y + 390), 30, fill=HERO[1])
    d.text((p + 26, y + 176), '12', font=font(84), fill='#EEF5EA')
    d.text((p + 150, y + 206), 'week streak', font=font(26), fill='#EEF5EA')
    rounded(d, (p + 26, y + 310, p + 230, y + 364), 27, LIME)
    d.text((p + 62, y + 322), 'Check in', font=font(24), fill=ON_LIME)
    rounded(d, (p + 250, y + 310, p + 420, y + 364), 27, r['amberTint'])
    d.text((p + 272, y + 322), '3 to go', font=font(22), fill=r['amber'])
    # list card
    rounded(d, (p, y + 420, x + W - 34, y + 700), 30, r['card'], r['line'], 2)
    for i, (t, s, tag, tagbg, tagfg) in enumerate([
        ('Leg day', 'Today · 45 min', 'Done', r['primaryTint'], r['primaryText']),
        ('Fee due', '₹1,500 · in 2 days', 'Pay', r['amberTint'], r['amber']),
        ('Overdue', '₹1,200 · 4 days late', 'Late', r['redTint'], r['red']),
    ]):
        yy = y + 444 + i * 84
        d.ellipse((p + 22, yy + 6, p + 74, yy + 58), fill=r['surface'])
        d.text((p + 92, yy + 4), t, font=font(24), fill=r['ink'])
        d.text((p + 92, yy + 36), s, font=font(19), fill=r['muted'])
        rounded(d, (x + W - 150, yy + 14, x + W - 54, yy + 50), 18, tagbg)
        d.text((x + W - 132, yy + 20), tag, font=font(19), fill=tagfg)
        if i < 2:
            d.line((p + 92, yy + 74, x + W - 54, yy + 74), fill=r['line'], width=2)
    # chips + input
    for i, (t, on) in enumerate([('Beginner', False), ('Regular', True), ('Pro', False)]):
        cx = p + i * 150
        rounded(d, (cx, y + 730, cx + 138, y + 782), 26, r['primary'] if on else r['surface'])
        d.text((cx + 22, y + 744), t, font=font(20), fill=r['onPrimary'] if on else r['ink'])
    rounded(d, (p, y + 810, x + W - 34, y + 870), 18, r['card'], r['outline'], 2)
    d.text((p + 22, y + 826), 'Phone number', font=font(22), fill=r['muted'])
    # tab bar
    rounded(d, (p, y + 900, x + W - 34, y + 970), 30, r['card'], r['line'], 2)
    rounded(d, (p + 8, y + 908, p + 120, y + 962), 24, r['primaryTint'])
    for i, t in enumerate(['Home', 'Train', 'Shop', 'You']):
        d.text((p + 30 + i * 112, y + 922), t, font=font(20), fill=r['primaryText'] if i == 0 else r['muted'])
    d.text((x, y + H + 22), label, font=font(28), fill='#17221A')


def strip_preview(out):
    w, h = 1800, 1170
    im = Image.new('RGB', (w, h), '#FFFFFF')
    d = ImageDraw.Draw(im)
    d.text((60, 30), 'Preview · same screen in each theme', font=font(40), fill='#17221A')
    phone(d, 60, 100, ROLES['light'], 'A · Light, warm stone (recommended)')
    phone(d, 640, 100, ROLES['light-grey'], 'B · Light, soft grey')
    phone(d, 1220, 100, ROLES['dark'], 'Dark, night green (kept)')
    im.save(os.path.join(out, '05-preview.png'))


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    strip_core(out)
    strip_scales(out)
    report = {}
    report['light'] = strip_roles(out, 'light', 'Light theme · warm stone (recommended)', '03-light-roles.png')
    report['light-grey'] = strip_roles(out, 'light-grey', 'Light theme · soft grey (alternative)', '03b-light-grey-roles.png')
    report['dark'] = strip_roles(out, 'dark', 'Dark theme · night green', '04-dark-roles.png')
    strip_preview(out)
    for mode, rows in report.items():
        bad = [f'{fg}/{bg} {ratio:.1f}' for fg, bg, ratio, need in rows if ratio < need]
        print(mode, 'all pass' if not bad else 'FAIL: ' + ', '.join(bad))


if __name__ == '__main__':
    main()
