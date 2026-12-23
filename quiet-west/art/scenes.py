"""The paintings. One function each."""
import math
import cv2
import numpy as np
from brush import Scene, W, H, noise, crags, comb, along, fall, level, carry, jag, view, hexmix, spline
import brush
import figures as F

INK = ('#3a3a38', '#77756a')

def ramp(*c, n=6):
    """Even steps through a few hand-picked colours."""
    x = np.linspace(0, len(c) - 1, n)
    return [hexmix(c[int(min(v, len(c) - 2))], c[int(min(v, len(c) - 2)) + 1], v - int(min(v, len(c) - 2))) for v in x]

def norm(t, on, lo=3, hi=97):
    a, b = np.percentile(t[on], [lo, hi]); return np.clip((t - a) / (b - a), 0, 1)

def drawn(on, lit, dist, z, reach=30, broad=.5):
    """What the light finds in the survey, drawn out the way the ice runs: long strokes of snow, with ribs of rock between."""
    q = level(lit, on, .8); wide = level(q, on, 22); q = along(np.where(on, q, wide).astype('f4'), *fall(on, dist, z), reach)
    return norm(q - wide + broad * (.6 * q + .4 * wide), on)

def rills(q, on, dist, z, across=120, reach=40):
    """Ribs and gullies finer than the survey holds, running the way each face falls."""
    n = along(noise(q, across, across * .45, 3), *fall(on, dist, z), reach); return 1 - 1.5 * np.abs(n / n.std())

def tetons():
    s = Scene('tetons', 'Tetons, Mormon Row', 'Morning mist under the Teton Range, with an old barn, horses and a canoe on still water', 11)
    r = s.rng
    s.layer('back').sky((0, '#86a6cb'), (.3, '#a9c0dc'), (.5, '#d9d3df'), (.64, '#f3d9d2'), (.8, '#f6e6df'))
    s.cloud(40, 400, '#fff1ec', 21, .85, .5)
    on, lit, dist, z = view('tetons')
    s.layer('far')
    rough = noise(r, 60, 34, 4) * .12 + crags(r, on, .5, 170, 5) * .34
    snow = np.clip((z - 2900) / 900, 0, 1)
    far = on & (dist > 7000)
    t = drawn(far, lit + rough * .3, dist, z, 14, .8) * .74 + rills(np.random.default_rng(4), far, dist, z, 150, 30) * .12 + snow * .3 - .05
    far, t = jag(r, far, t, 7)
    s.rock(far, t, ramp('#6a87ab', '#8ba3c0', '#bccbdc', '#f0dcd6', '#fdeee4', n=5), least=70, eps=1.18, soft=.8)
    s.veil(505, 700, '#ecebf0', 0, .94, (.45, .3))
    s.mist([(300, 640, 460, 42, .9), (900, 610, 420, 30, .8), (1420, 640, 380, 46, .9), (1130, 622, 230, 34, .55), (600, 634, 210, 36, .5)], '#f8f4f4')
    s.layer('land')
    # A far line of cottonwoods, half lost.
    for base, col, n, hh in ((694, ('#9fb7bd', '#b3c8ca', '#cbd9d6'), 26, 30), (706, ('#6f8f8a', '#93ab98', '#c3cfae'), 17, 44)):
        c = np.stack([r.uniform(-20, W + 20, n), np.full(n, base)], 1); tips = []
        for x, y in c:
            h = hh * r.uniform(.6, 1.2); tips += [(x + r.normal(0, h * .22), y - h * r.uniform(.25, 1)) for _ in range(9)]
        s.leaves(np.array(tips), col, 17, 12, (2.9, 2.4, 2), .8, spacing=1.45)
    s.mist([(200, 700, 380, 16, .9), (820, 704, 420, 14, .85)], '#eef4f5')
    # The far bank.
    x = np.linspace(-10, W + 10, 90); top = 715 + 4 * np.sin(x / 90) - 9 * np.exp(-((x - 1230) / 260) ** 2)
    s.fill([np.vstack([np.stack([x, top], 1), [(W + 10, 733), (-10, 733)]])], '#7d9280')
    s.fill([np.vstack([np.stack([x, top], 1), np.stack([x, top + 5 + 3 * np.sin(x / 31)], 1)[::-1]])], '#b9bf8f')
    s.grass(np.stack([r.uniform(0, W, 230), r.uniform(714, 731, 230)], 1), '#d9d3a0', .8, 9, 2)
    s.grass(np.stack([r.uniform(0, W, 160), r.uniform(720, 733, 160)], 1), '#5c7667', .8, 9, 3)
    barn(s, 1262, 712, 1.25)
    # Tall cottonwoods beside the barn, in leaf.
    for tx, ty, L, w, lean in ((1450, 716, 62, 13, -93), (1105, 716, 40, 8, -88), (1392, 714, 36, 7, -95)):
        tips = s.tree(tx, ty, L * 1.1, w, lean, 3, 32, .08, .06, .78, wood=('#45463f', '#8b8875'), twig='#5f6256')
        s.leaves(tips, ('#66867a', '#9db08a', '#e2dfb4'), 26, 13, (2.2, 1.9, 1.6))
    fence(s, 760, 1130, 722)
    s.shape(905, 726, .92, F.horse('#6b4630', '#3a261c', True)); s.shape(978, 724, .86, F.horse('#e6ddcd', '#b9ab97'), -1); s.shape(1034, 727, .92, F.horse('#8a5533', '#40291d'))
    s.water(733, '#e6e3ea', '#9fbad4', open='M0 1466H3200V1800H830L640 1690H0z')
    s.layer('front')
    s.ripples(46, '#f5fafb', 742, 880, 1, .6); s.ripples(20, '#7f9fb8', 760, 890, 1, .35)
    bars(s, ((-40, 250, 10), (300, 170, 6), (1040, 130, 7), (1180, 190, 5), (1420, 230, 14)), '#7d9280', '#b9bf8f', 733)
    # The barn's image, broken up and thinned by the ripples.
    s.fill([[(1150, y), (1374, y), (1374 - 8, y + h), (1158, y + h)] for y, h in ((752, 5), (763, 7), (777, 6), (790, 9), (806, 7), (820, 8))], '#c6d2df', .42, ' class="o"')
    s.shape(640, 792, 1.15, F.canoe('#b8402c'), extra=' class="b"'); s.ripples(5, '#f5fafb', 793, 797, 1, .5)
    # The old cottonwood on the near bank, reaching in over the water.
    s.fill([[(-10, 846), (60, 826), (150, 820), (250, 832), (330, 850), (380, 872), (410, 910), (-10, 910)]], '#51685d')
    s.fill([[(-10, 842), (60, 823), (150, 817), (245, 829), (322, 847), (240, 846), (150, 834), (60, 838), (-10, 858)]], '#a8b385')
    tips = s.tree(128, 832, 172, 42, -72, 5, 35, .08, .1, .77, wood=INK, twig='#4b4c46', first=[(.55, -24, 150, 17), (.8, -140, 110, 15)])
    s.leaves(tips, ('#5d8076', '#93aa86', '#ece6b8'), 58, 24, (2.6, 2.1, 1.7), spacing=.85)
    s.boulders([(262, 850, 30), (310, 862, 22), (222, 846, 17), (352, 880, 26)], ('#5f7d9c', '#8ba6bf', '#c9d8e2'))
    s.grass(np.stack([r.uniform(0, 390, 90), 846 + r.uniform(0, 50, 90)], 1), '#dcd79f', 1, 24, 4); s.grass(np.stack([r.uniform(0, 390, 60), 850 + r.uniform(0, 50, 60)], 1), '#3f5a50', 1, 22, 4)
    s.birds(1010, 300, 7, '#54687c')
    s.seal(1504, 838, 'M6 33L15 17L20 25L26 12L33 33')
    q = lambda *a: [(1262 + x * 1.25, 712 + y * 1.25) for x, y in a]
    s.lamp([q((-7, 0), (-7, -22), (9, -22), (9, 0)), q((-4, -40), (-4, -51), (5, -51), (5, -40))], 34)
    s.sky_at_night = {'moon': (396, 170), 'sky': ('#0b1734', '#1d3462', '#4b659a')}
    return s

