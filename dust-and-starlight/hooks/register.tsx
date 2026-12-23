import type { Register } from 'claude-code'

import { seen, showerOn } from './astro'
import type { Feed } from './feed'
import { isDue, refresh } from './feed'
import { LOOK, PLUGIN, problems, SCENE_NAME } from './look'
import type { Moment, View } from './scene'
import { bestOf, buildScene, describe, fahrenheit, freshKp, viewsOf, words } from './scene'

const BOARD = 'sky-town'
// The sun moves five degrees in this long. Each redraw restarts the scene's slow motion, so it is kept rare.
const STEP_MS = 20 * 60_000

const clock = (now: number, view: View): string => {
  if (view.weather === undefined) return ''
  const local = new Date(now + view.weather.offset * 1000)
  const hour = local.getUTCHours()
  return ((hour + 11) % 12) + 1 + ':' + String(local.getUTCMinutes()).padStart(2, '0') + (hour < 12 ? ' am' : ' pm')
}
const moonLine = ({ moon }: View): string => (moon.alt > 0 ? 'moon up, ' + Math.round(moon.lit * 100) + '% lit' : 'moon down')
const weatherLine = ({ weather: w }: View): string =>
  w === undefined ? 'no recent weather' : [fahrenheit(w.temp), words(w.code), Math.round(w.cloud * 100) + '% cloud', 'wind ' + Math.round(w.wind * 0.621) + ' mph'].join(' · ')

export const register: Register = on => {
  let feed: Feed | undefined
  let shift = 0
  let from: -1 | 0 | 1 = 0
  let isSeen = false
  let drawnFor = ''
  let svg = ''
  let alt = ''

  const moment = (now: number): Moment => ({ now: Math.floor(now / STEP_MS) * STEP_MS, feed, shift, from })
  const keyOf = (m: Moment) => [m.now, feed?.at ?? 0, shift, from].join('|')
  /** Leaves the picture for this moment in `svg` and `alt`, and draws it only when it has changed. */
  const draw = (m: Moment) => {
    isSeen = true
    if (keyOf(m) === drawnFor) return
    svg = buildScene(m)
    alt = describe(m)
    drawnFor = keyOf(m)
  }

  on('session.start', async ($, e, next) => {
    const unpainted = problems.find(line => line.startsWith("Desktop won't paint"))
    if (unpainted !== undefined) $.ui.toast(unpainted)
    await $.command.register({ name: BOARD, description: 'Show the sky over every place in the town right now' })
    const set = await $.theme.set(LOOK)
    isSeen = set.isDrawn

    // Nothing is fetched until a window draws the town, and a failure leaves the last sky up.
    const beat = async () => {
      try {
        if (!isSeen) return
        const now = await $.clock.now()
        if (isDue(feed, now)) feed = await refresh($, now)
        if (drawnFor !== '' && keyOf(moment(now)) !== drawnFor) {
          from = 0
          $.ui.invalidate('ui.render')
        }
      } catch (error) {
        $.ui.log('sky town: ' + String(error))
      }
    }
    void beat()
    $.clock.every(60_000, beat)

    return next(e)
  })

  // theme-examples clears the session's theme when its fireworks or a preview ends.
  // This look is the default, so it comes back after any clear.
  on('theme.clear', async ($, e, next) => {
    const cleared = await next(e)
    await $.theme.set(LOOK)

    return cleared
  })

  on('ui.render', { component: 'Backdrop' }, async ($, e, next) => {
    if (e.props.plugin !== PLUGIN || e.props.scene !== SCENE_NAME) return next(e)
    if (e.surface !== 'desktop' && e.surface !== 'mobile') return next(e)
    draw(moment(await $.clock.now()))
    const { Svg } = $.ui.resolve(e)

    return <Svg source={svg} alt={alt} isInteractive />
  })

  // A click on the bare backdrop walks the town one plot: left of the middle to the west, right of it to the east.
  on('ui.pointer', ($, e, next) => {
    if (e.scene === SCENE_NAME) {
      from = e.x < 0.5 ? -1 : 1
      shift += from
      $.ui.invalidate('ui.render')
    }

    return next(e)
  })

  on('command.run', { command: BOARD }, async $ => {
    await $.ui.open({ id: BOARD, title: 'Sky town' })
    const now = await $.clock.now()
    if (isDue(feed, now)) {
      feed = await refresh($, now)
      $.ui.invalidate('ui.render')
    }
    const best = bestOf(viewsOf({ now, feed }))

    return { text: best ? 'Best sky in town right now: ' + best.place.name + '.' : 'No place in town has a good dark sky right now.' }
  })

  on('ui.render', { component: 'Pane', requestId: BOARD }, async ($, e) => {
    const { Box, Text } = $.ui.resolve(e)
    const now = await $.clock.now()
    const views = viewsOf({ now, feed })
    const best = bestOf(views)
    const kp = freshKp(feed, now)
    const shower = showerOn(now)
    const canSee = shower ? views.filter(v => v.dark > 0.6 && seen(shower, now, v.place.lat, v.place.lon).alt > 10).map(v => v.place.name) : []
    const hasWeather = views.some(v => v.weather !== undefined)
    let picture = null
    // VS Code draws no backdrop, so there this is where the town shows.
    if (e.surface !== 'terminal') {
      const { Svg } = $.ui.resolve(e)
      draw(moment(now))
      picture = <Svg source={svg} alt={alt} />
    }

    return (
      <Box flexDirection="column" gap={1}>
        {picture}
        <Text>{best ? 'The camera is at ' + best.place.name + ', the best sky in town.' : 'The camera is packed away: no place has a good dark sky.'}</Text>
        {views.map(v => (
          <Box flexDirection="column">
            <Box flexDirection="row" gap={1}>
              <Text bold>{v.place.name}</Text>
              <Text dimColor>{clock(now, v)}</Text>
            </Box>
            <Text>{weatherLine(v)}</Text>
            <Text dimColor>{v.sky + ' · ' + moonLine(v)}</Text>
            <Text dimColor>{v.place.kind}</Text>
          </Box>
        ))}
        {shower && <Text>{shower.name + ' active' + (canSee.length ? '; radiant up in the dark at ' + canSee.join(', ') : '; radiant not up in the dark anywhere in town')}</Text>}
        {hasWeather && feed && (
          <Text dimColor>
            {(kp === undefined ? '' : 'Kp ' + kp.toFixed(1) + ' · ') + 'read ' + Math.max(0, Math.round((now - feed.at) / 60_000)) + ' min ago · weather by Open-Meteo.com, Kp by NOAA SWPC'}
          </Text>
        )}
      </Box>
    )
  })
}
