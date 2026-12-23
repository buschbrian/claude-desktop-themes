// Draws the whole town for one moment as one SVG string: the same time, feed and turn always give the same string.
import { GALAXY, moonSeen, seen, showerOn, sunAt, turn } from './astro'
import type { Roof } from './art'
import { HOUSES, PLOTS } from './art'
import type { Feed, Weather } from './feed'
import { STALE_MS } from './feed'
import type { Place } from './places'
import { PLACES } from './places'
import { STARS } from './stars'

export type Moment = {
  now: number
  feed?: Feed | undefined
  /** How many plots the town has been walked east. */
  shift?: number
  /** Which way the last walk went, so the town slides in from that side. */
  from?: -1 | 0 | 1
}
export type View = {
  place: Place
  weather: Weather | undefined
  sun: number
  moon: ReturnType<typeof moonSeen>
  /** 0 by day to 1 when the sun is 18 degrees down. */
  dark: number
  /** 0..1, how good the sky is for a camera now. */
  score: number
  sky: 'day' | 'golden hour' | 'twilight' | 'night'
}

const WIDE = 200
const HORIZON = 800
const GROUND = 850
const UP = 8 // units to a degree of altitude
const ACROSS = 5 // units to a degree of azimuth: true to shape halfway up the sky

const clamp = (x: number, lo = 0, hi = 1) => Math.min(hi, Math.max(lo, x))
const ease = (x: number) => { const t = clamp(x); return t * t * (3 - 2 * t) }
const n1 = (x: number) => String(Math.round(x * 10) / 10)
const n2 = (x: number) => String(Math.round(x * 100) / 100)
const noise = (seed: number) => {
  let s = seed | 0
  return () => { s = (s + 0x6d2b79f5) | 0; let t = Math.imul(s ^ (s >>> 15), 1 | s); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296 }
}

type Rgb = readonly [number, number, number]
const rgb = (hex: string): Rgb => [parseInt(hex.slice(1, 3), 16), parseInt(hex.slice(3, 5), 16), parseInt(hex.slice(5, 7), 16)]
const mix = (a: Rgb, b: Rgb, t: number): Rgb => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t]
const hex = (c: Rgb) => '#' + c.map(v => Math.round(clamp(v, 0, 255)).toString(16).padStart(2, '0')).join('')
const WHITE: Rgb = [255, 255, 255]
const BLACK: Rgb = [8, 7, 12]

// Every color of the sky and the land by the sun's altitude, for a dark window and a light one. A dark window's day
// stays dim and a light window's night stays pale, so words keep their contrast at any hour.
const SUN = [-18, -12, -6, -1, 4, 12, 35]
type Ramp = readonly Rgb[]
const ramp = (list: string): Ramp => list.split(' ').map(rgb)
type Tones = { top: Ramp; mid: Ramp; low: Ramp; far: Ramp; land: Ramp; near: Ramp; cloud: Ramp; words: string }
const DARK: Tones = {
  top: ramp('#0b0c14 #0f1221 #161f38 #1f2d49 #26395a #294260 #294562'),
  mid: ramp('#161a2b #1f253d #343a5b #55526f #56627f #47637f #42627d'),
  low: ramp('#303149 #4b425b #8d6d79 #c08a78 #a78f8c #748b98 #678593'),
  far: ramp('#262436 #372f47 #4f3d50 #6d4f5c #5e5866 #4c5d6c #48596a'),
  land: ramp('#1b1925 #221d2b #30242f #4b373f #524851 #4c515b #4a525d'),
  near: ramp('#0e0d14 #100f17 #15121b #1e1820 #211e27 #1f2229 #1e2229'),
  cloud: ramp('#33364a #453f55 #8a6a76 #b98a80 #9d9297 #8f9ca8 #92a1ad'),
  words: '#d9d3e2',
}
const LIGHT: Tones = {
  top: ramp('#aeb3d4 #b8bcdc #c4c8e4 #cfd5ea #cbdcec #c2d8ea #bcd4e7'),
  mid: ramp('#c5c6e0 #d1cae3 #dfcbdd #eed8d6 #e6e2e3 #d6e5ef #d0e1ee'),
  low: ramp('#dad1e3 #e6cfdc #f4c8c0 #fbcfae #f8e1ca #edeee8 #e8eeec'),
  far: ramp('#b9b1cd #c3b2ca #d3b4c0 #dfbdb4 #dbc9c1 #cbd0d3 #c5ced4'),
  land: ramp('#928aab #9b8ba3 #a98792 #b38c84 #b69a90 #a8a4a5 #a2a2a6'),
  near: ramp('#a49bbb #ac9cb5 #bb9aa5 #c49f98 #c5aca3 #b9b5b6 #b4b4b8'),
  cloud: ramp('#c9c7dc #d6cbdc #f0d5d2 #fbe3d2 #fbf2ea #fbfbfa #ffffff'),
  words: '#29232f',
}
const at = (tones: Ramp, sun: number): Rgb => {
  let i = 0
  while (i < SUN.length - 2 && sun > SUN[i + 1]!) i++
  return mix(tones[i]!, tones[i + 1]!, clamp((sun - SUN[i]!) / (SUN[i + 1]! - SUN[i]!)))
}

