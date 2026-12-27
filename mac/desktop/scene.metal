// The moving parts of the desktop, drawn on the graphics chip. Swift passes this file to Metal when the app starts.
#include <metal_stdlib>
using namespace metal;

// Four numbers at a time, so Swift and Metal agree on where each one lies. Stage.swift has the same list.
struct Look {
    float4 frame;    // the whole picture's size on this screen, and how much is off its left and top
    float4 clock;    // seconds, how far it has faded in, night, seconds since the last frame
    float4 land;     // where water starts, the middle of the mist, how strong it is, how high the picture is
    float4 lights;   // the moon, and the low sun
    float4 cloud;    // from, to, strength, cut
    float4 tint;     // color of the clouds, and snow blown off the ridge
    float4 sky;      // aurora, far lightning, sun rays, falling stars
    float4 wind;     // gust, 1 for a picture in one piece, 1 while leaving, day cloud shadows
    float4 bits;     // two kinds of thing in the air, how many of the first there are, and a number for this visit's own clouds
    float4 flock;    // birds, their size, how high they fly, 1 for circling
    float4 rings[8]; // where something touched the water, how long ago, how hard
};

constant float2 UNIT = float2(1. / 1600., 1. / 900.);
constexpr sampler smooth_(filter::linear, address::clamp_to_edge);
constexpr sampler soft_(filter::linear, mip_filter::linear, address::clamp_to_edge);
constexpr sampler tile_(filter::linear, mip_filter::linear, address::repeat);

static float hash1(float n) { return fract(sin(n * 12.9898 + 4.1) * 43758.5453); }
static float hash2(float2 p) { return fract(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453); }

// MARK: Noise, made once at the start

