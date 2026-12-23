// Plays the paintings outside Claude, in WebGL: the mist, water and seeds of quiet-west/hooks/air.ts, and more besides.
// Wind passes through the leaves and grass, swells cross the water, and by day the clouds drift.
// build.py puts this together with the pictures. Nothing is fetched and nothing is sent.
const VERTEX = 'attribute vec2 a;void main(){gl_Position=vec4(a,0.,1.);}'
const FRAGMENT = `precision highp float;
uniform sampler2D scene, guide; uniform vec2 all, from; uniform float time, shown, night;
uniform float water, mist, haze, drift, plays; uniform vec2 moon;
const vec2 UNIT = vec2(1. / 1600., -1. / 900.);   // one step in the picture, as the texture measures it
void main() {
  // Where this pixel falls in the 1600 by 900 picture, which fills the window and is cropped.
  // "all" is how large the whole picture is at this window's scale, and "from" where its corner lies.
  vec2 uv = (gl_FragCoord.xy - from) / all;
  float x = uv.x * 1600., y = 900. - uv.y * 900.;
  // The guide says what is here: leaves in red, things that bend from the root in green, water in blue, a boat in both, and sky where it is clear.
  // Softened, it lets leaves come to rest before a bare limb, and water before a bank or a stone.
  vec4 here = texture2D(guide, uv, log2(all.x / 1024.)), soft = texture2D(guide, uv, log2(all.x / 1024.) + 3.);
  float leaf = soft.r, boat = min(here.g, here.b), bend = here.g - boat, wet = smoothstep(.75, 1., soft.b) * (1. - boat) * (1. - smoothstep(0., .5, soft.g));
  vec2 move = vec2(0.);
  float wind = 0.;
  if (leaf + here.g > .01) {
    // Breaths of wind, crossing from the left with calm between them.
    wind = .25 + .75 * smoothstep(-.3, 1.5, sin(x * .0041 - time * .31) + .7 * sin(x * .0023 - time * .173 + 2.) + .3 * sin(x * .011 - time * .47));
    move = leaf * wind * vec2(1.5 * sin(time * .67 + x * .012) + .9 * sin(time * 1.13 + y * .019 + x * .007) + .75 * sin(time * 2.1 + x * .19 + y * .13), .5 * sin(time * .83 + x * .017) + .7 * sin(time * 1.7 + x * .16 - y * .21));
    move.x += bend * bend * wind * (1.9 * sin(time * .71 + x * .021) + 1.1 * sin(time * 1.37 + x * .067));
    move += boat * vec2(.5 * sin(time * .37), 1.3 * sin(time * .59) + .5 * sin(time * .97));
  }
  float swell = 0.;
  if (wet > 0.) {
    float deep = (y - water) / 100., edge = wet * smoothstep(0., 6., y - water);
    swell = (sin(y * .16 - time * .53 + sin(x * .0061 + time * .07) * 2.2) + .6 * sin(y * .071 + x * .013 + time * .31)) * edge;
    move += vec2((sin(y * .55 - time * 1.1 + sin(x * .013) * 2.) + .6 * sin(y * .21 + x * .02 + time * .7)) * (1. + 1.3 * deep) * edge + swell * (.8 + deep), swell * (.6 + .9 * deep));
  }
  vec3 c = texture2D(scene, uv + move * UNIT).rgb;
  if (leaf > .01) c *= 1. + leaf * wind * .07 * sin(time * 1.3 + x * .083 + y * .061);
  if (wet > 0.) {
    float deep = (y - water) / 100., light = dot(c, vec3(.3, .6, .1));
    c *= 1. + .03 * swell;
    c += wet * .08 * smoothstep(.93, 1., sin(y * .9 / (.6 + deep) + sin(x * .0071 + time * .19) * 1.9 + sin(x * .0263 - y * .05 - time * .23) * 1.2 + sin(x * .0617 + y * .11) * .7 + time * .35));
    c *= 1. + night * wet * smoothstep(.4, .6, light) * (.3 * sin(y * 1.9 + x * .031 - time * 1.21) - .08);   // the moon's path breaks and joins
  }
  float sky = 1. - here.a;
  if (night < .5 && sky > .7 && y < 520.) {
    // Clouds drift by being drawn twice, each running on for a while and fading as the other takes over.
    vec2 on = fract(time * 100. / 6283.1853 + vec2(0., .5)), far = (on - .5) * 70., w = 1. - abs(on * 2. - 1.);
    vec2 a = uv - vec2(far.x, 0.) * UNIT, b = uv - vec2(far.y, 0.) * UNIT;
    w *= 1. - smoothstep(0., .06, vec2(texture2D(guide, a, -9.).a, texture2D(guide, b, -9.).a));
    c = mix(c, (texture2D(scene, a).rgb * w.x + texture2D(scene, b).rgb * w.y + c * .02) / (w.x + w.y + .02), smoothstep(.7, 1., sky) * (1. - smoothstep(430., 520., y)));
  } else if (night > .5 && haze > 0. && (sky > .9 || c.g > .5 && c.r > c.b + .2) && c.g > .35 && distance(vec2(x, y), moon) > 20.) {
    // Stars and lamps waver a little, each in its own time. They are small, so it is dark on both sides. The moon keeps still.
    float own = fract(sin(dot(floor(vec2(x, y) / 9.), vec2(12.9898, 78.233))) * 437.585);
    float around = max(texture2D(scene, uv + vec2(2.5, -5.5) * UNIT).g, texture2D(scene, uv - vec2(2.5, -5.5) * UNIT).g);
    c *= 1. - .45 * smoothstep(.12, .3, c.g - around) * (.5 + .5 * sin(time * floor(500. + own * 900.) / 1000. + own * 60.));
  }
  if (plays * night > .5 && sky > .5 && y < 520. && distance(vec2(x, y), moon) > 18.) {
    // A star falls about once a minute, each on its own path, and is gone in a second. A picture that holds still has none.
    float t = time * 120. / 6283.1853 + .5, gone = fract(t) * 52., own = fract(sin(floor(t) * 12.9898 + 4.1) * 437.585);
    if (gone < 1.) {
      vec2 way = normalize(vec2(own < .5 ? -1. : 1., .3 + .3 * fract(own * 7.3))), e = vec2(x, y) - vec2(300. + 1000. * fract(own * 31.7), 50. + 150. * fract(own * 17.9)) - way * gone * 260.;
      float back = -dot(e, way), off = dot(e, vec2(-way.y, way.x));
      c += vec3(.8, .87, 1.) * sky * sin(gone * 3.1416) * step(0., back) * exp(-back / 38. - off * off / 1.1);
    }
  }
  // Mist takes its color from the painting's own, so it is right by day and by night.
  vec3 m = texture2D(scene, vec2(.5, .956 - mist / 900.)).rgb;
  float up = (y - mist) / 62.;
  if (abs(up) < 2.3) {
    float roll = sin(x * .0062 - time * .083 + sin(y * .021 + time * .045) * 1.3) + .7 * sin(x * .0133 + y * .012 - time * .125) + .4 * sin(x * .029 - y * .03 - time * .18);
    c = mix(c, m * .94 + vec3(.05, .05, .06), clamp(exp(-up * up) * smoothstep(-.4, 1.9, roll) * .6 * haze, 0., .6));
  }
  if (drift > .01 && y > 280. && y < 780.) {
    float s = 0.;
    for (int n = 0; n < 9; n++) {
      float i = float(n), h = fract(sin(i * 12.9898 + 4.1) * 437.585);
      vec2 e = vec2(x - fract(h * 7.3 + time * floor(38. + h * 38.) / 6283.1853) * 1700. + 50., y - 330. - fract(h * 31.7) * 400. - sin(time * .31 + i * 2.1) * 26. - cos(time * .17 + i) * 14.);
      s = max(s, exp(-dot(e, e) / (2.2 + h * 3.)));
    }
    c = mix(c, m * .5 + vec3(.5, .48, .44), s * .75 * drift);
  }
  gl_FragColor = vec4(c, shown);
}`
const VALUES = ['water', 'mist', 'haze', 'drift']