export const words = (code: number): string =>
  code === 0 ? 'clear' : code === 1 ? 'mostly clear' : code === 2 ? 'partly cloudy' : code === 3 ? 'overcast' : code <= 48 ? 'fog' : code <= 57 ? 'drizzle' :
  code <= 67 ? 'rain' : code <= 77 ? 'snow' : code <= 82 ? 'showers' : code <= 86 ? 'snow showers' : 'thunderstorms'
export const fahrenheit = (celsius: number) => Math.round(celsius * 1.8 + 32) + '°F'
const falls = (w: Weather | undefined): 'rain' | 'snow' | undefined =>
  w === undefined || w.code < 51 ? undefined : (w.code >= 71 && w.code <= 77) || w.code === 85 || w.code === 86 ? 'snow' : 'rain'

export const viewOf = (place: Place, now: number, weather: Weather | undefined): View => {
  const sun = seen(sunAt(now), now, place.lat, place.lon).alt
  const moon = moonSeen(now, place.lat, place.lon)
  const dark = ease((-sun - 6) / 12)
  const glow = moon.alt > 0 ? moon.lit * clamp(moon.alt / 20 + 0.3) : 0
  const score = weather === undefined ? 0 : dark * (1 - weather.cloud) * (1 - 0.8 * glow) * (falls(weather) || weather.code >= 45 ? 0.1 : 1)
  return { place, weather, sun, moon, dark, score, sky: sun > 6 ? 'day' : sun > -4 ? 'golden hour' : sun > -18 ? 'twilight' : 'night' }
}
export const freshWeather = (feed: Feed | undefined, now: number): readonly Weather[] =>
  feed !== undefined && now - feed.at < STALE_MS && feed.weather.length === PLACES.length ? feed.weather : []
export const viewsOf = ({ now, feed }: Moment): View[] => {
  const weather = freshWeather(feed, now)
  return PLACES.map((place, i) => viewOf(place, now, weather[i]))
}
/** Where the camera stands: the best sky right now, or nowhere if none is worth it. */
export const bestOf = (views: readonly View[]): View | undefined => {
  const best = views.reduce((a, b) => (b.score > a.score ? b : a))
  return best.score > 0.12 ? best : undefined
}

const stop = (offset: number, color: Rgb | string, alpha?: number) =>
  '<stop offset="' + String(Math.round(offset * 1e4) / 1e4) + '" stop-color="' + (typeof color === 'string' ? color : hex(color)) + '"' + (alpha === undefined ? '' : ' stop-opacity="' + alpha + '"') + '/>'
const radial = (id: string, stops: string) => '<radialGradient id="' + id + '">' + stops + '</radialGradient>'

/**
 * One color of every plot, west to east. Between two plots it is the sun's own altitude that runs evenly, so dusk falls
 * where it should. The colors are straight lines between SUN's altitudes, so those are the only stops a gap needs.
 */
const across = (id: string, views: readonly View[], color: (sun: number, cloud: number, tint: Rgb) => Rgb) => {
  let out = ''
  const put = (x: number, sun: number, cloud: number, tint: Rgb) => { out += stop(x / 1600, color(sun, cloud, tint)) }
  views.forEach((v, i) => {
    const next = views[i + 1]
    const x = i * WIDE + WIDE / 2
    const cloud = v.weather?.cloud ?? 0
    const tint = rgb(v.place.tint)
    put(x, v.sun, cloud, tint)
    if (next === undefined) return
    // Past the ends of SUN nothing changes color, so none of the gap is spent there.
    const a = clamp(v.sun, -18, 35)
    const span = clamp(next.sun, -18, 35) - a
    const cuts = SUN.map(sun => (sun - a) / span).filter(t => t > 0.04 && t < 0.96).sort((p, q) => p - q)
    for (const t of cuts) put(x + WIDE * t, a + span * t, cloud + ((next.weather?.cloud ?? 0) - cloud) * t, mix(tint, rgb(next.place.tint), t))
  })
  return '<linearGradient id="' + id + '" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="1600" y2="0">' + out + '</linearGradient>'
}

