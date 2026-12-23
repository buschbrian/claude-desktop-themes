// Serves this folder, turning the mod's .ts files into plain JavaScript on the way.
import { createServer } from 'node:http'
import { existsSync, readFileSync } from 'node:fs'
import { stripTypeScriptTypes } from 'node:module'
import { fileURLToPath } from 'node:url'
import { extname, join, normalize } from 'node:path'

const root = fileURLToPath(new URL('..', import.meta.url))
const kinds = { '.html': 'text/html', '.js': 'text/javascript', '.svg': 'image/svg+xml', '.png': 'image/png' }
createServer((req, res) => {
  const path = normalize(join(root, decodeURIComponent(new URL(req.url, 'http://x').pathname)))
  const ts = path.replace(/(\.js)?$/, '.ts')
  if (!path.startsWith(root)) return res.writeHead(403).end()
  if (existsSync(ts)) return res.writeHead(200, { 'content-type': 'text/javascript' }).end(stripTypeScriptTypes(readFileSync(ts, 'utf8')))
  if (!existsSync(path) || !extname(path)) return res.writeHead(404).end()
  res.writeHead(200, { 'content-type': kinds[extname(path)] ?? 'text/plain', 'cache-control': 'no-store' }).end(readFileSync(path))
}).listen(8944, '127.0.0.1', () => console.log('http://127.0.0.1:8944/art/play.html?s=tetons'))