// The pictures hold both day and night, and choose by the computer's setting. Here the player chooses.
function lit(svg, night) {
  return svg.replace(/@media \(prefers-color-scheme:(dark|light)\)\{((?:[^{}]*\{(?:[^{}]*|(?:[^{}]*\{[^{}]*\})*[^{}]*)\})*)\}/g, (_, mode, css) => (mode === 'dark') === night ? css : '')
}

// The guide is the same drawing in flat colors, small, and stretched to a size that can be softened. art/brush.py names the parts,
// and the heron's legs are widened so the water leaves them alone.
const GUIDE = `svg>g>*,g[clip-path]>g,[fill^=url]{display:none}svg>g>.p,svg>g>.s{display:inline}g{filter:none}path,rect,circle,ellipse{fill:#000}[fill=none]{fill:none}[stroke]{stroke:#000}.p .d path{stroke-width:18}.q{display:none}[stroke="#5a6470"]{stroke-width:10}
rect.o{display:inline;fill:#00f}.o[stroke]{stroke:#00f}.b path{fill:#0ff;opacity:1}.b [stroke]{stroke:#0ff}.h{stroke:url(#root);stroke-width:12}.f path{fill:url(#root)}.f [stroke]{stroke:none}`
  + [1, 2, 3, 4, 5, 6, 7, 8, 9].map(n => `.l${n} path{fill:rgb(${n * 28},0,0);stroke:rgb(${n * 28},0,0);opacity:1}`).join('')