const line = (points: string, x: number) => { const p = points.split(' ').map(Number); let d = ''; for (let i = 0; i < p.length; i += 2) d += 'L' + (p[i]! + x) + ' ' + p[i + 1]; return d }
const nearAt = (x: number) => 869 + 5 * Math.sin(x / 63) + 3 * Math.sin(x / 27 + 1)

const starsOver = (v: View, x: number, now: number, i: number) => {
  const { place, moon, dark } = v
  const wash = moon.alt > 0 ? moon.lit : 0
  const show = dark * (1 - 0.93 * (v.weather?.cloud ?? 0)) * (1 - 0.5 * wash)
  if (show < 0.03) return ''
  const spot = (ra: number, dec: number) => {
    const p = seen({ ra, dec }, now, place.lat, place.lon)
    return { dx: turn(p.az - place.look) * ACROSS, y: HORIZON - p.alt * UP, alt: p.alt }
  }
  let galaxy = ''
  let rift = ''
  const band = GALAXY.map(g => ({ l: g.l, ...spot(g.ra, g.dec) }))
  band.forEach((g, k) => {
    const n = band[(k + 1) % band.length]!
    const step = Math.hypot(n.y - g.y, n.dx - g.dx)
    // Near the zenith the drawing stretches a step across the whole plot, so the band is let go there.
    if (Math.abs(g.dx) > 118 || g.alt < 2 || step > 170) return
    const lean = Math.atan2(n.y - g.y, n.dx - g.dx) * 57.3
    const long = clamp(step * 1.25, 54, 120)
    const heart = Math.exp(-((g.l / 48) ** 2))
    const edge = (1 - ease((Math.abs(g.dx) - 62) / 56)) * ease(g.alt / 30) * (1 - ease((g.alt - 70) / 18))
    const o = (0.6 + 0.4 * heart) * edge
    if (o < 0.06) return
    const where = 'translate(' + Math.round(x + g.dx) + ' ' + Math.round(g.y) + ')rotate(' + Math.round(lean) + ')'
    galaxy += '<ellipse rx="' + Math.round(long) + '" ry="' + Math.round(32 + 26 * heart) + '" transform="' + where + '" fill="url(#' + (heart > 0.35 ? 'g-core' : 'g-band') + ')" opacity="' + n2(o) + '"/>'
    if (Math.abs(g.l) < 80 && k % 2 === 0) rift += '<ellipse cy="' + (k % 4 === 0 ? 5 : -4) + '" rx="' + Math.round(long * 0.8) + '" ry="' + (6 + (k % 3) * 3) + '" transform="' + where + '" fill="url(#g-rift)" opacity="' + n2(0.8 * edge) + '"/>'
  })
  const rnd = noise(977 * (PLACES.indexOf(place) + 3))
  let faint = ''
  for (let k = 0; k < 46; k++) { const y = 30 + rnd() ** 1.2 * 700; faint += 'M' + Math.round(x - 98 + rnd() * 196) + ' ' + Math.round(y) + 'h0' }
  let dots = ''
  let bright = ''
  for (const [ra, dec, mag, tint] of STARS) {
    const p = spot(ra, dec)
    if (Math.abs(p.dx) > 104 || p.alt < 3) continue
    const r = 0.85 + Math.max(0, 3.6 - mag) * 0.45
    const where = 'cx="' + n1(x + p.dx) + '" cy="' + n1(p.y) + '" r="'
    if (mag > 1.6) dots += '<circle ' + where + n1(r) + '"' + (tint === 0 ? '' : ' class="' + (tint === 1 ? 'q' : 'o') + '"') + '/>'
    else bright += '<g class="b' + (Math.round(ra) % 3) + '"><circle ' + where + n1(r * 5) + '" style="fill:url(#g-halo)"/><circle ' + where + n1(r) + '"' + (tint === 2 ? ' class="o"' : '') + '/></g>'
  }
  return '<g class="st" opacity="' + n2(show) + '"><g class="mw" opacity="' + n2(0.95 * (1 - 0.75 * wash)) + '">' + galaxy + rift + '</g><path class="f t' + (i % 3) + '" d="' + faint + '"/>' + dots + bright + '</g>'
}