def barn(s, x, y, k):
    """A gambrel barn with a lean-to each side."""
    P = lambda *q: [(x + a * k, y + b * k) for a, b in q]
    s.fill([P((-72, 2), (-40, -2), (40, -2), (84, 2), (60, 5), (-50, 5))], '#4a5a4c', .55)
    s.fill([P((-62, 0), (-62, -20), (-26, -36), (-26, 0))], '#94714f'); s.fill([P((26, 0), (26, -36), (62, -20), (62, 0))], '#755744')
    s.fill([P((-27, 0), (-27, -40), (-17, -60), (0, -72), (17, -60), (27, -40), (27, 0))], '#9d7857')
    s.fill([P((-27, -40), (-17, -60), (0, -72), (17, -60), (27, -40), (27, -34), (16, -54), (0, -65), (-16, -54), (-27, -34))], '#7f5f47')
    s.fill([P((-7, 0), (-7, -22), (9, -22), (9, 0))], '#3f322b'); s.fill([P((-4, -40), (-4, -51), (5, -51), (5, -40))], '#3f322b')
    s.stroke([P((a, -1), (a, -38 - (1 - abs(a) / 27) * 26)) for a in range(-23, 26, 4)], '#5f4636', .6, .7)
    s.stroke([P((a, -1), (a, -34 + (abs(a) - 26) * .42)) for a in list(range(-58, -28, 5)) + list(range(30, 62, 5))], '#4e3b30', .6, .7)
    s.fill([P((-62, -20), (-26, -36), (-26, -30), (-62, -14)), P((26, -36), (62, -20), (62, -14), (26, -30)), P((-27, -34), (-16, -54), (0, -65), (16, -54), (27, -34), (27, -29), (14, -50), (0, -60), (-14, -50), (-27, -29))], '#4a3529', .5)   # shade under the eaves
    s.stroke([P((-31, -38), (-18, -63), (0, -75), (18, -63), (31, -38))], '#39424c', 3.4 * k * .8); s.stroke([P((-31, -39.5), (-18, -64.5), (0, -76.5), (18, -64.5), (31, -39.5))], '#c4d0d6', 1)
    s.stroke([P((-66, -17.5), (-27, -36)), P((27, -36), (66, -17.5))], '#39424c', 3 * k * .8); s.stroke([P((-66, -19), (-27, -37.5)), P((27, -37.5), (66, -19))], '#c4d0d6', 1)

def fence(s, x0, x1, y):
    """Buck and rail, the kind that needs no post holes."""
    x = np.arange(x0, x1, 21); b = []
    for v in x: b += [[(v - 4, y + 1), (v + 3, y - 13)], [(v + 4, y + 1), (v - 3, y - 13)]]
    s.stroke(b, '#4f4a42', 1.2); s.stroke([[(a, y - 10 + s.rng.normal(0, .5)), (a + 21, y - 10 + s.rng.normal(0, .5))] for a in x] + [[(a, y - 5), (a + 21, y - 5 + s.rng.normal(0, .5))] for a in x], '#a89f8b', 1.1)


def monument_valley():
    s = Scene('monument-valley', 'Monument Valley', 'The Mittens and Merrick Butte standing out of morning fog, with a rider on the rim', 23)
    r = s.rng
    s.layer('back').sky((0, '#7fa3c8'), (.34, '#b3c6d6'), (.56, '#ecd9c2'), (.7, '#f7d9b4'), (.86, '#f8e6d0')); s.glow(760, 700, 760, 330, '#ffdda2', .75); s.cloud(60, 470, '#fff3e2', 5, .9, .47)
    # The left butte is moved out from behind the words; the open desert between takes up the stretch.
    on, lit, dist, z = (draw_out(q, 120, 560, 980) for q in view('monument-valley'))
    s.layer('land')
    # Lower mesas a long way behind, in steps.
    s.fill([[(-10, 760), (-10, 690), (70, 688), (78, 700), (150, 702), (166, 722), (250, 726), (300, 760)], [(540, 760), (580, 728), (640, 724), (652, 706), (760, 704), (772, 722), (850, 727), (900, 760)], [(1060, 760), (1092, 726), (1150, 722), (1162, 696), (1284, 693), (1296, 708), (1352, 711), (1390, 760)], [(1500, 760), (1520, 712), (1610, 709), (1610, 760)]], '#c9a2a0', .62)
    s.fill([[(1162, 696), (1284, 693), (1296, 708), (1160, 710)], [(652, 706), (760, 704), (764, 714), (650, 716)], [(-10, 690), (70, 688), (76, 698), (-10, 701)]], '#ecc8b0', .4)
    far = on & (dist > 900)
    strata = np.interp(z, np.linspace(1480, 1900, 90), r.uniform(-1, 1, 90))
    streak = noise(r, 150, 7, 3)
    cliff = np.clip((z - 1690) / 40, 0, 1)
    t = norm(lit, far, 2, 98) * .72 + .12 + streak * .24 * cliff + cv2.GaussianBlur(strata.astype('f4'), (0, 0), 1) * .14 + noise(r, 60, 30, 3) * .1 * (1 - cliff)
    s.rock(far, t, ramp('#7a5f66', '#a87265', '#cf9477', '#ecc3a0', '#f8e4cb', n=7), least=16, eps=.75, soft=.7)
    # Desert varnish: thin dark runs down the walls.
    yy, xx = np.nonzero(far & (z > 1740) & (dist < 6500)); k = r.choice(len(yy), 420)
    s.stroke([[(x, y), (x + r.normal(0, .6), y + r.uniform(8, 34))] for x, y in zip(xx[k], yy[k]) if far[min(y + 36, H - 1), x] and z[min(y + 36, H - 1), x] > 1690], '#6b4d55', .9, .4)
    s.veil(625, 800, '#f0e4d8', 0, .84, (.5, .42))
    s.mist([(600, 748, 300, 44, .85), (980, 742, 260, 38, .8), (1330, 756, 300, 40, .85), (330, 730, 240, 40, .6), (1520, 732, 160, 36, .55)], '#f6f3ee')
    s.birds(1130, 330, 6, '#6b6470')
    s.layer('front')
    # The rim.
    x = np.linspace(-10, W + 10, 120); top = 826 + 5 * np.sin(x / 70) + r.normal(0, 1.2, 120) - 26 * np.exp(-((x - 60) / 230) ** 2) + 14 * np.exp(-((x - 760) / 260) ** 2) - 12 * np.exp(-((x - 1330) / 180) ** 2)
    s.rock(*ledges(np.random.default_rng(3), np.interp(np.arange(W), x, top)), ramp('#694349', '#8f5b52', '#b67c66', '#ecc09c', n=6), 14, .7, .6)
    s.stroke([[(a, np.interp(a, x, top) + b), (a + r.normal(0, 2), np.interp(a, x, top) + b + r.uniform(8, 26))] for a, b in zip(r.uniform(0, W, 170), r.uniform(9, 50, 170))], '#5d3b42', 1, .5)
    # Juniper, twisted by the wind.
    tips = s.tree(104, 808, 60, 26, -66, 5, 40, .17, .03, .8, wood=('#4a3d38', '#a08c7c'), twig='#5b4c44', first=[(.6, -165, 66, 11), (.35, -20, 56, 9)], clear=14)
    s.leaves(tips, ('#3f5f58', '#6f8f74', '#b9c79a'), 46, 14, (2.8, 2.3, 1.8), .6)
    s.shape(1338, 818, 1.45, F.rider('#b8402c'), -1)
    g = lambda n, a, b: np.stack([(q := r.uniform(a, b, n)), np.interp(q, x, top) + r.uniform(2, 26, n)], 1)
    s.leaves(np.array([(q, np.interp(q, x, top) + 1) for q in (300, 322, 415, 560, 905, 930, 1115, 1190, 1480, 1510, 1575)]), ('#5c7a78', '#93aa98', '#d0d6b6'), 34, 9, (2.4, 2, 1.7), .6)
    s.grass(g(110, 0, W), '#ecd3a2', .9, 13, 4); s.grass(g(60, 0, W), '#6d5a4a', .8, 11, 3)
    s.seal(1504, 838, 'M6 33V17H11V9H16V17H20V33M26 33V21H33V33')
    s.sky_at_night = {'moon': (352, 215), 'phase': .22, 'stars': 260, 'sky': ('#0c1229', '#262a55', '#544d79'), 'fog': '#968fa2', 'warm': .8, 'dim': .8}
    return s

