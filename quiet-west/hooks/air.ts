// The only thing that moves: mist, water, seeds on the wind and the leaves of the near tree, over a still painting.
// All plain numbers, so art/play.html can run the same file without a GPU.
import { abs, clamp, cos, exp, floor, fract, max, picture, pointers, scene, shader, sin, size, smoothstep, sqrt, time, values, vec2, vec4 } from 'claude-code/shader'

const v = values({ water: [0, 900], leaves: [0, 900], bank: [0, 1600], boat: [0, 1600], aside: [-350, 350], mist: [0, 900], haze: [0, 1], drift: [0, 1] })

const breeze = picture(p => {
  // Where this pixel falls in the 1600 by 900 picture, which fills the window and is cropped evenly,
  // but moved over in a tall window and up in a very wide one. register.tsx moves the drawing the same way.
  const k = max(size.x / 1600, size.y / 900)
  const x = (p.point.x - size.x / 2) / k + 800 + (size.x > size.y ? 0 : v.aside)
  const up = size.x < size.y * 2.5 ? 0 : 110
  const y = 450 + up - (p.point.y - size.y / 2) / k
  let r = 0
  let g = 0
  let b = 0
  let a = 0

  // The pointer parts the mist, and a press sends one ring across.
  let near = 0
  let ring = 0
  for (const q of pointers) {
    const dx = p.point.x - q.at.x
    const dy = p.point.y - q.at.y
    const d = sqrt(dx * dx + dy * dy)
    const here = 1 - smoothstep(0, 0.8, q.gone)
    near = max(near, exp((-d * d) / 9800) * here * smoothstep(0, 0.5, q.age))
    if (q.down > 0.5) {
      const w = (d - q.age * 150) / 7
      ring = max(ring, exp(-w * w) * clamp(1 - q.age * 1.15, 0, 1))
    }
  }

  // Still water, breathing, except where it would bend the boat or the seal.
  if (v.water > 1 && y > v.water && y < v.water + 104) {
    const deep = (y - v.water) / 100
    const edge = smoothstep(0, 5, y - v.water) * smoothstep(0, 16, v.water + 104 - y) * smoothstep(0, 40, x - v.bank) * max(smoothstep(24, 70, abs(x - v.boat)), 1 - v.boat) * smoothstep(24, 60, abs(x - 1555))
    const push = (sin(y * 0.55 - time * 1.1 + sin(x * 0.013) * 2) + 0.6 * sin(y * 0.21 + x * 0.02 + time * 0.7)) * (0.7 + deep) * 1.1 * edge
    const swell = sin(y * 0.16 - time * 0.53 + sin(x * 0.0061 + time * 0.07) * 2.2) * (0.6 + deep) * edge
    const c = scene.sample(vec2(p.uv.x + ((push + swell) * k) / size.x, p.uv.y - (swell * k) / size.y))
    const glint = smoothstep(0.93, 1, sin(y * 0.9 / (0.6 + deep) + sin(x * 0.0071 + time * 0.19) * 1.9 + sin(x * 0.0263 - y * 0.05 - time * 0.23) * 1.2 + sin(x * 0.0617 + y * 0.11) * 0.7 + time * 0.35)) * 0.07 * edge
    r = c.r + glint
    g = c.g + glint
    b = c.b + glint
    a = 1
  }

  // The near tree stands at the left. Wind stirs the middle of its leaves most, so that nothing tears at the edge.
  const wide = (x - 125) / 185
  const tall = (y - v.leaves) / 150
  const leaf = max(1 - wide * wide - tall * tall, 0)
  if (v.leaves > 1 && leaf > 0) {
    const wind = leaf * (0.6 + 0.4 * sin(x * 0.0041 - time * 0.31))
    const sway = (1.7 * sin(time * 0.67 + x * 0.012) + 0.9 * sin(time * 2.1 + x * 0.19 + y * 0.13)) * wind
    const c = scene.sample(vec2(p.uv.x + (sway * k) / size.x, p.uv.y + (0.8 * sin(time * 1.7 + x * 0.16 - y * 0.21) * wind * k) / size.y))
    r = c.r
    g = c.g
    b = c.b
    a = 1
  }

  // Mist takes its color from the painting's own, so it is right by day and by night.
  const m = scene.sample(vec2(0.5, 0.5 + ((410 + up - v.mist) * k) / size.y))
  const high = (y - v.mist) / 62
  const roll = sin(x * 0.0062 - time * 0.083 + sin(y * 0.021 + time * 0.045) * 1.3) + 0.7 * sin(x * 0.0133 + y * 0.012 - time * 0.125) + 0.4 * sin(x * 0.029 - y * 0.03 - time * 0.18)
  const fog = clamp(exp(-high * high) * smoothstep(-0.4, 1.9, roll) * 0.6 * v.haze * (1 - 0.75 * near), 0, 0.6)
  r = r * (1 - fog) + (m.r * 0.94 + 0.05) * fog
  g = g * (1 - fog) + (m.g * 0.94 + 0.05) * fog
  b = b * (1 - fog) + (m.b * 0.94 + 0.06) * fog
  a = a * (1 - fog) + fog

  // Cottonwood seeds, a few at a time.
  if (v.drift > 0.01) {
    let s = 0
    for (let i = 0; i < 9; i++) {
      const h = fract(sin(i * 12.9898 + 4.1) * 437.585)
      const sx = fract(h * 7.3 + (time * floor(38 + h * 38)) / 6283.1853) * 1700 - 50
      const sy = 330 + fract(h * 31.7) * 400 + sin(time * 0.31 + i * 2.1) * 26 + cos(time * 0.17 + i) * 14
      const ex = x - sx
      const ey = y - sy
      s = max(s, exp(-(ex * ex + ey * ey) / (2.2 + h * 3)))
    }
    const f = s * 0.75 * v.drift
    r = r * (1 - f) + (m.r * 0.5 + 0.5) * f
    g = g * (1 - f) + (m.g * 0.5 + 0.48) * f
    b = b * (1 - f) + (m.b * 0.5 + 0.44) * f
    a = a * (1 - f) + f
  }

  const o = ring * 0.42
  return vec4(r * (1 - o) + o, g * (1 - o) + o, b * (1 - o) + o, a * (1 - o) + o)
})

export default shader({ fps: 30, passes: [breeze] })
