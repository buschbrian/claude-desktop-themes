// Just enough of 'claude-code/shader' to run hooks/air.ts on the CPU, one pixel at a time.
export let time = 0, size = { x: 0, y: 0 }, pointers = []
let V = {}, S = null
export const run = (t, w, h, vals, sample, ptr, pic, put) => {
  time = t; size = { x: w, y: h }; pointers = ptr; Object.assign(V, vals); S = sample
  return pic
}
export const { abs, cos, exp, floor, max, min, sin, sqrt } = Math
export const clamp = (x, a, b) => Math.min(Math.max(x, a), b)
export const fract = x => x - Math.floor(x)
export const smoothstep = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t) }
export const vec2 = (x, y) => ({ x, y })
export const vec4 = (r, g, b, a) => ({ r, g, b, a })
export const values = () => V
export const picture = f => f
export const scene = { sample: uv => S(uv.x, uv.y) }
export const shader = o => o.passes[0]