def draw_out(q, by, a, b):
    """Slide everything left of `a` over by `by`, easing back to nothing at `b`."""
    x = np.arange(W, dtype='f4'); u = np.clip((x - (a - by)) / (b - a + by), 0, 1); xs = x + by * (1 - u * u * (3 - 2 * u))
    m = cv2.remap(q.astype('f4'), np.repeat(xs[None], H, 0), np.repeat(np.arange(H, dtype='f4')[:, None], W, 1), cv2.INTER_NEAREST, borderMode=cv2.BORDER_REPLICATE)
    return m > .5 if q.dtype == bool else m

def slabs(q, x, least, most):
    """Upright slabs between joints: each its own tone, light on the left edge and dark in the joint on the right."""
    j = np.cumsum(q.uniform(least, most, int(2 * W / least))) - 200; i = np.clip(np.searchsorted(j, x), 1, len(j) - 1); w = j[i] - j[i - 1]; u = (x - j[i - 1]) / w
    return q.normal(0, 1, len(j))[i] * .11 + .1 * np.exp(-np.abs(u) * w / 5) - .17 * np.exp(-np.abs(1 - u) * w / 5)

def ledges(q, top):
    """Worn shelves of sandstone below a rim: each has a lit top, a jointed front and a dark undercut."""
    yy, xx = np.mgrid[0:H, 0:W].astype('f4'); t = np.full((H, W), .9, 'f4'); x = np.arange(W); y0 = top + 9
    for tall, least, most in ((17, 14, 50), (27, 24, 90), (60, 40, 130)):
        broken = np.repeat(q.normal(0, 1, W // 20), 20)[(x + (3 * noise(q, 40, 2, 2)[450]).astype(int)) % (W // 20 * 20)]   # the lip has fallen away here and there
        a = y0 + broken * tall * .1 + noise(q, 9, 2, 3)[450] * tall * .3; u = (yy - a) / tall; shelf = .16 + .12 * noise(q, 14, 2, 3)[450]
        front = .47 + slabs(q, xx + yy * .12, least, most) * 1.25 - .3 * np.clip(u - .55, 0, .5); t = np.where(u > 0, np.where(u < shelf, .88 - .5 * u, front), t); y0 = y0 + tall
    return yy > top, t

def arch_mask():
    """Delicate Arch from the bowl's edge: the pinched leg, the stout one, and the flat cap."""
    k = lambda q: spline([(1165 + (x - 388) * .78, 485 + (y - 76) * .81) for x, y in q], 4).astype('i4')
    outer = k([(388, 440), (392, 405), (389, 360), (397, 306), (409, 286), (403, 250), (411, 195), (431, 140), (457, 107), (461, 90), (498, 76), (558, 73), (618, 81), (652, 93), (656, 121), (668, 152), (692, 196), (735, 221), (764, 275), (789, 330), (814, 388), (828, 450)])
    inner = k([(616, 450), (621, 395), (634, 334), (631, 282), (612, 238), (585, 206), (553, 184), (526, 184), (501, 209), (489, 247), (470, 276), (457, 292), (474, 320), (487, 360), (487, 440)])
    m = np.zeros((H, W), 'u1'); cv2.fillPoly(m, [np.array(outer), ], 255); cv2.fillPoly(m, [np.array(inner)], 0)
    return cv2.GaussianBlur(m, (0, 0), 2.2) > 127

def carve(r, on, light=(-.62, -.5, .6), rnd=34, k=1.):
    """Light a flat cut-out as if it were rounded stone."""
    d = cv2.distanceTransform(on.astype('u1'), cv2.DIST_L2, 5); h = np.sqrt(np.clip(rnd ** 2 - np.clip(rnd - d, 0, rnd) ** 2, 0, None)) + noise(r, 30, 26, 4) * 9 * k
    h = cv2.GaussianBlur(h.astype('f4'), (0, 0), 2); gy, gx = np.gradient(h); n = np.sqrt(gx ** 2 + gy ** 2 + 1)
    return (-gx * -light[0] * -1 - gy * light[1] * 1 + light[2]) / n

def delicate_arch():
    s = Scene('delicate-arch', 'Delicate Arch', 'Delicate Arch above the slickrock with the La Sal Mountains in haze behind it', 31)
    r = s.rng
    s.layer('back').sky((0, '#6f9cc9'), (.36, '#9fc0dc'), (.6, '#d6e2e6'), (.78, '#f6ead8')); s.cloud(70, 440, '#ffffff', 33, .95, .5)
    on, lit, dist, z = view('la-sals')
    s.layer('land')
    far = on & (dist > 24000); up = 70
    sh = lambda q: np.roll(q, up, 0)
    # The slope turns over at 608, and gullies there would line up into a seam.
    f2 = sh(far); f2[:up] = False; t = sh(drawn(far, lit, dist, z, 14, .8) + rills(np.random.default_rng(6), far, dist, z, 150, 30) * .16 * (1 - np.exp(-((np.arange(W) - 608) / 34.) ** 2))) * .6 + np.clip((sh(z) - 2700) / 900, 0, 1) * .42 + crags(r, f2, .5) * .06
    f2, t = jag(r, f2, t, 3)
    f2, t = carry(r, f2, t)
    s.rock(f2, t, ramp('#8199b5', '#a0b5c9', '#c6d3dc', '#eceeea', '#faf7ef', n=6), least=52, eps=1.1, soft=1.2)
    s.veil(500, 690, '#e9ebe8', 0, .97, (.5, .5))
    s.mist([(500, 640, 520, 30, .9), (1330, 640, 380, 28, .9), (900, 590, 300, 14, .55), (260, 575, 260, 13, .5)], '#f5f4f0')
    # Fins and domes between, half dissolved.
    yy = np.arange(H)[:, None]; xx = np.arange(W)
    def dome(seed, base, amp, k):
        n = noise(np.random.default_rng(seed), k, 2, 4)[450]; return yy > base - amp * (n + .3)
    d1 = dome(5, 678, 34, 9); t1 = .5 + noise(r, 60, 60, 3) * .3 + noise(r, 5, 90, 3) * .3 - np.clip((yy - 660) / 90, 0, .4)
    s.rock(d1, t1, ramp('#b98f85', '#d3ab98', '#e9cdb6', '#f5e5d4', n=5), least=34, eps=1)
    s.veil(650, 760, '#f1ece5', .1, .95); s.mist([(420, 725, 460, 24, .9), (1000, 722, 460, 22, .85), (1500, 730, 300, 22, .9)], '#f8f5f0')
    # The bowl: one long sweep of sandstone with its bedding showing.
    c = 800 - 46 * np.exp(-((xx - 1330) / 330.) ** 2) - 24 * np.exp(-((xx - 60) / 240.) ** 2) + 26 * np.exp(-((xx - 620) / 260.) ** 2) + noise(r, 14, 2, 4)[400] * 4
    bowl = yy > c
    dep = yy - c; w = dep + noise(r, 7, 4, 4) * 26 + 16 * np.sin(xx / 210.)
    t2 = .8 + .17 * np.interp(w % 400, np.linspace(0, 400, 56), r.uniform(-1, 1, 56)) + noise(r, 7, 90, 4) * .17 - np.clip(dep / 210, 0, .5)
    s.rock(bowl, t2, ramp('#8f5c50', '#b87a63', '#d69c7c', '#ecc3a0', '#f7dfc4', n=6), least=40, eps=1)
    # The arch.
    A = arch_mask() & (yy < c + 8)[...]
    band = cv2.GaussianBlur(np.interp(yy + noise(r, 5, 3, 3) * 14 + xx * .03, np.linspace(470, 820, 46), r.uniform(-1, 1, 46)).astype('f4'), (0, 0), 1.6)
    ta = norm(carve(r, A, k=.16, rnd=37), A) * .84 + .08 + band * .17 + noise(r, 14, 90, 3) * .03
    # The underside of the span is in its own shade.
    hole = ~A & (xx > 1205) & (xx < 1375) & (yy > 560) & (yy < 800); below = np.logical_or.accumulate(hole, 0)
    over = np.where(A & ~below, cv2.distanceTransform((~hole).astype('u1'), cv2.DIST_L2, 5), 999); ta -= .42 * np.exp(-(over / 16.) ** 2)
    s.rock(A, ta, ramp('#7c4a44', '#a96352', '#cf8763', '#ecb68b', '#f8dcb9', n=7), least=9, eps=.6, soft=.7)
    k = lambda *q: spline([(1165 + (x - 388) * .78, 485 + (y - 76) * .81) for x, y in q])
    s.stroke([q[a:b] for q in [k((461, 92), (510, 90), (570, 93), (630, 104), (654, 118)), k((398, 293), (425, 291), (458, 293)), k((642, 262), (690, 250), (744, 238)), k((634, 330), (700, 318), (782, 316)), k((622, 392), (700, 384), (810, 384)), k((392, 402), (440, 408), (486, 406))] for a, b in ((0, len(q) * 3 // 8), (len(q) // 2, len(q) * 4 // 5))], '#6b3f3d', 1.1, .42)
    # Its shadow, thrown across the bowl.
    s.fill([spline([(1440, 790), (1510, 796), (1590, 812), (1650, 828), (1650, 852), (1580, 836), (1500, 816), (1455, 804)])], '#8f5c50', .35, ' class="d"')
    r2 = s.r2
    # Rain left in the rock.
    for px, py, a, b in ((800, 846, 118, 11), (560, 872, 150, 12), (1250, 868, 96, 8)):
        th = np.linspace(0, 2 * np.pi, 44); e = 1 + .16 * np.sin(2 * th + px) + .1 * np.sin(3 * th + py) + .06 * np.sin(5 * th + a); P = lambda k, dy: np.stack([px + a * k * e * np.cos(th), py + dy + b * k * e * np.sin(th)], 1)
        s.fill([P(1.07, 1.2)], '#8f5c50', .6); s.fill([P(1, 0)], s.gradient([(0, '#e9e4dc', 1), (.5, '#cbdbe5', 1), (1, '#a3c2da', 1)]))
        s.stroke([P(1.02, .4)[2:21]], '#f3d9bd', .8, .7); s.stroke([[(px + a * u, py + b * v), (px + a * (u + d), py + b * v)] for u, v, d in ((-.5, .3, .34), (.1, -.25, .4), (-.1, .55, .22))], '#f4f8fa', .7, .7)
    s.layer('front')
    s.boulders([(x, 772 + r2.uniform(-3, 9), r2.uniform(4, 10)) for x in np.r_[np.linspace(1160, 1246, 9), np.linspace(1338, 1512, 14)]], ('#8f5c50', '#c98a68', '#f0c79f'))
    s.shape(1300, 776, .62, F.walker('#b8402c')); s.shape(1283, 777, .58, F.walker('#e9dcc3', '#54483a', '#8396a8', stick=False), -1)
    # Pinyon at the bowl's edge.
    tips = s.tree(70, 806, 104, 30, -70, 5, 36, .12, .05, .77, wood=('#46403b', '#93877a'), twig='#574e46', first=[(.5, -12, 120, 12)])
    s.leaves(tips, ('#40635a', '#73957a', '#c2cf9f'), 52, 17, (2.6, 2.1, 1.7), .66)
    s.leaves(np.array([(300, 806), (322, 809), (420, 818), (1420, 786), (1440, 789), (1530, 800)]), ('#5c7a70', '#93aa88', '#d5d8ae'), 34, 9, (2.4, 2, 1.7), .6)
    s.grass(np.array([(q, np.interp(q, xx, c) + r.uniform(1, 14)) for q in r.uniform(0, W, 90)]), '#f0dcaa', .9, 13, 4)
    s.birds(640, 300, 5, '#5f6f82')
    s.seal(1504, 838, 'M8 35V22C8 6 30 6 30 22V35M15 35V24C15 16 23 16 23 24V35')
    s.sky_at_night = {'moon': None, 'stars': 260, 'river': (1010, 260, -52), 'sky': ('#080f24', '#152648', '#3d5480'), 'warm': 1, 'dim': .82}
    return s

def bristlecone():
    s = Scene('bristlecone', 'Bristlecone, Wheeler Peak', 'An ancient bristlecone pine on white limestone below Wheeler Peak, with a family walking past', 47)
    r = s.rng; s.silver = True
    s.layer('back').sky((0, '#7f9fcb'), (.4, '#b4c4e0'), (.62, '#dcd9e8'), (.8, '#f0e6e8')); s.cloud(60, 420, '#ffffff', 8, .8, .52)
    on, lit, dist, z = view('wheeler-peak')
    s.layer('land')
    roll = lambda q: np.roll(np.roll(q, 60, 0), 210, 1)
    f = roll(on); f[:60] = False; t = roll(drawn(on, lit, dist, z, 22, .7) + rills(np.random.default_rng(5), on, dist, z) * .2); t[:, :210] = t[:, 210:211]; f[:, :210] = f[:, 210:211]
    t = t * .8 + .09
    f, t = jag(r, f, t, 6, 90)
    s.rock(f, t, ramp('#7a95b2', '#9db3c8', '#c4d2dc', '#e6ebe9', '#f9f6ee', n=5), least=110, eps=1.4, soft=1.3)
    s.veil(430, 760, '#e8eff0', 0, .97, (.5, .55))
    s.mist([(1120, 640, 300, 44, .7), (760, 668, 300, 42, .8), (1470, 690, 280, 46, .85)], '#f6f8f6')
    s.firs([(x, 742 + r.normal(0, 5), r.uniform(34, 70)) for x in np.r_[r.uniform(640, 980, 15), r.uniform(1180, W, 24)]], '#8fa9b2', '#a5bcc0', '#c6d5d3', far=True)
    s.mist([(700, 766, 210, 30, .7), (1060, 760, 190, 34, .75), (1430, 768, 240, 30, .7)], '#f2f6f5')
    yy = np.arange(H)[:, None]; xx = np.arange(W)
    c = 792 - 40 * np.exp(-((xx - 250) / 300.) ** 2) + noise(r, 20, 2, 4)[400] * 5 - 10 * np.exp(-((xx - 1500) / 160.) ** 2)
    lime = yy > c; dep = yy - c
    t3 = .93 - np.clip(dep / 150, 0, .62) + noise(r, 16, 22, 4) * .2
    s.rock(lime, t3, ramp('#8fa3b3', '#b5c3cb', '#d6dcda', '#eeede4', '#faf7ee', n=5), least=120, eps=1.2)
    p = np.array([(q, np.interp(q, xx, c) + d, 5 + d * .2 * r.uniform(.5, 1.5)) for q, d in zip(r.uniform(0, W, 120), r.uniform(1, 92, 120) ** 1.)])[:88]
    p = p[np.argsort(p[:, 1])]
    for k in range(4): s.boulders(p[k * 22:(k + 1) * 22], ('#8398ab', '#b9c6cd', '#f4f1e8'))
    s.layer('front')
    # The old tree: mostly bare, polished wood, one strip of bark still feeding a green side.
    T = ('#6a5344', '#a9845f', '#dcbb8e', '#f4e2c4'); D = ('#7d6a5c', '#b59c82', '#e0cdb0', '#f8ecd8')   # living wood, and long dead
    stem = lambda pts, a, b, t=T, g=5: s.strand(pts, a, b, t, g)
    q = s.r2
    for pts, a, b in (([(300, 786), (236, 800), (170, 798), (112, 818)], 46, 5), ([(370, 786), (436, 802), (506, 806), (566, 830)], 46, 5), ([(330, 792), (300, 822), (250, 838)], 40, 5), ([(352, 794), (392, 828), (452, 842)], 36, 5)): stem(pts, a, b, T, 4)
    # Dead spires at the back, then the great fluted stems, then the one low limb that is still alive.
    tips = []
    def old(line, w, t, g, spots=()):
        """A stem and, behind it, its dead branches, which leave it low and bend back up. How far along, which side, length, width."""
        c = spline(line, 10)
        for f, sd, L, w_ in spots:
            i = int((len(c) - 1) * f); d = c[min(i + 2, len(c) - 1)] - c[max(i - 2, 0)]; a = math.atan2(d[1], d[0]); pts = [c[i]]
            for turn in (.95, .62, .3, .5): a1 = a + sd * (turn + q.normal(0, .1)); pts.append(pts[-1] + L / 4 * np.array([math.cos(a1), math.sin(a1)]))
            stem(pts, w_, 1.2, D, 1)
        stem(line, w, 1.6, t, g)
    def living(c, n, L, w, lo=.35):
        for k in range(n):
            i = int(len(c) * (lo + (.98 - lo) * (k + q.random() * .8) / n)); i = min(i, len(c) - 3); d = c[i + 2] - c[i - 2]; a = math.atan2(d[1], d[0]) + (-1) ** k * q.uniform(.45, 1.); l = L * q.uniform(.7, 1.15)
            p1 = c[i] + l * .5 * np.array([math.cos(a), math.sin(a)]); a = a * .75 - .25 * math.pi / 2; e = p1 + l * .5 * np.array([math.cos(a), math.sin(a)]); b_ = stem([c[i], p1, e], w, 2, T, 1)
            tips.extend([b_[j] + q.normal(0, 7, 2) for j in range(len(b_) // 3, len(b_), 3)]); tips.extend(e + q.normal(0, 15, (5, 2)))
        tips.extend(c[-1] + q.normal(0, 14, (6, 2)))
    old([(292, 780), (252, 700), (228, 620), (234, 540), (212, 456), (214, 392), (196, 330)], 84, D, 5, [(.46, -1, 120, 15), (.66, 1, 74, 10), (.84, -1, 44, 6)])
    old([(364, 780), (396, 670), (386, 570), (412, 478), (408, 392), (428, 316), (424, 268)], 88, D, 5, [(.5, 1, 104, 14), (.7, -1, 70, 9), (.86, 1, 40, 6)])
    m = stem([(372, 770), (430, 690), (492, 640), (560, 612), (618, 560), (668, 548)], 62, 7); living(m, 8, 74, 10)
    m = stem([(392, 740), (440, 620), (452, 520), (500, 450), (506, 380)], 54, 6); living(m, 7, 66, 9)
    m = stem([(290, 770), (222, 716), (160, 690), (112, 630), (64, 612)], 52, 6); living(m, 6, 60, 9, .45)
    old([(334, 812), (344, 716), (318, 612), (328, 512), (306, 404), (312, 312), (296, 238), (300, 180)], 156, T, 9, [(.52, 1, 176, 30), (.6, -1, 130, 17), (.78, -1, 84, 10), (.86, 1, 50, 7)])
    old([(388, 814), (396, 740), (376, 670), (368, 600), (350, 520), (336, 440)], 84, T, 5)   # two old roots of the trunk, wound up into it
    old([(268, 814), (262, 750), (284, 676), (294, 600), (308, 520)], 70, D, 5)
    tips = np.array(tips)
    s.leaves(tips, ('#35584f', '#648a70', '#b4c592'), 46, 15, (2.4, 2, 1.6), .72, spacing=.85)
    s.dab(tips[q.choice(len(tips), 22)] + q.normal(0, 6, (22, 2)), '#7d5a3c', 2.4)
    X = 1190; Y = np.interp(X, xx, c) + 8
    s.shape(X, Y, 1.5, F.walker('#8fa07a', '#54483a', '#b8402c')); s.shape(X + 58, Y + 1, 1.4, F.walker('#efe6d6', '#6a7d92', '#7a5a43', stick=False)); s.shape(X + 98, Y + 3, 1.4, F.child()); s.shape(X - 58, Y + 3, 1.2, F.dog())
    # Stones and grass gathered where the roots go in.
    s.boulders([(x, 812 + q.uniform(-4, 10), q.uniform(8, 19)) for x in np.linspace(246, 420, 15)], ('#8fa3b3', '#d6dcda', '#faf7ee'))
    s.grass(np.stack([np.linspace(236, 424, 36), 822 + q.uniform(-6, 6, 36)], 1), '#a3a27c', .9, 15, 4)
    clear = lambda q: q[(q < 236) | (q > 440)]
    s.grass(np.array([(q, np.interp(q, xx, c) + r.uniform(2, 40)) for q in clear(r.uniform(0, W, 130))]), '#d2cca0', .9, 13, 4); s.grass(np.array([(q, np.interp(q, xx, c) + r.uniform(2, 40)) for q in clear(r.uniform(0, W, 60))]), '#6f8577', .8, 11, 4)
    s.birds(1260, 200, 5, '#5f7488')
    s.seal(1504, 838, 'M19 37V20M19 28L9 18M19 24L30 13M19 20L15 8')
    s.sky_at_night = {'moon': None, 'stars': 320, 'river': (1270, 210, -58), 'sky': ('#070d22', '#142145', '#3c4c7c'), 'warm': .7, 'dim': .78}
    return s

def rainier():
    s = Scene('rainier', 'Rainier, Reflection Lakes', 'Mount Rainier over a still lake, with firs, lupine and paintbrush on the near shore', 59)
    r = s.rng
    s.layer('back').sky((0, '#6f9bcb'), (.34, '#a3c1df'), (.58, '#dfe2e8'), (.7, '#f8e4d2')); s.glow(260, 560, 620, 260, '#ffe2bd', .7); s.cloud(30, 420, '#ffffff', 14, .85, .51)
    on, lit, dist, z = view('rainier')
    s.layer('far')
    f = on & (dist > 3300)
    ice = np.clip((z - 2000) / 900, 0, 1)
    f, t = carry(r, f, drawn(f, lit, dist, z) * .86 + ice * .2 - .08)
    s.rock(f, t, ramp('#5f80a6', '#86a2c1', '#b9cadb', '#eeeae8', '#fff6ea', n=6), least=26, eps=.85, soft=.8)
    s.veil(500, 690, '#eceef1', 0, .93, (.45, .4))
    s.mist([(300, 600, 420, 34, .9), (820, 590, 420, 26, .75), (1390, 600, 360, 34, .85), (1090, 600, 230, 34, .5)], '#f8f7f5')
    s.layer('land')
    s.firs([(x, 688 + r.normal(0, 3), r.uniform(40, 92)) for x in r.uniform(-20, W + 20, 62)], '#8faab4', '#a3bac0', '#c0d0d0', far=True)
    s.mist([(420, 684, 480, 18, .9), (1150, 686, 480, 16, .85)], '#eef4f5')
    big = [(x, 703 + r.normal(0, 3), h) for x, h in ((-8, 300), (46, 380), (104, 330), (150, 236), (196, 268), (238, 170), (282, 130), (330, 96), (1330, 120), (1368, 170), (1404, 214), (1446, 300), (1494, 250), (1540, 350), (1590, 300), (1290, 84), (640, 60), (668, 78), (1120, 58))]
    s.firs(big, '#36565a', '#527673', '#8fae98', 6, wild=True)
    x = np.linspace(-10, W + 10, 90); s.fill([np.vstack([np.stack([x, 702 + 3 * np.sin(x / 60)], 1), [(W + 10, 716), (-10, 716)]])], '#6d8a72'); s.fill([np.vstack([np.stack([x, 702 + 3 * np.sin(x / 60)], 1), np.stack([x, 706 + 3 * np.sin(x / 47)], 1)[::-1]])], '#b3bf8e')
    s.water(716, '#e4e6ea', '#93b4d3', .78, .3, 'M0 1432H3200V1630H2560L2400 1690H400L0 1660z')
    s.layer('front')
    s.ripples(40, '#f5fafb', 726, 850, 1, .55); s.ripples(14, '#7f9fb8', 740, 850, 1, .3)
    x = np.linspace(-10, W + 10, 100); top = 852 + 9 * np.sin(x / 130) + r.normal(0, 1.5, 100) - 26 * np.exp(-((x - 1420) / 240) ** 2) - 16 * np.exp(-((x - 160) / 240) ** 2)
    s.fill([np.vstack([np.stack([x, top], 1), [(W + 10, H + 10), (-10, H + 10)]])], '#4f6c5c')
    at = lambda n, a, b, lo=-3, hi=40: np.stack([(q := r.uniform(a, b, n)), np.interp(q, x, top) + r.uniform(lo, hi, n)], 1)
    s.boulders([(980, 852, 30), (1026, 858, 20), (1200, 842, 24), (420, 860, 24)], ('#617f9d', '#8da8c0', '#cad8e1'))
    s.grass(at(330, 0, W), '#8fae82', 1, 20, 5); s.grass(at(200, 0, W), '#d4d79e', .9, 18, 4)
    for col, n, w in (('#6f6fb8', 520, 2.4), ('#a9a6dc', 420, 2), ('#fbf6ec', 300, 2.2), ('#c8472f', 260, 2.8)):
        c0 = at(26, 0, W, 2, 34); p = c0[r.integers(0, 26, n)] + r.normal(0, 1, (n, 2)) * [26, 7]; p = p[p[:, 1] > np.interp(p[:, 0], x, top) - 9]; s.dab(np.vstack([p, p + [0, -2.5]])[:n], col, w)
    s.shape(1214, 832, 1.25, F.walker('#b8402c', stick=True), -1)
    s.birds(560, 260, 7, '#5b7086')
    s.seal(1504, 838, 'M5 34C12 28 14 16 18 13L23 13C27 18 28 28 34 34M12 26L18 22L22 26L27 23')
    s.sky_at_night = {'moon': (372, 150), 'phase': .5, 'sky': ('#0a1633', '#1a3463', '#456698')}
    return s

def bars(s, spots, body, lit, y):
    """Low bars and points running out from the far bank, so the water does not end in a ruled line."""
    a, b = [], []
    for x, w, h in spots:
        t = np.linspace(0, 1, 12); near = y + h * np.sin(np.pi * t) ** .7 * (1 + .22 * np.sin(9 * t + x)); xs = x + w * t
        a.append(np.vstack([np.stack([xs, near], 1), [(x + w, y - 5), (x, y - 5)]])); b.append(np.vstack([np.stack([xs, y - 5 + (near - y) * .45], 1), [(x + w, y - 6), (x, y - 6)]]))
    s.fill(a, body); s.fill(b, lit); s.stroke([q[1:11] + [0, 1.6] for q in a], '#f7faf8', 1, .5)

def wall(q, on, lit, dist, foot=712):
    """A sandstone wall: slabs between upright joints, a ledge, then level beds down to the talus. Also the dark varnish that runs down from the rims."""
    yy, xx = np.mgrid[0:H, 0:W].astype('f4'); d = np.log(np.where(on, dist, 1e5)); rim = np.zeros((H, W), 'f4')
    edge = np.abs(np.diff(d, axis=0, prepend=20)) > .3   # where one face stands in front of another
    rim = np.maximum.accumulate(np.where(edge & on, yy, 0), 0); up = np.clip(1 - (yy - rim) / np.maximum(foot - rim, 40), 0, 1)   # 1 at the rim, 0 at the foot
    big, small = (slabs(q, xx + noise(q, 5, 3, 2) * lean + rim * .15, *size) for lean, size in ((16, (34, 96)), (10, (12, 36)))); beds = np.interp(up + noise(q, 5, 4, 3) * .012, np.linspace(0, 1, 46), q.uniform(-1, 1, 46))
    ledge = lambda at, k: .2 * np.exp(-np.abs(up - at - .012) / .012) - .2 * np.exp(-np.abs(up - at + .02) / .02) if k else 0
    high = np.clip((up - .36) / .05, 0, 1)
    t = .47 + cv2.GaussianBlur(np.where(on, lit, 0).astype('f4'), (0, 0), 9) * .5 + (big + small * .6) * (.25 + .75 * high) + beds * .17 * (1 - high) + ledge(.36, 1) + ledge(.7, 1) * .6 + .24 * np.exp(-(yy - rim) / 9) - .1 * (rim < 1)
    runs = []
    for x in np.sort(q.uniform(0, 1010, 150)).astype(int):
        ys = np.nonzero(edge[:, x] & on[:, x])[0]
        if not len(ys): continue
        y = q.choice(ys) + 2; L = q.uniform(.1, .5) * (foot - y); w = q.uniform(1.5, 6)
        if L > 24: runs.append([(x - w, y), (x + w, y), (x + w * .8, y + L * .45), (x + w * .2, y + L), (x - w * .3, y + L * .9), (x - w * .7, y + L * .4)])
    return t, runs

def zion():
    s = Scene('zion', 'The Watchman, Zion', 'The Watchman above the Virgin River, cottonwoods along the bank and a heron in the shallows', 67)
    r = s.rng
    s.layer('back').sky((0, '#77a3cd'), (.34, '#abc8de'), (.56, '#e6e3dc'), (.72, '#f8e3c6')); s.glow(1240, 610, 560, 260, '#ffe0a8', .8); s.cloud(30, 380, '#fffaf0', 27, .9, .5)
    on, lit, dist, z = view('zion')
    s.layer('land')
    yy, xx = np.mgrid[0:H, 0:W]
    strata = cv2.GaussianBlur(np.interp(z, np.linspace(1200, 2010, 150), r.uniform(-1, 1, 150)).astype('f4'), (0, 0), 1)
    streak = noise(r, 130, 6, 3)
    far = on & (dist > 1500); near = on & (dist <= 1500)
    # The Watchman, set over to the right by itself.
    s.layer('far')
    t = norm(lit, far & (xx > 960), 2, 98) * .7 + .14 + strata * .14 + streak * .2 * np.clip((z - 1450) / 150, 0, 1)
    s.rock(far, t, ramp('#7d6470', '#a97368', '#cf9378', '#eec09c', '#f9e2c8', n=7), least=16, eps=.75, soft=.7)
    s.veil(430, 700, '#efe9e2', 0, .9, (.5, .36))
    s.mist([(1130, 620, 330, 24, .8), (1450, 640, 300, 24, .85), (900, 600, 220, 36, .5)], '#f7f4ee')
    s.layer('land')
    n2 = near & (yy < 760)
    t, streaks = wall(np.random.default_rng(8), n2, lit, dist)
    s.rock(n2, t + noise(r, 50, 40, 3) * .03, ramp('#745866', '#9c6c66', '#c48f78', '#e8bd9b', n=6), least=66, eps=1.05, soft=.8)
    s.fill(streaks, '#5f4a5a', .3)
    s.veil(330, 704, '#efe8e1', 0, .93, (.55, .3))
    s.mist([(330, 640, 330, 44, .75), (660, 660, 300, 38, .8)], '#f7f4ef')
    tips = np.array([(x + r.normal(0, 13), 704 - r.uniform(4, 44) * k) for x, k in zip(np.linspace(-20, W + 20, 56), r.uniform(.5, 1.3, 56)) for _ in range(6)])
    # Willows in a few uneven thickets, with the bank showing between them.
    q = s.r2; tall = lambda x: sum(h * np.exp(-((x - a) / w) ** 2) for a, w, h in ((20, 60, 1.5), (196, 34, .8), (330, 74, 1.25), (520, 46, .7), (700, 90, 1.2), (940, 40, .7), (1150, 60, .9), (1262, 26, .55), (1388, 58, 1.5), (1552, 52, 1.15)))
    tips = np.array([(x + 1.0, 706 - 44 * k * q.random() ** .8) for x in np.arange(-20, W + 20, 9.) if (k := tall(x)) > .22 for _ in range(2)])
    s.leaves(tips[::2], ('#7f9c86', '#b3bf8a', '#ecdc9f'), 24, 13, (2.7, 2.2, 1.8), .8, spacing=1.35, kinds=4); s.leaves(tips[1::2], ('#6f8a6c', '#a8a763', '#dcc27a'), 18, 11, (2.6, 2.2, 1.8), .8, spacing=2.6, kinds=2)
    for tx, L, w, a in ((1290, 58, 13, -84), (1420, 70, 16, -96), (1530, 62, 14, -88), (720, 40, 8, -92), (600, 48, 10, -86)):
        k = s.tree(tx, 716, L * 1.1, w, a, 3, 32, .08, .07, .78, wood=('#4a4540', '#94897a'), twig='#6a6156'); s.leaves(k, ('#7d9670', '#c8b866', '#f3dc92'), 34, 14, (2.3, 1.9, 1.6))
    x = np.linspace(-10, W + 10, 90); s.fill([np.vstack([np.stack([x, 712 + 3 * np.sin(x / 50)], 1), [(W + 10, 730), (-10, 730)]])], '#8b7d68'); s.fill([np.vstack([np.stack([x, 712 + 3 * np.sin(x / 50)], 1), np.stack([x, 717 + 3 * np.sin(x / 37)], 1)[::-1]])], '#c5bd8b')
    s.boulders([(q, 730 + r.uniform(0, 3), h) for q, h in ((66, 9), (84, 17), (108, 8), (402, 12), (424, 21), (447, 10), (640, 9), (880, 14), (902, 8), (1118, 9), (1134, 19), (1158, 12), (1176, 7), (1338, 8), (1462, 15), (1486, 24), (1512, 11))], ('#8a6a66', '#b88f80', '#e6c8b0'))
    s.water(729, '#e8e4dd', '#94b7cb', .7, open='M0 1458H3200V1800H710L600 1700H0z')
    s.layer('front')
    s.ripples(54, '#f7faf8', 738, 890, 1.1, .6); s.ripples(20, '#6f95ab', 745, 890, 1, .35)
    s.boulders([(1010, 806, 26), (1050, 812, 17), (1240, 850, 40), (1300, 862, 30), (1180, 858, 20), (780, 776, 13), (806, 778, 9)], ('#7f6063', '#b18678', '#ebcdb4'))
    bars(s, ((-40, 330, 15), (372, 150, 7), (1096, 210, 11), (1390, 260, 19)), '#a08d74', '#d3c795', 729)
    s.shape(1014, 790, 1.25, F.heron(), -1)
    # A cottonwood leaning from the near bank, gold with autumn.
    s.fill([[(-10, 838), (90, 818), (190, 822), (290, 846), (340, 880), (360, 910), (-10, 910)]], '#6d6650'); s.fill([[(-10, 836), (90, 816), (190, 820), (285, 843), (190, 836), (90, 832), (-10, 850)]], '#c9bf87')
    tips = s.tree(118, 828, 150, 40, -66, 6, 33, .09, .09, .765, wood=('#453f3a', '#94897a'), twig='#5d5449')
    s.leaves(tips, ('#a08a4a', '#dcb858', '#f8e4a0'), 46, 20, (2.6, 2.1, 1.7), .72)
    s.grass(np.stack([r.uniform(0, 340, 90), 846 + r.uniform(-6, 48, 90)], 1), '#efe0a4', 1, 24, 4); s.grass(np.stack([r.uniform(0, 340, 60), 850 + r.uniform(-6, 48, 60)], 1), '#4f5a45', 1, 22, 4)
    s.birds(900, 250, 6, '#6a6a78')
    s.seal(1504, 838, 'M5 35L13 22L19 8L25 21L33 35M14 35L19 24L24 35')
    s.sky_at_night = {'moon': (1210, 170), 'phase': .34, 'sky': ('#0c1530', '#22305c', '#5a648f'), 'fog': '#84889a', 'warm': 1}
    return s

def golden_gate():
    """The bridge at its true size, seen from the bluffs off its south end."""
    s = Scene('golden-gate', 'Golden Gate', 'The Golden Gate Bridge rising out of sea fog, with a wind-bent cypress and a small sailboat', 71)
    r = s.rng
    s.layer('back').sky((0, '#86aabf'), (.36, '#aeccd3'), (.6, '#e0e8e2'), (.76, '#f8ecd6')); s.glow(620, 640, 620, 260, '#ffe9c0', .7); s.cloud(40, 460, '#ffffff', 41, .55, .46)
    s.layer('land')
    yy, xx = np.mgrid[0:H, 0:W]
    def hills(seed, base, tops, ramp_, spurs=34):
        """Grassy headlands: a few rounded tops, and spurs that leave each one the way it falls, lit from the left."""
        q = np.random.default_rng(seed); x = np.arange(W); c = base - 14 * np.log(sum(np.exp(h / 14 * np.exp(-((x - a) / w) ** 2)) for a, h, w in tops)) + noise(q, 16, 2, 4)[450] * 7
        m = yy > c; dep = yy - c; away = cv2.GaussianBlur(np.gradient(c)[None].astype('f4'), (0, 0), 16)[0] * 2.4
        n = noise(q, spurs, 5, 2); n = cv2.remap(n, (xx - dep * away[None] + noise(q, 12, 8, 3) * 3).astype('f4'), (dep * 1.2 + 200).astype('f4'), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REFLECT)
        side = cv2.GaussianBlur(np.gradient(n, axis=1), (0, 0), 1.5); s.rock(m, .62 - np.clip(away, -.7, .7) * .35 + np.clip(side / side[m].std(), -2, 2) * .12 * np.clip(dep / 14, 0, 1) - dep / 420, ramp_, 44, 1, 1)
    hills(3, 672, [(330, 60, 150), (560, 104, 150), (740, 70, 110), (985, 122, 150), (1190, 84, 130), (1440, 66, 200)], ramp('#9db3c6', '#b9cad6', '#d8e2e6', n=5))
    s.veil(560, 700, '#e8eef0', 0, .95); s.mist([(420, 640, 480, 30, .8), (1180, 660, 420, 26, .8)], '#f4f7f7')
    hills(12, 742, [(420, 96, 150), (640, 46, 120), (1010, 34, 130), (1290, 62, 170), (1570, 78, 160)], ramp('#6f8f93', '#8fab9f', '#bccbab', '#e2e2c0', n=5), 26)
    s.veil(640, 790, '#eaf0f1', 0, .97, (.4, .4))
    # Metres: x along the bridge, y up. The camera stands off to one side.
    eye = np.array([2046., 60., -473.]); th = math.radians(24.5); foc = 2500   # near tower stands right of the chat, far one left
    def P(x, y, z=0.):
        d = np.array([x, y, z]) - eye; b = -d[0] * math.cos(th) + d[2] * math.sin(th)
        return (930 + foc * (d[0] * math.sin(th) + d[2] * math.cos(th)) / b, 706 - foc * d[1] / b)
    red, lit_, dark = '#b8452f', '#e08262', '#82302a'
    deck = lambda x: 67 + 6 * (1 - ((x - 640) / 985.) ** 2)
    cab = lambda x: 78 + (227 - 78) * ((x - 640) / 640.) ** 2 if 0 <= x <= 1280 else (227 - (227 - 70) * (-x if x < 0 else x - 1280) / 343.)
    xs = np.linspace(-343, 1623, 150)
    for zz, c1, w in ((27, dark, 2), (0, red, 3)):
        if zz == 27: 
            for X in (0, 1280): tower(s, P, X, zz, dark, dark)
        s.stroke([[P(x, cab(x), zz) for x in xs]], c1, w)
        s.stroke([[P(x, cab(x), zz), P(x, deck(x), zz)] for x in np.arange(-328, 1610, 15.240)], c1, .8, .7)
        s.fill([[P(x, deck(x), zz) for x in xs] + [P(x, deck(x) - 8, zz) for x in xs[::-1]]], c1)
        if zz == 0:
            s.stroke([[P(x, deck(x) - (0 if i % 2 else 8), zz) for i, x in enumerate(np.arange(-343, 1623, 9))]], dark, 1, .8); s.stroke([[P(x, deck(x) + .5, zz) for x in xs]], lit_, 1.5)
            for X in (0, 1280): tower(s, P, X, zz, red, lit_)
    for X in (0, 1280):   # struts between the two legs of each tower
        for lo, hi in STRUTS: s.fill([[P(X, lo, 0), P(X, lo, 27), P(X, hi, 27), P(X, hi, 0)]], red if lo > 67 else dark)
        s.stroke([[P(X, hi, 1), P(X, hi, 26)] for lo, hi in ((l, h) if h > l else (h, l) for l, h in STRUTS)], lit_, 1.6)   # light on each ledge
        s.stroke([[P(X, a, 0), P(X, b, 27)] for a, b in ((50, 30), (30, 50), (22, 2), (2, 22))], dark, 3.2)   # the crossed bracing under the deck
    s.veil(650, 800, '#e6eef0', 0, .86, (.5, .4))
    s.mist([(400, 748, 340, 46, .85), (790, 744, 260, 34, .7), (1250, 752, 330, 44, .85), (1550, 716, 200, 40, .7), (600, 690, 180, 34, .45)], '#f8fafa')
    s.water(792, '#d5e2e4', '#86adbc', .62, open='M0 1584H3200V1800H790L640 1700L560 1584z')
    s.layer('front')
    s.ripples(50, '#f7fbfb', 798, 890, 1.1, .6); s.ripples(16, '#7f9fb5', 805, 890, 1, .35)
    pier(s, P, 1280, red, lit_, dark)
    s.add('<g class="b">'); x0, y0 = 1424, 838; s.fill([[(x0 + 1, y0 + 5), (x0 + 2, y0 + 42), (x0 + 22, y0 + 6)], [(x0 - 2, y0 + 5), (x0 - 3, y0 + 36), (x0 - 16, y0 + 6)]], '#f4f5ef', .38); s.fill([[(x0 - 22, y0 - 5), (x0 + 26, y0 - 5), (x0 + 18, y0 + 3), (x0 - 16, y0 + 3)]], '#3f4d5c'); s.fill([[(x0 + 1, y0 - 7), (x0 + 1, y0 - 62), (x0 + 25, y0 - 8)]], '#fbf8ef'); s.fill([[(x0 - 2, y0 - 7), (x0 - 2, y0 - 54), (x0 - 18, y0 - 8)]], '#e3e6e2'); s.stroke([[(x0, y0 - 5), (x0, y0 - 66)]], '#4b4c46', 1.2); s.stroke([[(x0 - 14, y0 + 6), (x0 + 10, y0 + 6)], [(x0 - 6, y0 + 10), (x0 + 4, y0 + 10)]], '#f7fbfb', 1); s.add('</g>')
    # Headland and cypress.
    on = yy > 800 + 150 * np.clip((np.arange(W) - 190) / 260., 0, 1) ** 1.5 - 34 * np.exp(-((np.arange(W) - 70) / 130.) ** 2) + noise(r, 26, 2, 4)[300] * 6
    s.rock(on & (np.arange(W) < 470), comb(.8 - np.clip((yy - 800) / 140, 0, .6) + crags(r, on, .4, 160, 8) * .3 + noise(r, 60, 50, 3) * .2, on, 26, 4), ramp('#4f6468', '#75898a', '#a9b5a6', '#dcd9b8', n=5), 40, 1)
    tips = s.tree(92, 780, 118, 34, -52, 5, 30, .1, -.015, .78, wood=('#40403d', '#8f897c'), twig='#54524b', first=[(.6, -100, 96, 14), (.5, -20, 74, 11)])
    s.leaves(tips, ('#2f5450', '#557f6c', '#a4bd8c'), 62, 21, (2.7, 2.2, 1.8), .42, spacing=.8)
    q = r.uniform(0, 300, 70); s.grass(np.stack([q, 792 + r.uniform(0, 60, 70)], 1), '#e2dfae', 1, 16, 4)
    s.dab(np.stack([r.normal(180, 60, 120), 806 + np.abs(r.normal(0, 16, 120))], 1), '#e0913a', 2.6)
    s.birds(620, 300, 8, '#5f7285'); s.birds(860, 600, 4, '#7d8f9d', 5)
    s.seal(1504, 838, 'M12 36V8M26 36V8M12 14H26M12 24H26M4 20C8 18 10 14 12 8M26 8C28 14 30 18 34 20')
    s.sky_at_night = {'moon': (1482, 130), 'sky': ('#0a1a2e', '#1c3c58', '#40647b'), 'fog': '#909faa'}
    # Floodlights stand on the deck and fade up the towers.
    s.defs.append('<linearGradient id="tl" x2="0" y2="1"><stop offset="0" stop-color="#b4553f" stop-opacity=".3"/><stop offset="1" stop-color="#e0704a" stop-opacity=".8"/></linearGradient>')
    for X, foot in ((0, 116), (1280, 72)):
        q = [[P(X - w, max(lo, foot), z), P(X - w, hi, z), P(X + w, hi, z), P(X + w, max(lo, foot), z)] for z in (27, 0) for lo, hi, w in LEG if hi > foot] + [[P(X, lo, 0), P(X, lo, 27), P(X, hi, 27), P(X, hi, 0)] for lo, hi in STRUTS if hi > foot]
        s.lamps.append(f'<path d="{brush.path(q, True)}" fill="url(#tl)"/>')
    a, b = P(1280, 0, 0)[0], P(1280, 0, 27)[0]; s.lamps.append(f'<path d="{brush.path([[(c - k, y), (c + k, y)] for y, c, k in zip(np.arange(878, 899, 3), s.r2.choice([a, b], 7) + s.r2.normal(0, 4, 7), s.r2.uniform(6, 16, 7))])}" fill="none" stroke="#d8694a" stroke-width="2.6" opacity=".4" clip-path="url(#nw)"/>')
    s.bulbs([P(X, 229, z) for X in (0, 1280) for z in (0, 27)], 8, '#ff7a5c'); s.bulbs([q for q in (P(x, deck(x) + 6) for x in np.r_[np.arange(80, 1330, 46), np.arange(1330, 1600, 16)]) if 470 < q[0] < W and not 1232 < q[0] < 1326], 6, streak=True)
    return s

LEG = (0, 67, 9.5), (67, 116, 8), (116, 152, 7), (152, 186, 6), (186, 227, 5)   # metres above the water, and half the width
STRUTS = (222, 211), (190, 180), (156, 146), (120, 108), (60, 50), (30, 22)

def pier(s, P, X, body, edge, dark):
    """The foot of the near tower, which stands in front of the far shore's mist: it clears toward the water."""
    s.defs.append(f'<linearGradient id="pf" gradientUnits="userSpaceOnUse" x1="0" y1="1570" x2="0" y2="1720"><stop offset="0" stop-color="{body}" stop-opacity="0"/><stop offset="1" stop-color="{body}"/></linearGradient><linearGradient id="pd" gradientUnits="userSpaceOnUse" x1="0" y1="1570" x2="0" y2="1720"><stop offset="0" stop-color="{dark}" stop-opacity="0"/><stop offset="1" stop-color="{dark}"/></linearGradient>')
    leg = lambda z, a, b: [P(X + a, 3, z), P(X + a, 34, z), P(X + b, 34, z), P(X + b, 3, z)]
    s.fill([leg(27, -9.5, 9.5)], 'url(#pd)'); s.fill([[P(X, 22, 0), P(X, 22, 27), P(X, 30, 27), P(X, 30, 0)]], 'url(#pd)')
    s.fill([leg(0, -9.5, 9.5)], 'url(#pf)')
    # The concrete fender: a long oval wall round both legs.
    t = np.linspace(0, 2 * math.pi, 40); top = [P(X + 21 * math.cos(a), 4.5, 13.5 + 31 * math.sin(a)) for a in t]; foot = [P(X + 21 * math.cos(a), -1, 13.5 + 31 * math.sin(a)) for a in t]
    x = [p[0] for p in top]; l, r = int(np.argmin(x)), int(np.argmax(x))
    s.fill([foot], '#8d9a98'); s.fill([[top[l], top[r], foot[r], foot[l]]], '#8d9a98'); s.fill([top], '#c9cfc6')
    s.fill([[P(X + a, 4.5, z), P(X + b, 4.5, z), P(X + b, 9, z), P(X + a, 9, z)] for z in (27, 0) for a, b in ((-11, 11),)], '#a9b2ac')
    s.stroke([[(foot[l][0] - 14 + 9 * k, foot[l][1] + 5 + 4 * k), (foot[r][0] + 10 - 12 * k, foot[l][1] + 5 + 4 * k)] for k in range(3)], '#f7fbfb', 1.1, .55)

def tower(s, P, X, z, body, edge):
    """One leg: it steps in as it climbs, as the real ones do."""
    for lo, hi, w in LEG:
        s.fill([[P(X - w, lo, z), P(X - w, hi, z), P(X + w, hi, z), P(X + w, lo, z)]], body)
        s.fill([[P(X - w, lo, z), P(X - w, hi, z), P(X - w * .35, hi, z), P(X - w * .35, lo, z)]], edge)

ALL = [tetons, monument_valley, delicate_arch, bristlecone, rainier, zion, golden_gate]