const bodies = (v: View, x: number, now: number) => {
  const { place, moon } = v
  const veil = 1 - 0.75 * (v.weather?.cloud ?? 0)
  let out = ''
  if (v.sun > -3) {
    const sun = seen(sunAt(now), now, place.lat, place.lon)
    out += '<circle class="su" cx="' + n1(x + clamp(turn(sun.az - place.look) * ACROSS, -62, 62)) + '" cy="' + n1(HORIZON - sun.alt * UP) + '" r="105" fill="url(#g-sun)" opacity="' + n2(veil) + '"/>'
  }
  if (moon.alt > -1 && moon.lit > 0.015) {
    const r = 13
    const mx = x + clamp(turn(moon.az - place.look) * ACROSS, -62, 62)
    const my = HORIZON - moon.alt * UP
    const day = 1 - 0.6 * (1 - ease((-v.sun + 6) / 12))
    // Drawn lit side up, then turned to where the sun really is.
    out += '<g transform="translate(' + n1(mx) + ' ' + n1(my) + ')rotate(' + Math.round(moon.limb) + ')" opacity="' + n2(veil * day) + '"><circle r="' + r * 5 + '" fill="url(#g-moon)" opacity="' + n2(moon.lit * v.dark) + '"/>' + (v.dark > 0.2 ? '<circle class="md" r="' + r + '"/>' : '') +
      '<path class="ml" d="M' + -r + ' 0A' + r + ' ' + r + ' 0 0 1 ' + r + ' 0A' + r + ' ' + n1(r * Math.abs(1 - 2 * moon.lit)) + ' 0 0 ' + (moon.lit > 0.5 ? 1 : 0) + ' ' + -r + ' 0Z"/></g>'
  }
  return out
}

const airOver = (v: View, x: number, i: number) => {
  const w = v.weather
  if (w === undefined) return ''
  const rnd = noise(4211 * (PLACES.indexOf(v.place) + 1) + 7)
  const blow = -Math.sin((w.from * Math.PI) / 180) * w.wind // toward the east, km/h
  const cloud = (shape: 'q-heap' | 'q-streak' | 'q-deck', cx: number, cy: number, sx: number, sy: number, o: number) =>
    '<use href="#' + shape + '" transform="translate(' + Math.round(cx) + ' ' + Math.round(cy) + ')scale(' + n2(sx) + ' ' + n2(sy) + ')" opacity="' + n2(o) + '"/>'
  const layer = (body: string, slow: number) => {
    const reach = Math.round(clamp(Math.abs(blow) * 0.7 + 5, 5, 34)) * (blow < 0 ? -1 : 1)
    return body && '<g class="c' + i + '"><g class="dr" style="--x:' + reach + 'px;animation-duration:' + slow + 's">' + body + '</g></g>'
  }
  // Heaps while the sky is broken; as a layer closes over, decks fill in behind them.
  const bank = (cover: number, y0: number, y1: number, size: number) => {
    const closed = ease((cover - 0.55) / 0.45)
    let body = ''
    for (let k = 0; k < 3 && closed > 0.05; k++) body += cloud('q-deck', x + (rnd() - 0.5) * 30, y0 + ((k + 0.5) / 3) * (y1 - y0), 0.95, 1.15, closed * 0.75)
    const count = Math.ceil(cover * 5)
    for (let k = 0; k < count; k++) body += cloud('q-heap', x - 66 + ((k + rnd()) / count) * 132, y0 + rnd() * (y1 - y0), size * (0.7 + rnd() * 0.45), size * (0.65 + rnd() * 0.5), 0.55 + 0.35 * cover)
    return body
  }
  let high = ''
  for (let k = 0; k < Math.ceil(w.high * 5); k++) high += cloud('q-streak', x - 40 + rnd() * 80, 100 + rnd() * 200, 0.75 + rnd() * 0.5, 0.7 + rnd() * 1.1, 0.35 + w.high * 0.35)
  let out = layer(high, 90) + layer(bank(w.mid, 260, 430, 0.8), 70) + layer(bank(w.low, 440, 620, 1.05), 52)
  const kind = falls(w)
  const slant = clamp(blow * 0.5, -22, 22)
  if (kind === 'rain') {
    const heavy = w.code === 65 || w.code === 82 || w.code >= 95 ? 30 : w.code <= 57 ? 12 : 20
    for (const half of [0, 1]) {
      let d = ''
      for (let k = 0; k < heavy; k++) d += 'M' + Math.round(x - 88 + rnd() * 176) + ' ' + Math.round(590 + rnd() * 230) + 'l' + n1(slant * 0.7) + ' 22'
      out += '<path class="ra ra' + half + '" style="--x:' + n1(slant * 2.2) + 'px" d="' + d + '"/>'
    }
  }
  if (kind === 'snow') {
    for (const half of [0, 1]) {
      let d = ''
      for (let k = 0; k < 26; k++) d += 'M' + Math.round(x - 90 + rnd() * 180) + ' ' + Math.round(560 + rnd() * 270) + 'h0'
      out += '<path class="sn sn' + half + '" style="--x:' + n1(slant * 1.6) + 'px" d="' + d + '"/>'
    }
  }
  if (w.code >= 95) out += '<g class="bo"><ellipse cx="' + (x + 12) + '" cy="600" rx="70" ry="60" fill="url(#g-moon)"/><path class="fo" d="M' + (x + 14) + ' 590l-9 24 7 5 -14 27 8 6 -11 30M' + (x + 12) + ' 619l13 16 -3 14"/></g>'
  return out
}

