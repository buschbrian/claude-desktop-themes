"""Look at real elevation data from a real place, and keep what the eye would see.

Each view is a panorama: one column per compass direction, walked outward from the
viewer until the ground hides whatever is behind it. The result is a small PNG a
view (red = light and shadow, green = distance, blue = height) that build.py paints from,
so the paintings can be rebuilt without the elevation files.

    python terrain.py <folders of elevation files, split by ;> [view ...]

It looks for USGS 3DEP tiles by their own names, and for two grids made from USGS data:
wyoming_dem_filled_60m.tif (60 m, Albers) and z.npy (Rainier, 4 m, UTM zone 10).
"""
import json, sys
from pathlib import Path
import cv2
import numpy as np

HERE = Path(__file__).parent
W, H = 1600, 900

class LatLon:
    """A USGS one-degree tile in latitude and longitude."""
    def __init__(s, path, north, west, crop):
        z = cv2.imread(str(path), cv2.IMREAD_UNCHANGED)
        n = z.shape[0] - 12
        s.d = 1 / n
        la0, la1, lo0, lo1 = crop
        s.N, s.Wt = north + 6 * s.d, west - 6 * s.d
        r0, r1 = int((s.N - la1) / s.d), int((s.N - la0) / s.d)
        c0, c1 = int((lo0 - s.Wt) / s.d), int((lo1 - s.Wt) / s.d)
        r0, c0 = max(r0, 0), max(c0, 0)
        s.z = z[r0:r1, c0:c1].copy()
        s.N -= r0 * s.d; s.Wt += c0 * s.d
        s.res = s.d * 111132
    def rc(s, lat, lon): return (s.N - lat) / s.d - .5, (lon - s.Wt) / s.d - .5

class Projected:
    """A grid in metres. `to` turns latitude and longitude into its easting and northing."""
    def __init__(s, z, x0, y1, res, to): s.z, s.x0, s.y1, s.res, s.to = z, x0, y1, res, to
    def rc(s, lat, lon):
        x, y = s.to(lat, lon)
        return (s.y1 - y) / s.res - .5, (x - s.x0) / s.res - .5

def utm(cm):
    a, e2, k = 6378137., .00669437999, .9996
    def f(lat, lon):
        p, l = np.radians(lat), np.radians(np.asarray(lon) - cm)
        ep = e2 / (1 - e2); N = a / np.sqrt(1 - e2 * np.sin(p) ** 2); T = np.tan(p) ** 2; C = ep * np.cos(p) ** 2; A = l * np.cos(p)
        M = a * ((1 - e2/4 - 3*e2**2/64 - 5*e2**3/256) * p - (3*e2/8 + 3*e2**2/32 + 45*e2**3/1024) * np.sin(2*p) + (15*e2**2/256 + 45*e2**3/1024) * np.sin(4*p) - 35*e2**3/3072 * np.sin(6*p))
        x = k * N * (A + (1 - T + C) * A**3 / 6) + 500000
        y = k * (M + N * np.tan(p) * (A**2/2 + (5 - T + 9*C + 4*C*C) * A**4 / 24))
        return x, y
    return f

def albers(p1, p2, p0, l0):
    e2 = .00669438; e = np.sqrt(e2); a = 6378137.
    q = lambda p: (1 - e2) * (np.sin(p) / (1 - e2 * np.sin(p) ** 2) - np.log((1 - e * np.sin(p)) / (1 + e * np.sin(p))) / 2 / e)
    m = lambda p: np.cos(p) / np.sqrt(1 - e2 * np.sin(p) ** 2)
    p1, p2, p0 = np.radians([p1, p2, p0])
    n = (m(p1) ** 2 - m(p2) ** 2) / (q(p2) - q(p1)); C = m(p1) ** 2 + n * q(p1)
    rho = lambda p: a * np.sqrt(C - n * q(p)) / n
    def f(lat, lon):
        r, t = rho(np.radians(lat)), n * np.radians(np.asarray(lon) - l0)
        return r * np.sin(t), rho(p0) - r * np.cos(t)
    return f

def sample(z, r, c):
    return cv2.remap(z, c.astype('f4'), r.astype('f4'), cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT, borderValue=-9999)

