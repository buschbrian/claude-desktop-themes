"""The brushes: rock, trees, leaves, mist, water and small figures, all as SVG paths.

Everything is drawn in a 1600 by 900 picture. Points are kept on a half-unit grid and
written as relative whole numbers, which is what keeps a painting of thirty thousand
points inside the size a scene may have.
"""
import json, math
from pathlib import Path
import contourpy
import cv2
import numpy as np

W, H = 1600, 900
HERE = Path(__file__).parent

def num(v): return str(v) if v < 0 else ' ' + str(v)

def path(lines, close=False):
    """Many separate lines as one relative path."""
    out, cx, cy = [], 0, 0
    for l in lines:
        p = np.rint(np.asarray(l, float) * 2).astype(int)
        keep = np.r_[True, (np.diff(p, axis=0) != 0).any(1)] if len(p) > 1 else np.array([True])
        p = p[keep]
        if close and len(p) < 3: continue
        s = 'm' + (num(p[0][0] - cx) + num(p[0][1] - cy)).strip()
        d = np.diff(p, axis=0)
        s += ('l' + ''.join(num(a) + num(b) for a, b in d).strip()) if len(d) else 'h0'
        if close: s += 'z'; cx, cy = p[0]
        else: cx, cy = p[-1]
        out.append(s)
    return ''.join(out).replace(' -', '-')

