// Plays the paintings outside Claude: the same mist, water and seeds as quiet-west/hooks/air.ts, in WebGL.
// build.py puts this together with the pictures. Nothing is fetched and nothing is sent.
const VERTEX = 'attribute vec2 a;void main(){gl_Position=vec4(a,0.,1.);}'
const FRAGMENT = `precision highp float;
uniform sampler2D scene; uniform vec2 size, all, from; uniform float time, shown;
uniform float water, shore, bank, boat, mist, haze, drift;
void main() {
  // Where this pixel falls in the 1600 by 900 picture, which fills the window and is cropped evenly.
  // "all" is how large the whole picture is at this window's scale, and "from" where its corner lies.
  vec2 uv = (gl_FragCoord.xy - from) / all;
  float k = max(size.x / 1600., size.y / 900.);
  float x = (gl_FragCoord.x - size.x / 2.) / k + 800., y = 450. - (gl_FragCoord.y - size.y / 2.) / k;
  vec3 c = texture2D(scene, uv).rgb;
  if (water > 1. && y > water && y < shore) {
    float deep = (y - water) / 100.;
    float edge = smoothstep(0., 5., y - water) * smoothstep(0., 16., shore - y) * smoothstep(0., 40., x - bank) * max(smoothstep(24., 70., abs(x - boat)), 1. - min(boat, 1.)) * smoothstep(24., 60., abs(x - 1555.));
    float push = (sin(y * .55 - time * 1.1 + sin(x * .013) * 2.) + .6 * sin(y * .21 + x * .02 + time * .7)) * (.7 + deep) * 1.1 * edge;
    float glint = smoothstep(.93, 1., sin(y * .9 / (.6 + deep) + sin(x * .0071 + time * .19) * 1.9 + sin(x * .0263 - y * .05 - time * .23) * 1.2 + sin(x * .0617 + y * .11) * .7 + time * .35)) * .07 * edge;
    c = texture2D(scene, vec2(uv.x + push * k / all.x, uv.y)).rgb + glint;
  }
  // Mist takes its color from the painting's own, so it is right by day and by night.
  vec3 m = texture2D(scene, vec2(.5, (size.y / 2. - from.y + (450. - mist - 40.) * k) / all.y)).rgb;
  float up = (y - mist) / 62.;
  float roll = sin(x * .0062 - time * .055 + sin(y * .021 + time * .03) * 1.3) + .7 * sin(x * .0133 + y * .012 - time * .083) + .4 * sin(x * .029 - y * .03 - time * .12);
  c = mix(c, m * .94 + vec3(.05, .05, .06), clamp(exp(-up * up) * smoothstep(-.4, 1.9, roll) * .6 * haze, 0., .6));
  if (drift > .01) {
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
const VALUES = ['water', 'shore', 'bank', 'boat', 'mist', 'haze', 'drift']

// The pictures hold both day and night, and choose by the computer's setting. Here the player chooses.
function lit(svg, night) {
  return svg.replace(/@media \(prefers-color-scheme:(dark|light)\)\{((?:[^{}]*\{(?:[^{}]*|(?:[^{}]*\{[^{}]*\})*[^{}]*)\})*)\}/g, (_, mode, css) => (mode === 'dark') === night ? css : '')
}

/** Plays on one canvas. Returns show(name, night), still(yes) and stop(). */
function play(canvas, scenes, { fps = 30, sharp = 2 } = {}) {
  const FADE = 1.6, ROUND = 2000 * Math.PI   // every wave in the shader comes round in this many seconds, so the clock can start again
  const calm = matchMedia('(prefers-reduced-motion: reduce)')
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
    at = Object.fromEntries(['size', 'all', 'from', 'time', 'shown', ...VALUES].map(n => [n, gl.getUniformLocation(program, n)]))
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer())
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW)
    gl.enableVertexAttribArray(0)
    gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0)
    gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true)
  }

  function measure() { const { width, height } = canvas.getBoundingClientRect(), d = Math.min(devicePixelRatio || 1, sharp), w = Math.round(width * d), h = Math.round(height * d); return box = { w, h } }
  // How a picture lies in the window: its height for a width of 1600, whether it stands on the bottom edge, and its scale.
  function lie(name, { w, h }) { const [, a, b, foot] = scenes[name].svg.match(/viewBox="0 0 (\d+) (\d+)" preserveAspectRatio="xMidY(M..)/), high = 1600 * b / a; return { high, low: foot === 'Max', k: Math.max(w / 1600, h / high) } }
  const moving = () => gl && !held && !document.hidden && !calm.matches

  // The whole picture is kept, not only what the window shows, so a window can change shape without waiting for a new one.
  async function paint() {
    const mine = ++turn, { w, h } = measure()
    if (!on || !w || !h) return
    asked = box
    const { name, night } = on, { high, low, k } = lie(name, box), over = (full, part) => part + 2 * Math.ceil((full - part) / 2 - .01)   // even on both sides, so its pixels land on the window's
    const W = over(1600 * k, w), H = over(high * k, h)
    const most = gl ? gl.getParameter(gl.MAX_TEXTURE_SIZE) || 4096 : 1 / 0, less = Math.min(1, most / Math.max(W, H))
    const image = new Image()
    image.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(lit(scenes[name].svg, night).replace('<svg ', `<svg width="${Math.floor(W * less)}" height="${Math.floor(H * less)}" `).replace(' slice"', ' meet"'))
    await image.decode()
    if (mine !== turn) return
    if (!gl) { canvas.width = w; canvas.height = h; canvas.getContext('2d').drawImage(image, (w - W) / 2, low ? h - H : (h - H) / 2); return }
    if (gl.isContextLost()) return
    const next = { name, night, low, k, W, H, air: scenes[name].air, texture: gl.createTexture() }
    gl.bindTexture(gl.TEXTURE_2D, next.texture)
    for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v)
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, image)
    if (now?.name === name && now.night === night) gl.deleteTexture(now.texture)   // the same picture at a new size
    else { if (before) gl.deleteTexture(before.texture); before = now; fade = before && moving() ? 0 : 1 }
    now = next; draw()
  }
  function draw() {
    if (!now || gl.isContextLost()) return
    const { w, h } = box
    if (!w || !h) return
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h; gl.viewport(0, 0, w, h) }
    if (fade >= 1 && before) { gl.deleteTexture(before.texture); before = undefined }
    gl.uniform2f(at.size, w, h); gl.uniform1f(at.time, clock)
    for (const one of before ? [before, now] : [now]) {
      const top = one === now && before
      top ? gl.enable(gl.BLEND) : gl.disable(gl.BLEND)
      gl.bindTexture(gl.TEXTURE_2D, one.texture)
      const grown = lie(one.name, box).k / one.k, W = one.W * grown, H = one.H * grown
      gl.uniform2f(at.all, W, H); gl.uniform2f(at.from, (w - W) / 2, one.low ? 0 : (h - H) / 2); gl.uniform1f(at.shown, top ? fade * fade * (3 - 2 * fade) : 1)
      for (const n of VALUES) gl.uniform1f(at[n], one.air[n])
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
  function pace() { cancelAnimationFrame(frame); if (moving()) { last = performance.now(); frame = requestAnimationFrame(tick) } else if (fade < 1) { fade = 1; draw() } }
  function resized() {
    const { w, h } = measure()
    draw(); clearTimeout(later)
    // Finer or coarser pixels are only worth painting for once the window has come to rest.
    if (!on || !asked || lie(on.name, asked).k !== lie(on.name, box).k || (asked.w - w) % 2 || (asked.h - h) % 2 || !gl && (asked.w !== w || asked.h !== h)) later = setTimeout(paint, 200)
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