def look(g, lat, lon, heading, fov, far, up=2., near=60., vex=1.3, base=700, light=(-55, 28), eye=None):
    """Return light, distance and height for each pixel; distance 0 is sky."""
    z = g.z
    gy, gx = np.gradient(cv2.GaussianBlur(z, (0, 0), .8), g.res)
    r, d = [], near
    while d < far:
        r.append(d); d += max(g.res * .7, d * .0016)
    r = np.array(r)
    az = np.radians(heading + (np.arange(W) + .5 - W / 2) / W * fov)
    E, N = np.outer(np.sin(az), r), np.outer(np.cos(az), r)
    la = lat + N / 111132; lo = lon + E / (111320 * np.cos(np.radians(lat)))
    R, C = g.rc(la, lo)
    zz = sample(z, R, C)
    r0, c0 = g.rc(np.array([[lat]]), np.array([[lon]]))
    ground = float(sample(z, r0, c0)[0, 0]) if eye is None else eye
    K = W / np.radians(fov)
    t = (zz - ground - up - r ** 2 / 2 / 6371000 * .87) / r
    y = K * t * vex
    top = np.maximum.accumulate(y, 1)
    rows = base - (np.arange(H) + .5)
    idx = np.stack([np.searchsorted(top[i], rows[::-1])[::-1] for i in range(W)], 1)
    sky = idx >= len(r); idx = np.minimum(idx, len(r) - 1)
    cols = np.broadcast_to(np.arange(W), idx.shape)
    hr, hc = R[cols, idx], C[cols, idx]
    sx, sy = sample(gx, hr, hc) * vex, -sample(gy, hr, hc) * vex
    a, e = np.radians(heading + light[0]), np.radians(light[1])
    ln = np.array([np.sin(a) * np.cos(e), np.cos(a) * np.cos(e), np.sin(e)])
    lit = (-sx * ln[0] - sy * ln[1] + ln[2]) / np.sqrt(1 + sx ** 2 + sy ** 2)
    dist = np.where(sky, 0, r[idx]); hgt = np.where(sky, 0, zz[cols, idx])
    print('  eye', round(ground), 'top row', int(np.argmax((~sky).any(1))), 'z', hgt[~sky].min().round(), hgt.max().round())
    return np.where(sky, 0, lit), dist, hgt

def usgs(root, name): return next(p for d in root.split(';') for p in Path(d).rglob(name))

def wyoming(root):
    z = cv2.imread(str(usgs(root, 'wyoming_dem_filled_60m.tif')), cv2.IMREAD_UNCHANGED)
    to = albers(41.7, 44.3, 43, -107.5)
    x, y = to(43.74, -110.8); c, r = int((x + 435000) / 60), int((327000 - y) / 60)
    z = cv2.resize(z[r-400:r+400, c-400:c+400], None, fx=3, fy=3, interpolation=cv2.INTER_CUBIC)
    return Projected(z, -435000 + (c - 400) * 60, 327000 - (r - 400) * 60, 20, to)

def rainier(root):
    z = np.load(usgs(root, 'z.npy'), mmap_mode='r')
    return Projected(np.nan_to_num(np.array(z[2500:9000:2, 1500:7500:2])), 577000 + 6000, 5209000 - 10000, 8, utm(-123))

def views(root):
    U = lambda n, la, lo, crop: LatLon(usgs(root, n), la, lo, crop)
    return {
        'monument-valley': lambda: look(U('USGS_13_n37w111_*.tif', 37, -111, (36.86, 37.0, -110.2, -110.0)), 36.9828, -110.1125, 73, 60, 12000, up=8, vex=1.6),
        'la-sals': lambda: look(U('USGS_13_n39w110_*.tif', 39, -110, (38.2, 38.8, -109.55, -109.0)), 38.7436, -109.4993, 133, 30, 60000, up=6, near=12000, vex=1.7),
        'wheeler-peak': lambda: look(U('USGS_1_n39w115_*.tif', 39, -115, (38.9, 39.0, -114.4, -114.2)), 38.9990, -114.2700, 238, 56, 9000, up=250, near=600, vex=1.25, light=(-60, 30)),
        'tetons': lambda: look(wyoming(root), 43.6605, -110.6640, 300, 50, 26000, up=4, near=1500, vex=1.3, light=(55, 32)),
        'rainier': lambda: look(rainier(root), 46.7690, -121.7300, 332, 58, 16000, up=4, near=3000, vex=1.0, light=(75, 34)),
        'zion': lambda: look(U('USGS_13_n38w113_*.tif', 38, -113, (37.1, 37.3, -113.05, -112.88)), 37.2176, -112.9745, 177, 54, 9000, up=6, near=120, vex=1.05),
    }

def main():
    root, want = sys.argv[1], sys.argv[2:]
    todo = views(root)
    for k in want or todo:
        print(k); save(k, *todo[k]())

def save(k, lit, dist, hgt):
    on = dist > 0
    lo, hi = hgt[on].min(), hgt[on].max(); ld = np.log(np.maximum(dist, 1)); a, b = ld[on].min(), ld[on].max()
    img = np.zeros((H, W, 3), 'u1')
    img[..., 2] = np.clip((lit * .5 + .5) * 255, 0, 255)
    img[..., 1] = np.where(on, 1 + (ld - a) / (b - a) * 254, 0)
    img[..., 0] = np.clip((hgt - lo) / (hi - lo) * 255, 0, 255)
    img[~on] = 0
    cv2.imwrite(str(HERE / 'views' / f'{k}.png'), img)
    (HERE / 'views' / f'{k}.json').write_text(json.dumps({'distance': [float(np.exp(a)), float(np.exp(b))], 'height': [float(lo), float(hi)]}))

if __name__ == '__main__': main()