def dots(pts):
    """Round dabs of a brush: lines of no length with a round cap."""
    p = np.unique(np.rint(np.asarray(pts, float) * 2).astype(int), axis=0)
    # Walk in short hops so each step is a small number.
    order = np.lexsort((p[:, 1] * np.where((p[:, 0] // 24) % 2, -1, 1), p[:, 0] // 24)); p = p[order]
    d = np.diff(np.vstack([[0, 0], p]), axis=0)
    return ''.join('m' + (num(a) + num(b)).strip() + 'h0' for a, b in d).replace(' -', '-')

def hexmix(a, b, t):
    A, B = [[int(c[i:i+2], 16) for i in (1, 3, 5)] for c in (a, b)]
    return '#' + ''.join('%02x' % round(x + (y - x) * t) for x, y in zip(A, B))

def noise(rng, fx, fy, octaves=4, h=H, w=W):
    """Soft noise from -1 to 1. fx and fy are how many blots fit across and down."""
    o, amp, tot = np.zeros((h, w), 'f4'), 1., 0.
    for k in range(octaves):
        n = rng.standard_normal((max(int(fy * 2**k), 2) + 1, max(int(fx * 2**k), 2) + 1)).astype('f4')
        o += cv2.resize(n, (w, h), interpolation=cv2.INTER_CUBIC) * amp; tot += amp; amp *= .5
    return np.tanh(o / tot * 1.05)

def crags(rng, on, slant=.5, across=190, down=5, h=H, w=W):
    """Ridges and gullies finer than the elevation data holds: noise folded at zero, leaning both ways."""
    yy, xx = np.mgrid[0:h, 0:w].astype('f4'); o = np.zeros((h, w), 'f4')
    for sl, a in ((slant, 1.), (-slant, 1.), (slant * .4, .6)):
        n = noise(rng, across, down, 3, h, w * 2)
        bend = noise(rng, 9, 7, 3, h, w) * 46   # no two gullies run quite the same way
        o += a * (1 - 2 * np.abs(cv2.remap(n, xx + w / 2 + yy * sl + bend, yy + bend * .4, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)) * 1.6)
    return np.where(on, o / 2.6, 0)

def carry(rng, on, t):
    """Run a landform on down behind the haze, where the elevation was left out for being too near."""
    low = np.logical_or.accumulate(on, 0) & ~on
    w = cv2.GaussianBlur(on.astype('f4'), (0, 0), 28); near = cv2.GaussianBlur(np.where(on, t, 0).astype('f4'), (0, 0), 28) / np.maximum(w, 1e-3)
    k = np.clip(w * 2, 0, 1); base = near * k + .5 * (1 - k)
    fade = np.clip(1.25 - np.cumsum(low, 0) / 110, 0, 1)  # detail only where the mist lets it show
    return on | low, np.where(low, base + noise(rng, 70, 34, 4) * .55 * fade, t)

def jag(rng, on, t, amp, fine=130):
    """Break a smooth skyline into teeth by sliding each column of the picture up or down a little."""
    n = noise(rng, fine, 2, 3)[H // 2]; n = np.rint((1 - 2 * np.abs(n)) * amp).astype(int) - int(amp * .4)
    i = np.clip(np.arange(H)[:, None] + n[None], 0, H - 1); c = np.arange(W)[None]
    return on[i, c], t[i, c]

def view(name):
    i = cv2.imread(str(HERE / 'views' / f'{name}.png')).astype('f4')
    j = json.loads((HERE / 'views' / f'{name}.json').read_text())
    on = i[..., 1] > 0
    a, b = np.log(j['distance'])
    dist = np.where(on, np.exp(a + (i[..., 1] - 1) / 254 * (b - a)), 0)
    lo, hi = j['height']
    return on, i[..., 2] / 127.5 - 1, dist, lo + i[..., 0] / 255 * (hi - lo)

def contours(field, level, least, eps):
    g = contourpy.contour_generator(z=field, fill_type='OuterOffset')
    out = []
    for poly, off in zip(*g.filled(level, 1e9)):
        for k, (a, b) in enumerate(zip(off[:-1], off[1:])):
            q = poly[a:b].astype('f4')
            if abs(cv2.contourArea(q)) < (least if k == 0 else least * 1.5): 
                if k == 0: break
                continue
            out.append(cv2.approxPolyDP(q.reshape(-1, 1, 2), eps, True)[:, 0])
    return out

class Scene:
    def __init__(s, name, title, alt, seed):
        s.name, s.title, s.alt = name, title, alt
        s.rng = np.random.default_rng(seed)
        s.back, s.land, s.front, s.defs, s.night = [], [], [], [], []
        s.occ = np.zeros((H, W), 'u1')          # where anything stands, so no star shines through it
        s.ids = 0; s.clumps = {}
        s.to = s.land

    # -- plumbing ---------------------------------------------------------
    def add(s, x): s.to.append(x)
    def layer(s, which): s.to = getattr(s, which); return s
    def ident(s): s.ids += 1; return 'g%d' % s.ids
    def fill(s, polys, color, o=None, extra=''):
        d = path(polys, True)
        if d: s.add(f'<path d="{d}" fill="{color}"' + (f' opacity="{o}"' if o else '') + extra + '/>')
        s.stamp(polys)
    def stamp(s, polys):
        if s.to is not s.back: cv2.fillPoly(s.occ, [np.rint(np.asarray(p)).astype('i4') for p in polys if len(p) > 2], 255)
    def stroke(s, lines, color, w, o=None):
        if not len(lines): return
        if len(lines) > 60:   # neighbours next to each other, so each move is a small number
            lines = sorted(lines, key=lambda l: (l[0][0] // 14, l[0][1] * (1 if (l[0][0] // 14) % 2 else -1)))
        s.add(f'<path d="{path(lines)}" fill="none" stroke="{color}" stroke-width="{round(w*2,1)}"' + (f' opacity="{o}"' if o else '') + '/>')
        if s.to is not s.back: cv2.polylines(s.occ, [np.rint(np.asarray(l)).astype('i4') for l in lines], False, 255, max(1, round(w)))
    def dab(s, pts, color, w, o=None):
        if not len(pts): return
        s.add(f'<path d="{dots(pts)}" stroke="{color}" stroke-width="{round(w*2,1)}"' + (f' opacity="{o}"' if o else '') + '/>')
        if s.to is not s.back:
            p = np.rint(np.asarray(pts)).astype(int); p = p[(p[:, 0] >= 0) & (p[:, 0] < W) & (p[:, 1] >= 0) & (p[:, 1] < H)]
            s.occ[p[:, 1], p[:, 0]] = 255
    def gradient(s, stops, x2=0, y2=1):
        i = s.ident()
        s.defs.append(f'<linearGradient id="{i}" x2="{x2}" y2="{y2}">' + ''.join(f'<stop offset="{a}" stop-color="{c}"' + (f' stop-opacity="{o}"' if o < 1 else '') + '/>' for a, c, o in stops) + '</linearGradient>')
        return f'url(#{i})'
    def rect(s, x, y, w, h, fill, extra=''): s.add(f'<rect x="{round(x*2)}" y="{round(y*2)}" width="{round(w*2)}" height="{round(h*2)}" fill="{fill}"{extra}/>')

    # -- air --------------------------------------------------------------
    def sky(s, *stops):
        s.air = stops[-1][1]
        s.rect(0, 0, W, H, s.gradient([(a, c, 1) for a, c in stops]))
    def veil(s, y0, y1, color, top=0, bottom=1, mid=None):
        """Mist that thickens downward."""
        k = (y1 - y0) / (H - y0)   # below y1 it holds, so it never ends in a line
        st = [(0, color, top), (round(k, 3), color, bottom)]
        if mid: st.insert(1, (round(mid[0] * k, 3), color, mid[1]))
        s.rect(0, y0, W, H - y0, s.gradient(st))
    def mist(s, puffs, color):
        """Soft banks of cloud: x, y, half width, half height, strength."""
        i = s.ident()
        s.defs.append(f'<radialGradient id="{i}"><stop offset="0" stop-color="{color}"/><stop offset=".45" stop-color="{color}" stop-opacity=".62"/><stop offset="1" stop-color="{color}" stop-opacity="0"/></radialGradient>')
        for x, y, a, b, o in puffs: s.add(f'<ellipse cx="{round(x*2)}" cy="{round(y*2)}" rx="{round(a*2)}" ry="{round(b*2)}" fill="url(#{i})" opacity="{o}"/>')

    # -- rock -------------------------------------------------------------
    def rock(s, on, tone, ramp, least=14, eps=.6, soft=.9, base=None):
        """Paint a landform as flat washes, darkest first, each one lighter and smaller.
        `tone` is 0 in shadow to 1 in light."""
        m = cv2.GaussianBlur(on.astype('f4'), (0, 0), .7)
        s.fill(contours(m, .5, 60, eps * .8), base or ramp[0])
        t = cv2.GaussianBlur(np.where(on, tone, 0).astype('f4'), (0, 0), soft) / np.maximum(cv2.GaussianBlur(on.astype('f4'), (0, 0), soft), .05)
        t = np.where(m > .55, t, -1)
        n = len(ramp)
        for k in range(1, n): s.fill(contours(t, k / n, least, eps), ramp[k])

    # -- trees ------------------------------------------------------------
    def limb(s, p, a, length, gnarl, up=0.):
        n = max(int(length / 9), 3); pts = [np.array(p, float)]; bend = 0
        for _ in range(n):
            bend = bend * .72 + s.rng.normal(0, gnarl); a += bend
            a += up * math.sin(-math.pi / 2 - a)
            if pts[-1][1] > s.floor: a += .5 * math.sin(-math.pi / 2 - a)
            pts.append(pts[-1] + length / n * np.array([math.cos(a), math.sin(a)]))
        return np.array(pts), a
    @staticmethod
    def taper(pts, w0, w1, rough=None):
        d = np.gradient(pts, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1), 1e-6)[:, None]
        n = np.stack([-d[:, 1], d[:, 0]], 1); w = np.linspace(w0, w1, len(pts))[:, None] / 2
        r = (1 + rough[:, None]) if rough is not None else 1
        return np.vstack([pts + n * w * r, (pts - n * w * r)[::-1]])
    def tree(s, x, y, length, w, a=-90, levels=5, spread=38, gnarl=.09, up=.05, shrink=.74, kids=(2, 3), wood=('#3b3a37', '#6f6d63'), twig='#55554e', first=None, bark=True, tipw=1.):
        """Grow a tree and return where its leaves go. Limbs taper, wander and lean for the light."""
        s.floor = y - length * .35
        big, lit, twigs, tips, scars = [], [], {1: [], 2: []}, [], []
        def grow(p, a, L, w, lv, first=None):
            pts, end = s.limb(p, a, L, gnarl, up)
            w1 = max(w * (.62 if lv > 1 else .5), .5)
            if w > 2.6:
                big.append(s.taper(pts, w, w1, s.rng.normal(0, .07, len(pts)) if w > 9 else None))
                if w > 5: lit.append(pts + np.array([-w * .2, -w * .12]))
                if bark and w > 12:
                    for _ in range(min(int(len(pts) * w / 8), 70)):
                        k = s.rng.integers(1, len(pts) - 2); q = pts[k] + s.rng.uniform(-.38, .38) * w * np.array([1, .2]); v = pts[k+1] - pts[k]
                        scars.append([q, q + v * s.rng.uniform(.5, 1.3) + s.rng.normal(0, .6, 2)])
            else: twigs[2 if w > 1.4 else 1].append(pts[[0, len(pts)//2, -1]])
            if lv == 0: tips.append(pts[-1]); tips.append(pts[len(pts)//2]); return
            n = s.rng.integers(kids[0], kids[1] + 1)
            side = s.rng.choice([-1, 1])
            for k in range(n):
                f = 1 if k == 0 else s.rng.uniform(.45, .95)
                i = min(int(f * (len(pts) - 1)), len(pts) - 1)
                da = s.rng.normal(0, spread * .3) if k == 0 else side * s.rng.uniform(.6, 1.35) * spread; side = -side
                grow(pts[i], end + math.radians(da), L * shrink * s.rng.uniform(.8, 1.15), (w1 if k == 0 else w1 * .74), lv - 1)
            for lx in first or []:   # limbs asked for by hand: how far up the trunk, angle, length, width
                i = int(lx[0] * (len(pts) - 1)); grow(pts[i], math.radians(lx[1]), lx[2], lx[3], lv - 1)
        grow((x, y), math.radians(a), length, w, levels, first)
        s.stroke(twigs[1], twig, .8 * tipw); s.stroke(twigs[2], twig, 1.7 * tipw)
        s.fill(big, wood[0])
        for l in [lit]:
            if l: s.stroke([q[::2] for q in l], wood[1], 1.8, .75)
        if scars: s.stroke(scars, wood[1], .8, .7)
        tips = np.array(tips); return tips[tips[:, 1] < y - 14]
    def leaves(s, tips, colors, each=14, r=15, size=(2.5, 2.1, 1.7), flat=.72, droop=0., share=(.42, .36, .22), kinds=5, spacing=.95):
        """Clumps of dabs: shade beneath, body, and light on the upper left.
        A few clumps are drawn, then set at every twig's end."""
        key = (tuple(colors), each, r, flat); ks = s.clumps.setdefault(key, [])
        for _ in range(kinds - len(ks)):
            i = s.ident(); ks.append(i); g = s.rng.normal(0, 1, (each * 3, 2)) * r * [1, flat]
            g[:, 1] += np.abs(s.rng.normal(0, 1, len(g))) * droop
            q = np.argsort(-(g[:, 0] * .5 + g[:, 1]) / r + s.rng.normal(0, .5, len(g))); k = 0; o = ''
            for col, f, w in zip(colors, share, size):
                m = int(len(g) * f); o += f'<path d="{dots(g[q[k:k+m]])}" stroke="{col}" stroke-width="{round(w*2,1)}"/>'; k += m
            s.defs.append(f'<g id="{i}">{o}</g>')
        tips = tips[(tips[:, 0] > -40) & (tips[:, 0] < W + 40) & (tips[:, 1] > -40)]
        cell = np.floor(tips / (r * spacing)).astype(int)   # one clump is enough where twigs crowd
        tips = tips[np.unique(cell, axis=0, return_index=True)[1]]
        for x, y in tips[np.argsort(tips[:, 1])]:
            s.add(f'<use href="#{s.rng.choice(ks)}" x="{round(x*2)}" y="{round(y*2)}"/>')
            if s.to is not s.back: cv2.circle(s.occ, (int(x), int(y)), int(r), 255, -1)
    def firs(s, spots, dark, mid, light, kinds=3):
        """Tall conifers. A few are drawn and then planted many times."""
        ks = []
        for _ in range(kinds):
            i = s.ident(); ks.append(i); a, b, c = [], [], []
            hh = 200; y = 6.
            a.append([(0, 0), (0, hh)])
            while y < hh * .96:
                w = 3 + (y / hh) ** .85 * 34 * s.rng.uniform(.65, 1.15)
                for sg in (-1, 1):
                    ww = w * s.rng.uniform(.7, 1.1); dr = ww * s.rng.uniform(.28, .5)
                    a.append([(0, y - 3), (sg * ww * .55, y + dr * .5), (sg * ww, y + dr * 1.15)])
                    b.append([(sg * ww * .2, y + dr * .1), (sg * ww * .9, y + dr)])
                    if sg < 0 or s.rng.random() < .3: c.append([(sg * ww * .4, y + dr * .2), (sg * ww * .85, y + dr * .8)])
                y += 3.2 + y * .016
            s.defs.append(f'<g id="{i}" fill="none"><path d="{path(a)}" stroke="{dark}" stroke-width="9"/><path d="{path(b)}" stroke="{mid}" stroke-width="5"/><path d="{path(c)}" stroke="{light}" stroke-width="2.4"/></g>')
        for x, y, h in sorted(spots, key=lambda q: q[1]):
            k = h / 200; f = s.rng.choice([-1, 1])
            s.add(f'<use href="#{s.rng.choice(ks)}" transform="translate({round(x*2)} {round((y-h)*2)})scale({round(k*f*s.rng.uniform(.85,1.1),2)} {round(k,2)})"/>')
            s.stamp([[(x, y - h), (x + h * .16, y), (x - h * .16, y)]])
    def grass(s, spots, color, w=1., tall=16, fan=5, lean=.15):
        """Tufts, drawn as a few small patches and planted along the ground."""
        ks = []
        for _ in range(4):
            i = s.ident(); ks.append(i); l = []
            for x in np.sort(s.rng.uniform(-22, 22, fan * 4)):
                h = tall * s.rng.uniform(.4, 1.15); b = s.rng.normal(lean, .35) * h; y = s.rng.normal(0, 2)
                l.append([(x, y), (x + b * .35, y - h * .6), (x + b, y - h)])
            s.defs.append(f'<path id="{i}" d="{path(l)}" fill="none" stroke="{color}" stroke-width="{round(w*2,1)}"/>')
        for x, y in spots[::4]: s.add(f'<use href="#{s.rng.choice(ks)}" x="{round(x*2)}" y="{round(y*2)}"/>')
    def boulders(s, spots, ramp):
        """Low stones, each a few facets."""
        body, mids, tops = [], [], []
        for x, y, r in spots:
            n = 9; a = np.linspace(math.pi, 2 * math.pi, n) + s.rng.normal(0, .06, n)
            rr = r * s.rng.uniform(.72, 1.08, n); q = np.stack([x + np.cos(a) * rr, y + np.sin(a) * rr * .72], 1); q[0, 1] = q[-1, 1] = y
            body.append(q); c = np.array([x - r * .08, y - r * .2])
            mids.append(np.vstack([q[:6], c + [r * .1, r * .05]])); tops.append(np.vstack([q[1:5], c + [0, -r * .12]]))
        s.fill(body, ramp[0]); s.fill(mids, ramp[1]); s.fill(tops, ramp[2])

    # -- water ------------------------------------------------------------
    def water(s, y, top, bottom, mirror=.62):
        """Still water from `y` down. Everything on land is turned over into it."""
        s.waterline = y; Y = round(y * 2)
        s.mirror = (Y, s.gradient([(0, top, .28), (.35, top, .5), (1, bottom, .9)]), top, mirror)
    def ripples(s, n, color, y0, y1, w=1.1, o=.5):
        l = []
        for _ in range(n):
            t = s.rng.random() ** 1.3; y = y0 + (y1 - y0) * t; x = s.rng.uniform(-50, W); L = s.rng.uniform(20, 60) * (1 + 3 * t)
            l.append([(x, y), (x + L * .5, y + s.rng.normal(0, .6)), (x + L, y)])
        s.stroke(l, color, w, o)

    # -- small marks --------------------------------------------------------
    def birds(s, x, y, n, color, size=7):
        l = []
        for k in range(n):
            a, b, z = x + s.rng.normal(0, 46), y + s.rng.normal(0, 16), size * s.rng.uniform(.6, 1.1)
            l.append([(a - z, b - z * .28), (a - z * .45, b - z * .42), (a, b), (a + z * .5, b - z * .5), (a + z, b - z * .22)])
        s.stroke(l, color, 1.1, .75)
    def shape(s, x, y, k, parts, flip=1):
        """A small figure from hand-written paths, feet at x, y."""
        s.add(f'<g transform="translate({round(x*2)} {round(y*2)})scale({round(2*k*flip,3)} {round(2*k,3)})">' + ''.join(f'<path d="{d}" ' + (f'fill="{c}"' if not c.startswith('/') else f'fill="none" stroke="{c[1:].split()[0]}" stroke-width="{c.split()[1]}"') + '/>' for d, c in parts) + '</g>')
        s.stamp([[(x - 12*k, y), (x + 12*k, y), (x + 12*k, y - 34*k), (x - 12*k, y - 34*k)]])
    def glow(s, spots, color='#ffc670'):
        """Lamps that are only lit in the dark."""
        s.night.append((spots, color))
    def seal(s, x, y, mark):
        s.add(f'<g transform="translate({round(x*2)} {round(y*2)})"><rect width="38" height="46" rx="5" fill="#b8402c"/><path d="{mark}" fill="none" stroke="#f6e9dc" stroke-width="3"/></g>')

    # -- finish -------------------------------------------------------------
    def svg(s, moon=(420, 150), stars=170):
        rng = np.random.default_rng(7)
        top = min(getattr(s, 'waterline', 640), 640)
        block = cv2.dilate(s.occ, np.ones((7, 7), 'u1'))
        p = rng.uniform([0, 0], [W, top], (stars * 4, 2)); p = p[rng.random(len(p)) > (p[:, 1] / top) ** .8]
        p = np.array([q for q in p if not block[int(q[1]), int(q[0])] and (moon is None or math.hypot(q[0] - moon[0], q[1] - moon[1]) > 60)])[:stars]
        body = ''.join(s.back) + '<g id="land">' + ''.join(s.land) + '</g>'
        if hasattr(s, 'mirror'):
            Y, g, top_c, o = s.mirror
            body += f'<g clip-path="url(#w)"><rect y="{Y}" width="3200" height="1800" fill="{top_c}"/><use href="#land" transform="translate(0 {2*Y})scale(1-1)" opacity="{o}" filter="url(#r)"/><rect y="{Y}" width="3200" height="{1800-Y}" fill="{g}"/></g>'
            s.defs.append(f'<clipPath id="w"><path d="M0 {Y}H3200V1800H0z"/></clipPath><filter id="r" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency=".004 .07" numOctaves="2" seed="4"/><feDisplacementMap in="SourceGraphic" scale="16" xChannelSelector="R" yChannelSelector="A"/></filter>')
        body += ''.join(s.front)
        n = f'<rect width="3200" height="1800" fill="url(#nt)" style="mix-blend-mode:multiply"/>'
        if len(p): n += f'<path d="{dots(p[::3])}" stroke="#fff" stroke-width="3.4" opacity=".9"/><path d="{dots(np.delete(p, np.s_[::3], 0))}" stroke="#dbe6ff" stroke-width="2.2" opacity=".7"/>'
        if moon: 
            x, y = moon[0] * 2, moon[1] * 2
            n += f'<circle cx="{x}" cy="{y}" r="330" fill="url(#mh)"/><circle cx="{x}" cy="{y}" r="34" fill="#f6f1e2"/>'
        for spots, c in s.night:
            for x, y, r in spots: n += f'<circle cx="{round(x*2)}" cy="{round(y*2)}" r="{round(r*2)}" fill="url(#lp)"/>'
        defs = ''.join(s.defs) + '<linearGradient id="nt" x2="0" y2="1"><stop offset="0" stop-color="#1b2a4d"/><stop offset=".55" stop-color="#36507d"/><stop offset=".8" stop-color="#4a648c"/><stop offset="1" stop-color="#1f2f50"/></linearGradient><radialGradient id="mh"><stop offset="0" stop-color="#dfe8ff" stop-opacity=".42"/><stop offset=".22" stop-color="#dfe8ff" stop-opacity=".2"/><stop offset=".55" stop-color="#dfe8ff" stop-opacity=".06"/><stop offset="1" stop-color="#dfe8ff" stop-opacity="0"/></radialGradient><radialGradient id="lp"><stop offset="0" stop-color="#ffe2a6"/><stop offset=".12" stop-color="#ffbf66" stop-opacity=".75"/><stop offset="1" stop-color="#ff9a3c" stop-opacity="0"/></radialGradient><filter id="k" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency=".8 .012" numOctaves="2" seed="9"/><feColorMatrix values="0 0 0 0 1 0 0 0 0 1 0 0 0 0 1 1.5 0 0 0-.62"/></filter>'
        silk = '<rect width="3200" height="1800" filter="url(#k)" opacity=".07"/>'
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 3200 1800" preserveAspectRatio="xMidYMid slice"><style>.n{{display:none}}@media (prefers-color-scheme:dark){{.n{{display:inline}}}}</style><defs>{defs}</defs>'
                f'<g stroke-linecap="round" stroke-linejoin="round">{body}{silk}<g class="n">{n}</g></g></svg>')
