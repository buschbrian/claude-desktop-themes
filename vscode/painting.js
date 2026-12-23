// The painting in its own view or tab. It follows the color theme: "Quiet West: Zion Night" shows Zion by night,
// and any other theme gets the painting of the day, by day or night to match. Nothing is fetched and nothing is sent.
// colors/build.py puts the player and the pictures in when it packs the extension.
/*PLAYER*/
const SCENES = /*SCENES*/
const THEMES = /*THEMES*/

if (typeof document === 'undefined') module.exports = { SCENES, THEMES, lit }   // for extension.js, which hangs one behind the chat
else {
  const canvas = document.querySelector('canvas'), body = document.body, code = acquireVsCodeApi()
  const player = play(canvas, SCENES, { fps: 20, sharp: 1.5 })
  // The town is left out of the daily turn, as in the Claude app, so that both hang the same place.
  const DAILY = Object.keys(SCENES).filter(name => name !== 'dust-and-starlight')
  const today = () => { const d = new Date(); return DAILY[Math.floor(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 864e5) % DAILY.length] }
  let away = true, title
  function hang() {
    const light = body.classList.contains('vscode-light') || body.classList.contains('vscode-high-contrast-light')
    const [name, night] = THEMES[body.dataset.vscodeThemeId] ?? [today(), !light]
    player.still(away || body.classList.contains('vscode-reduce-motion'))
    if (title !== SCENES[name].title) { title = SCENES[name].title; canvas.setAttribute('aria-label', `A painting of ${title}`); code.postMessage({ title }) }
    player.show(name, night)
  }
  // The player sizes the canvas just before the first stroke. Until then it is black, so it stays hidden.
  new MutationObserver(() => { canvas.style.opacity = 1 }).observe(canvas, { attributes: true, attributeFilter: ['width'] })
  // The window's focus comes from extension.js, since in here focus only means a click on the painting.
  addEventListener('message', e => { if (typeof e.data?.away === 'boolean') { away = e.data.away; hang() } })
  new MutationObserver(hang).observe(body, { attributes: true, attributeFilter: ['class', 'data-vscode-theme-id'] })
  setInterval(hang, 60_000)
  hang()
}
