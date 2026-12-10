"""GymGen palette generator.

Give it a name and the four main values; it derives the full palette (the
one green scale, gradients and text pairs) and renders <name>.png showing
the fundamental palette. With --dart it also prints the class G that
lib/theme/app_theme.dart uses, so a new palette can be adopted directly.

The four values, as on the welcome plate:
  primary    the innermost circle
  base       the second circle (the hub); dark grounds deepen from it into black
  signature  the third circle (the plate): main buttons and rings
  cream      the welcome buttons: light surfaces and text on dark

Examples:
  python3 tool/palette.py                       # current GymGen palette
  python3 tool/palette.py --name "Ocean" --primary 2F8FD8 --base 0B2A44 \\
      --signature 4FD1FF --cream EAF4FA --out design/palette --dart
"""
import argparse
import colorsys
import os
import re

from PIL import Image, ImageDraw, ImageFont

FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'fonts', 'Archivo.ttf')
DEFAULT = dict(name='GymGen', primary='4CAE38', base='0E3A12', signature='66E048', cream='EEF6EA')


# ---------------------------------------------------------------- colour maths
def rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def hexc(c):
    return '#' + ''.join(f'{max(0, min(255, round(v))):02X}' for v in c)


def mix(a, b, t):
    """t of a, 1 - t of b."""
    a, b = rgb(a), rgb(b)
    return hexc(tuple(x * t + y * (1 - t) for x, y in zip(a, b)))


def hls(h):
    r, g, b = (v / 255 for v in rgb(h))
    return colorsys.rgb_to_hls(r, g, b)


def from_hls(h, l, s):
    return hexc(tuple(v * 255 for v in colorsys.hls_to_rgb(h, max(0, min(1, l)), max(0, min(1, s)))))


def lum(h):
    def ch(c):
        c /= 255
        return c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (ch(c) for c in rgb(h))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    x, y = sorted((lum(a), lum(b)), reverse=True)
    return (x + 0.05) / (y + 0.05)


def on(h):
    return '#FFFFFF' if lum(h) < 0.3 else '#0A140C'


# ---------------------------------------------------------------- derivation
def derive(primary, base, signature, cream):
    """The full scale from the four values, darkest to lightest."""
    hb, lb, sb = hls(base)
    hs = hls(signature)[0]
    # Dark grounds: the base's hue sinking towards black, less saturated as it darkens.
    abyss = from_hls(hb, 0.03, sb * 0.35)
    night = from_hls(hb, 0.042, sb * 0.35)
    deep = from_hls(hb, 0.09, sb * 0.28)
    moss = from_hls(hb, 0.14, sb * 0.25)
    # Between the hub and the primary.
    forest = mix(primary, base, 0.33)
    # The light page: cream lifted halfway to white.
    light_bg = mix(cream, '#FFFFFF', 0.5)
    # The primary darkened until it reads as text on the light page (and so
    # also under white text): WCAG 4.5, with a little margin.
    hp, lp, sp = hls(primary)
    fill = primary
    while contrast(fill, light_bg) < 4.8 and lp > 0.05:
        lp -= 0.01
        fill = from_hls(hp, lp, sp)
    # Light end: the signature lifting towards white, keeping its hue.
    bright = mix(signature, '#FFFFFF', 0.72)
    pale = mix(signature, '#FFFFFF', 0.42)
    mist = mix(signature, '#FFFFFF', 0.14)
    on_signature = abyss
    return {
        'abyss': (abyss, 'Oily black: bottom of every dark gradient'),
        'night': (night, 'Dark page'),
        'deep': (deep, 'Dark cards'),
        'moss': (moss, 'Dark chips, inputs'),
        'base': ('#' + base.lstrip('#').upper(), 'The hub: dark glows, hero card'),
        'forest': (forest, 'Shadows, deep gradients'),
        'fill': (fill, 'Green under white text; light-theme accent'),
        'primary': ('#' + primary.lstrip('#').upper(), 'The inner circle: primary'),
        'signature': ('#' + signature.lstrip('#').upper(), 'The plate: main buttons, rings'),
        'bright': (bright, 'Top of the signature gradient'),
        'pale': (pale, 'Soft accent text on dark'),
        'mist': (mist, 'Tints on light'),
    }, {'onSignature': on_signature, 'cream': '#' + cream.lstrip('#').upper(), 'lightBg': light_bg, 'hue': hs}


