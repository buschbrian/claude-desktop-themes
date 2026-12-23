// Writes hooks/land.ts: each landmark modelled as a small landform, lit from the upper left and traced into a few flat shapes.
// Shapes are from general knowledge of each place, not from survey data. Run: node scripts/build-land.mjs
import { writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const PX = 2 // samples to a scene unit, and the scale the paths are written at
const HALF = 150
const W = HALF * 2 * PX
const H = 250 * PX
const FLOOR = 14 // how far below the ground line a shape goes on
const clamp = (x, lo = 0, hi = 1) => Math.min(hi, Math.max(lo, x))
const ease = x => { const t = clamp(x); return t * t * (3 - 2 * t) }
const hash = (x, y) => { let h = Math.imul(x, 374761393) + Math.imul(y, 668265263); h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967296 }
const noise = (x, y) => { const i = Math.floor(x), j = Math.floor(y), u = ease(x - i), v = ease(y - j); return (hash(i, j) * (1 - u) + hash(i + 1, j) * u) * (1 - v) + (hash(i, j + 1) * (1 - u) + hash(i + 1, j + 1) * u) * v }
const fbm = (x, y, n = 4) => { let s = 0, a = 0.5; for (let k = 0; k < n; k++) { s += a * (noise(x, y) - 0.5) * 2; x = x * 2 + 17.3; y = y * 2 + 9.1; a /= 2 } return s }

/** A landform from its ridges: [x, depth, height] points, falling away at `slope`, cut by ribs that run down from the crest. */
const ridges = (lines, { slope = 1.5, rib = 0.5, every = 9, seed = 0, rough = 5 } = {}) => (x, y) => {
  let best = -99
  lines.forEach((line, n) => {
    let run = 0
    for (let k = 0; k + 1 < line.length; k++) {
      const [ax, ay, ah] = line[k], [bx, by, bh] = line[k + 1]
      const dx = bx - ax, dy = by - ay, long = Math.hypot(dx, dy)
      const t = clamp(((x - ax) * dx + (y - ay) * dy) / long ** 2)
      const off = Math.hypot(x - ax - dx * t, y - ay - dy * t)
      const cut = Math.abs(fbm((run + t * long + off * 0.25) / every + seed + n * 7, off / 46 + n * 3, 3)) * 2
      best = Math.max(best, ah + (bh - ah) * t - off * slope * (1 - 0.25 * clamp(off / 90)) - cut * rib * Math.min(off, 34))
      run += long
    }
  })
  return best + rough * fbm(x / 13 + seed, y / 13, 4)
}

/** Looks at a landform from the front and a little above. Gives a tone, 0 dark to 1 lit, and a steepness for every sample. */
const look = (form, { depth = 130, tilt = 0.16, near = -70, run = 1.5, reach = HALF - 18, frayed = 9, light = [-0.62, -0.5, 0.5] } = {}) => {
  const tone = new Float32Array(W * H).fill(-1)
  const steep = new Float32Array(W * H)
  const [lx, ly, lz] = light.map(v => v / Math.hypot(...light))
  const step = 0.5
  const z = (x, y) => Math.min(form(x, y), (reach - Math.abs(x)) * run + frayed * fbm(x / 11, y / 14, 3)) // runs out into the plain before its plot ends
  for (let i = 0; i < W; i++) {
    const x = (i + 0.5) / PX - HALF
    let top = 0
    for (let y = near; y < depth && top < H; y += step) {
      const h = z(x, y)
      const row = Math.min(H, Math.round((h + y * tilt + FLOOR) * PX))
      if (row <= top) continue
      const gx = (z(x + 0.7, y) - z(x - 0.7, y)) / 1.4, gy = (z(x, y + 0.7) - z(x, y - 0.7)) / 1.4
      const n = Math.hypot(gx, gy, 1)
      const lit = clamp((-gx * lx - gy * ly + lz) / n)
      for (let r = top; r < row; r++) { tone[(H - 1 - r) * W + i] = lit; steep[(H - 1 - r) * W + i] = n }
      top = row
    }
  }
  return { tone, steep }
}

/** A standing slab with holes, such as a stone bridge: rounded at its edges and bedded across. */
const slab = (inside, { round = 14, bed = 0.2 } = {}) => {
  const far = new Float32Array(W * H)
  const at = (i, j) => [(i + 0.5) / PX - HALF, H / PX - FLOOR - (j + 0.5) / PX]
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) far[j * W + i] = inside(...at(i, j)) ? 1e4 : 0
  for (const [from, to, d] of [[0, W * H, 1], [W * H - 1, -1, -1]]) for (let k = from; k !== to; k += d) if (far[k]) for (const [o, s] of [[-1, 1], [-W, 1], [-W - 1, 1.41], [-W + 1, 1.41]]) far[k] = Math.min(far[k], (far[k + o * d] ?? 1e4) + s)
  const swell = k => { const d = clamp((far[k] ?? 0) / PX / round); return round * Math.sqrt(1 - (1 - d) ** 2) }
  const tone = new Float32Array(W * H).fill(-1)
  for (let k = 0; k < W * H; k++) {
    if (!far[k]) continue
    const [x, y] = at(k % W, Math.floor(k / W))
    const gx = (swell(k + 2) - swell(k - 2)) / 2, gy = (swell(k + 2 * W) - swell(k - 2 * W)) / 2
    tone[k] = clamp(0.52 - 0.3 * gx / Math.hypot(gx, 1) - 0.34 * gy / Math.hypot(gy, 1) + bed * fbm(x / 60, y / 4.5, 3) + 0.22 * fbm(x / 9 + 4, y / 26, 3))
  }
  return { tone }
}

