"""Look at a real place through its elevation, and keep what the light needs to move across it.

quiet-west/art/terrain.py does this for paintings lit from one side. The Mac desktop moves the sun, so here each pixel
keeps which way its ground faces, how far off it is, and how high the sun must stand in each direction to reach it.

    uv run --with numpy --with scipy --with opencv-python-headless python relief.py <folder for elevation> [place]

Elevation comes from the USGS 3D Elevation Program, which is public, and is kept in the folder given for next time.
Writes ../desktop/relief/<place>-{land,sun}.jpg, -far.png and .json.
"""
import json, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import cv2
import numpy as np
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).parent.parent / 'desktop' / 'relief'
W, H, TURNS = 4800, 2700, 16   # looked at finely, and kept at half that, so ridges come out smooth
URL = 'https://elevation.nationalmap.gov/arcgis/rest/services/3DEPElevation/ImageServer/exportImage'

# west, south, east, north and cell in metres of a UTM zone; the viewer; where they look, how wide, how near and far;
# the row of the level line in a picture 900 high; how much taller than life it stands; and the arc the sun and moon can shine from.
# The survey smooths over cliffs and thin spires. `sheer` stands the walls between two heights upright again, and each of `thumbs` puts back
# a spire: where it is, its radius, its top, and how low and how far around it the ground is cut down.
PLACES = {
    'rainier': dict(zone=26910, box=(582000, 5179500, 598000, 5196500), cell=5, eye=(596887, 5180180), up=4, heading=332, wide=58, near=1500, far=16000, level=700, lift=1, arc=(45, 315)),
    'tetons': dict(zone=26912, box=(505000, 4833500, 529000, 4851500), cell=6, eye=(527092, 4834221), up=4, heading=301.5, wide=40, near=2500, far=23000, level=700, lift=1.3, arc=(45, 325)),
    'zion': dict(zone=26912, box=(322500, 4111500, 327500, 4122000), cell=2.5, eye=(324809, 4120838), up=6, heading=177, wide=54, near=120, far=9000, level=700, lift=1.05, arc=(60, 300)),
    'monument-valley': dict(zone=26912, box=(578000, 4088500, 590000, 4097500), cell=3, eye=(579012, 4093310), up=6, heading=79, wide=54, near=250, far=10500, level=560, lift=1, arc=(60, 300),
        sheer=(1745, 1865), thumbs=((580569, 4094104, 7.5, 1830, 1764, 46), (582911, 4094149, 8, 1822, 1752, 40))),
}

def fetch(folder, name, p):
    """The ground as one grid, north at the top. Asked for in pieces, since the service turns away large ones."""
    kept = folder / f'{name}.npy'
    if kept.exists(): return np.load(kept)
    x0, y0, x1, y1 = p['box']; size = int(1000 * p['cell'])
    def piece(at):
        x, y = at; file = folder / f'{name}-{x}-{y}.tif'; w, h = min(size, x1 - x), min(size, y1 - y)
        ask = f"{URL}?bbox={x},{y},{x+w},{y+h}&bboxSR={p['zone']}&imageSR={p['zone']}&size={int(w / p['cell'])},{int(h / p['cell'])}&format=tiff&pixelType=F32&interpolation=RSP_BilinearInterpolation&f=image"
        for wait in range(10):
            z = cv2.imread(str(file), cv2.IMREAD_UNCHANGED) if file.exists() else None
            if z is not None: return z
            time.sleep(wait); subprocess.run(['curl', '-s', '--max-time', '40', '-o', file, ask], check=False)   # a busy service gets a rest
        raise SystemExit(f'No elevation for {at}')
    ys, xs = list(range(y0, y1, size))[::-1], list(range(x0, x1, size))
    with ThreadPoolExecutor(2) as pool: got = list(pool.map(piece, [(x, y) for y in ys for x in xs]))
    z = np.vstack([np.hstack(got[i * len(xs):(i + 1) * len(xs)]) for i in range(len(ys))]); np.save(kept, z)
    return z

def sample(z, r, c): return cv2.remap(z, c.astype('f4'), r.astype('f4'), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)