def checks(scale, extra):
    s = {k: v[0] for k, v in scale.items()}
    return [
        ('Text on signature button', extra['onSignature'], s['signature'], 4.5),
        ('White text on fill', '#FFFFFF', s['fill'], 4.5),
        ('Cream text on dark page', extra['cream'], s['night'], 4.5),
        ('Signature on dark page', s['signature'], s['night'], 4.5),
        ('Fill text on light page', s['fill'], extra['lightBg'], 4.5),
        ('Pale text on dark card', s['pale'], s['deep'], 4.5),
    ]


# ---------------------------------------------------------------- drawing
def font(n):
    return ImageFont.truetype(FONT, n)


def gradient(size, stops, kind):
    w, h = size
    im = Image.new('RGB', size)
    px = im.load()
    cs = [rgb(c) for c in stops]
    for y in range(h):
        for x in range(w):
            if kind == 'v':
                t = y / (h - 1)
            elif kind == 'd':
                t = (x / (w - 1) + y / (h - 1)) / 2
            else:
                t = min(1.0, (((w - x) / w) ** 2 + (y / h) ** 2) ** 0.5 / 1.2)
            seg = min(int(t * (len(cs) - 1)), len(cs) - 2)
            f = t * (len(cs) - 1) - seg
            a, b = cs[seg], cs[seg + 1]
            px[x, y] = tuple(round(a[k] + (b[k] - a[k]) * f) for k in range(3))
    return im


def paste_round(im, tile, xy, r):
    m = Image.new('L', tile.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, tile.size[0] - 1, tile.size[1] - 1), r, fill=255)
    im.paste(tile, xy, m)


def wrap(d, xy, text, f, width, fill, step):
    x, y = xy
    line = ''
    for wd in text.split():
        t = (line + ' ' + wd).strip()
        if d.textlength(t, font=f) > width:
            d.text((x, y), line, font=f, fill=fill)
            y, line = y + step, wd
        else:
            line = t
    d.text((x, y), line, font=f, fill=fill)


