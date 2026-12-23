// Plays the paintings outside Claude: the same mist, water and seeds as quiet-west/hooks/air.ts, in WebGL.
// build.py puts this together with the pictures. Nothing is fetched and nothing is sent.
const VERTEX = 'attribute vec2 a;void main(){gl_Position=vec4(a,0.,1.);}'
const FRAGMENT = `precision highp float;
uniform sampler2D scene; uniform vec2 size; uniform float time;
uniform float water, shore, bank, boat, mist, haze, drift;
void main() {
  // Where this pixel falls in the 1600 by 900 picture, which fills the window and is cropped evenly.
  vec2 uv = gl_FragCoord.xy / size;
  float k = max(size.x / 1600., size.y / 900.);
  float x = (gl_FragCoord.x - size.x / 2.) / k + 800., y = 450. - (gl_FragCoord.y - size.y / 2.) / k;
  vec3 c = texture2D(scene, uv).rgb;
  if (water > 1. && y > water && y < shore) {
    float deep = (y - water) / 100.;
    float edge = smoothstep(0., 5., y - water) * smoothstep(0., 16., shore - y) * smoothstep(0., 40., x - bank) * max(smoothstep(24., 70., abs(x - boat)), 1. - min(boat, 1.)) * smoothstep(24., 60., abs(x - 1555.));
    float push = (sin(y * .55 - time * 1.1 + sin(x * .013) * 2.) + .6 * sin(y * .21 + x * .02 + time * .7)) * (.7 + deep) * 1.1 * edge;
    float glint = smoothstep(.93, 1., sin(y * .9 / (.6 + deep) + sin(x * .0071 + time * .19) * 1.9 + sin(x * .0263 - y * .05 - time * .23) * 1.2 + sin(x * .0617 + y * .11) * .7 + time * .35)) * .07 * edge;
    c = texture2D(scene, vec2(uv.x + push * k / size.x, uv.y)).rgb + glint;
  }
  // Mist takes its color from the painting's own, so it is right by day and by night.
  vec3 m = texture2D(scene, vec2(.5, .5 + (450. - mist - 40.) * k / size.y)).rgb;
  float up = (y - mist) / 62.;
  float roll = sin(x * .0062 - time * .055 + sin(y * .021 + time * .03) * 1.3) + .7 * sin(x * .0133 + y * .012 - time * .083) + .4 * sin(x * .029 - y * .03 - time * .12);
  c = mix(c, m * .94 + vec3(.05, .05, .06), clamp(exp(-up * up) * smoothstep(-.4, 1.9, roll) * .6 * haze, 0., .6));
  if (drift > .01) {
    float s = 0.;
    for (int n = 0; n < 9; n++) {
      float i = float(n), h = fract(sin(i * 12.9898 + 4.1) * 437.585);
      vec2 e = vec2(x - fract(h * 7.3 + time * (.006 + h * .006)) * 1700. + 50., y - 330. - fract(h * 31.7) * 400. - sin(time * .31 + i * 2.1) * 26. - cos(time * .17 + i) * 14.);
      s = max(s, exp(-dot(e, e) / (2.2 + h * 3.)));
    }
    c = mix(c, m * .5 + vec3(.5, .48, .44), s * .75 * drift);
  }
  gl_FragColor = vec4(c, 1.);
}`
const VALUES = ['water', 'shore', 'bank', 'boat', 'mist', 'haze', 'drift']

// The pictures hold both day and night, and choose by the computer's setting. Here the player chooses.
function lit(svg, night) {
  return svg.replace(/@media \(prefers-color-scheme:(dark|light)\)\{((?:[^{}]*\{(?:[^{}]*|(?:[^{}]*\{[^{}]*\})*[^{}]*)\})*)\}/g, (_, mode, css) => (mode === 'dark') === night ? css : '')
}

/** Plays on one canvas. Returns show(name, night), still(yes) and stop(). */
function play(canvas, scenes, { fps = 30, sharp = 2 } = {}) {
  const calm = matchMedia('(prefers-reduced-motion: reduce)')
  let gl, at, on, held = false, frame = 0, last = 0, clock = 0, turn = 0, ready = false, later

  function setUp() {
    gl = canvas.getContext('webgl', { alpha: false, antialias: false, powerPreference: 'low-power' })
    if (!gl) return
    const program = gl.createProgram()
    for (const [kind, text] of [[gl.VERTEX_SHADER, VERTEX], [gl.FRAGMENT_SHADER, FRAGMENT]]) {
      const part = gl.createShader(kind)
      gl.shaderSource(part, text); gl.compileShader(part); gl.attachShader(program, part)
    }
    gl.bindAttribLocation(program, 0, 'a'); gl.linkProgram(program); gl.useProgram(program)
    at = Object.fromEntries(['size', 'time', ...VALUES].map(n => [n, gl.getUniformLocation(program, n)]))
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer())
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW)
    gl.enableVertexAttribArray(0)
    gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0)
    gl.bindTexture(gl.TEXTURE_2D, gl.createTexture())
    for (const [k, v] of [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, k, v)
    gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true)
  }

  async function paint() {
    const mine = ++turn, box = canvas.getBoundingClientRect(), d = Math.min(devicePixelRatio || 1, sharp)
    const w = Math.round(box.width * d), h = Math.round(box.height * d)
    if (!on || !w || !h) return
    const image = new Image()
    image.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(lit(scenes[on.name].svg, on.night).replace('<svg ', `<svg width="${w}" height="${h}" `))
    await image.decode()
    if (mine !== turn) return
    canvas.width = w; canvas.height = h
    if (!gl) { canvas.getContext('2d').drawImage(image, 0, 0, w, h); return }
    gl.viewport(0, 0, w, h)
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB, gl.RGB, gl.UNSIGNED_BYTE, image)
    gl.uniform2f(at.size, w, h)
    for (const n of VALUES) gl.uniform1f(at[n], scenes[on.name].air[n])
    ready = true; draw()
  }
  function draw() { gl.uniform1f(at.time, clock); gl.drawArrays(gl.TRIANGLES, 0, 3) }
  function tick(now) {
    frame = requestAnimationFrame(tick)
    if (now - last < 1000 / fps - 2) return
    clock += Math.min((now - last) / 1000, .1); last = now
    if (ready) draw()
  }
  // Only runs while there is someone to see it.
  function pace() { cancelAnimationFrame(frame); if (gl && !held && !document.hidden && !calm.matches) { last = performance.now(); frame = requestAnimationFrame(tick) } }

  setUp(); pace()
  const lost = e => { e.preventDefault(); ready = false }, back = () => { setUp(); paint() }
  const sized = new ResizeObserver(() => { clearTimeout(later); later = setTimeout(paint, 200) })
  canvas.addEventListener('webglcontextlost', lost); canvas.addEventListener('webglcontextrestored', back)
  document.addEventListener('visibilitychange', pace); calm.addEventListener('change', pace); sized.observe(canvas)
  return {
    show(name, night) { if (on?.name === name && on.night === night) return; on = { name, night }; return paint() },
    still(yes) { held = yes; pace() },
    stop() { turn++; cancelAnimationFrame(frame); clearTimeout(later); sized.disconnect(); document.removeEventListener('visibilitychange', pace); calm.removeEventListener('change', pace); gl?.getExtension('WEBGL_lose_context')?.loseContext() },
  }
}