def main():
    folder, name = Path(sys.argv[1]), (sys.argv[2:] or ['rainier'])[0]; p = PLACES[name]; folder.mkdir(parents=True, exist_ok=True)
    z = fetch(folder, name, p).astype('f4'); cell, (x0, _, _, y1), (ex, ey) = p['cell'], p['box'], p['eye']
    if 'sheer' in p:
        lo, hi = p['sheer']; t = np.clip((z - lo) / (hi - lo) / .6, 0, 1); u = (z - hi) / 12
        z = np.where(z < lo, z, np.where(z < hi, lo + (hi - lo) * (1 - (1 - t) ** 2), hi + 12 * (np.floor(u) + np.clip((u % 1 - .5) / .3, 0, 1)))).astype('f4')   # and the caps in ledges
    for tx, ty, wide, high, foot, clear in p.get('thumbs', ()):
        gy, gx = np.mgrid[:z.shape[0], :z.shape[1]]; off = np.hypot(x0 + (gx + .5) * cell - tx, y1 - (gy + .5) * cell - ty)
        z = np.where(off < clear, np.minimum(z, foot + 34 * (off / clear) ** 1.6), z); z = np.maximum(z, np.where(off < wide * 1.5, foot + (high - foot) * np.clip((wide * 1.5 - off) / (wide * .5), 0, 1), 0)).astype('f4')
    rc = lambda x, y: ((y1 - y) / cell - .5, (x - x0) / cell - .5)
    eye = float(sample(z, *(np.array([[v]]) for v in rc(ex, ey)))[0, 0]) + p['up']

    # One column for each direction, walked outward until the ground hides what is behind it.
    r, d = [], p['near']
    while d < p['far']: r.append(d); d += max(cell * .7, d * .0008)
    r = np.array(r); az = np.radians(p['heading'] + (np.arange(W) + .5 - W / 2) / W * p['wide']); K = W / np.radians(p['wide'])
    E, N = ex + np.outer(np.sin(az), r), ey + np.outer(np.cos(az), r); zz = sample(z, *rc(E, N))
    y = K * (zz - eye - r ** 2 / 2 / 6371000 * .87) / r * p['lift']; top = np.maximum.accumulate(y, 1)
    base = p['level'] / 900 * H; rows = base - (np.arange(H) + .5)
    at = np.stack([np.searchsorted(top[i], rows[::-1])[::-1] for i in range(W)], 1); sky = at >= len(r); at = np.minimum(at, len(r) - 1)
    c = np.broadcast_to(np.arange(W), at.shape); e, n, g = E[c, at], N[c, at], zz[c, at]; hr, hc = rc(e, n)

    # Which way the ground faces: its broad shape, with some of the fine kept, so the light falls in washes and not in grain.
    def face(s):
        gy, gx = np.gradient(gaussian_filter(z, s), cell); return sample(gx, hr, hc), -sample(gy, hr, hc)
    (ax, ay), (bx, by) = face(3), face(.8); sx, sy = (.4 * ax + .6 * bx) * p['lift'], (.4 * ay + .6 * by) * p['lift']
    k = 1 / np.sqrt(1 + sx ** 2 + sy ** 2); h = np.radians(p['heading']); east, north = -sx * k, -sy * k
    right, ahead = east * np.cos(h) - north * np.sin(h), east * np.sin(h) + north * np.cos(h)
    hollow = sample(gaussian_filter(z, 14) - gaussian_filter(z, 1.5), hr, hc)   # above 0 in gullies, below on ribs
    land = np.stack([hollow / 60 + .5, ahead / 2 + .5, right / 2 + .5], 2); land[sky] = .5; land = cv2.resize(land.astype('f4'), (W // 2, H // 2), interpolation=cv2.INTER_AREA)

    # Ground nearer than the view begins has no shape of its own, so it is let go flat, and mist hides it.
    lost = cv2.GaussianBlur((at == 0).astype('f4'), (0, 0), W / 80); lost = np.clip(lost * 2, 0, 1); ease = cv2.resize(lost, (W // 2, H // 2), interpolation=cv2.INTER_AREA)[..., None]; land = land * (1 - ease) + .5 * ease

    # How high the sun must be, in each of some directions, to clear the ground on that side.
    small = (W // 4, H // 4); pick = lambda a: cv2.resize(a.astype('f4'), small, interpolation=cv2.INTER_NEAREST)
    pr, pc, pg = pick(hr), pick(hc), pick(g); soft = gaussian_filter(z, 1.2); steps = [25 * 1.17 ** i for i in range(37)]
    bare = cv2.resize(lost, small, interpolation=cv2.INTER_AREA)
    def rise(i):
        a = np.radians(p['arc'][0] + (p['arc'][1] - p['arc'][0]) * i / (TURNS - 1)); best = np.zeros(pg.shape, 'f4')
        for s in steps: best = np.maximum(best, (sample(soft, pr - np.cos(a) * s / cell, pc + np.sin(a) * s / cell) - pg) / s)
        return np.degrees(np.arctan(best * p['lift'])) / 60 * (1 - bare) + .05 * bare
    with ThreadPoolExecutor(6) as pool: up = list(pool.map(rise, range(TURNS)))
    sun = np.vstack([np.hstack(up[i:i + 4]) for i in range(0, TURNS, 4)])

    far = np.log(r[at][::2, ::2] / p['near'])   # never blended: halfway between a hill and the mountain behind it there is nothing
    far = far / np.log(p['far'] / p['near'])
    OUT.mkdir(exist_ok=True); byte = lambda a: np.clip(a * 255 + .5, 0, 255).astype('u1')
    fine = [cv2.IMWRITE_JPEG_QUALITY, 90, cv2.IMWRITE_JPEG_SAMPLING_FACTOR, cv2.IMWRITE_JPEG_SAMPLING_FACTOR_444]
    cv2.imwrite(str(OUT / f'{name}-land.jpg'), byte(land), fine)
    cv2.imwrite(str(OUT / f'{name}-sun.jpg'), byte(sun), [cv2.IMWRITE_JPEG_QUALITY, 88])
    cv2.imwrite(str(OUT / f'{name}-far.png'), np.clip(far * 65535, 0, 65535).astype('u2'))
    keep = {k: p[k] for k in ('heading', 'wide', 'near', 'far', 'level', 'lift', 'arc')}
    (OUT / f'{name}.json').write_text(json.dumps(keep | {'eye': round(eye, 1), 'ridge': [round(float((base - v) / H * 900), 2) for v in (top[::2, -1] + top[1::2, -1]) / 2]}))
    print(name, 'eye', round(eye), 'highest', round(float(z.max())), 'ridge', round(900 * float(base - top.max()) / H))

if __name__ == '__main__': main()