def render(name, core, scale, extra, path):
    s = {k: v[0] for k, v in scale.items()}
    W, H = 1800, 2300
    im = gradient((W // 6, H // 6), [s['base'], s['night'], s['abyss']], 'r').resize((W, H))
    d = ImageDraw.Draw(im)
    ink, soft = extra['cream'], mix(extra['cream'], s['night'], 0.62)
    d.text((60, 50), f'{name} · palette', font=font(52), fill=ink)
    d.text((60, 120), 'Four main values in, the whole system out. Gradients from neighbouring shades.', font=font(24), fill=soft)

    # The plate, ring by ring.
    groove = mix(s['base'], s['signature'], 0.55)
    cx, cy = 300, 430
    for r, c in [(230, s['signature']), (198, groove), (190, s['signature']), (138, groove), (130, s['signature']), (70, s['base']), (37, s['primary'])]:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=c)
    x = 600
    for label, key, note in [('Primary', 'primary', 'Inner circle'), ('Base', 'base', 'Second circle, into black'),
                             ('Signature', 'signature', 'Third circle, the plate'), ('Cream', None, 'Buttons, light surfaces')]:
        hx = s[key] if key else extra['cream']
        d.rounded_rectangle((x, 240, x + 250, 460), 28, fill=hx)
        d.text((x + 20, 410), hx, font=font(22), fill=on(hx))
        d.text((x, 480), label, font=font(30), fill=ink)
        d.text((x, 522), note, font=font(18), fill=soft)
        x += 290

    # Scale.
    y = 700
    d.text((60, y), 'Derived scale', font=font(32), fill=ink)
    cw = (W - 120) // len(scale)
    for i, (k, (hx, note)) in enumerate(scale.items()):
        x0 = 60 + i * cw
        d.rounded_rectangle((x0 + 4, y + 60, x0 + cw - 4, y + 240), 20, fill=hx, outline=mix(ink, s['night'], 0.12))
        d.text((x0 + 14, y + 200), hx, font=font(15), fill=on(hx))
        d.text((x0 + 6, y + 252), k, font=font(20), fill=ink)
        wrap(d, (x0 + 6, y + 282), note, font(14), cw - 14, soft, 20)

    # Gradients.
    y = 1110
    d.text((60, y), 'Gradients', font=font(32), fill=ink)
    grads = [('Signature fill', [s['bright'], s['signature']], 'v'), ('Hero card', [s['fill'], s['base'], s['abyss']], 'd'),
             ('Dark page', [s['base'], s['night']], 'r'), ('Light page', [mix(s['signature'], extra['lightBg'], 0.22), extra['lightBg']], 'r')]
    gw = (W - 120 - 3 * 30) // 4
    for i, (label, stops, kind) in enumerate(grads):
        x0 = 60 + i * (gw + 30)
        paste_round(im, gradient((gw // 2, 230), stops, kind).resize((gw, 460)), (x0, y + 60), 32)
        d.text((x0, y + 540), label, font=font(22), fill=ink)
        d.text((x0, y + 572), ' → '.join(stops), font=font(15), fill=soft)

    # Contrast.
    y = 1740
    d.text((60, y), 'Readability (WCAG: 4.5 for text)', font=font(32), fill=ink)
    for i, (label, fg, bg, need) in enumerate(checks(scale, extra)):
        x0, y0 = 60 + (i % 2) * 860, y + 60 + (i // 2) * 150
        ratio = contrast(fg, bg)
        d.rounded_rectangle((x0, y0, x0 + 560, y0 + 110), 22, fill=bg, outline=mix(ink, s['night'], 0.15))
        d.text((x0 + 26, y0 + 34), label, font=font(26), fill=fg)
        ok = ratio >= need
        d.text((x0 + 590, y0 + 22), f'{ratio:.1f} : 1', font=font(30), fill=ink)
        d.rounded_rectangle((x0 + 590, y0 + 66, x0 + 700, y0 + 102), 18, fill=s['mist'] if ok else '#FDE8E4')
        d.text((x0 + 612, y0 + 71), 'Pass' if ok else 'Fail', font=font(20), fill=s['fill'] if ok else '#A1200F')
    im.save(path)


def dart(scale, extra):
    lines = ['abstract final class G {']
    for k, (hx, note) in scale.items():
        lines.append(f'  /// {note}.')
        lines.append(f'  static const {k} = Color(0xFF{hx[1:]});')
        lines.append('')
    lines[-1] = '}'
    lines.append(f"const cream = Color(0xFF{extra['cream'][1:]});")
    lines.append(f"// light page: Color(0xFF{extra['lightBg'][1:]})")
    return '\n'.join(lines)


def main():
    ap = argparse.ArgumentParser(description='Generate a palette from four main values.')
    ap.add_argument('--name', default=DEFAULT['name'])
    for k in ('primary', 'base', 'signature', 'cream'):
        ap.add_argument('--' + k, default=DEFAULT[k], help='hex, e.g. 4CAE38')
    ap.add_argument('--out', default='design/palette')
    ap.add_argument('--dart', action='store_true', help='also print class G for app_theme.dart')
    a = ap.parse_args()
    for k in ('primary', 'base', 'signature', 'cream'):
        if not re.fullmatch(r'#?[0-9A-Fa-f]{6}', getattr(a, k)):
            ap.error(f'--{k} must be a 6-digit hex colour')
    scale, extra = derive(a.primary, a.base, a.signature, a.cream)
    os.makedirs(a.out, exist_ok=True)
    slug = re.sub(r'[^A-Za-z0-9]+', '-', a.name).strip('-').lower() or 'palette'
    path = os.path.join(a.out, f'{slug}.png')
    render(a.name, a, scale, extra, path)
    print(path)
    bad = [f'{label} {contrast(fg, bg):.1f}' for label, fg, bg, need in checks(scale, extra) if contrast(fg, bg) < need]
    print('readability: all pass' if not bad else 'readability FAIL: ' + ', '.join(bad))
    if a.dart:
        print(dart(scale, extra))


if __name__ == '__main__':
    main()