const auroraOver = (v: View, x: number, kp: number | undefined) => {
  const need = v.place.auroraKp
  if (kp === undefined || need === undefined || kp < need || v.dark < 0.4) return ''
  const o = clamp(0.45 + (kp - need) * 0.18) * v.dark * (1 - 0.9 * (v.weather?.cloud ?? 0))
  let rays = ''
  for (let k = 0; k < 8; k++) {
    const cx = x - 84 + k * 24
    const foot = 716 - 26 * Math.sin((k / 7) * Math.PI) - (k * 37) % 22
    const tall = 78 + (k * 53) % 60
    rays += '<ellipse cx="' + cx + '" cy="' + n1(foot - tall * 1.5) + '" rx="19" ry="' + tall + '" fill="url(#g-aur2)"/><ellipse cx="' + cx + '" cy="' + n1(foot - tall * 0.6) + '" rx="' + (17 + (k * 7) % 9) + '" ry="' + n1(tall * 0.75) + '" fill="url(#g-aur)"/>'
  }
  return '<g class="au" opacity="' + n2(o) + '"><g class="b1">' + rays + '</g></g>'
}

/** Three puffs off a chimney, laid over by the wind. */
const smoke = (x: number, y: number, w: Weather) => {
  const blow = clamp(-Math.sin((w.from * Math.PI) / 180) * w.wind, -40, 40)
  const lift = 1 - Math.abs(blow) / 60
  return [1, 2, 3].map(k => '<circle class="sm" cx="' + n1(x + blow * 0.09 * k * k) + '" cy="' + n1(y - (4 + 7 * k) * lift) + '" r="' + n1(1.4 + 1.5 * k) + '" opacity="' + n2(0.34 - 0.08 * k) + '"/>').join('')
}
const house = (x: number, y: number, s: number, roof: Roof) => '<use href="#h-' + roof + '" transform="translate(' + x + ' ' + y + ')scale(' + s + ')"/>'