static float2 lean(int2 p, int period, float seed) {
    p = ((p % period) + period) % period;
    float a = hash2(float2(p) + seed * 17.3) * 6.2831853;
    return float2(cos(a), sin(a));
}
static float perlin(float2 p, int period, float seed) {
    int2 i = int2(floor(p)); float2 f = fract(p), u = f * f * f * (f * (f * 6. - 15.) + 10.);
    float a = dot(lean(i, period, seed), f), b = dot(lean(i + int2(1, 0), period, seed), f - float2(1, 0));
    float c = dot(lean(i + int2(0, 1), period, seed), f - float2(0, 1)), d = dot(lean(i + 1, period, seed), f - 1.);
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
kernel void noise(texture2d<float, access::write> out [[texture(0)]], uint2 at [[thread_position_in_grid]]) {
    float2 p = (float2(at) + .5) / out.get_width(); float4 v = 0.;
    for (int k = 0; k < 4; k++) {
        float sum = 0., size = 1.; int period = 8;
        for (int o = 0; o < 6; o++) { sum += perlin(p * period, period, float(k * 7 + o)) * size; size *= .5; period *= 2; }
        v[k] = .5 + .62 * sum;
    }
    out.write(v, at);
}

// MARK: The painting

struct Flat { float4 position [[position]]; };
vertex Flat cover(uint n [[vertex_id]]) { return { float4(n == 1 ? 3. : -1., n == 2 ? 3. : -1., 0., 1.) }; }

// Breaths of wind, crossing from the left with calm between them.
static float breath(float x, float t, float gust) {
    return gust * (.25 + .75 * smoothstep(-.3, 1.5, sin(x * .0041 - t * .42) + .7 * sin(x * .0023 - t * .231 + 2.) + .3 * sin(x * .011 - t * .63)));
}

static float3 rings(float2 p, constant Look& u, float deep) {
    float3 sum = 0.;   // how far to look aside, and how bright
    for (int i = 0; i < 8; i++) {
        float4 r = u.rings[i];
        if (r.w <= 0.) continue;
        float near = .35 + .9 * saturate((r.y - u.land.x) / 170.);
        float2 d = (p - r.xy) * float2(1., 3.4) / near; float l = length(d) + .001;
        float off = l - r.z * 17., w = sin(off * .62) * exp(-off * off / 130.) * r.w * exp(-r.z * .55) * smoothstep(0., .25, r.z);
        sum += float3(d / l * float2(1., .5) * w * 3.2, w);
    }
    return sum;
}

fragment float4 paint(Flat in [[stage_in]], constant Look& u [[buffer(0)]],
                      texture2d<float> skyT [[texture(0)]], texture2d<float> backT [[texture(1)]], texture2d<float> mistT [[texture(2)]],
                      texture2d<float> frontT [[texture(3)]], texture2d<float> guideT [[texture(4)]], texture2d<float> noiseT [[texture(5)]]) {
    float2 uv = (in.position.xy + u.frame.zw) / u.frame.xy;
    float t = u.clock.x, night = u.clock.z, high = u.land.w, water = u.land.x, haze = u.land.z, gust = u.wind.x;
    float2 p = uv * float2(1600., high); float x = p.x, y = p.y;
    float2 unit = float2(1. / 1600., 1. / high);

    // A new scene comes in on the wind, not all at once.
    float shown = u.clock.y;
    if (shown < 1.) {
        float lead = uv.x * .55 + noiseT.sample(tile_, p * float2(.0004, .0009)).r * .9 - .25;
        shown = smoothstep(lead * .7, lead * .7 + .3, shown);
        if (shown <= 0.) return 0.;
    }

    // What stands nearest, moved by wind and water.
    float4 here = guideT.sample(smooth_, uv), around = guideT.sample(soft_, uv, level(3.));
    float leaf = around.r, boat = min(here.g, here.b), bend = here.g - boat;
    float wet = water > 0. ? smoothstep(.75, 1., around.b) * (1. - boat) * (1. - smoothstep(0., .5, around.g)) : 0.;
    float2 move = 0.; float wind = breath(x, t, gust);
    if (leaf + here.g > .01) {
        move = leaf * wind * float2(2.4 * sin(t * .9 + x * .012) + 1.5 * sin(t * 1.63 + y * .019 + x * .007) + 1.1 * sin(t * 3.1 + x * .19 + y * .13),
                                    .9 * sin(t * 1.13 + x * .017) + 1.1 * sin(t * 2.6 + x * .16 - y * .21));
        move.x += bend * bend * wind * (3. * sin(t * 1.05 + x * .021) + 1.8 * sin(t * 2.03 + x * .067) + 1.6);
        move += boat * float2(.8 * sin(t * .43), 1.6 * sin(t * .67) + .7 * sin(t * 1.13));
    }
    float swell = 0., deep = 0.; float3 ring = 0.;
    if (wet > 0.) {
        deep = (y - water) / 100.; float edge = wet * smoothstep(0., 6., y - water);
        float ruffle = smoothstep(.45, .75, noiseT.sample(tile_, float2(x * .0005 - t * .006, y * .004 + t * .002)).g);
        swell = (sin(y * .16 - t * .7 + sin(x * .0061 + t * .09) * 2.2) + .6 * sin(y * .071 + x * .013 + t * .41)) * edge;
        move += float2((sin(y * .55 - t * 1.5 + sin(x * .013) * 2.) + .6 * sin(y * .21 + x * .02 + t * .9)) * (1. + 1.6 * deep) * (.7 + ruffle) * edge + swell * (.8 + deep), swell * (.6 + .9 * deep));
        ring = rings(p, u, deep) * wet;
        move += ring.xy;
    }
    float4 front = u.wind.y > .5 ? float4(0.) : frontT.sample(smooth_, uv + move * unit);

    // Mist takes its color from the painting's own, low down where it is thickest.
    float4 low = backT.sample(smooth_, float2(.5, (u.land.y + 75.) / high));
    float3 m = min(low.rgb / max(low.a, .01) * (night > .5 ? 1.12 : 1.03) + .015, 1.);
    float3 c = 0.;
    if (front.a < .996) {
        // The sky, and what moves in it.
        c = skyT.sample(smooth_, uv).rgb;
        float open = 1. - front.a;
        float2 moon = u.lights.xy, sun = u.lights.zw;
        if (night > .5) {
            if (distance(p, moon) > 22. && c.g > .3) {
                // Stars waver, each in its own time. They are small, so it is dark on both sides.
                float own = hash2(floor(p / 9.)), beside = max(skyT.sample(smooth_, uv + float2(2.5, 5.5) * unit).g, skyT.sample(smooth_, uv - float2(2.5, 5.5) * unit).g);
                float star = smoothstep(.1, .28, c.g - beside);
                c *= 1. + star * (.38 * sin(t * (.8 + own * 2.4) + own * 60.) + .22 * sin(t * (3.1 + own * 4.) + own * 9.) - .1);
            }
            if (u.sky.x > 0.) {
                // Curtains of light, folding slowly, brightest along the lower hem.
                float3 glow = 0.;
                for (int k = 0; k < 3; k++) {
                    float f = float(k), fold = noiseT.sample(tile_, float2(x * .00021 + f * .31 + t * .0011, t * .0016 + f * .2)).r;
                    float hem = 390. - f * 105. - (fold - .5) * 150. - 34. * sin(x * .0043 + f * 2.1 + t * .05) - 20. * sin(x * .0091 - f * 1.3 - t * .07), up = hem - y;
                    float rays = noiseT.sample(tile_, float2(x * .0021 + fold * .9 + t * .0035 * (f - .8), f * .37 + t * .0021)).g;
                    float curtain = smoothstep(-75., 55., up) * exp(-max(up, 0.) / (70. + 190. * rays)) * smoothstep(.3, .78, rays);
                    curtain *= .5 + .5 * smoothstep(.35, .65, noiseT.sample(tile_, float2(x * .0003 - t * .0024, f * .6)).b);
                    glow += curtain * mix(float3(.2, .95, .55), float3(.55, .3, .85), smoothstep(20., 210., up)) * (1. - .25 * f);
                }
                c += glow * u.sky.x * .5;
            }
            if (u.sky.y > 0.) {
                // Lightning far below the horizon, seen only as light inside the clouds.
                float bank = smoothstep(.4, .74, noiseT.sample(tile_, float2(x * .0005 + t * .0004, y * .0016)).r) * smoothstep(330., 520., y);
                c = mix(c, c * .72 + float3(.02, .015, .04), bank * .7);
                for (int k = 0; k < 2; k++) {
                    float when = t / (6.3 + 4.1 * float(k)) + float(k) * .37, n = floor(when), age = fract(when) * (6.3 + 4.1 * float(k)), own = hash1(n + 31. * float(k));
                    if (own < .35) continue;
                    float flash = exp(-age * 7.) + .8 * exp(-abs(age - .19 - own * .1) * 16.) + .5 * exp(-abs(age - .44) * 13.);
                    float2 d = (p - float2(280. + 1150. * hash1(n * 3.7 + float(k)), 600.)) / float2(330., 170.);
                    c += float3(.72, .62, 1.) * flash * exp(-dot(d, d)) * (.25 + .75 * bank) * u.sky.y;
                }
            }
            if (u.sky.w > 0. && y < 540.) {
                // A star falls every so often, each on its own path, and is gone in a second.
                float gap = u.sky.w, n = floor(t / gap), age = fract(t / gap) * gap - 3., own = hash1(n);
                if (age > 0. && age < 1.1) {
                    float2 way = normalize(float2(own < .5 ? -1. : 1., .3 + .35 * hash1(n + 7.))), e = p - float2(300. + 1000. * hash1(n + 3.), 40. + 190. * hash1(n + 5.)) - way * age * 330.;
                    float back = -dot(e, way), off = dot(e, float2(-way.y, way.x));
                    c += float3(.8, .88, 1.) * sin(age / 1.1 * 3.1416) * step(0., back) * exp(-back / 52. - off * off / 1.3);
                }
            }
        }
        if (u.cloud.z > 0.) {
            // Thin cloud pulled out by the wind. It forms and thins as it goes, and its lower side is in shade.
            float2 q = float2(x * .000275 - t * .0013, y * .0019) + fract(u.bits.w * float2(1., 7.3)), warp = noiseT.sample(tile_, q * .7 + float2(t * .0007, .3)).ba - .5;
            float body = noiseT.sample(tile_, q + warp * .09).r, wisps = noiseT.sample(tile_, q * float2(1.9, 1.5) + warp * .16 - float2(t * .0011, t * .0004)).g;
            float below = noiseT.sample(tile_, q + warp * .09 + float2(.004, .022)).r;
            float n = body * .72 + wisps * .28 + .05 * (gust - .8), k = (y - u.cloud.x) / (u.cloud.y - u.cloud.x);
            float a = saturate(4.1 * (n - u.cloud.w + .015)) * smoothstep(0., .35, k) * (1. - smoothstep(.62, 1., k)) * u.cloud.z;
            float lit = .5 + clamp((body - below) * 5., -.5, .5);
            if (night > .5) c = mix(c, c * .55 + float3(.09, .12, .2) * (.6 + .8 * lit + 1.6 * exp(-distance(p, moon) / 190.) * step(0., moon.x)), a * .42);
            else c = mix(c, u.tint.rgb * mix(float3(.86, .89, .95), float3(1.02), lit), a);
        }
        if (u.sky.z > 0.) {
            float2 d = p - sun; float far = length(d), turn = atan2(d.y, d.x);
            float beam = noiseT.sample(tile_, float2(turn * .33 + t * .0012, .2 + t * .0017)).r * .6 + noiseT.sample(tile_, float2(turn * .8 - t * .002, .7)).g * .4;
            c += float3(1., .84, .58) * smoothstep(.4, .75, beam) * exp(-far / 430.) * smoothstep(0., 260., far) * .3 * u.sky.z;
        }

        if (u.wind.y < .5 && open > .004) {
            // The far land, with cloud shadow crossing it and snow blowing off the ridges.
            float4 back = backT.sample(smooth_, uv);
            if (u.wind.w > 0.) back.rgb *= 1. - u.wind.w * smoothstep(40., 210., u.land.y - y) * float3(1.25, 1., .6) * smoothstep(.44, .72, noiseT.sample(tile_, float2(x * .00036 - t * .0021, y * .0009 + .4)).b);
            if (u.tint.w > 0. && back.a < .6 && y < 560.) {
                float plume = 0.; float2 loose = noiseT.sample(tile_, float2(x * .0046 - t * .02, y * .007 + t * .006)).ba - .5;
                for (int k = 1; k <= 8; k++) {
                    float f = float(k) * 9.;
                    plume += backT.sample(smooth_, uv + float2(-f, f * .3 + 1.) * unit + loose * f * 2.6 * unit).a * exp(-f / 30.);
                }
                plume *= .42;
                float gusts = noiseT.sample(tile_, float2(x * .0031 - t * .031, y * .0085 + x * .0007 + t * .004)).r * noiseT.sample(tile_, float2(x * .0007 - t * .011, .3)).g * 4.;
                float3 snow = night > .5 ? float3(.42, .5, .68) : float3(1.);
                c = mix(c, snow, saturate(plume * smoothstep(.72, 1.5, gusts)) * .6 * u.tint.w * (.35 + .65 * gust));
            }
            c = back.rgb + c * (1. - back.a);

            // The painted mist, set flowing, and more that rolls through behind the trees.
            float2 flow = noiseT.sample(tile_, float2(x * .0006 - t * .0045, y * .0021 + t * .0012)).rg - .5;
            float4 bank = mistT.sample(smooth_, uv + float2(flow.x * 250. + 40. * sin(t * .05), flow.y * 56.) * unit);
            float3 laid = bank.rgb + c * (1. - bank.a);
            c = night > .5 ? laid : max(c, laid);
            float up = (y - u.land.y) / 78.;
            if (abs(up) < 2.4) {
                float roll = noiseT.sample(tile_, float2(x * .00058 - t * .0062, y * .0027 + t * .0009) + flow * .12).b;
                float3 over = mix(c, m, saturate(exp(-up * up) * smoothstep(.4, .72, roll) * .85 * haze));
                c = night > .5 ? over : max(c, over);
            }
        }
        c = front.rgb + c * open;
    } else c = front.rgb;

    if (front.a > .01) {
        if (u.wind.w > 0.) c *= 1. - front.a * .6 * u.wind.w * float3(1.25, 1., .6) * smoothstep(.44, .72, noiseT.sample(tile_, float2(x * .00036 - t * .0021 + .013, y * .0009 + .4)).b);
        if (leaf > .01) c *= 1. + leaf * wind * .11 * sin(t * 1.9 + x * .083 + y * .061);
        if (wet > 0.) {
            float light = dot(c, float3(.3, .6, .1));
            c *= 1. + .045 * swell + .16 * ring.z;
            c += wet * .1 * smoothstep(.93, 1., sin(y * .9 / (.6 + deep) + sin(x * .0071 + t * .26) * 1.9 + sin(x * .0263 - y * .05 - t * .31) * 1.2 + sin(x * .0617 + y * .11) * .7 + t * .48));
            float2 cell = float2(p.x + 3. * floor(p.y / 2.6), p.y) / float2(9., 2.6), in_ = fract(cell) - .5; float own = hash2(floor(cell));
            float glint = smoothstep(.93, 1., sin(t * (1.1 + 1.7 * own) + own * 90.)) * step(.72, hash2(floor(cell) + 3.7)) * exp(-in_.x * in_.x * 16. - in_.y * in_.y * 22.);
            float2 light0 = night > .5 ? u.lights.xy : u.lights.zw;
            if (light0.x > 0.) c += wet * (night > .5 ? float3(.5, .58, .75) : float3(.6, .52, .4)) * 1.5 * glint * exp(-pow((x - light0.x) / (60. + 130. * deep), 2.));
            if (u.sky.x > 0.) {   // the northern lights, turned over in the lake
                float q = x + move.x * 4., rays = noiseT.sample(tile_, float2(q * .0012 + t * .003, .37 + t * .002)).g;
                c += wet * u.sky.x * float3(.04, .3, .19) * smoothstep(.4, .72, rays) * smoothstep(-.1, .5, deep) * exp(-deep * .7);
            }
            c *= 1. + night * wet * smoothstep(.4, .6, light) * (.4 * sin(y * 1.9 + x * .031 - t * 1.6) - .08);
        }
    }
    if (u.wind.y < .5) {
        // A last thin veil in front of it all.
        float up = (y - u.land.y - 34.) / 52.;
        if (abs(up) < 2.4) {
            float roll = noiseT.sample(tile_, float2(x * .00047 - t * .0094, y * .0031 - t * .0011)).a;
            float3 over = mix(c, m, saturate(exp(-up * up) * smoothstep(.5, .8, roll) * .42 * haze) * (1. - front.a * (1. - wet)));   // over the water, but not what stands near
            c = night > .5 ? over : max(c, over);
        }
    }
    return float4(c + (hash2(in.position.xy) - .5) / 255., 1.) * shown;
}

// MARK: Things in the air

// 1 seed, 2 leaf, 3 snow, 4 dust, 5 firefly
struct Bit { float2 at, speed; float turn, age, own, depth; };

static float kindOf(constant Look& u, uint n) { return float(n) < u.bits.z ? u.bits.x : u.bits.y; }

static Bit fresh(Bit b, uint n, constant Look& u, float kind, bool first) {
    float a = hash1(float(n) * 1.37 + u.clock.x * 3.1), c = hash1(float(n) * 2.11 + u.clock.x * 1.7 + 5.);
    b.own = hash1(float(n) * 7.7 + 2.); b.depth = pow(hash1(float(n) * 3.3 + 9.), 1.6); b.age = first ? a * 8. : 0.; b.turn = a * 6.28; b.speed = float2(10., 0.);
    float high = u.land.w;
    if (kind == 3.) b.at = first ? float2(a * 1700. - 50., c * high) : float2(a * 1900. - 250., -12.);
    else if (kind == 5.) b.at = float2(a * 1600., mix(high * .7, high * .97, c));
    else if (kind == 4.) b.at = float2(first ? a * 1700. - 50. : -30., mix(high * .74, high, sqrt(c)));
    else if (kind == 2.) b.at = first || c > .5 ? float2(a * 1500. - 60., high * (.3 + .45 * c * a)) : float2(-20., high * (.25 + .5 * c));
    else b.at = float2(first ? a * 1650. - 40. : -20., mix(high * .3, high * .88, c));
    return b;
}

kernel void drift(device Bit* bits [[buffer(1)]], constant Look& u [[buffer(0)]], texture2d<float> noiseT [[texture(5)]], uint n [[thread_position_in_grid]]) {
    Bit b = bits[n]; float kind = kindOf(u, n), t = u.clock.x, dt = u.clock.w;
    if (b.own == 0.) { bits[n] = fresh(b, n, u, kind, true); return; }
    // Air that turns over on itself: the slope of a slow noise, taken sideways.
    float2 q = b.at * .0011 + float2(-t * .012, t * .005); float e = .006;
    float mid = noiseT.sample(tile_, q, level(2.)).r;
    float2 curl = float2(noiseT.sample(tile_, q + float2(0, e), level(2.)).r - mid, mid - noiseT.sample(tile_, q + float2(e, 0), level(2.)).r) / e;
    float w = breath(b.at.x, t, u.wind.x), near = .35 + .65 * b.depth; float2 want;
    if (kind == 3.) want = float2(14. + 70. * w, 34. + 26. * b.own) * near + curl * 9.;
    else if (kind == 2.) want = float2(16. + 78. * w + 20. * sin(t * 1.7 + b.own * 40.), 26. + 14. * cos(t * 2.3 + b.own * 30.)) * near + curl * 14.;
    else if (kind == 4.) want = float2(60. + 260. * w, 0.) * near + curl * float2(10., 7.);
    else if (kind == 5.) want = curl * 12. + 7. * float2(sin(t * .6 + b.own * 50.), cos(t * .73 + b.own * 70.));
    else want = float2(9. + 40. * w, 3. * sin(t * .5 + b.own * 20.) - 1.) * near + curl * 12.;
    b.speed = mix(b.speed, want, saturate(dt * 1.8)); b.at += b.speed * dt; b.age += dt;
    b.turn += dt * (kind == 2. ? 1.6 + 2.4 * w : .4) * (b.own < .5 ? -1. : 1.);
    if (b.at.x > 1650. || b.at.x < -330. || b.at.y > u.land.w + 15. || b.at.y < -20. || (kind == 5. && b.age > 16. + 9. * b.own)) b = fresh(b, n, u, kind, false);
    bits[n] = b;
}

struct Speck { float4 position [[position]]; float2 on; float4 color; float kind [[flat]]; };

static float4 place(float2 p, constant Look& u, float2 screen) {
    float2 at = p / float2(1600., u.land.w) * u.frame.xy - u.frame.zw;
    return float4(at.x / screen.x * 2. - 1., 1. - at.y / screen.y * 2., 0., 1.);
}

vertex Speck bit(uint v [[vertex_id]], uint n [[instance_id]], constant Look& u [[buffer(0)]], const device Bit* bits [[buffer(1)]], constant float2& screen [[buffer(2)]]) {
    Bit b = bits[n]; float kind = kindOf(u, n), night = u.clock.z, t = u.clock.x;
    float2 on = float2(v & 1 ? 1. : -1., v & 2 ? 1. : -1.), size = 1.; float a = 1.; float3 color = 1.;
    if (kind == 3.) { size = mix(1., 4.2, b.depth * b.depth); a = mix(.75, .42, b.depth); color = night > .5 ? float3(.68, .75, .9) : float3(1.); }
    else if (kind == 2.) {
        size = mix(2.8, 6.4, b.depth) * float2(1., .25 + .75 * abs(cos(b.turn * 1.3 + b.own * 9.)));
        color = mix(float3(.93, .7, .2), float3(.8, .47, .16), b.own) * (.8 + .4 * abs(sin(b.turn * 1.3))); if (night > .5) color *= float3(.38, .4, .55); a = .95;
    }
    else if (kind == 4.) { size = float2(4. + length(b.speed) * .045, mix(.7, 1.7, b.depth)); a = (night > .5 ? .16 : .34) * saturate(length(b.speed) / 130.); color = night > .5 ? float3(.36, .35, .5) : float3(.98, .78, .58); }
    else if (kind == 5.) { float lamp = pow(saturate(sin(t * (.9 + b.own) + b.own * 80.)), 3.); size = 11. * (.6 + .5 * b.depth); color = float3(1., .86, .38); a = lamp * smoothstep(0., 2., b.age); }
    else { size = mix(2., 4.4, b.depth); a = .8; color = night > .5 ? float3(.5, .56, .7) : float3(1., .99, .95); }
    float r = kind == 4. ? atan2(b.speed.y, b.speed.x) : b.turn; float2 s = on * size;
    return { place(b.at + float2(s.x * cos(r) - s.y * sin(r), s.x * sin(r) + s.y * cos(r)), u, screen), on, float4(color, a * smoothstep(.6, 1., u.clock.y) * (1. - u.wind.z)), kind };
}
fragment float4 speck(Speck in [[stage_in]]) {
    float2 q = in.on; float a, r = length(q); bool glow = false;
    if (in.kind == 2.) a = 1. - smoothstep(.75, 1., abs(q.y) / max(.001, 1. - q.x * q.x) + .1 * step(.98, abs(q.x)));
    else if (in.kind == 4.) a = (1. - q.y * q.y) * (1. - q.x * q.x);
    else if (in.kind == 5.) { a = exp(-r * r * 60.) + .35 * exp(-r * r * 7.) * (1. - smoothstep(.8, 1., r)); glow = true; }
    else if (in.kind == 1.) a = smoothstep(1., .1, r) * (.55 + .45 * smoothstep(.45, .1, r));
    else a = smoothstep(1., .35, r);
    a = saturate(a) * in.color.a;
    return float4(in.color.rgb * a, glow ? 0. : a);
}

// MARK: Birds

struct Wing { float4 position [[position]]; float2 on; float flap [[flat]], ink [[flat]]; };
vertex Wing bird(uint v [[vertex_id]], uint n [[instance_id]], constant Look& u [[buffer(0)]], constant float2& screen [[buffer(2)]]) {
    float t = u.clock.x, own = hash1(float(n) * 5.1 + 1.), size = u.flock.y * (.8 + .4 * own), flap; float2 at, way;
    if (u.flock.w > .5) {   // hawks, riding round on warm air
        float turn = t * (.13 + .03 * own) + own * 6.28, wide = 120. + 70. * own;
        at = float2(700. + 260. * own + 160. * sin(t * .011 + own * 4.) + cos(turn) * wide, u.flock.z + 70. * own + sin(turn) * wide * .32);
        way = float2(-sin(turn), .3 * cos(turn)); flap = .28 + .5 * smoothstep(.93, 1., sin(t * .37 + own * 20.)) * sin(t * 9.);
    } else {
        // Two lines behind a leader, never quite even. They cross, are gone a while, and come again by another way.
        float round_ = 105., trip = floor((t + 28.) / round_), s = fract((t + 28.) / round_) * round_, side = n % 2 ? 1. : -1., row = float((n + 1) / 2), dir = hash1(trip + 2.) < .4 ? -1. : 1.;
        float2 rank = float2(-row * 23., side * row * 9.) * (size / 7.) + 6. * float2(sin(t * .7 + own * 30.), cos(t * .53 + own * 50.));
        float ahead = s * 23. - 130., x = ahead + rank.x;
        at = float2(dir > 0. ? x : 1600. - x, u.flock.z + 110. * (hash1(trip) - .5) + 34. * sin(x * .0052 + trip) + rank.y);
        way = float2(dir, .18 * cos(x * .0052 + trip)); float beat = t * (6.3 + 1.6 * own) + own * 20.;
        flap = mix(.25, sin(beat), smoothstep(-.35, .2, sin(t * .45 + own * 5.)));
    }
    float2 on = float2(v & 1 ? 1. : -1., v & 2 ? 1. : -1.), s = on * size * 1.25; float r = way.y * (way.x < 0. ? -.5 : .5);
    float night = u.clock.z;
    return { place(at + float2(s.x * cos(r) - s.y * sin(r), s.x * sin(r) + s.y * cos(r)), u, screen), on * 1.25, flap, (1. - night) * .8 * smoothstep(.6, 1., u.clock.y) * (1. - u.wind.z) };
}
fragment float4 feather(Wing in [[stage_in]]) {
    float x = abs(in.on.x), wing = -in.flap * (.62 * x - .1) + .3 * x * x * (in.flap + .55) - .08, thick = mix(.11, .015, saturate(x));
    float a = (1. - smoothstep(thick, thick + .09, abs(in.on.y - wing))) * (1. - smoothstep(.96, 1.04, x));
    a = max(a, 1. - smoothstep(.1, .2, length(in.on * float2(1., .8)))) * in.ink;
    return float4(float3(.3, .36, .45) * a, a);
}

// MARK: Cars on the bridge, by night

struct Lamp { float4 position [[position]]; float2 on; float3 color; };
vertex Lamp car(uint v [[vertex_id]], uint n [[instance_id]], constant Look& u [[buffer(0)]], constant float2& screen [[buffer(2)]], constant float2* road [[buffer(3)]], constant int& count [[buffer(4)]]) {
    float own = hash1(float(n) * 3.1), far = road[count - 1].x - road[0].x, s = fract(own + u.clock.x * (.011 + .006 * hash1(float(n) + 8.))); bool away = n % 2;
    float x = road[0].x + far * (away ? s : 1. - s), y = road[count - 1].y;
    for (int i = 1; i < count; i++) if (road[i].x >= x) { y = mix(road[i - 1].y, road[i].y, (x - road[i - 1].x) / max(.01, road[i].x - road[i - 1].x)); break; }
    float2 on = float2(v & 1 ? 1. : -1., v & 2 ? 1. : -1.), hidden = 1. - smoothstep(1226., 1234., x) * (1. - smoothstep(1324., 1332., x)); float size = 5. + 4.5 * (x - road[0].x) / far;
    return { place(float2(x, y + 6. + (away ? 1. : 0.)) + on * size, u, screen), on, (away ? float3(1., .2, .12) : float3(1., .93, .78)) * smoothstep(0., .03, s) * smoothstep(1., .97, s) * hidden.x * u.clock.z * smoothstep(.6, 1., u.clock.y) * (1. - u.wind.z) };
}
fragment float4 lamp(Lamp in [[stage_in]]) { float r = dot(in.on, in.on); return float4(in.color * (exp(-r * 40.) + .28 * exp(-r * 6.) * smoothstep(1., .6, r)), 0.); }

// MARK: Glass

struct Pane { float4 box, on, light; };   // where it lies on the screen; the screen's size, strength, night; the pointer, seconds, pixels to a point

fragment float4 glass(Flat in [[stage_in]], constant Pane& u [[buffer(0)]], texture2d<float> scene [[texture(0)]]) {
    float2 size = u.box.zw, p = in.position.xy / u.light.w, half_ = size * .5, q = p - half_;
    // How far in from the edge of a rounded window, and which way is out.
    float round_ = 16.; float2 a = abs(q) - half_ + round_; float outside = length(max(a, 0.)) + min(max(a.x, a.y), 0.) - round_, in_ = -outside;
    if (in_ < -.5) return 0.;
    float2 n = (a.x > 0. && a.y > 0. ? normalize(a) : a.x > a.y ? float2(1, 0) : float2(0, 1)) * sign(q);
    // The rim is a lens: near the edge it gathers light from farther in, and parts the colors a little.
    float k = saturate(1. - in_ / 26.), bend = k * k * (3. - 2. * k) * 46.;
    float2 at = u.box.xy + p; float blur = mix(1.9, 1.5, k); float3 c;
    for (int i = 0; i < 3; i++) c[i] = scene.sample(soft_, (at - n * bend * (1. + .16 * float(i - 1))) / u.on.xy, level(blur))[i];
    if (blur > 1.) {   // softer than a small picture made large
        float3 more = 0.; float turn = 6.28 * hash2(in.position.xy);
        for (int i = 0; i < 8; i++) { float r = turn + float(i) * 2.4; more += scene.sample(soft_, (at - n * bend + float2(cos(r), sin(r)) * (1.5 + mix(1., .45, k) * float(i))) / u.on.xy, level(blur)).rgb; }
        c = mix(c, more / 8., mix(1., .6, k));
    }
    float lamp = exp(-length(p - u.light.xy) / 170.);
    float facing = .5 + .5 * dot(n, normalize(float2(-.55, -.83)));
    float line = smoothstep(-.5, .4, in_) * smoothstep(1.9, .7, in_), rim = line * (.12 + .5 * pow(facing, 3.) + .2 * pow(1. - facing, 4.) + .55 * lamp) + k * k * k * (.035 + .1 * lamp);
    float cover = saturate(in_ + .5), s = u.on.z;
    if (u.on.w > .5) {   // by night it covers only as much as it shines, so the dark takes the light and words stay bright
        float lum = dot(c, float3(.3, .5, .2)); c = max(mix(float3(lum), c, 1.35), 0.) * (.3 + 3.1 * lum);   // the lit parts come through, and the dark stays dark
        c = c / (1. + 1.7 * max(c.r, max(c.g, c.b))) * s * (.95 + .6 * k);
        c = saturate((c + rim * float3(.8, .9, 1.)) * cover + (hash2(in.position.xy) - .5) / 255.);
        return float4(c, max(c.r, max(c.g, c.b)));
    }
    float veil = s * (.3 + .45 * k);
    return float4(mix(c, float3(1.), .1) * veil + rim, saturate(veil + rim)) * cover;
}
