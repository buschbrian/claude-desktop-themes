// Runs in live/quiet-west.html, which holds the paintings, and takes one apart for Metal: the sky, the far land, the mist
// between, and all that stands nearer. Painted clouds and birds are left out, since the app moves its own.
// Uses SCENES, lit() and guide() from that page. Called with name, night, w and h, the size to paint the whole picture at.
const { svg, air } = SCENES[name], whole = lit(svg, night), page = new DOMParser().parseFromString(whole, 'image/svg+xml'), root = page.documentElement
const [, wide, tall, foot] = svg.match(/viewBox="0 0 (\d+) (\d+)" preserveAspectRatio="xMidY(M..)/), unit = wide / 1600
const text = node => new XMLSerializer().serializeToString(node)
const picture = async (source, w, h) => {
  const image = new Image()
  image.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(source)
  await image.decode()
  const canvas = Object.assign(document.createElement('canvas'), { width: w, height: h })
  canvas.getContext('2d').drawImage(image, 0, 0, w, h)
  const data = canvas.toDataURL('image/png').slice(22)
  canvas.width = canvas.height = 0
  return data
}
const sized = (source, w, h) => source.replace('<svg ', `<svg width="${w}" height="${h}" `).replace(' slice"', ' meet"')
const number = (node, key) => +node.getAttribute(key) / unit
const moon = svg.match(/<circle cx="(\d+)" cy="(\d+)" r="34"/)
const out = { title: SCENES[name].title, air, high: tall / unit, foot, moon: moon ? [moon[1] / unit, moon[2] / unit] : null, clouds: [], sun: null, lamps: [] }
const land = page.getElementById('land')
if (!land) return { ...out, sky: await picture(sized(whole, w, h), w, h) }

const top = [...root.children].at(-1), body = [...top.children].find(node => node.getAttribute('class') === 'p')
// What the day sky holds, read from the picture as it was written, since lit() has no part in it.
const day = new DOMParser().parseFromString(svg, 'image/svg+xml').documentElement.lastElementChild
for (const node of day.children) {
  if (node.getAttribute('class') !== 'd') continue
  if (node.tagName === 'ellipse') out.sun = [number(node, 'cx'), number(node, 'cy')]
  const rect = node.querySelector('rect[filter]')
  if (!rect) continue
  const values = page.getElementById(rect.getAttribute('filter').slice(5, -1)).querySelector('feColorMatrix').getAttribute('values').replace(/(\d)-/g, '$1 -').trim().split(/\s+/).map(Number)
  const y = number(rect, 'y')
  out.clouds.push({ from: y, to: y + number(rect, 'height'), strength: +node.getAttribute('opacity'), cut: -values.at(-1) / 3.4, color: [values[4], values[9], values[14]] })
}
for (const node of day.querySelectorAll('circle[fill="url(#lp)"]')) out.lamps.push([number(node, 'cx'), number(node, 'cy')])

for (const node of root.querySelectorAll('g.d')) if (node.querySelector('rect[filter]') || [...node.children].every(child => child.tagName === 'path')) node.remove()
const copy = () => { const twin = root.cloneNode(true), g = twin.lastElementChild; return { twin, g, p: [...g.children].find(node => node.getAttribute('class') === 'p') } }
const misty = node => node.getAttribute('filter') === 'url(#mw)'
const parts = [...land.children], first = parts.findIndex(misty)
let last = first
while (last >= 0 && last < parts.length && misty(parts[last])) last++

const layers = {}
{ // everything behind the land
  const { twin, g, p } = copy()
  while (p.nextSibling) p.nextSibling.remove()
  p.remove(); layers.sky = twin
}
const only = keep => {
  const { twin, g, p } = copy(), far = [...p.children].find(node => node.id === 'far'), near = [...p.children].find(node => node.id === 'land')
  for (const node of [...g.children]) if (node !== p) node.remove()
  for (const node of [...p.children]) if (node !== far && node !== near) node.remove()
  if (keep === 'mist') far.remove()
  ;[...near.children].forEach((node, i) => { if (keep === 'mist' ? i < first || i >= last : i >= first) node.remove() })
  return twin
}
if (first >= 0) { layers.back = only('back'); layers.mist = only('mist') }
{ // the rest, with the whole of the land kept aside for the water to turn over
  const { twin, g, p } = copy(), far = [...p.children].find(node => node.id === 'far'), near = [...p.children].find(node => node.id === 'land')
  for (const node of [...g.children]) { if (node === p) break; node.remove() }
  for (const node of g.querySelectorAll('.k')) node.remove()
  if (first >= 0) {
    const aside = document.createElementNS('http://www.w3.org/2000/svg', 'defs'), stay = near.cloneNode(true)
    stay.removeAttribute('id'); [...stay.children].forEach((node, i) => { if (i < last) node.remove() })
    p.insertBefore(stay, near); p.insertBefore(aside, stay); aside.append(far, near)
  }
  layers.front = twin
}
for (const [key, node] of Object.entries(layers)) {
  const k = key === 'mist' ? 2 : 1   // mist is soft, so half the size will do
  out[key] = await picture(sized(text(node), Math.round(w / k), Math.round(h / k)), Math.round(w / k), Math.round(h / k))
}
if (air.mist) out.guide = await picture(guide(svg), 1024, 512)
return out
