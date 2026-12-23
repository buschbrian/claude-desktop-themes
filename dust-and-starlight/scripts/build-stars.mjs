// Writes hooks/stars.ts from the Yale Bright Star Catalogue, 5th edition.
// Run: node scripts/build-stars.mjs <bsc5.dat>   (http://tdc-www.harvard.edu/catalogs/bsc5.dat.gz, unzipped)
import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const LIMIT = 3.6
const rows = []
for (const line of readFileSync(process.argv[2], 'latin1').split('\n')) {
  const mag = parseFloat(line.slice(102, 107))
  if (!(mag <= LIMIT) || line.slice(75, 83).trim() === '') continue
  const ra = (+line.slice(75, 77) + +line.slice(77, 79) / 60 + +line.slice(79, 83) / 3600) * 15
  const dec = (line[83] === '-' ? -1 : 1) * (+line.slice(84, 86) + +line.slice(86, 88) / 60 + +line.slice(88, 90) / 3600)
  const bv = parseFloat(line.slice(109, 114)) || 0
  rows.push([ra, dec, mag, bv > 1.1 ? 2 : bv < 0 ? 1 : 0])
}
rows.sort((a, b) => a[2] - b[2])
const out = fileURLToPath(new URL('../hooks/stars.ts', import.meta.url))
writeFileSync(out, '// Written by scripts/build-stars.mjs: ' + rows.length + ' stars to magnitude ' + LIMIT + ', J2000.\n' +
  '// Right ascension and declination in degrees, magnitude, tint (0 white, 1 blue, 2 warm).\n' +
  'export const STARS: readonly (readonly [number, number, number, number])[] = [\n' +
  rows.map(r => '  [' + r[0].toFixed(2) + ', ' + r[1].toFixed(2) + ', ' + r[2].toFixed(2) + ', ' + r[3] + '],').join('\n') + '\n]\n')
console.log(rows.length, 'stars')