/** The town at this moment. */
export const buildScene = (moment: Moment): string => {
  const { now, feed, shift = 0, from = 0 } = moment
  const all = viewsOf(moment)
  const views = all.map((_, i) => all[(((i + shift) % all.length) + all.length) % all.length]!)
  const kp = freshWeather(feed, now).length ? feed?.kp : undefined
  const best = bestOf(all)
  const shower = showerOn(now)
  let css = ''
  let light = ''
  let skies = ''
  let air = ''
  let art = ''
  let front = ''
  let clouds = ''
  let far = 'M0 1000'
  let mid = 'M0 1000'
  views.forEach((v, i) => {
    const x = i * WIDE + WIDE / 2
    const w = v.weather
    const plot = PLOTS[v.place.id]!
    const tint = rgb(v.place.tint)
    const day = ease((v.sun + 8) / 16)
    const moonlit = v.moon.alt > 0 ? v.moon.lit * v.dark * (1 - 0.7 * (w?.cloud ?? 0)) : 0
    // Windows light up at dusk and most go out by local midnight.
    const hour = w === undefined ? undefined : (((now / 3600000 + w.offset / 3600) % 24) + 24) % 24
    const lit = v.sun > 1 ? 0 : hour !== undefined && hour < 5 ? 0.22 : 0.95
    const vars = (t: Tones, isDark: boolean) => {
      const land = mix(at(t.land, v.sun), tint, isDark ? 0.12 + 0.42 * day : 0.2 + 0.3 * day)
      const low = at(t.low, v.sun)
      const face = isDark ? mix(land, low, 0.2 + 0.25 * day + 0.22 * moonlit) : mix(land, WHITE, 0.28)
      const shade = isDark ? mix(land, BLACK, 0.4) : mix(land, rgb('#4a3f55'), 0.3)
      const white = isDark ? mix(at(t.far, v.sun), WHITE, 0.16 + 0.42 * day + 0.3 * moonlit) : mix(land, WHITE, 0.74)
      const water = mix(mix(at(t.mid, v.sun), low, 0.45), isDark ? BLACK : rgb('#8fa3bd'), isDark ? 0.3 : 0.28)
      return '.p' + i + '{--l:' + hex(land) + ';--h:' + hex(face) + ';--d:' + hex(shade) + ';--s:' + hex(white) + ';--e:' + hex(water) + '}'
    }
    css += vars(DARK, true)
    light += vars(LIGHT, false)
    if ((w?.cloud ?? 0) > 0.02) {
      css += '.c' + i + '{fill:url(#c-d' + i + ')}'
      light += '.c' + i + '{fill:url(#c-l' + i + ')}'
      const soft = (id: string, c: Rgb) => radial(id, stop(0, c, 0.92) + stop(0.55, c, 0.6) + stop(1, c, 0))
      clouds += soft('c-d' + i, mix(at(DARK.cloud, v.sun), WHITE, 0.14 * moonlit)) + soft('c-l' + i, at(LIGHT.cloud, v.sun))
    }
    far += line(plot.far, x)
    mid += line(plot.mid, x)
    skies += starsOver(v, x, now, i) + auroraOver(v, x, kp) + bodies(v, x, now)
    air += airOver(v, x, i)
    art += '<g class="p' + i + '" style="--g:' + lit + '" transform="translate(' + x + ' ' + GROUND + ')">' + plot.art + '</g>'
    const [first, second] = plot.homes
    const onRidge = (dx: number) => Math.round((nearAt(x + dx) + 4) * 10) / 10
    const homes = house(x + first[0], onRidge(first[0]), first[1], first[2]) + house(x + second[0], onRidge(second[0]), second[1], second[2])
    const lampAt = (first[0] + second[0]) / 2 + 4
    const isSnowy = (w?.snow ?? 0) > 0.03
    const chimney = first[2] === 'gable' ? 9 : first[2] === 'thatch' ? 13 : undefined
    front += '<g class="p' + i + '" style="--g:' + lit + (isSnowy ? ';--r:var(--s)' : '') + '">' +
      (w !== undefined && w.temp < 12 && chimney !== undefined ? smoke(x + first[0] + chimney * first[1], onRidge(first[0]) - 27 * first[1], w) : '') + homes +
      '<g transform="translate(' + (x + lampAt) + ' ' + onRidge(lampAt) + ')"><ellipse class="lc" cx="6" cy="0" rx="24" ry="7"/><path class="kp" d="M0 2V-22H6"/><path class="rf" d="M1.5 -23.5H10.5V-21.5H1.5Z"/><path class="w" d="M3 -21.5H9V-20H3Z"/></g></g>'
    if (best?.place === v.place) {
      front += '<g class="cam" transform="translate(' + (x + 18) + ' ' + onRidge(18) + ')"><path class="kt" d="M0 -26L-9 3M0 -26V3M0 -26L10 3"/><path d="M-8 -37H7V-27H-8ZM7 -35L14 -37V-28L7 -30Z"/><circle class="led" cx="-5" cy="-34" r="1.6"/></g>'
    }
    if (w && (w.visibility < 2500 || w.code === 45 || w.code === 48)) front += '<g class="c' + i + '"><ellipse cx="' + x + '" cy="800" rx="120" ry="58" opacity=".85"/><ellipse class="dr" style="--x:14px;animation-duration:60s" cx="' + (x - 10) + '" cy="846" rx="118" ry="34"/></g>'
    front += '<text class="nm" x="' + x + '" y="914">' + v.place.name + '</text>' + (w ? '<text x="' + x + '" y="930">' + fahrenheit(w.temp) + ' · ' + words(w.code) + '</text>' : '')
  })
  let near = 'M0 1000'
  for (let x = 0; x <= 1600; x += 20) near += 'L' + x + ' ' + n1(nearAt(x))
  let road = ''
  for (let x = 0; x <= 1600; x += 40) road += (x ? 'L' : 'M') + x + ' ' + n1(nearAt(x) + 14)
  // A meteor crosses the two best skies now and then, oftener while a shower is up.
  const meteors = views.map((v, i) => ({ v, x: i * WIDE + WIDE / 2 })).filter(({ v }) => v.dark > 0.6 && (v.weather?.cloud ?? 0) < 0.5).sort((a, b) => b.v.score - a.v.score).slice(0, 2)
    .map(({ v, x }, k) => {
      const isUp = shower !== undefined && seen(shower, now, v.place.lat, v.place.lon).alt > 10
      return '<path class="me" style="animation-duration:' + (isUp ? 19 + k * 12 : 53 + k * 34) + 's;animation-delay:-' + (6 + k * 9) + 's" d="M' + (x + 60) + ' ' + (210 + k * 70) + 'l-62 28.5l-.7 -1.6z"/>'
    }).join('')

  const grad = (mode: 'd' | 'l', t: Tones) =>
    across('k-t' + mode, views, (s, c) => mix(at(t.top, s), at(t.cloud, s), c * c * 0.42)) + across('k-m' + mode, views, (s, c) => mix(at(t.mid, s), at(t.cloud, s), c * c * 0.55)) +
    across('k-b' + mode, views, (s, c) => mix(at(t.low, s), at(t.cloud, s), c * c * 0.5)) + across('k-f' + mode, views, (s, _, tint) => mix(at(t.far, s), tint, 0.08 + 0.24 * ease((s + 8) / 16))) +
    across('k-g' + mode, views, (s, _, tint) => mix(at(t.land, s), tint, 0.1 + 0.3 * ease((s + 8) / 16))) + across('k-n' + mode, views, s => mix(at(t.near, s), at(t.near, -9), 0.55))
  const fills = (mode: string) => ['t', 'm', 'b', 'f', 'g', 'n'].map(part => '.z' + part + '{fill:url(#k-' + part + mode + ')}').join('')
  const fade = (id: string, stops: string) => '<linearGradient id="' + id + '-g" gradientUnits="userSpaceOnUse" x1="0" y1="0" x2="0" y2="860">' + stops + '</linearGradient><mask id="' + id + '" maskUnits="userSpaceOnUse" x="0" y="0" width="1600" height="1000"><rect width="1600" height="1000" fill="url(#' + id + '-g)"/></mask>'

  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMax slice"><style>' +
    '.a{fill:var(--l)}.b{fill:var(--h)}.d{fill:var(--d)}.rf{fill:var(--r,var(--d))}.s{fill:var(--s)}.e{fill:var(--e)}.sh{fill:var(--d);opacity:.32}.sl{fill:var(--d);opacity:.8}' +
    '.k,.kk,.kf,.kc,.km,.kp,.g1{fill:none;stroke:var(--d);stroke-linecap:round}.k{stroke-width:1.3;opacity:.55}.kk{stroke-width:3.6}.kf{stroke-width:2.7}.kc,.kp{stroke-width:2}.km{stroke-width:1.6}.g1{stroke:var(--s);stroke-width:1.2;opacity:.35}' +
    '.w{fill:#ffc27a;opacity:var(--g,0)}.lc{fill:url(#g-lamp);opacity:var(--g,0)}.r{fill:#e0604f}.rd{fill:none;stroke-width:5;opacity:.09;stroke:#d9d3e2}' +
    '.st circle{fill:#f6f3ff}.st .q{fill:#c3ccff}.st .o{fill:#ffd9b8}.f{fill:none;stroke:#e9e6f6;stroke-width:1.6;stroke-linecap:round;opacity:.62}.md{fill:#3b3f56;opacity:.55}.ml{fill:#f7f0df}' +
    '.ra,.sn,.kt{fill:none;stroke-linecap:round}.ra{stroke:#b9c9de;stroke-width:1.3;opacity:.42}.sn{stroke:#f2f3fa;stroke-width:3.2;opacity:.75}.sm{fill:#cfc9d8}.bo{opacity:.5}.fo{fill:none;stroke:#fff4d6;stroke-width:1.8;stroke-linejoin:round}' +
    '.cam{fill:#0b0a10}.kt{stroke:#0b0a10;stroke-width:2.2}.led{fill:#ff8a70;opacity:.8}.me{fill:#f8f4ea;opacity:0}' +
    'text{font:500 11px "Segoe UI",system-ui,sans-serif;text-anchor:middle;fill:' + DARK.words + ';opacity:.72}.nm{font-weight:600;font-size:12.5px;opacity:.95}' +
    css + fills('d') +
    '@media (prefers-color-scheme:light){' + light + fills('l') + 'text{fill:' + LIGHT.words + '}.st circle,.st .q,.st .o{fill:#fff}.f{stroke:#fff;opacity:.8}.mw{opacity:.4}.md{fill:#8f93b4;opacity:.35}.ml{fill:#fffdf6}.ra{stroke:#6f86a8}.sn{stroke:#fff;opacity:.95}.sm{fill:#fff}.cam{fill:#3a3142}.kt{stroke:#3a3142}.g1{opacity:.7}.w{fill:#fff0cc}.rd{stroke:#fff;opacity:.22}}' +
    '@keyframes dim{0%,100%{opacity:1}50%{opacity:.5}}@keyframes faint{0%,100%{opacity:.5}50%{opacity:.28}}@keyframes drift{0%{transform:translate(calc(var(--x)*-1),0)}100%{transform:translate(var(--x),0)}}' +
    '@keyframes rain{0%{transform:translate(calc(var(--x)*-.6),-46px);opacity:0}30%,70%{opacity:.42}100%{transform:translate(calc(var(--x)*.6),46px);opacity:0}}@keyframes snow{0%{transform:translate(calc(var(--x)*-1),-44px);opacity:0}25%,75%{opacity:.75}100%{transform:translate(var(--x),44px);opacity:0}}' +
    '@keyframes fall{0%{transform:translate(0,0);opacity:0}.8%{opacity:.9}3.5%{transform:translate(-120px,55px);opacity:0}100%{transform:translate(-120px,55px);opacity:0}}@keyframes led{0%,84%,100%{opacity:.15}92%{opacity:.95}}@keyframes bolt{0%,100%{opacity:.12}50%{opacity:.55}}@keyframes walk{0%{transform:translate(var(--from),0)}100%{transform:translate(0,0)}}' +
    '.b0{animation:dim 8s ease-in-out infinite}.b1{animation:dim 12s ease-in-out -5s infinite}.b2{animation:dim 15s ease-in-out -8s infinite}.t1{animation:faint 14s ease-in-out infinite}' +
    '.dr{animation:drift 60s ease-in-out infinite alternate}.ra{animation:rain 2.6s linear infinite}.ra1{animation-delay:-1.3s}.sn{animation:snow 11s linear infinite}.sn1{animation-delay:-5.5s}.me{animation:fall 60s linear infinite}.led{animation:led 9s ease-in-out infinite}.bo{animation:bolt 9s ease-in-out infinite}' +
    (from ? '.go{--from:' + from * WIDE + 'px;animation:walk 1.4s cubic-bezier(.2,.7,.2,1)}' : '') +
    '</style><defs>' + grad('d', DARK) + grad('l', LIGHT) + clouds +
    fade('m-mid', stop(0.1, '#000') + stop(0.62, '#fff')) + fade('m-low', stop(0.66, '#000') + stop(0.95, '#fff')) +
    radial('g-halo', stop(0, '#d9dcff', 0.5) + stop(0.4, '#aaaaff', 0.12) + stop(1, '#aaaaff', 0)) + radial('g-band', stop(0, '#a3a7d8', 0.42) + stop(0.5, '#7683ad', 0.2) + stop(1, '#4a5474', 0)) +
    radial('g-core', stop(0, '#ecc6b8', 0.5) + stop(0.3, '#b98f9c', 0.34) + stop(0.65, '#7a5f80', 0.12) + stop(1, '#4a3850', 0)) + radial('g-rift', stop(0, '#0b0b12', 0.5) + stop(0.5, '#10101a', 0.22) + stop(1, '#10101a', 0)) +
    radial('g-moon', stop(0, '#dfe3ff', 0.42) + stop(0.4, '#aab4e6', 0.13) + stop(1, '#aab4e6', 0)) +
    radial('g-sun', stop(0, '#fff6e6', 1) + stop(0.13, '#fff0da', 0.95) + stop(0.16, '#ffe2b8', 0.46) + stop(0.32, '#ffdcb0', 0.2) + stop(0.6, '#ffd9a8', 0.06) + stop(1, '#ffd9a8', 0)) +
    radial('g-lamp', stop(0, '#ffc27a', 0.42) + stop(1, '#ffc27a', 0)) +
    (Object.keys(HOUSES) as Roof[]).map(roof => '<g id="h-' + roof + '">' + HOUSES[roof] + '</g>').join('') +
    '<g id="q-heap"><ellipse rx="70" ry="22"/><ellipse cx="-22" cy="-13" rx="34" ry="19"/><ellipse cx="15" cy="-20" rx="31" ry="23"/><ellipse cx="38" cy="-8" rx="26" ry="14"/></g><g id="q-streak"><ellipse rx="86" ry="6"/><ellipse cx="30" cy="9" rx="62" ry="4"/></g><g id="q-deck"><ellipse rx="138" ry="52"/></g>' +
    radial('g-aur', stop(0, '#63d6a0', 0.5) + stop(0.5, '#58bf9c', 0.2) + stop(1, '#58bf9c', 0)) + radial('g-aur2', stop(0, '#b46aa8', 0.34) + stop(1, '#a06ab0', 0)) + '</defs>' +
    '<rect class="zt" width="1600" height="1000"/><rect class="zm" width="1600" height="1000" mask="url(#m-mid)"/><rect class="zb" width="1600" height="1000" mask="url(#m-low)"/>' +
    '<g class="go">' + skies + meteors + '<path class="zf" d="' + far + 'L1600 1000Z"/>' + air + '<path class="zg" d="' + mid + 'L1600 1000Z"/>' + art + '<path class="zn" d="' + near + 'L1600 1000Z"/><path class="rd" d="' + road + '"/>' + front + '</g></svg>'
}

/** One line for a reader who cannot see the scene. */
export const describe = (moment: Moment): string =>
  'A town of dark-sky places, west to east. ' + viewsOf(moment).map(v => v.place.name + ': ' + v.sky + (v.weather ? ', ' + words(v.weather.code) + ', ' + fahrenheit(v.weather.temp) : '')).join('. ') + '.'