const soften = (a, times) => {
  let from = a
  for (let n = 0; n < times; n++) {
    const to = new Float32Array(from)
    for (let k = W; k < W * (H - 1); k++) {
      if (a[k] < 0) continue
      let s = 0, c = 0
      for (const o of [0, 0, -1, 1, -W, W]) if (a[k + o] >= 0) { s += from[k + o]; c++ }
      to[k] = s / c
    }
    from = to
  }
  return from
}

/** The outline of every patch where `field` is over `level`, as one compact relative path. */
const trace = (field, level, { least = 46, slack = 1.65 } = {}) => {
  const v = (i, j) => (i < 0 || j < 0 || i >= W || j >= H ? -1 : field(j * W + i))
  const next = new Map()
  const spot = new Map()
  const cut = (i, j, p, q) => { // where the level crosses the edge from (i, j) to its right (0) or lower (1) neighbour
    const key = (j + 1) * (W + 2) * 2 + (i + 1) * 2 + (q ? 1 : 0)
    if (!spot.has(key)) { const a = v(i, j), b = v(i + p, j + q), t = clamp((level - a) / (b - a || 1)); spot.set(key, [i + p * t, j + q * t]) }
    return key
  }
  for (let j = -1; j < H; j++) for (let i = -1; i < W; i++) {
    const m = (v(i, j) > level ? 1 : 0) + (v(i + 1, j) > level ? 2 : 0) + (v(i + 1, j + 1) > level ? 4 : 0) + (v(i, j + 1) > level ? 8 : 0)
    if (m === 0 || m === 15) continue
    const T = () => cut(i, j, 1, 0), B = () => cut(i, j + 1, 1, 0), L = () => cut(i, j, 0, 1), R = () => cut(i + 1, j, 0, 1)
    const go = (a, b) => next.set(a, b)
    if (m === 1) go(L(), T()); else if (m === 2) go(T(), R()); else if (m === 3) go(L(), R()); else if (m === 4) go(R(), B()); else if (m === 6) go(T(), B()); else if (m === 7) go(L(), B())
    else if (m === 8) go(B(), L()); else if (m === 9) go(B(), T()); else if (m === 11) go(B(), R()); else if (m === 12) go(R(), L()); else if (m === 13) go(R(), T()); else if (m === 14) go(T(), L())
    else if (m === 5) { go(L(), T()); go(R(), B()) } else { go(T(), R()); go(B(), L()) }
  }
  let d = ''
  while (next.size) {
    const loop = []
    let k = next.keys().next().value
    while (next.has(k)) { loop.push(spot.get(k)); const n = next.get(k); next.delete(k); k = n }
    let area = 0
    loop.forEach(([x, y], n) => { const [p, q] = loop[(n + 1) % loop.length]; area += x * q - p * y })
    if (Math.abs(area) / 2 < least * PX * PX) continue
    const keep = (a, b) => { // Douglas and Peucker
      let far = 0, at = 0
      const [ax, ay] = loop[a], [bx, by] = loop[b], long = Math.hypot(bx - ax, by - ay) || 1
      for (let n = a + 1; n < b; n++) { const e = long === 1 ? Math.hypot(loop[n][0] - ax, loop[n][1] - ay) : Math.abs((bx - ax) * (ay - loop[n][1]) - (ax - loop[n][0]) * (by - ay)) / long; if (e > far) { far = e; at = n } }
      return far > slack * PX ? [...keep(a, at), ...keep(at, b)] : [a]
    }
    const half = Math.floor(loop.length / 2)
    const pts = [...keep(0, half), ...keep(half, loop.length - 1)].map(n => [Math.round(loop[n][0]) - HALF * PX, Math.round(loop[n][1]) - H + FLOOR * PX])
    let [x, y] = pts[0]
    d += 'M' + x + ' ' + y + 'l'
    let isFirst = true
    for (const [p, q] of pts.slice(1)) { if (p === x && q === y) continue; const a = p - x, b = q - y; d += (isFirst || a < 0 ? '' : ' ') + a + (b < 0 ? '' : ' ') + b; x = p; y = q; isFirst = false }
    d += 'z'
  }
  return d
}

