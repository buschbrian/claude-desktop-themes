// Shows the painting in a view and in a tab, and hangs a still one behind VS Code's own chat if you ask it to.
// It starts only when one of those is opened. painting.js does the drawing.
const vscode = require('vscode')

const VIEW = 'quietWest.painting', KEPT = 'behindChat'
const DARK = 'preferredDarkBackgroundImage', LIGHT = 'preferredLightBackgroundImage'
const settings = () => vscode.workspace.getConfiguration('chat.agentSessions')

/** Fills a view or a tab, and tells it when the window is left or comes back. */
function fill(webview, root, named) {
  webview.options = { enableScripts: true, localResourceRoots: [root] }
  const nonce = Array.from({ length: 32 }, () => Math.floor(Math.random() * 36).toString(36)).join('')
  const tell = () => webview.postMessage({ away: !vscode.window.state.focused })
  webview.onDidReceiveMessage(({ title }) => { named(title); tell() })
  webview.html = `<!DOCTYPE html>
<html lang="en">
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src data:; style-src 'nonce-${nonce}'; script-src 'nonce-${nonce}'">
<style nonce="${nonce}">html,body{height:100%;margin:0;padding:0;overflow:hidden}canvas{display:block;width:100vw;height:100vh;opacity:0;transition:opacity .5s}.vscode-reduce-motion canvas{transition:none}@media (prefers-reduced-motion:reduce){canvas{transition:none}}</style>
<body>
<canvas role="img" aria-label="A painting"></canvas>
<script nonce="${nonce}" src="${webview.asWebviewUri(vscode.Uri.joinPath(root, 'painting.js'))}"></script>
</html>`
  return vscode.window.onDidChangeWindowState(tell)
}

const KEYS = [DARK, LIGHT, `${DARK}Layout`, `${LIGHT}Layout`]
/** Whether a setting is still as this left it, and not as you have set it since. */
function ours(context, key) {
  const now = settings().inspect(key)?.globalValue
  return key.endsWith('Layout') ? now === 'stretch' : String(now).startsWith(context.globalStorageUri.fsPath)
}

/** VS Code can keep one picture behind its own chat for dark themes and one for light. This sets both. */
async function hangBehindChat(context) {
  const chat = settings()
  if (vscode.env.uiKind !== vscode.UIKind.Desktop || vscode.env.remoteName || chat.inspect(DARK)?.defaultValue === undefined) return vscode.window.showInformationMessage('This needs VS Code 1.138 or later on this computer, in a window that is not connected to another one.')
  const { SCENES, THEMES, lit } = require('./painting.js')
  const now = THEMES[vscode.workspace.getConfiguration('workbench').get('colorTheme')]?.[0]
  const places = Object.entries(SCENES).map(([name, { title }]) => ({ name, label: title, description: name === now ? 'your theme' : '' })).sort((a, b) => (b.name === now) - (a.name === now))
  const pick = await vscode.window.showQuickPick(places, { title: 'Hang a painting behind the chat', placeHolder: 'Changes four chat background settings. "Take Down" puts them back.' })
  if (!pick) return
  await vscode.workspace.fs.createDirectory(context.globalStorageUri)
  const next = { [`${DARK}Layout`]: 'stretch', [`${LIGHT}Layout`]: 'stretch' }
  for (const [key, night] of [[DARK, true], [LIGHT, false]]) {
    const file = vscode.Uri.joinPath(context.globalStorageUri, `${pick.name}-${night ? 'night' : 'day'}.svg`)
    await vscode.workspace.fs.writeFile(file, new TextEncoder().encode(lit(SCENES[pick.name].svg, night)))
    next[key] = file.fsPath
  }
  const kept = { ...context.globalState.get(KEPT) }
  for (const key of KEYS) if (!(key in kept) || !ours(context, key)) kept[key] = chat.inspect(key)?.globalValue ?? null
  await context.globalState.update(KEPT, kept)
  for (const [key, value] of Object.entries(next)) await chat.update(key, value, vscode.ConfigurationTarget.Global)
}

async function takeDown(context) {
  const kept = context.globalState.get(KEPT)
  if (!kept) return vscode.window.showInformationMessage('There is no painting behind the chat.')
  for (const key of KEYS) if (ours(context, key)) await settings().update(key, kept[key] ?? undefined, vscode.ConfigurationTarget.Global)
  await context.globalState.update(KEPT, undefined)
}

exports.activate = context => {
  const root = context.extensionUri
  let tab
  const own = panel => {
    tab = panel
    const watch = fill(panel.webview, root, title => { panel.title = title })
    panel.onDidDispose(() => { watch.dispose(); if (tab === panel) tab = undefined })
  }
  context.subscriptions.push(
    vscode.window.registerWebviewViewProvider(VIEW, { resolveWebviewView(view) { const watch = fill(view.webview, root, title => { view.description = title }); view.onDidDispose(() => watch.dispose()) } }),
    vscode.window.registerWebviewPanelSerializer(VIEW, { async deserializeWebviewPanel(panel) { own(panel) } }),
    vscode.commands.registerCommand('quietWest.open', () => tab ? tab.reveal() : own(vscode.window.createWebviewPanel(VIEW, 'Painting', vscode.ViewColumn.Active))),
    vscode.commands.registerCommand('quietWest.hangBehindChat', () => hangBehindChat(context)),
    vscode.commands.registerCommand('quietWest.takeDown', () => takeDown(context)),
  )
}