const ROOT = '<linearGradient id="root" x2="0" y2="1"><stop stop-color="#0f0"/><stop offset="1"/></linearGradient>'
const guide = svg => svg.replace(/<style>.*?<\/style><defs>/, `<style>${GUIDE}</style><defs>${ROOT}`).replace(/preserveAspectRatio="[^"]*"/, 'preserveAspectRatio="none"').replace('<svg ', '<svg width="1024" height="512" ')

/** Plays on one canvas. Returns show(name, night), still(yes) and stop(). */
function play(canvas, scenes, { fps = 30, sharp = 2 } = {}) {
  const FADE = 1.6, ROUND = 2000 * Math.PI   // every wave in the shader comes round in this many seconds, so the clock can start again
  const calm = matchMedia('(prefers-reduced-motion: reduce)'), plans = {}
  let gl, at, on, held = false, frame = 0, last = 0, clock = 0, turn = 0, later, density, box, asked
  let now, before, fade = 1   // the picture that hangs, the one it is replacing, and how far along that is

  function setUp() {
    gl = canvas.getContext('webgl', { alpha: false, antialias: false, powerPreference: 'low-power' })
    now = before = undefined
    if (!gl) return
    const program = gl.createProgram()
    for (const [kind, text] of [[gl.VERTEX_SHADER, VERTEX], [gl.FRAGMENT_SHADER, FRAGMENT]]) {
      const part = gl.createShader(kind)
      gl.shaderSource(part, text); gl.compileShader(part); gl.attachShader(program, part)
    }
    gl.bindAttribLocation(program, 0, 'a'); gl.linkProgram(program); gl.useProgram(program)
    at = Object.fromEntries(['all', 'from', 'time', 'shown', 'night', 'guide', 'moon', 'plays', ...VALUES].map(n => [n, gl.getUniformLocation(program, n)]))
    gl.uniform1i(at.guide, 1)
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer())
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW)
    gl.enableVertexAttribArray(0)
    gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0)
    gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true)
  }

  function measure() { const { width, height } = canvas.getBoundingClientRect(), d = Math.min(devicePixelRatio || 1, sharp), w = Math.round(width * d), h = Math.round(height * d); return box = { w, h } }
  // How a picture lies in the window: its scale, its size, and how much of it is off the left and the top.
  // The more is cropped, the nearer the place that matters in it comes to the middle.
  function lie(name, { w, h }) {
    const { svg, air } = scenes[name], [, a, b, foot] = svg.match(/viewBox="0 0 (\d+) (\d+)" preserveAspectRatio="xMidY(M..)/), high = 1600 * b / a, k = Math.max(w / 1600, h / high)
    const W = Math.max(w, Math.ceil(1600 * k - .01)), H = Math.max(h, Math.ceil(high * k - .01))
    const lean = (full, part, at) => { const lost = full - part, to = Math.min(Math.max(full * at - part / 2, 0), lost); return Math.round(lost / 2 + (to - lost / 2) * Math.min(1, 2 * lost / full) ** 2) }
    return { k, W, H, left: lean(W, w, (air.across || 800) / 1600), top: foot === 'Max' ? H - h : lean(H, h, (air.down || 450) / 900) }
  }
  const moving = () => gl && !held && !document.hidden && !calm.matches

  // The whole picture is kept, not only what the window shows, so a window can change shape without waiting for a new one.
  async function paint() {
    const mine = ++turn, { w, h } = measure()
    if (!on || !w || !h) return
    asked = box
    const { name, night } = on, { W, H, left, top } = lie(name, box)
    const most = gl ? gl.getParameter(gl.MAX_TEXTURE_SIZE) || 4096 : 1 / 0, less = Math.min(1, most / Math.max(W, H))
    const image = drawing(lit(scenes[name].svg, night).replace('<svg ', `<svg width="${Math.floor(W * less)}" height="${Math.floor(H * less)}" `).replace(' slice"', ' meet"')), plan = gl && !plans[name] && scenes[name].air.mist ? drawing(guide(scenes[name].svg)) : undefined
    await image.decode()
    await plan?.decode().then(() => plans[name] = plan, () => {})   // without a guide only the mist and seeds move
    if (mine !== turn) return
    if (!gl) { canvas.width = w; canvas.height = h; canvas.getContext('2d').drawImage(image, -left, -top); return }
    if (gl.isContextLost()) return
    const moon = scenes[name].svg.match(/<circle cx="(\d+)" cy="(\d+)" r="34"/)   // drawn at twice the size
    const next = { name, night, air: scenes[name].air, moon, texture: sheet() }, same = now?.name === name && now.night === night
    next.plan = same ? now.plan : plot(plans[name])
    gl.bindTexture(gl.TEXTURE_2D, next.texture)
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, image)
    if (same) gl.deleteTexture(now.texture)   // the same picture at a new size
    else {
      if (fade < 1 && before && moving()) {   // changed again halfway through a fade: carry on from what is on the screen
        draw()
        const seen = { air: {}, texture: sheet(), plan: plot() }
        gl.bindTexture(gl.TEXTURE_2D, seen.texture)
        gl.copyTexImage2D(gl.TEXTURE_2D, 0, gl.RGB, 0, 0, canvas.width, canvas.height, 0)
        drop(now); now = seen
      }
      if (before) drop(before)
      before = now; fade = before && moving() ? 0 : 1
    }
    now = next; draw()
  }
  const drawing = svg => { const image = new Image(); image.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg); return image }
  const drop = one => { gl.deleteTexture(one.texture); gl.deleteTexture(one.plan) }
  function plot(plan) {
    const texture = sheet()
    gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true)
    if (plan) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, plan)
    else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([0, 0, 0, 255]))
    gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, false)
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); gl.generateMipmap(gl.TEXTURE_2D)
    return texture
  }
  function sheet() {
    const texture = gl.createTexture()
    gl.bindTexture(gl.TEXTURE_2D, texture)
    for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v)
    return texture
  }
  function draw() {
    if (!now || gl.isContextLost()) return
    const { w, h } = box
    if (!w || !h) return
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; gl.viewport(0, 0, w, h) }
    if (fade >= 1 && before) { drop(before); before = undefined }
    gl.uniform1f(at.time, clock); gl.uniform1f(at.plays, moving() ? 1 : 0)
    for (const one of before ? [before, now] : [now]) {
      const top = one === now && before
      top ? gl.enable(gl.BLEND) : gl.disable(gl.BLEND)
      gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, one.plan); gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, one.texture)
      gl.uniform1f(at.night, one.night ? 1 : 0)
      const { W, H, left, top: up } = one.name ? lie(one.name, box) : { W: w, H: h, left: 0, top: 0 }
      gl.uniform2f(at.all, W, H); gl.uniform2f(at.from, -left, h - H + up); gl.uniform1f(at.shown, top ? fade * fade * (3 - 2 * fade) : 1)
      for (const n of VALUES) gl.uniform1f(at[n], one.air[n] ?? 0)
      gl.uniform2f(at.moon, one.moon ? one.moon[1] / 2 : -99, one.moon ? one.moon[2] / 2 : -99)
      gl.drawArrays(gl.TRIANGLES, 0, 3)
    }
  }
  function tick(time) {
    frame = requestAnimationFrame(tick)
    if (time - last < 1000 / fps - 2) return
    const step = Math.min((time - last) / 1000, .1); last = time
    clock = (clock + step) % ROUND; fade = Math.min(1, fade + step / FADE); draw()
  }
  // Only runs while there is someone to see it. A fade that is cut short ends at once.
  function pace() { cancelAnimationFrame(frame); if (moving()) { last = performance.now(); frame = requestAnimationFrame(tick) } else { fade = 1; draw() } }
  function resized() {
    const { w, h } = measure()
    draw(); clearTimeout(later)
    // Finer or coarser pixels are only worth painting for once the window has come to rest.
    if (!on || !asked || lie(on.name, asked).k !== lie(on.name, box).k || !gl && (asked.w !== w || asked.h !== h)) later = setTimeout(paint, 200)
  }
  // A window carried to another screen can keep its size and still need more or fewer pixels.
  function screen() { density?.removeEventListener('change', screen); density = matchMedia(`(resolution: ${devicePixelRatio}dppx)`); density.addEventListener('change', screen); if (on) resized() }

  canvas.style.objectFit = 'cover'   // without WebGL a window being resized crops the picture, and never stretches it
  setUp(); pace(); screen()
  const lost = e => { e.preventDefault(); now = before = undefined }, back = () => { setUp(); paint() }
  const sized = new ResizeObserver(resized)
  canvas.addEventListener('webglcontextlost', lost); canvas.addEventListener('webglcontextrestored', back)
  document.addEventListener('visibilitychange', pace); calm.addEventListener('change', pace); sized.observe(canvas)
  return {
    show(name, night) { if (on?.name === name && on.night === night) return; on = { name, night }; return paint() },
    still(yes) { held = yes; pace() },
    stop() {
      turn++; cancelAnimationFrame(frame); clearTimeout(later); sized.disconnect(); density.removeEventListener('change', screen)
      document.removeEventListener('visibilitychange', pace); calm.removeEventListener('change', pace)
      canvas.removeEventListener('webglcontextlost', lost); canvas.removeEventListener('webglcontextrestored', back)
      gl?.getExtension('WEBGL_lose_context')?.loseContext()
    },
  }
}
