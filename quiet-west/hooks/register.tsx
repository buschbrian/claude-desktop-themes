import type { EngineInterface, Register } from 'claude-code'

import { lookOf, problems } from './look'
import { NAMES, SCENES } from './scenes'
import { tall } from './tall'

const PLUGIN = 'quiet-west'
const PANE = 'painting'
const KEPT = 'scene'
const DAY = 86_400_000

const isScene = (name: unknown): name is string => typeof name === 'string' && NAMES.includes(name)

/** Counts days by the person's own midnight. live/page.html counts the same way, so the desktop agrees. */
const dayOf = (now: number) => Math.floor((now - new Date(now).getTimezoneOffset() * 60_000) / DAY)

/** The scene the person kept, or else today's. */
async function current($: EngineInterface): Promise<string> {
  const kept = await $.store.get(KEPT)

  return isScene(kept) ? kept : NAMES[dayOf(await $.clock.now()) % NAMES.length]!
}

/**
 * A window crops the picture evenly. One taller than wide is moved over to the place that matters, and a very wide one
 * is moved down to take in the ground. air.ts reckons with the same distances, which are doubled in the drawing.
 */
function hung({ svg, air: { across, down: _, ...air } }: (typeof SCENES)[string]) {
  const aside = Math.max(-350, Math.min(350, across - 800))
  const rules =
    `@media (max-aspect-ratio:1/1){svg>g{transform:translate(${-2 * aside}px,0)}}` +
    `@media (min-aspect-ratio:5/2){svg>g{transform:translate(0,-220px)}}`

  return { values: { ...air, aside }, source: svg.replace('</style>', `${rules}</style>`) }
}

/** Keeps one scene, or with no name goes back to a new one each day. Returns the one now showing. */
async function hang($: EngineInterface, name?: string): Promise<string> {
  await (name === undefined ? $.store.delete(KEPT) : $.store.set(KEPT, name))
  const shown = await current($)
  await $.theme.set(lookOf(shown))
  $.ui.invalidate('ui.render')

  return shown
}

const listOf = (on: string) => NAMES.map(name => `${name === on ? '•' : ' '} ${name}: ${SCENES[name]!.title}`).join('\n')

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({
      name: 'west',
      description: 'Change the painting: /west <name>, /west next, or /west daily',
    })
    const unpainted = problems.find(line => line.startsWith("Desktop won't paint"))

    if (unpainted !== undefined) {
      $.ui.toast(unpainted)
    }
    // After the rest, so that this look stands where another mod sets one too.
    const started = await next(e)
    await $.theme.set(lookOf(await current($)))

    return started
  })

  on('command.run', { command: 'west' }, async ($, e) => {
    const ask = e.args.trim().toLowerCase().replace(/\s+/g, '-')
    const now = await current($)

    if (ask === '') {
      // The terminal draws no pictures, so there the list is all.
      if ((await $.session.surfaces()).some(surface => surface !== 'terminal')) {
        await $.ui.open({ id: PANE, title: 'Quiet West' })
      }

      return { text: `${listOf(now)}\n\n/west <name> keeps one, /west next moves on, /west daily changes each day.` }
    }
    if (ask === 'daily') {
      return { text: `${SCENES[await hang($)]!.title}, and a new one each day.` }
    }
    const name = ask === 'next' ? NAMES[(NAMES.indexOf(now) + 1) % NAMES.length] : ask

    if (!isScene(name)) {
      return { text: `There is no painting called ${ask}.\n${listOf(now)}` }
    }

    return { text: `${SCENES[await hang($, name)]!.title}.` }
  })

  // The painting beside the chat. VS Code draws no backdrop, so there this is where it hangs.
  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Button, Text } = $.ui.resolve(e)
    const shown = await current($)
    const isDaily = !isScene(await $.store.get(KEPT))
    const { title, svg, alt } = SCENES[shown]!
    let picture = null

    if (e.surface !== 'terminal') {
      const { Svg } = $.ui.resolve(e)
      picture = <Svg source={svg} alt={alt} />
    }

    return (
      <Box flexDirection="column" gap={1}>
        {picture}
        <Text bold>{title}</Text>
        <Box flexWrap="wrap" gap={1}>
          {NAMES.map(name => (
            <Button
              key={name}
              label={SCENES[name]!.title}
              variant={name === shown && !isDaily ? 'primary' : 'secondary'}
              onPress={() => hang($, name)}
            />
          ))}
          <Button key="daily" label="A new one each day" variant={isDaily ? 'primary' : 'secondary'} onPress={() => hang($)} />
        </Box>
      </Box>
    )
  })

  on('ui.render', { component: 'Backdrop' }, ($, e, next) => {
    const scene = SCENES[e.props.scene]

    if (e.props.plugin !== PLUGIN || scene === undefined || (e.surface !== 'desktop' && e.surface !== 'mobile')) {
      return next(e)
    }
    if (e.surface === 'mobile') {
      // A phone plays no shader, so there the picture holds still.
      const { Svg } = $.ui.resolve(e)

      return <Svg source={tall(scene)} alt={scene.alt} />
    }
    const { Shader, Svg } = $.ui.resolve(e)
    const { values, source } = hung(scene)

    return (
      <Shader module="./air.ts" values={values}>
        <Svg source={source} alt={scene.alt} />
      </Shader>
    )
  })
}