/** Tones are ranked, so that 0.3 means the darkest three tenths of a landmark, whatever its shape. */
const paint = ({ tone, steep }, layers, { soft = 5, over = -FLOOR, ...how } = {}) => {
  for (let k = W * Math.max(0, H - Math.round((over + FLOOR) * PX)); k < W * H; k++) tone[k] = -1 // hidden behind water
  const t = soften(tone, soft)
  const sorted = Float32Array.from(t.filter((v, k) => tone[k] >= 0 && k < W * (H - FLOOR * PX))).sort()
  const rank = v => { let a = 0, b = sorted.length; while (a < b) { const m = (a + b) >> 1; if (sorted[m] < v) a = m + 1; else b = m } return a / sorted.length }
  for (let k = 0; k < t.length; k++) if (tone[k] >= 0) t[k] = rank(t[k])
  let out = ''
  for (const [name, test, level, more] of layers) {
    const d = trace(k => (tone[k] < 0 ? -1 : test({ t: t[k], y: H / PX - FLOOR - Math.floor(k / W) / PX, x: (k % W) / PX - HALF, n: steep?.[k] ?? 1 })), level, { ...how, ...more })
    if (d) out += '<path class="' + name + '" d="' + d + '"/>'
  }
  return out
}
const body = [() => 1, 0.5, { least: 60, slack: 0.45 }]
const lit = p => p.t
const dim = p => 1 - p.t

const LAND = {}

