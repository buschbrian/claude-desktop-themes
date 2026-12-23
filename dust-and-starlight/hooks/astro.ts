// Sun, moon and stars for a time and a place. Low-precision Meeus series, good to a fraction of a degree.
const R = Math.PI / 180
const sin = (d: number) => Math.sin(d * R)
const cos = (d: number) => Math.cos(d * R)
const wrap = (d: number) => ((d % 360) + 360) % 360
/** An angle difference as -180..180. */
export const turn = (d: number) => wrap(d + 180) - 180

type Equatorial = { ra: number; dec: number }
export type Horizontal = { alt: number; az: number }

const days = (ms: number) => ms / 86400000 + 2440587.5 - 2451545

const toEquatorial = (lon: number, lat: number): Equatorial => {
  const eps = 23.4393
  return {
    ra: wrap(Math.atan2(sin(lon) * cos(eps) - Math.tan(lat * R) * sin(eps), cos(lon)) / R),
    dec: Math.asin(sin(lat) * cos(eps) + cos(lat) * sin(eps) * sin(lon)) / R,
  }
}

export const sunAt = (ms: number) => {
  const T = days(ms) / 36525
  const M = 357.52911 + 35999.05029 * T
  const lon = wrap(280.46646 + 36000.76983 * T + (1.914602 - 0.004817 * T) * sin(M) + 0.019993 * sin(2 * M) - 0.00569)
  return { lon, ...toEquatorial(lon, 0) }
}

export const moonAt = (ms: number) => {
  const T = days(ms) / 36525
  const L = 218.3164477 + 481267.88123421 * T
  const D = 297.8501921 + 445267.1114034 * T
  const M = 357.5291092 + 35999.0502909 * T
  const P = 134.9633964 + 477198.8675055 * T
  const F = 93.272095 + 483202.0175233 * T
  const lon = wrap(
    L + 6.288774 * sin(P) + 1.274027 * sin(2 * D - P) + 0.658314 * sin(2 * D) + 0.213618 * sin(2 * P) -
      0.185116 * sin(M) - 0.114332 * sin(2 * F) + 0.058793 * sin(2 * D - 2 * P) + 0.057066 * sin(2 * D - M - P) +
      0.053322 * sin(2 * D + P) + 0.045758 * sin(2 * D - M) - 0.040923 * sin(M - P) - 0.03472 * sin(D) - 0.030383 * sin(M + P),
  )
  const lat =
    5.128122 * sin(F) + 0.280602 * sin(P + F) + 0.277693 * sin(P - F) + 0.173237 * sin(2 * D - F) +
    0.055413 * sin(2 * D - P + F) + 0.046271 * sin(2 * D - P - F) + 0.032573 * sin(2 * D + F)
  const km = 385000.56 - 20905.355 * cos(P) - 3699.111 * cos(2 * D - P) - 2955.968 * cos(2 * D) - 569.925 * cos(2 * P)
  const away = lon - sunAt(ms).lon
  return { lon, lat, km, lit: (1 - cos(lat) * cos(away)) / 2, isWaxing: sin(away) > 0, ...toEquatorial(lon, lat) }
}

const siderealAt = (ms: number, lon: number) => wrap(280.46061837 + 360.98564736629 * days(ms) + lon)

/** Altitude and azimuth, azimuth from north through east. */
export const seen = (at: Equatorial, ms: number, lat: number, lon: number): Horizontal => {
  const H = siderealAt(ms, lon) - at.ra
  return {
    alt: Math.asin(sin(lat) * sin(at.dec) + cos(lat) * cos(at.dec) * cos(H)) / R,
    az: wrap(Math.atan2(-cos(at.dec) * sin(H), sin(at.dec) * cos(lat) - cos(at.dec) * cos(H) * sin(lat)) / R),
  }
}

/** The moon as an observer has it: lower by its parallax, and which way its lit limb points, clockwise from up. */
export const moonSeen = (ms: number, lat: number, lon: number) => {
  const moon = moonAt(ms)
  const sun = sunAt(ms)
  const flat = seen(moon, ms, lat, lon)
  const H = siderealAt(ms, lon) - moon.ra
  const limb = Math.atan2(cos(sun.dec) * sin(sun.ra - moon.ra), sin(sun.dec) * cos(moon.dec) - cos(sun.dec) * sin(moon.dec) * cos(sun.ra - moon.ra)) / R
  const tilt = Math.atan2(sin(H), Math.tan(lat * R) * cos(moon.dec) - sin(moon.dec) * cos(H)) / R
  return { alt: flat.alt - (Math.asin(6378 / moon.km) / R) * cos(flat.alt), az: flat.az, lit: moon.lit, isWaxing: moon.isWaxing, limb: turn(tilt - limb) }
}

/** The middle line of the Milky Way, every 6 degrees of galactic longitude; 0 is the core. */
export const GALAXY: readonly (Equatorial & { l: number })[] = Array.from({ length: 60 }, (_, i) => {
  const l = i * 6
  const off = 122.93192 - l
  return { l: turn(l), dec: Math.asin(cos(27.12825) * cos(off)) / R, ra: wrap(192.85948 + Math.atan2(sin(off), -sin(27.12825) * cos(off)) / R) }
})

type Shower = { name: string; from: number; to: number; peak: number; ra: number; dec: number }
// Month * 100 + day, from the International Meteor Organization's 2027 working list. Peaks move a day or so between years.
const SHOWERS: readonly Shower[] = [
  { name: 'Quadrantids', from: 1228, to: 112, peak: 104, ra: 230, dec: 49 },
  { name: 'Lyrids', from: 414, to: 430, peak: 423, ra: 271, dec: 34 },
  { name: 'Eta Aquariids', from: 419, to: 528, peak: 506, ra: 338, dec: -1 },
  { name: 'Southern Delta Aquariids', from: 712, to: 823, peak: 731, ra: 340, dec: -16 },
  { name: 'Perseids', from: 717, to: 824, peak: 813, ra: 48, dec: 58 },
  { name: 'Orionids', from: 1002, to: 1107, peak: 1022, ra: 95, dec: 16 },
  { name: 'Leonids', from: 1106, to: 1130, peak: 1118, ra: 152, dec: 22 },
  { name: 'Geminids', from: 1204, to: 1220, peak: 1214, ra: 112, dec: 33 },
  { name: 'Ursids', from: 1217, to: 1226, peak: 1223, ra: 217, dec: 76 },
]
const dayOfYear = (md: number) => Math.floor(md / 100) * 30.4 + (md % 100)
/** The active shower nearest its peak, if any. */
export const showerOn = (ms: number): Shower | undefined => {
  const at = new Date(ms)
  const md = (at.getUTCMonth() + 1) * 100 + at.getUTCDate()
  const gap = (s: Shower) => { const d = Math.abs(dayOfYear(md) - dayOfYear(s.peak)); return Math.min(d, 365 - d) }
  return SHOWERS.filter(s => (s.from <= s.to ? md >= s.from && md <= s.to : md >= s.from || md <= s.to)).sort((a, b) => gap(a) - gap(b))[0]
}
