import { expect, mock, test } from 'claude-code/testing'

import { moonSeen, seen, sunAt } from './astro'
import type { Weather } from './feed'
import { FRESH_MS, KEY, readKp, readWeather, refresh, STALE_MS } from './feed'
import { ANSWER, ANSWER_AT } from './fixture'
import { problems } from './look'
import { PLACES } from './places'
import { register } from './register'
import { bestOf, buildScene, viewsOf } from './scene'

const BACKDROP = {
  plugin: 'dust-and-starlight',
  component: 'Backdrop',
  requestId: 'backdrop',
  props: { scene: 'town', plugin: 'dust-and-starlight', glass: { blur: 18, opacity: 0.76 } },
} as const
const KP = '[{"time_tag":"2026-12-22T00:00:00","Kp":0.33}]'
const HOUR = 3600_000

const weather = readWeather(JSON.stringify(ANSWER))
const feed = { at: ANSWER_AT, tried: ANSWER_AT, weather, kp: 0.33, kpAt: ANSWER_AT }
const all = (one: Partial<Weather>) => ({ ...feed, kp: 9, weather: weather.map(w => ({ ...w, ...one })) })
// Long enough for the worst sky, and what Desktop writes out again (tags closed in full, colors spelled out) still fits.
const spelledOut = (svg: string) => svg.length + [...svg.matchAll(/<(\w+)[^<>]*\/>/g)].reduce((n, m) => n + m[1]!.length + 2, 0) + [...svg.matchAll(/#[0-9a-f]{3,6}(?=[;}])/g)].length * 12

/** What look.md bounds besides length: tag depth times <use> links, and masks, patterns and clips. */
const shapeOf = (svg: string) => {
  let depth = 0
  let deepest = 0
  for (const [, close, self] of svg.matchAll(/<(\/?)\w[^<>]*?(\/?)>/g)) {
    if (close) depth--
    else { deepest = Math.max(deepest, depth + 1); if (!self) depth++ }
  }
  return { depth, links: deepest * [...svg.matchAll(/<use\b/g)].length, fills: [...svg.matchAll(/<(?:mask|pattern|clipPath)\b/g)].length }
}

test('the desktop app will paint the palette', () => {
  expect(problems.filter(line => line.startsWith("Desktop won't paint"))).toEqual([])
})

test('sun and moon agree with the night-sky script', () => {
  // Altitudes from buschbrian/omarchy-night-sky for the same moments.
  for (const [when, lat, lon, sun, moon] of [["2026-12-22T04:30:00Z",37.6111,-110.1348,-51.34,73.81],["2026-12-22T04:30:00Z",51.82,-10.27,-38.05,20.69],["2027-03-08T01:00:00Z",37.6111,-110.1348,3.12,-1.2],["2027-06-05T07:30:00Z",37.6111,-110.1348,-29.8,-26.02],["2027-10-14T19:45:00Z",-31.2754,149.0672,3.29,-13.11]] as const) {
    const ms = Date.parse(when)
    expect(Math.abs(seen(sunAt(ms), ms, lat, lon).alt - sun) < 0.1).toBe(true)
    expect(Math.abs(moonSeen(ms, lat, lon).alt - moon) < 0.4).toBe(true)
  }
})

test('a real answer reads as weather, and half an answer is refused', () => {
  expect(weather.length).toBe(PLACES.length)
  expect(weather[PLACES.findIndex(p => p.id === 'pic')]!.code).toBe(75)
  expect(readKp(KP)).toEqual({ kp: 0.33, kpAt: Date.parse('2026-12-22T00:00:00Z') })
  expect(() => readWeather(JSON.stringify(ANSWER.slice(1)))).toThrow()
  expect(() => readWeather('{"error":true}')).toThrow()
})

test('every sky the town can have fits and is well formed', () => {
  const skies = [feed, undefined, all({ code: 95, cloud: 1, low: 1, mid: 1, high: 1, wind: 90 }), all({ code: 75, cloud: 1, low: 1, mid: 1, high: 1, visibility: 200, temp: -20, snow: 2 }), all({ code: 0, cloud: 0, low: 0, mid: 0, high: 0, temp: 5 })]
  let longest = 0
  let links = 0
  let fills = 0
  for (const sky of skies) {
    for (let h = 0; h < 24; h += 3) {
      const now = ANSWER_AT + h * HOUR + h * 11 * 24 * HOUR
      const svg = buildScene({ now, feed: sky && { ...sky, at: now, kpAt: now }, shift: h, from: 1 })
      longest = Math.max(longest, spelledOut(svg))
      expect(/NaN|undefined|Infinity|<image|data:|@import|\\/.test(svg)).toBe(false)
      const ids = new Set([...svg.matchAll(/ id="([^"]+)"/g)].map(m => m[1]))
      expect([...ids].filter(id => !id!.includes('-'))).toEqual([])
      expect(svg.includes('<!--')).toBe(false)
      const shape = shapeOf(svg)
      expect(shape.depth).toBe(0)
      links = Math.max(links, shape.links)
      fills = Math.max(fills, shape.fills)
      expect([...svg.matchAll(/(?:url\(|href=")#([\w-]+)/g)].filter(m => !ids.has(m[1])).length).toBe(0)
    }
  }
  expect(longest < 115_000).toBe(true)
  expect(links < 4096).toBe(true)
  expect(fills < 256).toBe(true)
})

test('old weather is dropped, and the camera goes only to a dark clear sky', () => {
  const now = ANSWER_AT
  expect(viewsOf({ now: now + STALE_MS + 1, feed }).every(v => v.weather === undefined)).toBe(true)
  expect(bestOf(viewsOf({ now, feed }))?.place.id).toBe('elqui')
  expect(bestOf(viewsOf({ now, feed: all({ cloud: 1 }) }))).toBe(undefined)
})

test('a drawn session sets the look once and fetches once, sending only the landmarks', async ($, on) => {
  const sets: unknown[] = []
  const urls: string[] = []
  const clock = mock.clock(on, { now: ANSWER_AT })
  mock.store(on)
  on('theme.set', (_, e) => { sets.push(e); return { value: { isDrawn: true, requestId: 'r' } } })
  on('command.register', () => ({ value: { command: 'sky-town' } }))
  on('http.fetch', (_, e) => { urls.push(e.url); return { value: { status: 200, ok: true, headers: {}, text: e.url.includes('open-meteo') ? JSON.stringify(ANSWER) : KP } } })
  on('session.start', (_, e) => ({ cwd: e.cwd }))

  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  await clock.settle()
  expect(sets.length).toBe(1)
  expect(urls.length).toBe(2)
  expect(urls.every(url => !/[@]|user|name=/.test(url))).toBe(true)

  await clock.advance(FRESH_MS - 120_000)
  expect(urls.length).toBe(2)
  await clock.advance(240_000)
  expect(urls.length).toBe(4)

  const ui = await $.ui.mount({ ...BACKDROP, surface: 'desktop' })
  expect((await ui.find({ type: 'Svg' })) !== undefined).toBe(true)
  await ui.unmount()
})

test('a click walks the town, west on the left and east on the right', async () => {
  // The kit has no way to raise ui.pointer, so the module's own hooks are called with a stand-in engine.
  const hooks = new Map<string, (...args: unknown[]) => unknown>()
  const collect = (event: string, ...rest: unknown[]) => {
    const match = rest.length > 1 ? (rest[0] as { component?: string }).component ?? '' : ''
    hooks.set(event + match, rest.at(-1) as (...args: unknown[]) => unknown)
  }
  register(collect as unknown as Parameters<typeof register>[0], {} as Parameters<typeof register>[1])
  let redraws = 0
  const engine = { clock: { now: async () => ANSWER_AT }, ui: { invalidate: () => { redraws++ }, resolve: () => ({ Svg: 'Svg' }) } }
  const next = () => ({})
  const source = async () => JSON.stringify(await hooks.get('ui.renderBackdrop')!(engine, { ...BACKDROP, surface: 'desktop' }, next))
  const click = (x: number, scene = 'town') => hooks.get('ui.pointer')!(engine, { scene, x, y: 0.5 }, next)

  const order = (text: string) => [...PLACES].sort((a, b) => text.indexOf('>' + a.name) - text.indexOf('>' + b.name)).map(p => p.id)
  const start = order(await source())
  click(0.75)
  const east = order(await source())
  click(0.25)
  click(0.25)
  const west = order(await source())
  click(0.25, 'another')
  expect(east).toEqual([...start.slice(1), start[0]!])
  expect(west).toEqual([start.at(-1)!, ...start.slice(0, -1)])
  expect(redraws).toBe(3)
})

test('a session with a fresh shared answer fetches nothing', async ($, on) => {
  let fetches = 0
  const clock = mock.clock(on, { now: ANSWER_AT + 60_000 })
  mock.store(on, { [KEY]: feed })
  on('theme.set', () => ({ value: { isDrawn: true, requestId: 'r' } }))
  on('command.register', () => ({ value: { command: 'sky-town' } }))
  on('http.fetch', () => { fetches++; return { deny: 'no' } })
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  await clock.settle()
  expect(fetches).toBe(0)
})

test('offline, the town still draws', async ($, on) => {
  const clock = mock.clock(on, { now: ANSWER_AT })
  mock.store(on)
  on('theme.set', () => ({ value: { isDrawn: true, requestId: 'r' } }))
  on('command.register', () => ({ value: { command: 'sky-town' } }))
  on('http.fetch', () => ({ deny: 'offline' }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  await clock.settle()
  const ui = await $.ui.mount({ ...BACKDROP, surface: 'desktop' })
  expect((await ui.find({ type: 'Svg' })) !== undefined).toBe(true)
  await ui.unmount()
})

test('a session that opens while another is asking has the answer a minute later', async ($, on) => {
  let fetches = 0
  const clock = mock.clock(on, { now: ANSWER_AT })
  // What the store holds between the other session's claim and its answer.
  let held: unknown = { at: 0, tried: ANSWER_AT - FRESH_MS + 600_000, weather: [] }
  on('store.get', () => ({ value: held, version: 1 }))
  on('theme.set', () => ({ value: { isDrawn: true, requestId: 'r' } }))
  on('command.register', () => ({ value: { command: 'sky-town' } }))
  on('http.fetch', () => { fetches++; return { deny: 'no' } })
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  await clock.settle()
  held = feed
  await clock.advance(61_000)
  const ui = await $.ui.mount({ ...BACKDROP, surface: 'desktop' })
  expect(JSON.stringify(await ui.find({ type: 'Svg' }))).toContain('partly cloudy')
  expect(fetches).toBe(0)
  await ui.unmount()
})

/** One refresh against a held feed, with the weather answering and Kp as given. */
const refreshed = async (held: unknown, now: number, kp?: string) => {
  let fetches = 0
  const engine = {
    store: { get: async () => ({ value: held, version: 1 }), set: async () => ({ isSet: true, version: 2 }) },
    http: { fetch: async (url: string) => { fetches++; const text = url.includes('open-meteo') ? JSON.stringify(ANSWER) : kp; return { ok: text !== undefined, text } } },
  }
  return { feed: await refresh(engine as unknown as Parameters<typeof refresh>[0], now), fetches }
}

test('an old Kp is dropped, so no aurora stays up after its storm', async () => {
  const storm = { ...feed, kp: 8, kpAt: ANSWER_AT }
  expect((await refreshed(storm, ANSWER_AT + 8 * HOUR)).feed.kp).toBe(8)
  expect((await refreshed(storm, ANSWER_AT + 10 * HOUR)).feed.kp).toBe(undefined)
  expect((await refreshed(undefined, ANSWER_AT + 48 * HOUR, KP)).feed.kp).toBe(undefined)
  // Nor while offline, when the last answer still stands.
  const clear = { ...all({ code: 0, cloud: 0, low: 0, mid: 0, high: 0 }), at: ANSWER_AT + 8 * HOUR }
  const drawn = (now: number) => buildScene({ now, feed: clear })
  const calm = (now: number) => buildScene({ now, feed: { ...clear, kp: 0 } })
  expect(drawn(ANSWER_AT + 8 * HOUR) === calm(ANSWER_AT + 8 * HOUR)).toBe(false)
  expect(drawn(ANSWER_AT + 10 * HOUR) === calm(ANSWER_AT + 10 * HOUR)).toBe(true)
})

test('a clock set back does not stop the weather', async () => {
  const ahead = { ...feed, at: ANSWER_AT + 48 * HOUR, tried: ANSWER_AT + 48 * HOUR }
  expect((await refreshed(ahead, ANSWER_AT)).fetches).toBe(2)
  expect(viewsOf({ now: ANSWER_AT, feed: ahead }).every(v => v.weather === undefined)).toBe(true)
})

test('offline, most windows still go out after midnight', () => {
  // Late evening in Chile, one in the morning at Pic du Midi, two or so in Namibia.
  const svg = buildScene({ now: Date.parse('2027-01-15T01:20:00Z') })
  const light = [...svg.matchAll(/<g class="p(\d)" style="--g:([\d.]+)" transform/g)].sort((a, b) => Number(a[1]) - Number(b[1])).map(m => Number(m[2]))
  expect(light[PLACES.findIndex(p => p.id === 'elqui')]).toBe(0.95)
  expect(light[PLACES.findIndex(p => p.id === 'pic')]).toBe(0.22)
  expect(light[PLACES.findIndex(p => p.id === 'namib')]).toBe(0.22)
})

test('a walk draws the leaving plot again past the other end, so no gap opens', () => {
  for (const [from, x, edge] of [[1, -1600, 'M-200 1000'], [-1, 1600, 'L1800 1000Z']] as const) {
    const svg = buildScene({ now: ANSWER_AT, feed, from })
    expect(svg).toContain('<use href="#u-art" x="' + x + '"/>')
    expect(svg).toContain('<use href="#u-home" x="' + x + '"/>')
    expect(/<path class="zf" d="([^"]+)"/.exec(svg)![1]).toContain(edge)
  }
  expect(buildScene({ now: ANSWER_AT, feed }).includes('u-art')).toBe(false)
})

test('a session nothing draws for asks for nothing', async ($, on) => {
  let fetches = 0
  const clock = mock.clock(on, { now: ANSWER_AT })
  mock.store(on)
  on('theme.set', () => ({ value: { isDrawn: false, reason: 'no surface' } }))
  on('command.register', () => ({ value: { command: 'sky-town' } }))
  on('http.fetch', () => { fetches++; return { deny: 'no' } })
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  await $.session.start({ cwd: '/', surface: 'terminal', isInteractive: false })
  await clock.advance(3 * FRESH_MS)
  expect(fetches).toBe(0)
})

test('the board lists every place', async ($, on) => {
  mock.clock(on, { now: ANSWER_AT + 60_000 })
  mock.store(on, { [KEY]: feed })
  on('ui.open', () => ({ value: { isPlaced: true } }))
  const ran = await $.command.run({ command: 'sky-town', args: '', origin: { kind: 'composer' }, presentation: { isFullscreen: false, columns: 80 } })
  expect(JSON.stringify(ran)).toContain('Gabriela Mistral')
  const ui = await $.ui.mount({
    plugin: 'dust-and-starlight', component: 'Pane', requestId: 'sky-town', surface: 'desktop',
    props: { title: 'Sky town', isFocused: false, bodyColumns: 48, placement: 'dock', scroll: { offset: 0, bodyRows: 40 }, view: {} },
  })
  for (const place of PLACES) expect((await ui.find({ type: 'Text', text: new RegExp(place.name) })) !== undefined).toBe(true)
  expect((await ui.find({ type: 'Text', text: /Open-Meteo/ })) !== undefined).toBe(true)
  expect((await ui.find({ type: 'Svg' })) !== undefined).toBe(true)
  await ui.unmount()
})
