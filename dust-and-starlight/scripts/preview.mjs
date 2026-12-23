// Draws the town to files without loading the mod.
// Run: node scripts/preview.mjs <folder> [ISO time] [feed.json] [turn]
import { readFileSync, writeFileSync } from 'node:fs'
import { registerHooks } from 'node:module'

registerHooks({ resolve: (name, context, next) => next(/^\.\.?\//.test(name) && !/\.\w+$/.test(name) ? name + '.ts' : name, context) })
const { buildScene, describe } = await import('../hooks/scene.ts')
const { readWeather } = await import('../hooks/feed.ts')
const [folder, when, feedFile, turn] = process.argv.slice(2)
const now = when ? Date.parse(when) : Date.now()
const raw = feedFile ? JSON.parse(readFileSync(feedFile, 'utf8')) : undefined
const feed = raw && { at: now, tried: now, kp: raw.kp, kpAt: now, weather: raw.rows ? readWeather(JSON.stringify(raw.rows)) : raw.weather }
const svg = buildScene({ now, feed, shift: Number(turn ?? 0) })
writeFileSync(folder + '/town.svg', svg)
console.log(svg.length, 'characters;', describe({ now, feed }))
