import { expect, mock, test } from 'claude-code/testing'

import { problems } from './look'
import { NAMES, SCENES } from './scenes'
import { tall } from './tall'

// Noon where the test runs, on a day that begins the round again.
const NOON = new Date(2026, 0, 1, 12).getTime()

const run = (args: string) =>
  ({ command: 'west', args, origin: { kind: 'composer' }, presentation: { isFullscreen: false, columns: 80 } }) as const

test('the desktop app will paint the palette', () => {
  expect(problems.filter(line => line.startsWith("Desktop won't paint"))).toEqual([])
})

test('every painting fits what a scene may hold', () => {
  for (const name of NAMES) {
    const { svg } = SCENES[name]!
    const written = svg.length + [...svg.matchAll(/<(\w+)[^>]*\/>/g)].reduce((n, m) => n + m[1]!.length + 2, 0)
    expect(written < 128_000).toBe(true)
    // The phone's has its sky by day and by night, and is sent as it is.
    const phone = tall(SCENES[name]!)
    expect(phone.length < 131_072).toBe(true)
    expect([...phone.matchAll(/<rect y="-1400" width="3200" height="1210" fill="#\w{6}"\/>/g)].length).toBe(2)
    expect(phone.includes('viewBox="0 -1400 3200 3200" preserveAspectRatio="xMidYMax slice"')).toBe(true)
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
      expect((await ui.find({ type: 'Shader' })) !== undefined).toBe(surface === 'desktop')
      await ui.unmount()
    }
  }
})

test('a new painting hangs at the midnight of the person', async ($, on) => {
  mock.store(on)
  let now = new Date(2026, 0, 1, 23, 59).getTime()
  on('clock.now', () => ({ value: now }))
  const hung: unknown[] = []
  on('theme.set', (_, e) => {
    hung.push((e.backdrop as { scene?: string } | undefined)?.scene)

    return { value: { isDrawn: true, requestId: 'r' } }
  })

  await $.command.run(run('daily'))
  now += 2 * 60_000
  await $.command.run(run('daily'))
  expect(hung).toEqual([NAMES[0], NAMES[1]])
})

test('the pane shows the painting and hangs the one that is pressed', async ($, on) => {
  mock.store(on)
  on('clock.now', () => ({ value: NOON }))
  on('theme.set', () => ({ value: { isDrawn: false, reason: 'an editor draws no look' } }))

  for (const surface of ['vscode', 'desktop', 'mobile', 'terminal'] as const) {
    const ui = await $.ui.mount({
      plugin: 'quiet-west',
      component: 'Pane',
      requestId: 'painting',
      surface,
      props: { title: 'Quiet West', isFocused: false, bodyColumns: 60, placement: 'dock', scroll: { offset: 0, bodyRows: 30 }, view: {} },
    })
    await ui.press({ key: 'zion' })
    expect((await ui.find({ type: 'Text', text: SCENES.zion!.title })) !== undefined).toBe(true)
    expect((await ui.find({ type: 'Svg' })) !== undefined).toBe(surface !== 'terminal')
    await ui.press({ key: 'daily' })
    expect((await ui.find({ type: 'Text', text: SCENES[NAMES[0]!]!.title })) !== undefined).toBe(true)
    await ui.unmount()
  }
})

test('/west keeps a painting, moves on, and goes back to daily', async ($, on) => {
  mock.store(on)
  on('clock.now', () => ({ value: NOON }))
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
