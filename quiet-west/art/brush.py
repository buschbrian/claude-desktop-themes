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
FINE = False   # the wallpapers have no size to fit in, so they get more washes and closer edges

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

def flecks(pts, v):
    """Leaves: short dashes of a pointed brush, all leaning the way `v` says."""
    p = np.unique(np.rint(np.asarray(pts, float) * 2).astype(int), axis=0)
    order = np.lexsort((p[:, 1] * np.where((p[:, 0] // 16) % 2, -1, 1), p[:, 0] // 16)); p = p[order]
    d = p - np.vstack([[0, 0], p[:-1] + v]); e = 'l' + (num(v[0]) + num(v[1])).strip()
    return ''.join('m' + (num(a) + num(b)).strip() + e for a, b in d).replace(' -', '-')

def spline(pts, n=10):
    """A smooth line through a few points set down by hand."""
    p = np.asarray(pts, float); p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); o = []
    for a, b, c, d in zip(p[:-3], p[1:-2], p[2:-1], p[3:]):
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        o.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.vstack(o + [p[-2:-1]])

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

def along(t, vx, vy, reach):
    """Blur a tone along a field of directions, whichever way round each one points."""
    yy, xx = np.mgrid[0:H, 0:W].astype('f4'); o = t.copy()
    for sg in (-1, 1):
        x, y, px, py = xx, yy, vx * sg, vy * sg
        for _ in range(reach // 2):
            x, y = x + px * 2, y + py * 2; o += cv2.remap(t, x, y, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
            qx, qy = (cv2.remap(v, x, y, cv2.INTER_NEAREST, borderMode=cv2.BORDER_REPLICATE) for v in (vx, vy)); k = np.sign(qx * px + qy * py) + 1e-6; px, py = qx * k, qy * k
    return o / (reach // 2 * 2 + 1)

def level(a, on, s):
    """Smooth a field without letting in anything from past its edge."""
    return cv2.GaussianBlur(np.where(on, a, 0).astype('f4'), (0, 0), s) / np.maximum(cv2.GaussianBlur(on.astype('f4'), (0, 0), s), .05)

def fall(on, dist, z, fov=.7):
    """Which way ice and water would run down each face, as seen from here."""
    d = np.exp(level(np.log(np.maximum(dist, 1)), on, 5)); a = (np.arange(W) - W / 2) / W * fov
    g = [np.gradient(q)[::-1] for q in (d * np.sin(a), d * np.cos(a), level(z, on, 5))]; (zx, zy), dot = g[2], lambda i, j: sum(q[i] * q[j] for q in g)
    x = dot(0, 1) * zy - dot(1, 1) * zx; y = dot(0, 1) * zx - dot(0, 0) * zy
    for s in (0, 3): k = np.maximum(np.hypot(x, y), 1e-9); x, y = x / k, y / k; x, y = (level(q, on, 3) if not s else q for q in (x, y))
    return x.astype('f4'), y.astype('f4')

def comb(t, on, reach=12, wide=1.8):
    """Draw a tone out along its own grain, so ridges and gullies become strokes and not blots."""
    t = np.where(on, t, t[on].mean()).astype('f4'); g = cv2.GaussianBlur(t, (0, 0), 1.4); gx, gy = cv2.Sobel(g, cv2.CV_32F, 1, 0), cv2.Sobel(g, cv2.CV_32F, 0, 1)
    a, b, c = (cv2.GaussianBlur(q, (0, 0), wide) for q in (gx * gx, gx * gy, gy * gy))
    th = .5 * np.arctan2(2 * b, a - c) + np.pi / 2; return along(t, np.cos(th), np.sin(th), reach)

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
            q[q >= [W - 1, H - 1]] += 4; q[q <= 0] -= 4   # out past the edge, or a hair of sky shows along it
            if abs(cv2.contourArea(q)) < (least if k == 0 else least * 1.5): 
                if k == 0: break
                continue
            out.append(cv2.approxPolyDP(q.reshape(-1, 1, 2), eps, True)[:, 0])
    return out

class Scene:
    def __init__(s, name, title, alt, seed):
        s.name, s.title, s.alt = name, title, alt
        s.rng = np.random.default_rng(seed)
        s.back, s.far, s.land, s.front, s.defs, s.lamps, s.over = [], [], [], [], [], [], []
        s.r2 = np.random.default_rng(seed + 1000)   # for later touches, so they move nothing already placed
        s.ids = 0; s.clumps = {}
        s.to = s.land

    # -- plumbing ---------------------------------------------------------
    # Classes tell live/player.js what may move: l1 to l9 leaves, by the size of a clump, h grass and f firs, which bend from the root,
    # o open water, b a boat, and q flowers and such, which move with whatever is under them.
    def add(s, x): s.to.append(x)
    def layer(s, which): s.to = getattr(s, which); return s
    def ident(s): s.ids += 1; return 'g%d' % s.ids
    def fill(s, polys, color, o=None, extra=''):
        d = path(polys, True)
        if d: s.add(f'<path d="{d}" fill="{color}"' + (f' opacity="{o}"' if o else '') + extra + '/>')
    def stroke(s, lines, color, w, o=None, extra=''):
        if not len(lines): return
        if len(lines) > 60:   # neighbours next to each other, so each move is a small number
            lines = sorted(lines, key=lambda l: (l[0][0] // 14, l[0][1] * (1 if (l[0][0] // 14) % 2 else -1)))
        s.add(f'<path d="{path(lines)}" fill="none" stroke="{color}" stroke-width="{round(w*2,1)}"' + (f' opacity="{o}"' if o else '') + extra + '/>')
    def dab(s, pts, color, w, o=None):
        if not len(pts): return
        s.add(f'<path class="q" d="{dots(pts)}" stroke="{color}" stroke-width="{round(w*2,1)}"' + (f' opacity="{o}"' if o else '') + '/>')
    def gradient(s, stops, x2=0, y2=1, cls=''):
        i = s.ident()
        s.defs.append(f'<linearGradient id="{i}"{cls} x2="{x2}" y2="{y2}">' + ''.join(f'<stop offset="{a}" stop-color="{c}"' + (f' stop-opacity="{o}"' if o < 1 else '') + '/>' for a, c, o in stops) + '</linearGradient>')
        return f'url(#{i})'
    def rect(s, x, y, w, h, fill, extra=''): s.add(f'<rect x="{round(x*2)}" y="{round(y*2)}" width="{round(w*2)}" height="{round(h*2)}" fill="{fill}"{extra}/>')

    # -- air --------------------------------------------------------------
    def sky(s, *stops):
        s.air = stops[-1][1]
        k = lambda a: round((a * H + 100) / (H + 100), 3)   # it runs on above the picture, for taller screens
        s.rect(0, -100, W, H + 100, s.gradient([(k(a) if a else 0, c, 1) for a, c in stops]))
    def glow(s, x, y, a, b, color, o=.8):
        """Low sun somewhere behind the haze."""
        i = s.ident(); s.defs.append(f'<radialGradient id="{i}"><stop offset="0" stop-color="{color}"/><stop offset=".4" stop-color="{color}" stop-opacity=".5"/><stop offset="1" stop-color="{color}" stop-opacity="0"/></radialGradient>')
        s.add(f'<ellipse class="d" cx="{x*2}" cy="{y*2}" rx="{a*2}" ry="{b*2}" fill="url(#{i})" opacity="{o}"/>')
    def cloud(s, y0, y1, color, seed, o=.8, cut=.5, freq='.0011 .0075'):
        """High thin cloud, pulled out by the wind."""
        i = s.ident(); r, g, b = [round(int(color[k:k+2], 16) / 255, 3) for k in (1, 3, 5)]
        s.defs.append(f'<filter id="{i}" x="0" y="0" width="1" height="1" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency="{freq}" numOctaves="5" seed="{seed}"/><feColorMatrix values="0 0 0 0 {r} 0 0 0 0 {g} 0 0 0 0 {b} 3.4 0 0 0-{round(3.4*cut,2)}"/><feComposite in2="SourceGraphic" operator="in"/></filter>')
        g_ = s.gradient([(0, '#fff', 0), (.35, '#fff', 1), (.7, '#fff', 1), (1, '#fff', 0)])
        s.add(f'<g class="d" opacity="{o}"><rect y="{y0*2}" width="3200" height="{(y1-y0)*2}" fill="{g_}" filter="url(#{i})"/></g>')
    def veil(s, y0, y1, color, top=0, bottom=1, mid=None):
        """Mist that thickens downward."""
        k = (y1 - y0) / (H - y0)   # below y1 it holds, so it never ends in a line
        st = [(0, color, top), (round(k, 3), color, bottom)]
        if mid: st.insert(1, (round(mid[0] * k, 3), color, mid[1]))
        s.rect(0, y0, W, H - y0, s.gradient(st, cls=' class="v"'))
    def mist(s, puffs, color):
        """Soft banks of cloud: x, y, half width, half height, strength."""
        i = s.ident()
        s.defs.append( f'<radialGradient id="{i}" class="v"><stop offset="0" stop-color="{color}"/><stop offset=".45" stop-color="{color}" stop-opacity=".62"/><stop offset="1" stop-color="{color}" stop-opacity="0"/></radialGradient>')
        s.add('<g filter="url(#mw)">')
        for x, y, a, b, o in puffs:
            if b < 24: o, b = round(o * (.4 + b / 40), 2), b * .5 + 14   # a thin bank reads as a bar of light, so it is let out and thinned
            s.add(f'<ellipse cx="{round(x*2)}" cy="{round(y*2)}" rx="{round(a*2)}" ry="{round(b*2)}" fill="url(#{i})" opacity="{o}"/>')
        s.add('</g>')

    # -- rock -------------------------------------------------------------
    def rock(s, on, tone, ramp, least=14, eps=.6, soft=.9, base=None):
        """Paint a landform as flat washes, darkest first, each one lighter and smaller.
        `tone` is 0 in shadow to 1 in light."""
        if FINE:
            ramp = [ramp[0]] + [c for a, b in zip(ramp, ramp[1:]) for c in (hexmix(a, b, .5), b)]; least *= .4; eps *= .55; soft *= .8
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
    def tree(s, x, y, length, w, a=-90, levels=5, spread=38, gnarl=.09, up=.05, shrink=.74, kids=(2, 3), wood=('#3b3a37', '#6f6d63'), twig='#55554e', first=None, bark=True, tipw=1., clear=None):
        """Grow a tree and return where its leaves go. Limbs taper, wander and lean for the light."""
        s.floor = y - length * .35
        big, lit, twigs, tips, scars, trunk = [], [], {1: [], 2: []}, [], [], []
        def grow(p, a, L, w, lv, first=None):
            pts, end = s.limb(p, a, L, gnarl, up)
            if clear is not None and trunk: k = np.maximum(pts[:, 1] - (y - clear), 0); pts[:, 1] -= k * .9; end = -abs(math.atan2(math.sin(end), math.cos(end))) if k[-1] else end   # a limb that reaches the ground runs along it
            w1 = max(w * (.62 if lv > 1 else .5), .5)
            if not trunk: trunk.append(pts)
            if w > 2.6:
                big.append(s.taper(pts, w, w1, s.rng.normal(0, .07, len(pts)) if w > 9 else None))
                if w > 5: lit.append(pts + np.array([-w * .2, -w * .12]))
                if bark and w > 12:
                    for _ in range(min(int(len(pts) * w / 8), 70)):
                        k = s.rng.integers(1, len(pts) - 2); q = pts[k] + s.rng.uniform(-.38, .38) * w * np.array([1, .2]); v = pts[k+1] - pts[k]
                        scars.append([q, q + v * s.rng.uniform(.5, 1.3) + s.rng.normal(0, .6, 2)])
            elif pts[-1][1] < y - 4: twigs[2 if w > 1.4 else 1].append(pts[[0, len(pts)//2, -1]])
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
        s.fill(big, wood[0], extra=f' stroke="{wood[0]}" stroke-width="2"')   # the line closes the slits where a limb bends sharply
        if w > 24:   # an old trunk spreads where it goes into the ground
            k = [np.interp(w * u - y, -trunk[0][:, 1], trunk[0][:, 0]) for u in (.25, 1)]
            s.fill([[(x - w * 1.02, y + 4), (k[0] - w * .6, y - w * .25), (k[1] - w * .4, y - w), (k[1] + w * .38, y - w), (k[0] + w * .58, y - w * .25), (x + w * 1.08, y + 5), (x + w * .4, y + 2), (x - w * .1, y + 6), (x - w * .45, y + 2)]], wood[0])
        for l in [lit]:
            if l: s.stroke([q[::2] for q in l], wood[1], 1.8, .75)
        if scars: s.stroke(scars, wood[1], .8, .7)
        tips = np.array(tips); return tips[tips[:, 1] < y - 14]
    def leaves(s, tips, colors, each=14, r=15, size=(2.5, 2.1, 1.7), flat=.72, droop=0., share=(.42, .36, .22), kinds=5, spacing=.95):
        """Clumps of dabs: shade beneath, body, and light on the upper left.
        A few clumps are drawn, then set at every twig's end."""
        key = (tuple(colors), each, r, flat); ks = s.clumps.setdefault(key, [])
        for _ in range(kinds - len(ks)):
            i = s.ident(); ks.append(i); g = s.rng.normal(0, 1, (each * 3, 2)) * r * [1, flat]; g *= np.minimum(1, 2.1 * r / np.maximum(np.hypot(g[:, 0], g[:, 1] / flat), 1))[:, None]
            g[:, 1] += np.abs(s.rng.normal(0, 1, len(g))) * droop
            q = np.argsort(-(g[:, 0] * .5 + g[:, 1]) / r + s.rng.normal(0, .5, len(g))); k = 0
            th = np.linspace(0, 2 * np.pi, 11)[:-1]; q0 = np.stack([np.cos(th) * r * 1.25, np.sin(th) * r * flat * 1.1 + r * .2], 1) * s.r2.uniform(.75, 1.15, (10, 1))
            o = f'<path d="{path([q0], True)}" fill="{colors[0]}" opacity=".3"/>'
            for col, f, w in zip(colors, share, size):
                m = int(len(g) * f); v = np.array([s.r2.integers(2, 4), s.r2.integers(-3, 3)]); o += f'<path d="{flecks(g[q[k:k+m]], v)}" stroke="{col}" stroke-width="{round(w*2,1)}"/>'; k += m
            s.defs.append(f'<g id="{i}" class="l{min(round(r / 2.6), 9)}">{o}</g>')
        tips = tips[(tips[:, 0] > -40) & (tips[:, 0] < W + 40) & (tips[:, 1] > -40)]
        cell = np.floor(tips / (r * spacing)).astype(int)   # one clump is enough where twigs crowd
        tips = tips[np.unique(cell, axis=0, return_index=True)[1]]
        for x, y in tips[np.argsort(tips[:, 1])]:
            s.add(f'<use href="#{s.rng.choice(ks)}" x="{round(x*2)}" y="{round(y*2)}"/>')
    def firs(s, spots, dark, mid, light, kinds=3, far=False, wild=False):
        """Tall conifers. A few are drawn and then planted many times. `wild` ones have had a hard life: they lean, droop, and lose boughs and tops."""
        ks = []
        for _ in range(kinds):
            i = s.ident(); ks.append(i); a, b, c = [], [], []
            hh = 200; y = 7.; q = s.r2
            bow = q.uniform(-15, 15) if wild else 0; full = q.uniform(.62, 1.25, 2) if wild else (1, 1); swell = q.uniform(0, 6, 2); gap = q.uniform(.25, .8, 2); snag = wild and _ % 3 == 2
            lean = lambda p: [(u + bow * (1 - min(max(v, 0) / hh, 1)) ** 1.6, v) for u, v in p]
            if snag: y = 34.
            a.append(lean([(0, 12 if snag else -9), (-1.6, 24 if snag else 8), (-2.8, hh * .5), (-4, hh), (4, hh), (2.8, hh * .5), (1.6, 20 if snag else 8)]))
            while y < hh * .95:
                w = 2.5 + (y / hh) ** .8 * 27
                for sg in (-1, 1):
                    if q.random() < .07: continue   # a bough lost to snow
                    side = (sg + 1) // 2
                    if wild and (abs(y / hh - gap[side]) < .035 or q.random() < .06): continue
                    ww = w * q.uniform(.62, 1.12); dr = ww * q.uniform(.42, .66)
                    if wild: ww = max(ww, 7 if snag else 0) * full[side] * (1 + .26 * math.sin(y / 17 + swell[side])); dr = ww * q.uniform(.5, .98)
                    t = 1.4 + ww * .13; y1 = y + q.uniform(-1.5, 1.5)
                    f = [(sg * -1.5, y1 - 4), (sg * ww * .5, y1 + dr * .3), (sg * ww, y1 + dr), (sg * ww * .8, y1 + dr + t * .5), (sg * ww * .5, y1 + dr * .7 + t * 1.5), (sg * ww * .2, y1 + dr * .6 + t), (sg * -1.5, y1 + t * 1.6)]
                    if wild: f[2] = (f[2][0] * .97, f[2][1] + ww * .1); f = lean(f)
                    a.append(f[::-sg])   # both sides wound the same way, or they would cut holes where they meet
                    if far: continue     # in the mist only the outline tells
                    if ww > 5: b.append(lean([(sg * 1.5, y1 - 2), (sg * ww * .5, y1 + dr * .32), (sg * ww * .92, y1 + dr * .95), (sg * ww * .48, y1 + dr * .55 + t * .4)]))
                    if ww > 6 and (sg < 0 or q.random() < .4): c.append(lean([(sg * ww * .22, y1 + dr * .06), (sg * ww * .56, y1 + dr * .4), (sg * ww * .9, y1 + dr * .9)]))
                y += q.uniform(4.2, 6.6) + y * .014
            s.defs.append(f'<path id="{i}" d="{path(a, True)}" fill="{dark}"/>' if far else f'<g id="{i}" class="f"><path d="{path(a, True)}" fill="{dark}"/><path d="{path(b, True)}" fill="{mid}"/><path d="{path(c)}" fill="none" stroke="{light}" stroke-width="1.8"/></g>')
        for x, y, h in sorted(spots, key=lambda q: q[1]):
            k = h / 200; f = s.rng.choice([-1, 1])
            s.add(f'<use href="#{s.rng.choice(ks)}" transform="translate({round(x*2)} {round((y-h)*2)})scale({round(k*f*s.rng.uniform(.85,1.1),2)} {round(k,2)})"/>')
    def grass(s, spots, color, w=1., tall=16, fan=5, lean=.15):
        """Tufts, drawn as a few small patches and planted along the ground."""
        ks = []
        for _ in range(4):
            i = s.ident(); ks.append(i); l = []
            for x in np.sort(s.rng.uniform(-22, 22, fan * 4)):
                h = tall * s.rng.uniform(.4, 1.15); b = s.rng.normal(lean, .35) * h; y = s.rng.normal(0, 2)
                l.append([(x, y), (x + b * .35, y - h * .6), (x + b, y - h)])
            s.defs.append(f'<path id="{i}" class="h" d="{path(l)}" fill="none" stroke="{color}" stroke-width="{round(w*2,1)}"/>')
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
    def water(s, y, top, bottom, mirror=.62, squash=.34, open=None):
        """Still water from `y` down. Everything on land is turned over into it."""
        s.waterline = y; Y = round(y * 2); s.squash = squash   # the mountains, being far, are pressed down into the water
        s.open = open or f'M0 {Y}H3200V1800H0z'                # where nothing on the near bank covers it
        s.mirror = (Y, s.gradient([(0, top, .12), (.35, top, .3), (1, bottom, .85)], cls=' class="v"'), top, mirror)
    def ripples(s, n, color, y0, y1, w=1.1, o=.5):
        l = []
        for _ in range(n):
            t = s.rng.random() ** 1.3; y = y0 + (y1 - y0) * t; x = s.rng.uniform(-50, W); L = s.rng.uniform(20, 60) * (1 + 3 * t)
            l.append([(x, y), (x + L * .5, y + s.rng.normal(0, .6)), (x + L, y)])
        s.stroke(l, color, w, o, ' class="o"')

    # -- small marks --------------------------------------------------------
    def birds(s, x, y, n, color, size=7):
        l = []
        for k in range(n):
            a, b, z = x + s.rng.normal(0, 46), y + s.rng.normal(0, 16), size * s.rng.uniform(.6, 1.1)
            l.append([(a - z, b - z * .28), (a - z * .45, b - z * .42), (a, b), (a + z * .5, b - z * .5), (a + z, b - z * .22)])
        s.add('<g class="d">'); s.stroke(l, color, 1.1, .75); s.add('</g>')
    def shape(s, x, y, k, parts, flip=1, extra=''):
        """A small figure from hand-written paths, feet at x, y."""
        s.add(f'<g{extra} transform="translate({round(x*2)} {round(y*2)})scale({round(2*k*flip,3)} {round(2*k,3)})">' + ''.join(f'<path d="{d}" ' + (f'fill="{c}"' if not c.startswith('/') else f'fill="none" stroke="{c[1:].split()[0]}" stroke-width="{c.split()[1]}"') + '/>' for d, c in parts) + '</g>')
    def strand(s, pts, w0, w1, tones, grain=5, twist=.5, power=1.):
        """One stem of old bare wood: a shaded side, a lit side, and grain that winds along it."""
        c = spline(pts, 10 if FINE else 4 if w0 < 20 else 7); n = len(c); d = np.gradient(c, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1), 1e-6)[:, None]; m = np.stack([-d[:, 1], d[:, 0]], 1)
        u = np.linspace(0, 1, n); w = (w1 + (w0 - w1) * (1 - u) ** power) / 2 * (1 + s.r2.normal(0, .05, n))
        side = lambda k: c + m * (w * k)[:, None]
        if m[n // 3, 0] > 0: side = (lambda f: lambda k: f(-k))(side)   # so -1 is always the right-hand edge, away from the light
        s.fill([np.vstack([side(-1), side(1)[::-1]])], tones[1]); s.fill([np.vstack([side(-1), side(-.25 + .2 * np.sin(u * 9))[::-1]])], tones[0])
        s.fill([np.vstack([side(1), side(.5 + .25 * np.sin(u * 7 + 1))[::-1]])], tones[2])
        lines = {0: [], 1: []}
        for k in range(grain):
            f = -.85 + 1.7 * (k + .5) / grain; i0 = s.r2.integers(0, max(n // 4, 1)); i1 = s.r2.integers(n * 2 // 3, n)
            lines[k % 2].append(side(np.clip(f + twist * np.sin(u * 5 + f) * .3, -.95, .95))[i0:i1:2])
        s.stroke([l for l in lines[0] if len(l) > 1], tones[0], 1.3, .8); s.stroke([l for l in lines[1] if len(l) > 1], tones[3], 1.3, .8)
        if getattr(s, 'silver', False) and w0 > 40:   # by night only: moonlight along the right-hand ridges
            for k, o, wd in ((-.86, .8, 2.2), (-.52, .5, 1.5), (-.1, .32, 1.1)):
                e = side(np.clip(k + .1 * np.sin(u * 8 + k * 9), -.93, .93)); s.stroke([e[i:j] for i, j in ((n // 10, n * 4 // 10), (n * 9 // 20, n * 7 // 10), (n * 3 // 4, n)) if j - i > 1], '#ffffff', wd, o, ' class="n"')
        return c
    def lamp(s, polys, r=26, color='#ffc56e', water=True):
        """A window or doorway that is only lit in the dark, and what the water makes of it."""
        for q in polys:
            q = np.asarray(q, float); cx, cy = q.mean(0); s.lamps.append(f'<circle cx="{round(cx*2)}" cy="{round(cy*2)}" r="{round(r*2)}" fill="url(#lp)"/><path d="{path([q], True)}" fill="{color}"/>')
            if water and hasattr(s, 'waterline'):
                y = 2 * s.waterline - cy; ww = np.ptp(q[:, 0]) / 2; l = [[(cx + s.r2.normal(0, 1.6) - ww * k, v), (cx + s.r2.normal(0, 1.6) + ww * k, v)] for v, k in zip(np.arange(max(y - 12, s.waterline + 3), y + 46, 3.4), np.linspace(1.1, .4, 40))]
                s.lamps.append(f'<path d="{path(l)}" fill="none" stroke="{color}" stroke-width="3" opacity=".5"/>')
    def bulbs(s, pts, r, color='#ffc56e', streak=False):
        """Small lamps in a row, and the light they lay on the water."""
        if streak:
            l = [[(x + s.r2.normal(0, 1.4) - k, y), (x + s.r2.normal(0, 1.4) + k, y)] for x, _ in pts[::2] for y0, n in [(s.waterline + s.r2.uniform(3, 11), s.r2.integers(5, 12))] for y, k in zip(y0 + np.cumsum(s.r2.uniform(3, 8, n)), np.linspace(4.2, 1, n)) if s.r2.random() > .25]
            s.lamps.append(f'<path d="{path(l)}" fill="none" stroke="{color}" stroke-width="2.4" opacity=".34" clip-path="url(#nw)"/>')
        s.lamps += [f'<circle cx="{round(x*2)}" cy="{round(y*2)}" r="{round(r*2)}" fill="url(#lp)"/>' for x, y in pts]; s.lamps.append(f'<path d="{dots(pts)}" stroke="{color}" stroke-width="4"/>')
    def seal(s, x, y, mark):
        s.over.append(f'<g class="s" transform="translate({round(x*2)} {round(y*2)})"><rect width="38" height="46" rx="5" fill="#b8402c"/><path d="{mark}" fill="none" stroke="#f6e9dc" stroke-width="3"/></g>')

    # -- finish -------------------------------------------------------------
    def svg(s, moon=(420, 150), phase=1., stars=190, sky=('#0b1630', '#1b2f57', '#40598a'), river=None, fog='#7e8b9b', warm=0, dim=1):
        """Put the layers together. `phase` is how much of the moon is lit; `river` lays the Milky Way: x, y, angle.
        `warm` lets red rock keep some of its color, 0 to 1, and `dim` lowers the brightest tones where there is little moon."""
        rng = np.random.default_rng(int(s.rng.bit_generator.seed_seq.entropy)); top = min(getattr(s, 'waterline', 700), 700)
        p = rng.uniform([0, -100], [W, top], (stars * 4, 2)); p = p[rng.random(len(p)) > np.clip(p[:, 1] / top, 0, 1) ** .7]
        if moon: p = p[np.hypot(p[:, 0] - moon[0], p[:, 1] - moon[1]) > 70 + 60 * phase]
        p = p[:stars]; n = f'<rect y="-200" width="3200" height="2000" fill="url(#nt)"/>'
        s.defs.append('<linearGradient id="nt" x2="0" y2="1">' + ''.join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in zip((0, .45, .8), sky)) + '</linearGradient>')
        if river:
            x, y, a = river; q = rng.normal(0, 1, (420, 2)) * [620, 54]; t = math.radians(a); q = q @ np.array([[math.cos(t), math.sin(t)], [-math.sin(t), math.cos(t)]]) + [x, y]; q = q[(q[:, 0] > 0) & (q[:, 0] < W) & (q[:, 1] > -100) & (q[:, 1] < top)]
            s.defs.append('<linearGradient id="mg" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0"/><stop offset=".5" stop-color="#fff"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient><filter id="mf" x="0" y="0" width="1" height="1" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency=".0024 .0062" numOctaves="5" seed="12"/><feColorMatrix values=".5 0 0 0 .5 0 .3 0 0 .58 0 0 0 0 .92 0 2.7 0 0-.86"/><feComposite in2="SourceGraphic" operator="in"/></filter>')
            n += f'<g transform="translate({x*2} {y*2})rotate({a})" opacity=".5"><rect x="-2300" y="-330" width="4600" height="660" fill="url(#mg)" filter="url(#mf)"/></g><path d="{dots(q)}" stroke="#e8eeff" stroke-width="1.7" opacity=".75"/>'
        n += f'<path d="{dots(p[::7])}" stroke="#fff" stroke-width="4.4"/><path d="{dots(p[1::7])}" stroke="#ffe9cf" stroke-width="3.4"/><path d="{dots(np.vstack([p[k::7] for k in range(2, 7)]))}" stroke="#d3e0ff" stroke-width="2.3" opacity=".75"/>'
        if moon:
            x, y = moon[0] * 2, moon[1] * 2; R = 34; k = round(R * abs(1 - 2 * phase), 1); sweep = int(phase > .5)
            n += f'<circle cx="{x}" cy="{y}" r="{round(200+220*phase)}" fill="url(#mh)"/>' + (f'<circle cx="{x}" cy="{y}" r="{R}" fill="#f7f2e4"/><path d="M{x-14} {y-16}q12-8 18 2t-8 14t-14-4zM{x+6} {y+4}q12-4 12 6t-12 6z" fill="#d9d6cf" opacity=".6"/>' if phase > .97 else f'<circle cx="{x}" cy="{y}" r="{R}" fill="#8fa3cc" opacity=".24"/><path d="M{x} {y-R}A{R} {R} 0 0 1 {x} {y+R}A{k} {R} 0 0 {sweep} {x} {y-R}z" fill="#f7f2e4" transform="rotate(24 {x} {y})"/>')
        body = '<g id="far">' + ''.join(s.far) + '</g><g id="land">' + ''.join(s.land) + '</g>'
        if hasattr(s, 'mirror'):
            Y, g, top_c, o = s.mirror
            far = f'<use href="#far" transform="translate(0 {round(Y*(1+s.squash))})scale(1-{s.squash})"/>' if s.far else ''
            body += f'<g clip-path="url(#w)"><rect y="{Y}" width="3200" height="1800" fill="url(#wt)"/><g opacity="{o}" filter="url(#r)">{far}<use href="#land" transform="translate(0 {2*Y})scale(1-1)"/></g><rect y="{Y}" width="3200" height="{1800-Y}" fill="{g}" class="o"/></g>'
            s.defs.append(f'<linearGradient id="wt" class="v"><stop stop-color="{top_c}"/></linearGradient><clipPath id="w"><path d="M0 {Y}H3200V1800H0z"/></clipPath><filter id="r" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency=".003 .042" numOctaves="1" seed="4"/><feDisplacementMap in="SourceGraphic" scale="18" xChannelSelector="R" yChannelSelector="A"/></filter>')
        lamps = ''.join(s.lamps)
        if moon and hasattr(s, 'waterline') and phase > .3:
            q = s.r2; l = []; w0 = s.waterline + 3
            for _ in range(90):
                t = q.random() ** .8; y = w0 + (H - w0) * t; x = moon[0] + q.normal(0, 7 + 34 * t); L = q.uniform(3, 11) * (1 + 2 * t); l.append([(x - L, y), (x + L, y)])
            lamps = f'<path d="{path(l)}" fill="none" stroke="#dbe6fb" stroke-width="2.6" opacity=".5" clip-path="url(#nw)"/>' + lamps
            s.defs.append(f'<clipPath id="nw"><path d="{s.open}"/></clipPath>')
        tones = lambda t, k=1: ' '.join(str(round(v * k * (1 + (dim - 1) * i / 5), 3)) for i, v in enumerate(t))
        defs = ''.join(s.defs) + ('<radialGradient id="mh">' + ''.join(f'<stop offset="{v}" stop-color="#cfdcff" stop-opacity="{round(.37 * (1 - v) ** 6 + .13 * (1 - v) ** 2, 3)}"/>' for v in (0, .06, .12, .19, .27, .37, .49, .63, .8, 1)) + '</radialGradient>'
            '<radialGradient id="lp"><stop offset="0" stop-color="#ffcf86" stop-opacity=".7"/><stop offset=".3" stop-color="#ffb05a" stop-opacity=".25"/><stop offset="1" stop-color="#ff9a3c" stop-opacity="0"/></radialGradient>'
            '<filter id="k" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency=".8 .012" numOctaves="2" seed="9"/><feColorMatrix values="0 0 0 0 1 0 0 0 0 1 0 0 0 0 1 1.5 0 0 0-.62"/></filter>'
            '<filter id="mw" x="-.1" y="-.5" width="1.2" height="2" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency=".0022 .008" numOctaves="4" seed="3"/><feDisplacementMap in="SourceGraphic" scale="150" xChannelSelector="R" yChannelSelector="G"/></filter>'
            # Night is a grade, not a wash: dark goes to ink, snow and sails to silver.
            f'<filter id="ng" x="0" y="0" width="1" height="1" color-interpolation-filters="sRGB"><feColorMatrix type="saturate" values="{round(.42 + .3 * warm, 2)}"/><feComponentTransfer><feFuncR type="table" tableValues="{tones((.02, .045, .1, .2, .33, .62), 1 + .28 * warm)}"/><feFuncG type="table" tableValues="{tones((.04, .085, .165, .29, .44, .72))}"/><feFuncB type="table" tableValues="{tones((.09, .16, .28, .44, .6, .86), 1 - .08 * warm)}"/></feComponentTransfer></filter>')
        silk = '<rect class="k" y="-200" width="3200" height="2000" filter="url(#k)"/>'
        css = '.n{display:none}.k{opacity:.06}@media (prefers-color-scheme:dark){.k{opacity:.018}.n{display:inline}.d{display:none}.p{filter:url(#ng)}.s{opacity:.75}.v stop{stop-color:' + fog + '}}'
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 3200 1800" preserveAspectRatio="xMidYMid slice"><style>{css}</style><defs>{defs}</defs>'
                f'<g stroke-linecap="round" stroke-linejoin="round">{"".join(s.back)}<g class="n">{n}</g><g class="p">{body}{"".join(s.front)}</g><g class="n">{lamps}</g>{silk}{"".join(s.over)}</g></svg>')
