import { expect, mock, test } from 'claude-code/testing'

import { problems } from './look'
import { NAMES, SCENES } from './scenes'

test('the desktop app will paint the palette', () => {
  expect(problems.filter(line => line.startsWith("Desktop won't paint"))).toEqual([])
})

test('every painting fits what a scene may hold', () => {
  for (const name of NAMES) {
    const { svg } = SCENES[name]!
    const written = svg.length + [...svg.matchAll(/<(\w+)[^>]*\/>/g)].reduce((n, m) => n + m[1]!.length + 2, 0)
    expect(written < 128_000).toBe(true)
  }
})

test('every painting draws on desktop and mobile', async $ => {
  for (const scene of NAMES) {
    for (const surface of ['desktop', 'mobile'] as const) {
      const ui = await $.ui.mount({
        plugin: 'quiet-west',
        component: 'Backdrop',
        requestId: 'backdrop',
        surface,
        props: { scene, plugin: 'quiet-west', glass: { blur: 14, opacity: 0.62 } },
      })
      expect((await ui.find({ type: 'Svg' })) !== undefined).toBe(true)
      await ui.unmount()
    }
  }
})

const run = (args: string) =>
  ({ command: 'west', args, origin: { kind: 'composer' }, presentation: { isFullscreen: false, columns: 80 } }) as const

test('/west keeps a painting, moves on, and goes back to daily', async ($, on) => {
  mock.store(on)
  on('clock.now', () => ({ value: 0 }))
  const hung: unknown[] = []
  on('theme.set', (_, e) => {
    hung.push((e.backdrop as { scene?: string } | undefined)?.scene)

    return { value: { isDrawn: true, requestId: 'r' } }
  })
  on('command.register', () => ({ value: { command: 'west' } }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))

  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  await $.command.run(run('zion'))
  await $.command.run(run('next'))
  await $.command.run(run('Golden Gate'))
  await $.command.run(run('atlantis'))
  await $.command.run(run('daily'))
  expect(hung).toEqual([NAMES[0], 'zion', NAMES[0], 'golden-gate', NAMES[0]])
})
