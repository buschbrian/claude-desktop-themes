// Puts the painting behind VS Code's editor. It follows the color theme: pick "Quiet West: Zion Night"
// and Zion hangs there by night. With any other theme it takes itself down.
//
// VS Code has no setting for this, so another extension has to load the file. See vscode/README.md.
(() => {
/*PLAYER*/
const SCENES = /*SCENES*/
// How much of the theme's own color lies over each painting, in percent, as measured by veil.py.
// Lower shows more of the painting and makes text harder to read.
const VEILS = /*VEILS*/

// The theme's color lies under everything, the painting is faint over it, and each part of the window
// adds a little of its own color.
const style = document.createElement('style'), tint = (v, much) => `color-mix(in srgb, var(--vscode-${v}) ${much}%, transparent) !important`
const PARTS = 'body.west .monaco-workbench .monaco-grid-view .part'
style.textContent = `
body.west { background: var(--west-under) !important; isolation: isolate }
#quiet-west { position: fixed; inset: 0; width: 100vw; height: 100vh; z-index: -1; pointer-events: none }
body.west .monaco-workbench, body.west .monaco-workbench .monaco-grid-view, ${PARTS}.editor, ${PARTS}.editor > .content { background: transparent !important }
${PARTS}.editor :is(.editor-group-container, .editor-container, .editor-instance, .split-view-view, .monaco-editor, .monaco-editor-background, .monaco-editor .margin, .overflow-guard, .editor-group-watermark, .breadcrumbs-control, .breadcrumbs-below-tabs, .tabs-and-actions-container, .title, .tab, .tabs-container, .sticky-widget-line-numbers) { background-color: transparent !important }
${PARTS}.editor .tab.active { background-color: ${tint('tab-activeBackground', 60)} }
${PARTS}.editor .minimap { opacity: .8 }
${PARTS}.editor .sticky-widget { background: ${tint('editorStickyScroll-background', 85)}; backdrop-filter: blur(8px) }
${PARTS}:is(.sidebar, .auxiliarybar) { background: ${tint('sideBar-background', 45)} }
${PARTS}:is(.sidebar, .auxiliarybar) :is(.monaco-list, .monaco-list-rows, .pane, .pane-header, .content, .composite, .title) { background-color: transparent !important }
${PARTS}.panel { background: ${tint('panel-background', 45)} }
${PARTS}.activitybar { background: ${tint('activityBar-background', 45)} }
${PARTS}.titlebar { background: ${tint('titleBar-activeBackground', 60)} }
${PARTS}.statusbar { background: ${tint('statusBar-background', 60)} }
`
document.head.append(style)

let desk, canvas, player, resting
// It moves only while this window is in front, and not if VS Code is set to reduce motion. Typing in the Claude panel
// takes the focus from this page but not from the window, and tells no one when it ends, so it is looked at now and then.
function rest() { const now = !document.hasFocus() || !!desk?.classList.contains('monaco-reduce-motion'); if (player && now !== resting) player.still(resting = now) }
function look() {
  const found = desk.className.match(/quiet-west-themes-themes-([a-z-]+)-(day|night)-color-theme/)
  const name = found?.[1], night = found?.[2] === 'night'
  document.body.classList.toggle('west', !!SCENES[name])
  if (!SCENES[name]) { player?.stop(); canvas?.remove(); player = canvas = resting = undefined; return }
  if (!player) { canvas = document.createElement('canvas'); canvas.id = 'quiet-west'; document.body.prepend(canvas); player = play(canvas, SCENES, { fps: 20, sharp: 1.5 }) }
  rest()
  document.body.style.setProperty('--west-under', getComputedStyle(desk).getPropertyValue('--vscode-editor-background'))
  canvas.style.opacity = 1 - VEILS[`${name}-${night ? 'night' : 'day'}`] / 100
  player.show(name, night)
}
for (const e of ['focus', 'blur']) addEventListener(e, rest)
setInterval(rest, 2000)
const themes = new MutationObserver(look)
const wait = setInterval(() => { desk = document.querySelector('.monaco-workbench'); if (!desk) return; clearInterval(wait); themes.observe(desk, { attributes: true, attributeFilter: ['class'] }); look() }, 200)
})()
