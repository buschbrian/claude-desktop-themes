import type { EngineInterface, Register } from 'claude-code'

import { lookOf, problems } from './look'
import { NAMES, SCENES } from './scenes'

const PLUGIN = 'quiet-west'
const KEPT = 'scene'
const DAY = 86_400_000

const isScene = (name: unknown): name is string => typeof name === 'string' && NAMES.includes(name)

/** The scene the person kept, or else today's. */
async function current($: EngineInterface): Promise<string> {
  const kept = await $.store.get(KEPT)

  return isScene(kept) ? kept : NAMES[Math.floor((await $.clock.now()) / DAY) % NAMES.length]!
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
      return { text: `${listOf(now)}\n\n/west <name> keeps one, /west next moves on, /west daily changes each day.` }
    }
    if (ask === 'daily') {
      await $.store.delete(KEPT)
    } else {
      const name = ask === 'next' ? NAMES[(NAMES.indexOf(now) + 1) % NAMES.length] : ask

      if (!isScene(name)) {
        return { text: `There is no painting called ${ask}.\n${listOf(now)}` }
      }
      await $.store.set(KEPT, name)
    }
    const shown = await current($)
    await $.theme.set(lookOf(shown))

    return { text: `${SCENES[shown]!.title}${ask === 'daily' ? ', and a new one each day.' : '.'}` }
  })

  on('ui.render', { component: 'Backdrop' }, ($, e, next) => {
    const scene = SCENES[e.props.scene]

    if (e.props.plugin !== PLUGIN || scene === undefined || (e.surface !== 'desktop' && e.surface !== 'mobile')) {
      return next(e)
    }
    const { Shader, Svg } = $.ui.resolve(e)
    // A tall phone keeps the right side, where the landmark is.
    const right = e.surface === 'mobile' ? 1 : 0
    const source = right ? scene.svg.replace('xMidYMid slice', 'xMaxYMid slice') : scene.svg

    return (
      <Shader module="./air.ts" values={{ ...scene.air, right }}>
        <Svg source={source} alt={scene.alt} />
      </Shader>
    )
  })
}
