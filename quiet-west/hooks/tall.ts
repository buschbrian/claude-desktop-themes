import type { Scene } from './scenes'

// The pictures are drawn at twice their size: 3200 by 1800, with 200 more of sky and ground.
const MORE = 1400

/** A few stars for the added sky, always the same ones. */
const STARS = (() => {
  let d = ''
  let n = 7
  const next = (most: number) => (n = (n * 16807) % 2147483647) % most

  for (let i = 0; i < 70; i++) {
    d += `M${next(3200)} ${-MORE + next(MORE - 160)}h0`
  }

  return d
})()

/**
 * The picture for a phone or a tablet. A phone would see only a narrow strip of it, so this adds sky above. More of the
 * land then fits across, it sits low, and the words lie over quiet sky. Held upright, the place that matters is moved into view.
 */
export function tall({ svg, air: { across } }: Scene): string {
  const first = (id: string) => new RegExp(`id="${id}"[^>]*><stop offset="0" stop-color="(#\\w+)"`).exec(svg)?.[1] ?? 'none'
  const sky = (fill: string) => `<rect y="${-MORE}" width="3200" height="${MORE - 190}" fill="${fill}"/>`
  const aside = Math.max(-320, Math.min(320, across - 800)) * -2

  return svg
    .replace(/viewBox="[^"]*" preserveAspectRatio="[^"]*"/, `viewBox="0 ${-MORE} 3200 ${1800 + MORE}" preserveAspectRatio="xMidYMax slice"`)
    .replace('</style>', `@media (max-aspect-ratio:3/5){svg>g{transform:translate(${aside}px,0)}}</style>`)
    // Each goes over the top edge of the sky it carries on, or the edge would show as a line.
    .replace('<rect x="0" y="-200" width="3200" height="2000" fill="url(#g1)"/>', `$&${sky(first('g1'))}`)
    .replace('<rect y="-200" width="3200" height="2000" fill="url(#nt)"/>', `$&${sky(first('nt'))}<path d="${STARS}" stroke="#d3e0ff" stroke-width="3"/>`)
}