{ // Aoraki from the south: the long summit crest, its high peak first, and ice on every face.
  const z = ridges([
    [[-118, 78, 52], [-84, 70, 92], [-56, 64, 128], [-30, 58, 172], [-12, 54, 214], [12, 56, 200], [30, 60, 186], [46, 64, 158], [70, 72, 112], [98, 80, 84], [126, 86, 56]],
    [[-12, 54, 212], [-22, 34, 136], [-34, 14, 76], [-40, 0, 36]], [[30, 60, 184], [36, 38, 120], [34, 14, 60]], [[-56, 64, 126], [-70, 40, 74], [-84, 14, 34]], [[70, 72, 110], [80, 44, 62], [92, 16, 30]],
  ], { slope: 1.9, rib: 0.95, every: 11, seed: 3, rough: 7 })
  LAND.aoraki = paint(look(z, { run: 1.85, reach: HALF - 8, light: [-0.42, -0.66, 0.5] }), [['s', ...body], ['v', dim, 0.5], ['v', dim, 0.76], ['d', p => 1 - p.t + clamp((90 - p.y) / 90) * 0.4 + 0.3 * fbm(p.x / 6, p.y / 10, 3) - (p.x > 62 ? 1 : 0), 0.98]])
}
{ // The Breadknife, a thin wall of stone teeth, with Crater Bluff behind to the right.
  const wall = (x, y) => {
    const teeth = [[-104, 34], [-96, 74], [-88, 108], [-79, 126], [-72, 118], [-64, 152], [-56, 158], [-49, 139], [-42, 146], [-34, 122], [-27, 128], [-19, 96], [-10, 84], [-1, 52], [10, 24]]
    let k = 0
    while (k < teeth.length - 2 && x > teeth[k + 1][0]) k++
    const t = clamp((x - teeth[k][0]) / (teeth[k + 1][0] - teeth[k][0])), top = teeth[k][1] + (teeth[k + 1][1] - teeth[k][1]) * (t < 0.5 ? 2 * t * t : 1 - 2 * (1 - t) ** 2)
    if (x < -106 || x > 14) return -99
    return top + 6 * fbm(x / 4, 1, 3) - Math.max(0, Math.abs(y - 46 - 3 * fbm(x / 7, 3, 2)) - 4 - 7 * Math.abs(fbm(x / 6 + 9, 2, 2))) * 9
  }
  const bluff = (x, y) => { const r = Math.hypot(x - 54, (y - 84) * 0.9) + 9 * fbm(x / 9, y / 12, 3); return 146 - 0.012 * r * r - Math.max(0, r - 34) * 5.5 + 5 * fbm(x / 8, y / 8, 3) }
  const foot = ridges([[[-138, 60, 22], [-96, 50, 34], [-50, 46, 62], [0, 48, 40], [54, 84, 62], [104, 76, 38], [138, 70, 20]]], { slope: 0.7, rib: 0.3, every: 16, seed: 5 })
  LAND.warrumbungle = paint(look((x, y) => Math.max(wall(x, y), bluff(x, y), foot(x, y)), { run: 4 }), [['a', ...body], ['b', lit, 0.66], ['m', dim, 0.58], ['d', dim, 0.8]], { soft: 5, least: 44 })
}
{ // Owachomo: a long, thin, almost level span between two shoulders of bedded sandstone.
  const top = x => 121 - 0.0011 * (x + 10) ** 2 + 2.5 * fbm(x / 22, 4, 3)
  const under = x => 108 - 12 * Math.abs((x - 2) / 62) ** 2.4 - 38 * Math.abs((x - 2) / 80) ** 7 + 2 * fbm(x / 13, 8, 3)
  const inside = (x, y) => {
    const rim = x < -78 ? 116 - 0.04 * (x + 78) ** 2 + 4 * fbm(x / 10, 2, 3) : x > 84 ? 111 - 0.045 * (x - 84) ** 2 + 4 * fbm(x / 9, 6, 3) : top(x)
    if (y > rim) return false
    const left = -74 - 10 * ease((60 - y) / 70) + 4 * fbm(y / 13, 1, 3), right = 76 + 7 * ease((50 - y) / 60) + 4 * fbm(y / 11, 5, 3)
    return !(x > left && x < right && y < under(x)) || y < 7 + 5 * fbm(x / 24, 9, 3) - 5
  }
  LAND.bridges = paint(slab(inside, { round: 13, bed: 0.34 }), [['a', ...body], ['b', lit, 0.62], ['m', dim, 0.62], ['d', dim, 0.84]], { soft: 3, least: 22, slack: 0.8 })
}
{ // Cerro Pachon: a dry, broad ridge, leveled where the telescopes stand.
  const z = ridges([
    [[-138, 70, 60], [-108, 66, 98], [-74, 60, 122], [-44, 56, 136], [-24, 54, 142], [50, 54, 142], [78, 60, 126], [106, 68, 108], [138, 76, 60]],
    [[-24, 54, 142], [-40, 30, 88], [-52, 6, 40]], [[8, 54, 142], [6, 30, 94], [14, 6, 44]], [[50, 54, 142], [60, 32, 86], [74, 8, 34]], [[-104, 66, 76], [-110, 30, 34]], [[104, 68, 84], [108, 30, 36]],
  ], { slope: 1.35, rib: 0.75, every: 14, seed: 11, rough: 4 })
  LAND.elqui = paint(look((x, y) => Math.min(z(x, y), 142), { run: 1.75 }), [['a', ...body], ['b', lit, 0.66], ['m', dim, 0.6], ['d', dim, 0.82]], { least: 46 })
}
{ // Skellig Michael, its two peaks and the saddle between, and Little Skellig.
  const z = ridges([
    [[-60, 70, 6], [-44, 66, 74], [-30, 62, 128], [-20, 60, 150], [-6, 60, 112], [8, 60, 104], [24, 60, 150], [36, 60, 178], [48, 62, 142], [64, 66, 82], [82, 70, 6]],
    [[-20, 60, 150], [-28, 36, 80], [-34, 22, 2]], [[36, 60, 178], [28, 36, 92], [22, 20, 2]], [[8, 60, 104], [-2, 34, 40]], [[48, 62, 142], [56, 38, 60]],
    [[-112, 92, 4], [-101, 92, 60], [-94, 92, 82], [-86, 92, 54], [-74, 92, 2]],
  ], { slope: 2.1, rib: 1, every: 9, seed: 21, rough: 9 })
  LAND.kerry = paint(look((x, y) => (z(x, y) < 1 ? -99 : z(x, y) + 24), { tilt: 0.05, run: 9 }), [['a', ...body], ['b', lit, 0.68], ['m', dim, 0.56], ['d', dim, 0.78]], { least: 30 })
}
{ // The south face of Pic du Midi de Bigorre, with the summit leveled for the observatory.
  const z = ridges([
    [[-134, 74, 40], [-104, 68, 72], [-78, 62, 112], [-54, 58, 150], [-42, 56, 164], [42, 56, 164], [58, 60, 136], [82, 66, 96], [108, 74, 66], [138, 80, 38]],
    [[-42, 56, 164], [-52, 32, 98], [-64, 8, 42]], [[-6, 56, 164], [-10, 32, 100], [-4, 6, 40]], [[42, 56, 164], [46, 34, 100], [58, 8, 38]], [[-104, 68, 72], [-108, 30, 30]], [[82, 66, 96], [92, 34, 44]],
  ], { slope: 1.8, rib: 0.95, every: 10, seed: 31, rough: 6 })
  const seen = look((x, y) => Math.min(z(x, y), 164), { run: 1.9 })
  LAND.pic = paint(seen, [['a', ...body], ['b', lit, 0.68], ['m', dim, 0.56], ['d', dim, 0.8]], { least: 46 })
  // Snow lies in the gullies and on the ledges, and is drawn only in season.
  LAND.picSnow = paint(seen, [['s', p => ease((p.y - 34) / 80) * (0.62 + 0.55 * fbm(p.x / 7 + 3, p.y / 22, 3) + 0.25 * (p.t - 0.5)), 0.5], ['v', p => ease((p.y - 34) / 80) * (0.62 + 0.55 * fbm(p.x / 7 + 3, p.y / 22, 3) + 0.25 * (p.t - 0.5)) > 0.52 ? 1 - p.t : 0, 0.52]])
}
{ // A great red dune: one crest winding up to the summit, sunlit on one side and in shade on the other.
  const crest = y => 14 + 40 * Math.sin((y + 14) / 29) * clamp((96 - y) / 110) ** 0.8
  const z = (x, y) => {
    const h = 172 * ease((y + 66) / 176) - 1.4 * Math.max(0, y - 84), d = x - crest(y)
    return h - (d < 0 ? 0.86 * -d * (1 + d * -0.0008) : 1.05 * d - 0.0022 * d * d)
  }
  const back = (x, y) => 74 - 0.62 * Math.abs(x - 96 + (y - 100) * 0.5) - Math.abs(y - 112) * 0.7
  LAND.namib = paint(look((x, y) => Math.max(z(x, y), back(x, y), 2), { frayed: 0, run: 1.4 }), [['a', ...body], ['b', lit, 0.7], ['m', dim, 0.45], ['d', dim, 0.62]], { soft: 8, slack: 0.4, least: 30 })
}
{ // Forested hills and the undercut islets of a shallow bay.
  const hill = ridges([[[-138, 84, 74], [-104, 80, 104], [-62, 76, 84], [-24, 82, 122], [14, 86, 96], [52, 80, 84], [90, 78, 108], [138, 84, 74]], [[-24, 82, 122], [-34, 50, 60]], [[90, 78, 108], [80, 48, 56]], [[-104, 80, 104], [-96, 50, 60]]], { slope: 1.05, rib: 0.55, every: 15, seed: 41, rough: 3 })
  const leaf = (x, y) => 6 * Math.abs(fbm(x / 6, y / 6, 3))
  LAND.iriomote = paint(look((x, y) => hill(x, y) + leaf(x, y), {}), [['a', ...body], ['b', lit, 0.68], ['m', dim, 0.56], ['d', dim, 0.8]], { least: 60, soft: 8, over: 36 })
  const lump = (cx, cy, r, h) => (x, y) => { const d = Math.hypot((x - cx) / r, (y - cy) / (r * 0.8)); return d > 1 ? -99 : h * Math.sqrt(1 - d * d) }
  const isles = [lump(-50, 40, 24, 25), lump(-26, 30, 12, 15), lump(28, 44, 16, 19), lump(52, 34, 25, 28)]
  LAND.isles = paint(look((x, y) => Math.max(...isles.map(f => f(x, y) + 0.7 * leaf(x, y))), { near: 0, tilt: 0 }), [['a', ...body], ['b', lit, 0.62], ['d', dim, 0.64]])
}

const text = '// Written by scripts/build-land.mjs. Classes are named in art.ts; the scale is ' + PX + ' to a scene unit.\nexport const LAND = {\n' + Object.entries(LAND).map(([k, v]) => '  ' + k + ": '" + v + "',").join('\n') + '\n}\n'
writeFileSync(fileURLToPath(new URL('../hooks/land.ts', import.meta.url)), text)
for (const [k, v] of Object.entries(LAND)) console.log(k, v.length)
