// Live weather and Kp. Only the landmarks' own public coordinates are sent; nothing about the person is.
import type { EngineInterface } from 'claude-code'

import { PLACES } from './places'

export type Weather = {
  /** Celsius. */
  temp: number
  /** WMO weather code. */
  code: number
  /** Cloud cover, 0..1: all of it, then low, middle and high. */
  cloud: number
  low: number
  mid: number
  high: number
  /** km/h, and the degrees it blows from. */
  wind: number
  from: number
  /** Meters. */
  visibility: number
  snow: number
  /** Seconds east of UTC. */
  offset: number
}
/** `kpAt` is the start of the three hours that `kp` is for. */
export type Feed = { at: number; tried: number; weather: readonly Weather[]; kp?: number; kpAt?: number }

export const FRESH_MS = 30 * 60_000
const RETRY_MS = 10 * 60_000
/** Past this the town stops showing the weather it has. */
export const STALE_MS = 3 * 3600_000
// Kp comes out at the end of its three hours, so the newest is up to six hours old when all is well.
export const KP_STALE_MS = 9 * 3600_000

const FIELDS = 'temperature_2m,weather_code,cloud_cover,cloud_cover_low,cloud_cover_mid,cloud_cover_high,wind_speed_10m,wind_direction_10m,visibility,snow_depth'
export const WEATHER_URL =
  'https://api.open-meteo.com/v1/forecast?latitude=' + PLACES.map(p => p.lat).join(',') + '&longitude=' + PLACES.map(p => p.lon).join(',') +
  '&current=' + FIELDS + '&timezone=auto&forecast_days=1'
export const KP_URL = 'https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json'

const num = (value: unknown, or: number) => (typeof value === 'number' && Number.isFinite(value) ? value : or)

/** Throws unless every place is there with a temperature, so half an answer never draws. */
export const readWeather = (text: string): Weather[] => {
  const rows = JSON.parse(text) as { utc_offset_seconds?: unknown; current?: Record<string, unknown> }[]
  if (!Array.isArray(rows) || rows.length !== PLACES.length) throw new Error('weather: expected one answer per place')
  return rows.map(row => {
    const now = row.current ?? {}
    if (typeof now.temperature_2m !== 'number' || typeof now.cloud_cover !== 'number') throw new Error('weather: a place has no reading')
    const share = (key: string, or = 0) => Math.min(1, Math.max(0, num(now[key], or) / 100))
    return {
      temp: now.temperature_2m, code: num(now.weather_code, 0), cloud: share('cloud_cover'), low: share('cloud_cover_low'), mid: share('cloud_cover_mid'),
      high: share('cloud_cover_high'), wind: num(now.wind_speed_10m, 0), from: num(now.wind_direction_10m, 270), visibility: num(now.visibility, 20000),
      snow: num(now.snow_depth, 0), offset: num(row.utc_offset_seconds, 0),
    }
  })
}
export const readKp = (text: string): { kp?: number; kpAt?: number } => {
  const last = (JSON.parse(text) as { Kp?: unknown; time_tag?: unknown }[]).at(-1)
  const kpAt = Date.parse(String(last?.time_tag) + 'Z')
  return typeof last?.Kp === 'number' && Number.isFinite(kpAt) ? { kp: last.Kp, kpAt } : {}
}

// The key names the places, so an answer kept for another town is never read for this one.
export const KEY = 'feed:' + PLACES.map(p => p.id).join(',')
const EMPTY: Feed = { at: 0, tried: 0, weather: [] }

/** Older than half an hour, or from a clock that has since been set back. */
const isOld = (at: number, now: number) => now - at >= FRESH_MS || at - now >= FRESH_MS
/** Whether to look for a newer feed: another session may have one, so this goes by the weather's age and not the last try's. */
export const isDue = (feed: Feed | undefined, now: number) => feed === undefined || isOld(feed.at, now)

/** The newest feed there is. Sessions share it: whichever finds it old claims the one fetch, and the rest keep what they have. */
export async function refresh($: Pick<EngineInterface, 'store' | 'http'>, now: number): Promise<Feed> {
  const held = await $.store.get(KEY, { isVersioned: true })
  const have = (held.value as Feed | undefined) ?? EMPTY
  if (!isOld(have.tried, now)) return have
  // A failed try is due again in ten minutes, not thirty.
  const claim = await $.store.set(KEY, { ...have, tried: now - FRESH_MS + RETRY_MS }, { ifVersion: held.version })
  if (!claim.isSet) return have
  try {
    const [sky, field] = await Promise.all([
      $.http.fetch(WEATHER_URL, { timeoutMs: 20_000 }),
      $.http.fetch(KP_URL, { timeoutMs: 20_000 }).catch(() => undefined),
    ])
    if (!sky.ok) return have
    let { kp, kpAt } = have
    try { if (field?.ok) ({ kp = kp, kpAt = kpAt } = readKp(field.text)) } catch { /* the last Kp stands */ }
    const hasKp = kp !== undefined && kpAt !== undefined && now - kpAt < KP_STALE_MS
    const next: Feed = { at: now, tried: now, weather: readWeather(sky.text), ...(hasKp ? { kp, kpAt } : {}) }
    await $.store.set(KEY, next)
    return next
  } catch {
    return have
  }
}
