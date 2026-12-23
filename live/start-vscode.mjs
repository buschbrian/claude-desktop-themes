// Opens VS Code with the painting behind your code, and changes none of its files. The painting is handed to each
// window through a private pipe that only this script holds, so keep the script running while you work: VS Code closes
// when it ends.
//
//     node live/start-vscode.mjs [folder or file ...]
//
// Quit VS Code first: a copy that is already open can't be reached. Set VSCODE to its program if it is somewhere unusual.
import { spawn } from 'node:child_process'
import { existsSync, readFileSync } from 'node:fs'

const PLACES = [process.env.VSCODE, '/Applications/Visual Studio Code.app/Contents/MacOS/Code', `${process.env.LOCALAPPDATA}/Programs/Microsoft VS Code/Code.exe`, 'C:/Program Files/Microsoft VS Code/Code.exe', '/usr/share/code/code']
const program = PLACES.find(p => p && existsSync(p))
if (!program) { console.error('Could not find VS Code. Set VSCODE to its program.'); process.exit(1) }
const PAINTING = `if (document.head && !globalThis.quietWestHangs) { globalThis.quietWestHangs = true;\n${readFileSync(new URL('vscode-background.js', import.meta.url), 'utf8')}\n}`

const { ELECTRON_RUN_AS_NODE, ...env } = process.env   // set in VS Code's own terminal, where it would start Node instead
const app = spawn(program, ['--remote-debugging-pipe', ...process.argv.slice(2)], { env, detached: true, stdio: ['ignore', 'ignore', 'ignore', 'pipe', 'pipe'] })
const windows = new Map()   // each window's target, and the session that reaches it
let id = 0, rest = '', opened = false
const waiting = new Map()
const send = (method, params = {}, sessionId) => new Promise(done => { waiting.set(++id, done); app.stdio[3].write(JSON.stringify({ id, method, params, sessionId }) + '\0') })
const hang = session => send('Runtime.evaluate', { expression: PAINTING }, session)

async function meet({ targetId, type, url }) {
  if (type !== 'page' || !/workbench/.test(url) || windows.has(targetId)) return
  windows.set(targetId, undefined)
  const { result } = await send('Target.attachToTarget', { targetId, flatten: true })
  if (!result) return windows.delete(targetId)
  windows.set(targetId, result.sessionId); opened = true
  await send('Page.enable', {}, result.sessionId)   // tells of each load, so a reloaded window gets it again
  await hang(result.sessionId)
}

app.stdio[4].setEncoding('utf8').on('data', data => {
  const all = (rest + data).split('\0'); rest = all.pop()
  for (const { id, method, params, sessionId, ...answer } of all.map(m => JSON.parse(m))) {
    if (id) { waiting.get(id)?.(answer); waiting.delete(id) }
    else if (method === 'Target.targetCreated' || method === 'Target.targetInfoChanged') meet(params.targetInfo)
    else if (method === 'Target.targetDestroyed') windows.delete(params.targetId)
    else if (method === 'Page.loadEventFired') hang(sessionId)
  }
})
app.stdio[3].on('error', () => {})   // VS Code has gone
app.on('error', problem => { console.error(problem.message); process.exit(1) })
app.on('exit', () => { if (!opened) console.error('VS Code did not open here. If it was already open, quit it and run this again.'); process.exit(opened ? 0 : 1) })
send('Target.setDiscoverTargets', { discover: true })
console.log('Keep this running while you work: VS Code closes when it ends. To finish, quit VS Code.')
