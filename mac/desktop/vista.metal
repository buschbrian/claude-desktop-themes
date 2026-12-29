// A place drawn live and not from a painting: the ground from its real elevation, lit by a sun and moon that move, and
// everything near it grown here. Joined on after scene.metal, so it shares the noise, the wind and the rings on the water.

// Each place has its own copy of all this, made with its number, so what belongs to the others is left out of it.
constant int PLACE [[function_constant(0)]];
constant int RAINIER = 0, TETONS = 1, ZION = 2, VALLEY = 3;

// Vista.swift has the same list.
struct Air {
    float4 sun, moon;                    // which way each lies: right, up, toward the viewer; and how much light it gives
    float4 high, mid, low;               // the sky from top to foot; high.w stars, mid.w thin cloud, low.w the cap cloud
    float4 lit, shade, fog, glow;        // light and shadow on snow, the mist and how much, the sky by the sun and how much
    float4 leaf, dim;                    // green in the light and in the shade; leaf.w is the light on what stands near
    float4 land;                         // nearest and farthest ground, height of the eye, picture units in a radian
    float4 bend;                         // the sun's place among the kept directions, its height and the moon's in degrees, the turn of the stars
    float4 size;                         // pixels across and down, pixels in a unit, how strong the northern lights are
    float4 walker;                       // where, which way (0 for standing), how far through a step
    float4 ducks;                        // where, which way, 1 if there are any
    float4 more;                         // how much taller than life the ground stands, how bright the lamps are, how far through a paddle stroke, how much it matters which side the light is on
};
static float sq(float v) { return v * v; }   // pow() has no answer below zero
constexpr sampler crisp_(filter::nearest, address::clamp_to_edge);
// From the rim at Monument Valley the eye looks down, so the level line is higher in the picture.
constant float SHORE = 716., LEVEL = PLACE == VALLEY ? 560. : 700.;

static float2 units(float2 pixel, constant Look& u) { return (pixel + u.frame.zw) / u.frame.xy * float2(1600., u.land.w); }
static float2 onto(float2 p, constant Look& u) { return p / float2(1600., u.land.w) * u.frame.xy - u.frame.zw; }
static float4 pose(float2 p, float z, constant Look& u, constant Air& a) { float2 q = onto(p, u) / a.size.xy; return float4(q.x * 2. - 1., 1. - q.y * 2., z, 1.); }

// Even steps with clean edges, as if each were cut from paper.
static float wash(float v, float n, float soft) {
    float s = v * n, f = fract(s), w = max(fwidth(s) * .75, soft);
    return (floor(s) + smoothstep(.5 - w, .5 + w, f)) / n;
}
static float bank(float x) {
    if (PLACE == VALLEY) return 834. + 9. * sin(x / 143. + 1.) + 5. * sin(x / 47.) + 3. * sin(x / 19. + 2.) - 34. * exp(-sq((x - 1480.) / 300.)) - 20. * exp(-sq((x - 60.) / 260.));   // the edge of the rim
    if (PLACE == ZION) return 905.;
    if (PLACE == TETONS) return 992. + 8. * sin(x / 211. + 2.) + 5. * sin(x / 83.) - 74. * exp(-sq((x - 20.) / 300.)) - 64. * exp(-sq((x - 1500.) / 330.));
    return 962. + 12. * sin(x / 187.) + 7. * sin(x / 71. + 1.) - 88. * exp(-sq((x - 1560.) / 290.)) - 60. * exp(-sq((x + 10.) / 270.));
}

// The Virgin River runs from the viewer into the canyon. How far inside its edges, in units; below 0 on land.
static float river(float2 p) { float e = max(p.y - 700., 1.), away = 10188. / e; return (e * (1.12 + .2 * sin(away * .07 + p.x * .003) + .06 * sin(away * .5 + p.x * .02)) + 2. - abs(p.x - 800. - e * 1.5 * sin(away * .045 + 2.2))) * .62; }
static float landward(float2 p) { float e = max(p.y - 700., 1.), turn = sin(10188. / e * .045 + 2.2); return -river(p) / (4. + .24 * e * (1. - .72 * turn * sign(p.x - 800. - e * 1.5 * turn))); }   // 0 at the edge, 1 where the sand gives out

// MARK: The sky

static float3 heavens(float2 p, constant Look& u, constant Air& a, texture2d<float> noiseT) {
    float x = p.x, y = p.y, t = u.clock.x, night = u.clock.z, up = max(LEVEL - y, 0.) / LEVEL;
    float3 c = mix(a.low.rgb, a.mid.rgb, smoothstep(0., .42, up)); c = mix(c, a.high.rgb, smoothstep(.25, 1.05, up));
    float2 sun = float2(800. + a.land.w * atan2(a.sun.x, -a.sun.z), LEVEL - a.land.w * asin(a.sun.y)), moon = float2(800. + a.land.w * atan2(a.moon.x, -a.moon.z), LEVEL - a.land.w * asin(a.moon.y));
    if (a.high.w > 0.) {
        // To the south they turn about the other pole, and the other way.
        // Stars wheel about the pole, which lies off the top at the right. Seen from it, the sky turns like a page.
        float side = (x - 800.) / a.land.w, rise = (LEVEL - y) / a.land.w;
        float3 way = float3(sin(side) * cos(rise), sin(rise), cos(side) * cos(rise)), pole = PLACE == TETONS ? float3(.6136, .6904, .3834) : PLACE == ZION ? float3(.0417, -.6048, .7952) : PLACE == VALLEY ? float3(-.784, .6018, .1524) : float3(.3214, .729, .6044), e1 = normalize(cross(float3(0, 1, 0), pole)), e2 = cross(pole, e1);
        float2 s = float2(dot(way, e1), dot(way, e2)) / (1. + dot(way, pole)); float ca = cos(a.bend.w), sa = PLACE == ZION ? -sin(a.bend.w) : sin(a.bend.w); s = float2(s.x * ca - s.y * sa, s.x * sa + s.y * ca);
        float3 star = 0.; float unit = .5 * a.land.w * a.size.z;   // pixels to a step on that page
        for (int k = 0; k < 3; k++) {
            float grid = k == 0 ? 26. : k == 1 ? 58. : 120.; float2 q = s * grid + float(k) * 7.3, cell = floor(q); float own = hash2(cell + float(k) * 31.);
            if (own < (k == 0 ? .55 : .35)) continue;
            float2 at = .2 + .6 * float2(hash2(cell + 3.1), hash2(cell + 8.7)); float far = length(fract(q) - at) / grid * unit * 2.;
            float big = (k == 0 ? 1.5 + 1.3 * hash2(cell + 1.7) : k == 1 ? 1.15 : .85) * a.size.z / 1.9, waver = 1. + .35 * sin(t * (1.1 + own * 3.) + own * 80.);
            star += mix(float3(.75, .85, 1.), float3(1., .88, .72), step(.8, hash2(cell + 5.))) * exp(-far * far / (big * big)) * (k == 0 ? 1.1 : k == 1 ? .65 : .34) * waver;
            if (k == 0) star += float3(.3, .4, .6) * exp(-far / (big * 3.2)) * .16;
        }
        // The Milky Way: a broad band, broken by dust.
        float2 across = float2(s.x * .82 + s.y * .57, s.y * .82 - s.x * .57); float w = across.y + .33 + .12 * across.x * across.x;
        float cloudy = noiseT.sample(tile_, across * float2(.55, .9)).r, dust = noiseT.sample(tile_, across * float2(1.1, 1.9) + .3).g;
        float band = exp(-w * w * 42.) * smoothstep(.2, .8, cloudy), rift = smoothstep(.45, .66, dust) * exp(-sq(w * 11. + .4));
        star += float3(.36, .42, .62) * band * (1. - .75 * rift) * .55;
        c += star * a.high.w * smoothstep(-.02, .22, up);
        if (y < 520.) {   // now and then one falls
            float gap = 21., n = floor(t / gap), age = fract(t / gap) * gap - 3., own = hash1(n);
            if (age > 0. && age < 1.1) {
                float2 to = normalize(float2(own < .5 ? -1. : 1., .3 + .35 * hash1(n + 7.))), e = p - float2(300. + 1000. * hash1(n + 3.), 20. + 190. * hash1(n + 5.)) - to * age * 340.;
                float back = -dot(e, to), off = dot(e, float2(-to.y, to.x)); c += float3(.8, .88, 1.) * a.high.w * sin(age / 1.1 * 3.1416) * step(0., back) * exp(-back / 60. - off * off / .8);
            }
        }
    }
    if (a.size.w > 0.) {
        float3 light = 0.;
        for (int k = 0; k < 3; k++) {
            float f = float(k), fold = noiseT.sample(tile_, float2(x * .00021 + f * .31 + t * .0014, t * .002 + f * .2)).r;
            float hem = 440. - f * 110. - (fold - .5) * 190. - 34. * sin(x * .0043 + f * 2.1 + t * .06) - 20. * sin(x * .0091 - f * 1.3 - t * .08), over = hem - y;
            float rays = noiseT.sample(tile_, float2(x * .00135 + fold * .9 + t * .0035 * (f - .8), f * .37 + y * .00008 + t * .0021)).g;
            float curtain = smoothstep(-26., 30., over) * (exp(-max(over, 0.) / (40. + 190. * rays * rays)) + .5 * exp(-sq((over - 14.) / 22.))) * smoothstep(.34, .8, rays) * (.4 + .6 * smoothstep(.35, .65, noiseT.sample(tile_, float2(x * .0003 - t * .003, f * .6)).b));
            light += curtain * mix(float3(.18, .95, .55), float3(.6, .28, .85), smoothstep(30., 200., over)) * (1. - .25 * f);
        }
        c += light * a.size.w * .55;
    }
    float2 lamp = night > .5 ? moon : sun; float far = distance(p, lamp);
    if (a.glow.w > 0.) {
        float2 d = (p - sun) * float2(.62, 1.); float wide = exp(-length(d) / 330.) + .5 * exp(-length(d) / 90.);
        c = mix(c, a.glow.rgb, saturate(wide * a.glow.w * (.45 + .55 * exp(-sq(max(y - LEVEL, 0.) / 80.)))));
    }
    if (night > .5 && a.moon.y > -.02) {
        float2 q = (p - moon) / 19.; float r = length(q);
        c += float3(.55, .66, .9) * a.moon.w * (.34 * exp(-far / 60.) + .16 * exp(-far / 260.));
        if (r < 1.1) {
            float3 n = float3(q, sqrt(max(0., 1. - r * r))); float day = smoothstep(-.12, .3, dot(n, normalize(float3(.55, .25, .75)))), seas = smoothstep(.42, .64, noiseT.sample(tile_, q * .05 + .37).r);
            c = mix(c, mix(c * 1.12 + .015, float3(1., .97, .9) * (1. - .2 * seas), day), smoothstep(1.03, .97, r));
        }
    }
    float3 bright = night > .5 ? mix(a.mid.rgb, a.lit.rgb, .55) : mix(a.lit.rgb, float3(1.), .25), dark = mix(a.shade.rgb, a.mid.rgb, night > .5 ? .7 : .55);
    float2 toward = normalize(lamp - p + .01) * (PLACE == RAINIER ? 1. : a.more.w);
    if (a.mid.w > 0. && y < 640.) {
        // Mare's tails, drawn out by the wind up there, in a few clean tones.
        float2 q = float2(x * .00026 - t * .0017, y * .0017) + fract(u.bits.w * float2(1., 7.3)), warp = noiseT.sample(tile_, q * .7 + float2(t * .0009, .3)).ba - .5;
        float body = noiseT.sample(tile_, q + warp * .1).r, wisps = noiseT.sample(tile_, q * float2(2.1, 2.7) + warp * .22 - float2(t * .0016, t * .0005)).g, beside = noiseT.sample(tile_, q + warp * .1 + toward * float2(.012, .03)).r;
        float n = body * .7 + wisps * .3, m = saturate((n - .545) * 5.5) * smoothstep(-40., 150., y) * (1. - smoothstep(430., 640., y));
        float edge = saturate(.5 + (body - beside) * 6. + .35 * exp(-far / 380.));
        c = mix(c, mix(dark, bright, wash(edge, 4., .16)), wash(m, 4., .3) * a.mid.w);
    }
    if (a.low.w > 0.) {
        // The cap that forms where wind climbs over the summit. It stays where it is while the air runs through it.
        for (int k = 0; k < 4; k++) {
            float f = float(k), g = 3. - f, wide = (285. - 58. * g) * (1. + .05 * sin(t * .031 + g * 2.)), thick = 33. - 3. * g; float2 o = float2((PLACE == TETONS ? 1100. : 1092.) + 26. * g + 7. * sin(t * .017 + g), (PLACE == TETONS ? 196. : 190.) - 19. * g - 3. * sin(t * .023 + g * 1.3));   // the top one first, and the rest in front
            float2 q = (p - o) / float2(wide, thick); float ragged = noiseT.sample(tile_, float2(x * .0011 - t * .009, y * .008 + f * .27)).r - .5;
            q.y -= .34 * q.x * q.x - .1; float lens = 1. - (q.x * q.x + (q.y > 0. ? q.y * q.y * 4.5 : q.y * q.y)) + ragged * (.2 + 1.1 * smoothstep(.45, 1., abs(q.x)));
            float seen = smoothstep(0., .22, lens) * smoothstep(g * .2, g * .2 + .3, a.low.w);
            float grain = noiseT.sample(tile_, float2(x * .0006 - t * .006, y * .021 + f * .4)).g;
            float light = saturate(.5 - q.y * (.75 + .4 * a.sun.y) + (grain - .5) * .8 + .3 * toward.x * q.x);
            c = mix(c, mix(dark, bright, wash(light, 5., .14)), seen * .94);
        }
    }
    if (night < .5 && a.sun.y > -.03) {
        // Low, it can be looked at.
        float glare = a.glow.w; c += a.glow.rgb * (.5 * exp(-far / 38.) + .22 * exp(-far / 130.)) * glare; c = max(c, float3(1., .98, .9) * smoothstep(17., 15., far) * step(0., -a.sun.z));
        float2 d = p - sun; float turn = atan2(d.y, d.x), beam = noiseT.sample(tile_, float2(turn * .33 + t * .0014, .2 + t * .0019)).r * .6 + noiseT.sample(tile_, float2(turn * .8 - t * .0022, .7)).g * .4;
        c += a.glow.rgb * smoothstep(.44, .72, beam) * exp(-far / 420.) * smoothstep(0., 150., far) * .13 * glare;
    }
    return c;
}

// MARK: The mountain

static float clears(texture2d<float> sunT, float2 uv, float turn, float height, float soft) {
    // How high the light must stand to reach here, from the two kept directions on either side of it.
    float n = clamp(turn, 0., 15.), i = min(floor(n), 14.), need = 0.; float2 q = clamp(uv, .002, .998);
    for (int k = 0; k < 2; k++) { float j = i + float(k); need += sunT.sample(smooth_, (q + float2(fmod(j, 4.), floor(j / 4.))) / 4.).r * (k ? n - i : 1. - n + i); }
    return smoothstep(-soft, soft, height - need * 60.);
}

fragment float4 vista_far(Flat in [[stage_in]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]], texture2d<float> landT [[texture(0)]], texture2d<float> farT [[texture(1)]],
                          texture2d<float> sunT [[texture(2)]], texture2d<float> ridgeT [[texture(3)]], texture2d<float> noiseT [[texture(5)]]) {
    float2 p = units(in.position.xy, u); float x = p.x, y = p.y, t = u.clock.x, night = u.clock.z;
    float ridge = ridgeT.sample(smooth_, float2(x / 1600., .5)).r * 900., cover = saturate((y - ridge) * a.size.z + .5);
    float2 uv = float2(x / 1600., (PLACE == RAINIER ? y : max(y, max(ridge, max(ridgeT.sample(smooth_, float2((x - 1.4) / 1600., .5)).r, ridgeT.sample(smooth_, float2((x + 1.4) / 1600., .5)).r) * 900.) + 2.2)) / 900.), drift_ = float2(t * .0022, t * .0007);
    float3 c = 0.;
    // These are read before any branch, so the washes know how wide a pixel is.
    float3 land = landT.sample(smooth_, uv).rgb; float d = a.land.x * pow(a.land.y / a.land.x, farT.sample(crisp_, uv).r);
    float side = (x - 800.) / a.land.w, h = a.land.z + d * (LEVEL - y) / a.land.w / a.more.x + d * d * 6.8e-8;
    float3 wide = landT.sample(soft_, uv, level(4.2)).rgb * 2. - 1.; float broad = 1. - sqrt(max(.02, 1. - wide.r * wide.r - wide.g * wide.g));
    float2 at = float2(sin(side), cos(side)) * d;   // metres to the right and ahead
    float3 n = float3(land.r * 2. - 1., 0., 1. - land.g * 2.); n.y = sqrt(max(.02, 1. - dot(n.xz, n.xz))); float hollow = land.b * 2. - 1.;
    float3 lamp = night > .5 ? a.moon.xyz : a.sun.xyz; float height = night > .5 ? a.bend.z : a.bend.y;
    float dip = 57.3 * sqrt(max(h - 900., 0.) / 3185500.), open = clears(sunT, uv, a.bend.x, height + dip, 1.1);
    // How soft to read the noise is worked out from the distance. Left to the chip, it goes wrong along every crest, where the distance jumps.
    float step_ = 2048. * d / (a.land.w * a.size.z);
#define SOFT(k) level(max(0., log2(step_ * (k))))
    float fine = noiseT.sample(tile_, at * .00037, SOFT(.00037)).r - .5, grain = noiseT.sample(tile_, float2(at.x, h * 1.7) * .0011, SOFT(.0011)).g - .5, streak = noiseT.sample(tile_, float2(x * .0085 + y * .0016, y * .0017)).b - .5;
    float2 under = at + float2(lamp.x, -lamp.z) * max((PLACE == TETONS ? 5400. : PLACE == ZION || PLACE == VALLEY ? 3400. : 4600.) - h, 0.) / max(lamp.y, .3); float over = noiseT.sample(tile_, under * .000125 - drift_ * 1.6, SOFT(.0002)).b;
    if (PLACE == TETONS) over = noiseT.sample(tile_, (at + float2(lamp.x, -lamp.z) * 2400.) * float2(.00009, .00003) - drift_ * 1.6, SOFT(.0002)).b;
    float shadow = 1. - smoothstep(.5, .62, over) * (night > .5 ? .35 : PLACE == TETONS ? .3 : .45) * smoothstep(0., 8., height);
    float face = dot(n, lamp), steep = 1. - n.y, light = saturate(face * 1.2 - .12 * lamp.y + .1 - hollow * .35 + grain * .14) * open * shadow;
    float sky = .5 + .5 * n.y - hollow * .55;   // what the sky itself gives, less in the gullies
    float tone = wash(saturate(light), 6., .1), low = wash(saturate(sky * .9 - .1 + fine * .3), 5., .12);

    // What the ground is made of: forest, then meadow, then snow, with rock wherever it is too steep to hold any.
    float line = h + fine * 620. + grain * 260. - clamp(hollow, -.25, 1.) * 160., snow = smoothstep(1925., 1965., line - steep * 330.) * smoothstep(1800., 1900., h), bare = smoothstep(.425, .45, broad * .95 + steep * .5 + streak * .16 - hollow * .12);
    float wood = 1. - smoothstep(1880., 1905., line + (noiseT.sample(tile_, float2(at.x * .0045, h * .009 + at.y * .0011), SOFT(.006)).g - .5) * 420.);
    float2 low_ = normalize(lamp.xz + 1e-4); float warm = saturate(dot(n.xz, low_) * 1.5 + .12) * (night > .5 ? 0. : a.glow.w);   // the bright half of the sky reaches slopes the sun itself does not
    float3 white = mix(mix(a.shade.rgb * mix(.64, 1.12, low), a.glow.rgb, .6 * wash(warm, 4., .12)), a.lit.rgb, tone);
    white += a.glow.rgb * a.glow.w * .3 * (night > .5 ? 0. : 1.) * smoothstep(2900., 4300., h) * smoothstep(3., -2., height) * (.55 + .45 * low);   // the summit keeps the light longest
    float3 stone = mix(a.shade.rgb * float3(.56, .55, .6), a.lit.rgb * (night > .5 ? float3(.5, .52, .58) : float3(.6, .55, .54)), tone) * (.8 + .34 * low + .7 * streak); stone += a.glow.rgb * warm * .1;
    float3 grass = mix(a.dim.rgb * 1.1, a.leaf.rgb * float3(1.02, .98, .86), tone * .85);
    float stand = noiseT.sample(tile_, float2(at.x * .0045, h * .009 + at.y * .0011), SOFT(.006)).r - .5;
    float3 trees = mix(a.dim.rgb * .82, mix(a.dim.rgb, a.leaf.rgb, .55), wash(saturate(light * .55 + stand * 1.7), 4., .08));
    float3 g = mix(grass, trees, wood); g = mix(g, white, snow); g = mix(g, stone, bare * (1. - wood));
    if (PLACE == TETONS) {
        // Sagebrush flats, then forest, then granite, with old snow where the sun is slow to reach.
        float rib = noiseT.sample(tile_, float2(at.x * .0021 + at.y * .0009, h * .00042), SOFT(.0021)).g - .5, tufts = noiseT.sample(tile_, float2(at.x * .0075, h * .0052 + at.y * .0007), SOFT(.0075)).r - .5;
        float toward = saturate(.5 + .62 * dot(n.xz, low_) + .2 * (n.y - .7) - hollow * .5), form = wash(toward, 6., .1);   // even in the shade, one side of a rib is the brighter
        float edge = h + fine * 520. + tufts * 620. + clamp(hollow, -.5, .5) * 420. - steep * 500., woods_ = (1. - smoothstep(2690., 2720., edge)) * (1. - smoothstep(.1, .13, steep * .5 + rib * .5 - hollow * .15 - .2) * smoothstep(2250., 2450., h)), flat_ = 1. - smoothstep(2085., 2120., h + fine * 60.);
        trees = mix(a.dim.rgb * float3(.44, .48, .56), mix(a.dim.rgb * float3(.8, .84, .9), a.leaf.rgb, .2), wash(saturate(light * .5 + toward * .5 + tufts * .75 - .12), 5., .1));
        stone = mix(a.shade.rgb * float3(.62, .6, .68) * (.62 + .62 * form), a.lit.rgb * (night > .5 ? float3(.46, .48, .54) : float3(.66, .63, .63)), tone) * (.7 + .36 * low + .46 * (wash(saturate(rib * 1.8 + .5), 4., .12) - .5)) + a.glow.rgb * warm * .1;
        float3 scree = mix(a.shade.rgb * float3(.7, .69, .74) * (.7 + .5 * form), a.lit.rgb * (night > .5 ? float3(.56, .58, .62) : float3(.8, .76, .68)), tone);
        g = mix(stone, scree, (1. - smoothstep(.2, .27, steep + grain * .12)) * (1. - smoothstep(3300., 3700., h)));
        float held = hollow * 1.5 + (h - 3650.) / 2400. + fine * .5 + grain * .5 - steep * .8 + .16; white *= .9 + .22 * form; g = mix(g, white, smoothstep(.0, .035, held) * smoothstep(2900., 3100., h));
        g = mix(g, trees, woods_); g = mix(g, mix(a.dim.rgb * 1.1, a.leaf.rgb * float3(1.04, .98, .8), saturate(tone * .8 + fine)), flat_); snow = 0.;
        float first = (night > .5 ? 0. : 1.) * smoothstep(9., 1., height) * smoothstep(-6., -1., height) * smoothstep(3150. - 260. * max(height, -2.), 3500. - 260. * max(height, -2.), h + tufts * 120.);   // the first light, coming down from the tops
        g = mix(g, g * .55 + float3(1., .42, .3) * (.2 + .42 * form), first * (1. - .7 * woods_) * smoothstep(-.3, .3, a.sun.z) * .85);
    }
    if (PLACE == ZION) {
        // Navajo sandstone, red below and pale above, standing on ledges and slopes with juniper on them.
        float tufts = noiseT.sample(tile_, float2(at.x + at.y * .35, h * 1.25) * .036, SOFT(.034)).r - .5, patch_ = noiseT.sample(tile_, at * .0021, SOFT(.0021)).b - .5, crack = noiseT.sample(tile_, float2(at.x * .0042 + at.y * .0036, h * .0005), SOFT(.0055)).g - .5, stain = noiseT.sample(tile_, float2(at.x * .0017 + at.y * .0015, h * .00025), SOFT(.002)).r - .5;
        float toward = saturate(.5 + .6 * dot(n.xz, low_) + .2 * (n.y - .5) - hollow * .4), form = wash(toward, 6., .1), rise_ = h + patch_ * 60. + (at.x * .02);
        float layer = noiseT.sample(tile_, float2(at.x * .00022, rise_ * .0052), SOFT(.0052)).g - .5, bed = noiseT.sample(tile_, float2(at.x * .0004 + .4, rise_ * .017), SOFT(.017)).b - .5;
        float3 red = float3(.66, .29, .19), rust = float3(.82, .42, .26), rose = float3(.93, .6, .43), cream = float3(1., .84, .67);
        float up_ = rise_ + layer * 190. + stain * 170.; float3 rock = mix(red, rust, smoothstep(1390., 1470., up_)); rock = mix(rock, rose, smoothstep(1600., 1680., up_)); rock = mix(rock, cream, smoothstep(1790., 1890., up_));
        rock *= 1. + .3 * (wash(saturate(bed * 1.5 + .5), 3., .12) - .5) * (1. - .6 * smoothstep(1500., 1650., rise_)) + .5 * (wash(saturate(crack * 1.9 + .5), 4., .12) - .5) * smoothstep(.3, .5, steep) - .22 * smoothstep(.12, .2, stain - crack * .3) * smoothstep(.4, .6, steep);
        float3 lit = a.lit.rgb * rock * (night > .5 ? .72 : 1.02), dark = a.shade.rgb * mix(rock, float3(.8, .66, .68), .35) * (.7 + .66 * form); dark += rock * a.lit.rgb * float3(.27, .17, .11) * (night > .5 ? .2 : a.sun.w) * (.4 + .6 * form);   // light thrown back by the other wall
        float close_ = smoothstep(2600., 1200., d), split = noiseT.sample(tile_, float2(x * .0105 + y * .0012, y * .0013), level(1.)).a, stepped = fract(rise_ / 46. + bed * .7 + patch_ * .5);
        float seam = close_ * smoothstep(.24, .34, steep), lip = smoothstep(.0, .05, stepped) * smoothstep(.2, .12, stepped); g = mix(dark, lit, tone);
        g *= 1. - seam * (.42 * smoothstep(.6, .64, split) + .3 * smoothstep(.86, .93, stepped)); g += seam * lip * rock * mix(a.shade.rgb, a.lit.rgb, tone) * .22;
        float slope = 1. - smoothstep(.3, .4, steep + grain * .1), soil = slope * (1. - smoothstep(1650., 1800., h)); { float shelf = close_ * smoothstep(.12, .2, steep) * smoothstep(1300., 1340., h); g = mix(g, mix(a.shade.rgb * float3(.92, .58, .41) * (.66 + .56 * form) * (1. + .5 * bed) + a.lit.rgb * float3(.12, .06, .035) * a.sun.w, a.lit.rgb * float3(.82, .52, .37) * (1. + .4 * bed), tone) * (1. - .2 * shelf * smoothstep(.84, .92, stepped) + .1 * shelf * lip), soil * .8); }
        float bush = smoothstep(.085, .1, tufts + patch_ * .22 + hollow * .1 - .05 * smoothstep(1500., 1900., h)) * smoothstep(.5, .36, steep) * smoothstep(1700., 2300., d), thick_ = smoothstep(.0, .1, patch_ + hollow * .3) * slope;
        float3 green = mix(mix(a.dim.rgb * .66, a.shade.rgb * float3(.34, .36, .3), .4), mix(a.dim.rgb, a.leaf.rgb, .42), wash(saturate(light * .6 + form * .4 + tufts * .8), 4., .1)); g = mix(g, green, max(bush, .3 * thick_ * smoothstep(.0, .03, tufts)) * .95); snow = 0.;
    }
    if (PLACE == VALLEY) {
        // De Chelly sandstone standing in sheer walls, a thin dark cap on it, and Organ Rock shale stepping down to red sand.
        float patch_ = noiseT.sample(tile_, at * .0016, SOFT(.0016)).b - .5, crack = noiseT.sample(tile_, float2(side * 7.5, h * .0006), SOFT(.0045)).g - .5, split = noiseT.sample(tile_, float2(side * 21., h * .0011), SOFT(.012)).a - .5, stain = noiseT.sample(tile_, float2(side * 6.5 + .3, h * .00016), SOFT(.0036)).r - .5;
        float toward = saturate(.5 + .62 * dot(n.xz, low_) + .2 * (n.y - .5) - hollow * .4), form = wash(toward, 6., .1), wall = smoothstep(.36, .5, steep) * smoothstep(700., 1000., d), slope = smoothstep(.012, .06, steep) * (1. - wall);
        float3 red = float3(.8, .37, .22), pale = float3(.95, .56, .36), sand = float3(.86, .48, .31), shale = float3(.62, .27, .18);
        float3 rock = mix(red, pale, wash(saturate(stain * 1.5 + .5), 4., .12)) * (1. + .5 * (wash(saturate(crack * 1.8 + .5), 4., .12) - .5)) * (1. - .42 * smoothstep(.1, .16, split)) * (1. - .35 * smoothstep(.16, .22, stain - crack * .3));
        rock = mix(rock, shale * .72, smoothstep(1888., 1893., h + patch_ * 8.) * .7);
        float bed = noiseT.sample(tile_, float2(at.x * .00006, h * .0042), SOFT(.0042)).g, stepped = fract(h / 23. + bed * 2.2 + patch_ * .22), ledge = slope * smoothstep(9000., 1500., d) * smoothstep(700., 1000., d) * smoothstep(.36, .7, noiseT.sample(tile_, float2(side * 1.7, h * .009), SOFT(.009)).b + .12), rills = noiseT.sample(tile_, float2(at.x * .0052 + h * .003, at.y * .0031), SOFT(.0055)).g - .5;
        float3 talus = mix(shale, red, wash(saturate((h - 1600.) / 170. + patch_ * .8 + rills * .7), 4., .12)) * (1. - .3 * ledge * smoothstep(.72, .84, stepped) + .2 * ledge * smoothstep(.0, .06, stepped) * smoothstep(.3, .16, stepped)) * (1. + .34 * rills);
        float3 floor_ = mix(sand, float3(.74, .4, .27), wash(saturate(patch_ * 1.6 + .5 + fine * .8), 4., .12));
        float3 skin = mix(mix(floor_, talus, smoothstep(.012, .05, steep + patch_ * .02)), rock, wall);
        float3 lit = a.lit.rgb * skin * (night > .5 ? .74 : 1.04), dark = a.shade.rgb * mix(skin, float3(.7, .56, .6), .32) * (.66 + .6 * form); dark += skin * a.lit.rgb * float3(.24, .13, .08) * (night > .5 ? .15 : a.sun.w) * (.4 + .6 * form);
        g = mix(dark, lit, tone); g += skin * a.glow.rgb * warm * .16;
        // Sage and saltbush, thick along the washes. Laid out as it is seen, as if on level ground, or a slope that faces the eye would draw it out tall.
        float low_ground = 1. - smoothstep(.02, .08, steep), thick_ = saturate(.42 + patch_ * 1.5 + hollow * .9 + fine * .5), drop = max(y - LEVEL, 4.), brush = 0., bright = tone;
        for (int k = 0; k < 2; k++) {
            float size = k == 0 ? 9. : 5., run = 110. / size, back = -log(drop) * run, row = floor(back), wide_px = size * exp(-(row + .5) / run) / 110. * a.size.z; float across = (x - 800.) * a.size.z / wide_px; float2 cell_ = float2(floor(across), row), in_ = float2(across, back) - cell_ - .5;
            float r = .2 + .18 * hash2(cell_ + 5.3); in_ -= (float2(hash2(cell_ + 11.7), hash2(cell_ + 23.1)) - .5) * float2(.26, .4);
            float2 e = in_ * float2(1., 1.9); float dot_ = smoothstep(1.4 / wide_px, -1.4 / wide_px, length(e) - r) * step(hash2(cell_ + float(k) * 37.), thick_ * .8), on = mix(thick_ * .16, dot_, smoothstep(3., 7., wide_px));
            if (on > brush) { brush = on; bright = tone * mix(.35, 1., smoothstep(-.5, .4, (e.y * .8 + e.x * sign(lamp.x) * .6) / r)); }
        }
        g = mix(g, mix(a.shade.rgb * float3(.42, .43, .36), a.lit.rgb * float3(.5, .5, .34) * (night > .5 ? .7 : 1.), bright), brush * low_ground * mix(.4, .72, smoothstep(4500., 900., d)));
        // The dirt road that loops between the buttes.
        float road = 1. - smoothstep(5., 9., abs(at.x - (150. + 210. * sin(at.y / 520. + .6) + 90. * sin(at.y / 210.)))); g = mix(g, mix(a.shade.rgb * float3(.8, .6, .52), a.lit.rgb * float3(.98, .7, .5) * (night > .5 ? .7 : 1.), tone), road * (1. - wall) * smoothstep(4200., 1400., d) * .7);
        if (night > .5) g = mix(g, dot(g, float3(.3, .59, .11)) * float3(.78, .98, 1.5), .5);   // the moon takes the red out of it
        snow = 0.;
    }
    if (snow > .5) g += a.lit.rgb * smoothstep(.93, 1., hash2(floor(in.position.xy / 2.))) * light * .05;

    // Air between here and there, and mist that lies in the valleys and climbs them.
    float3 air = mix(a.fog.rgb, a.mid.rgb, night > .5 ? .5 : .45); g = mix(g, air, (1. - exp(-max(d - (PLACE == ZION ? 500. : 1800.), 0.) / (PLACE == ZION ? 16000. : PLACE == VALLEY ? 11000. : 30000.))) * (night > .5 ? .8 : 1.));
    float2 roll = at * .00012 - drift_ * 1.4; float puff = noiseT.sample(tile_, roll + (noiseT.sample(tile_, roll * 1.7 + drift_, SOFT(.0002)).ba - .5) * .09, SOFT(.00012)).r, wisp = noiseT.sample(tile_, float2(x * .0011 - t * .004, y * .0036 + d * .00002 + t * .0011), level(1.)).g;
    float lies = (PLACE == TETONS ? 2130. : PLACE == ZION ? 1150. : PLACE == VALLEY ? 1000. : 1660.) + (puff - .5) * 1500. + (wisp - .5) * 420., deep = smoothstep(lies + 170., lies - 210., h) * a.fog.w;
    float3 mist = mix(a.fog.rgb, a.lit.rgb, saturate(.2 + (puff - .45) * 2. + (wisp - .5) * 1.4) * .6 * (.4 + .6 * open)); mist = mix(mist, a.shade.rgb, .3 * smoothstep(.55, .3, puff * .6 + wisp * .4));
    // Most of it goes by where it is seen and not by how high the ground is, or it would take the shape of every hill.
    float ribbon = noiseT.sample(tile_, float2(x * .00062 - t * .0034, y * .0031 + t * .0006), level(1.)).r;
    float sink = saturate(deep * .2 + smoothstep(640., 712., y + (wisp - .5) * 70.) * .55 * a.fog.w + sq(smoothstep(.46, .74, ribbon)) * exp(-sq((y - 628.) / 44.)) * .62 * a.fog.w);
    if (PLACE == VALLEY) sink = saturate(sq(smoothstep(.4, .7, ribbon)) * exp(-sq((y - 606. - 26. * (wisp - .5)) / 26.)) * 1.5 * a.fog.w * smoothstep(1300., 3200., d) + .5 * smoothstep(4000., 9000., d) * a.fog.w);   // dust and haze low over the floor
    g = mix(g, mist, sink);

#undef SOFT
    if (cover < 1.) {
        c = heavens(p, u, a, noiseT);
        // Snow lifted off the ridge.
        float lee = 0.; for (int k = 1; k <= 6; k++) { float f = float(k) * 11.; lee += saturate((y + f * .28 + 2. - ridgeT.sample(smooth_, float2((x - f) / 1600., .5)).r * 900.) * .5) * exp(-f / 34.); }
        if (lee > 0. && ridge < 380. && PLACE == RAINIER) {
            float gust = noiseT.sample(tile_, float2(x * .0029 - t * .035, y * .009 + t * .004)).r * noiseT.sample(tile_, float2(x * .0007 - t * .013, .3)).g * 4.;
            c = mix(c, mix(a.shade.rgb, a.lit.rgb, .3 + .7 * clamp(face + .5, 0., 1.)), saturate(lee * .4 * smoothstep(.75, 1.5, gust)) * .7 * smoothstep(380., 300., ridge));
        }
        // Mist also stands against the sky where the ridge is low.
        if (PLACE == VALLEY) {   // the ground below lies at every distance, so here it goes only by where it is seen
            float veil = noiseT.sample(tile_, float2(x * .0009 - t * .002, y * .0034 + t * .0008), level(1.)).g; c = mix(c, mix(a.fog.rgb, a.lit.rgb, saturate(veil - .3) * .4), smoothstep(490., 580., y + (veil - .5) * 90.) * .7 * a.fog.w);
        } else c = mix(c, mist, smoothstep(600., 712., y + (wisp - .5) * 110.) * .9 * a.fog.w);
    }
    c = mix(c, g, cover);
    if (night < .5) c = mix(c, a.glow.rgb, .34 * a.glow.w * exp(-length((p - float2(800. + a.land.w * atan2(a.sun.x, -a.sun.z), LEVEL - a.land.w * asin(a.sun.y))) * float2(.8, 1.)) / 210.));
    return float4(c, 1.);
}

// Puts a finished picture down as it is, and the bank beyond the water.
fragment float4 vista_lay(Flat in [[stage_in]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]], texture2d<float> farT [[texture(0)]], texture2d<float> noiseT [[texture(5)]]) {
    float2 p = units(in.position.xy, u); float3 c = farT.read(uint2(in.position.xy)).rgb; if (PLACE == VALLEY) return float4(c, 1.);
    float top = 701. + 2.6 * sin(p.x / 61.) + 2. * sin(p.x / 23. + 1.), on = saturate((p.y - top) * a.size.z);
    float3 g = mix(a.leaf.rgb, a.dim.rgb, wash(saturate((p.y - top) / 10. + (noiseT.sample(tile_, p * float2(.004, .03)).r - .5) * .8), 3., .1)); g = mix(g, a.fog.rgb, .3 * a.fog.w + .1); if (PLACE == ZION) { top = 705. + 5. * sin(p.x / 97. + 1.) + 3. * sin(p.x / 37.); on = saturate((p.y - top) * a.size.z); g = mix(a.dim.rgb * .85, a.leaf.rgb * .8, .3 + .3 * a.leaf.w); }
    return float4(mix(c, g, on), 1.);
}

// MARK: Firs

struct Twig { float4 at, face; };     // across, up, how far along its bough, toward the viewer; which way it faces, and its own shade
struct Fir { float4 at, own; };       // foot, height, how near; lean, chance, mist over it, 1 for turned about
struct Needle { float4 position [[position]]; float3 color; };

vertex Needle vista_fir(uint v [[vertex_id]], uint n [[instance_id]], const device Twig* twigs [[buffer(2)]], const device Fir* firs [[buffer(3)]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]]) {
    Twig w = twigs[v]; Fir f = firs[n]; float t = u.clock.x, turn = f.own.w > .5 ? -1. : 1., own = f.own.y * 40., tall = f.at.z;
    float wind = breath(f.at.x, t, u.wind.x), up = w.at.y;
    float2 q = float2(w.at.x * turn, up);
    q.x += f.own.x * up * up + up * up * (.012 + .014 * sin(t * (.7 + .5 * f.own.y) + own)) * wind;
    float flap = w.at.z * w.at.z * wind; q.y += flap * .006 * sin(t * 2.3 + own + up * 37. + w.at.x * 60.); q.x += flap * .004 * sin(t * 1.9 + own + up * 23.);
    float sort = PLACE == RAINIER ? 0. : floor(w.face.w * .1 + .1); w.face.w -= sort * 10.;   // 0 for needles, 1 for broad leaves, 2 for their bark
    if (sort == 1.) q += w.at.z * float2(.0016 * sin(t * (4. + w.face.w * 3.) + w.at.x * 90. + own), .0012 * sin(t * (5. + w.face.w * 2.) + up * 110. + own)) * (.4 + wind);
    float2 p = f.at.xy + float2(q.x, -q.y) * tall;
    float3 lamp = u.clock.z > .5 ? a.moon.xyz : a.sun.xyz, face = normalize(float3(w.face.x * turn, w.face.yz));
    float into = saturate(length(float2(w.at.x, w.at.w)) * 8.5);
    float light = saturate(dot(face, lamp) * .7 + .3) * a.leaf.w * (.35 + .65 * into) + (w.face.w - .5) * .3, step_ = floor(saturate(light) * 5. + .5) / 5.;
    float3 c = mix(a.dim.rgb * (.5 + .45 * into), mix(a.dim.rgb, a.leaf.rgb, .72), step_);
    if (sort == 1.) {   // in the fall
        float s = saturate(dot(face, lamp) * .62 + .34) * a.leaf.w + (w.face.w - .5) * .42 + .07 * sin(t * (2. + w.face.w * 4.) + w.at.x * 140. + up * 90.) * wind; s = floor(saturate(s) * 5. + .5) / 5.;
        float3 lit = mix(float3(.96, .68, .2), float3(.8, .74, .3), smoothstep(.35, .95, f.own.y)), dark = mix(float3(.62, .33, .14), float3(.4, .42, .2), smoothstep(.35, .95, f.own.y));
        if (f.own.y > 1.) { lit = float3(.68, .72, .6); dark = float3(.38, .46, .42); }   // sage
        if (f.own.y > 2.) { lit = float3(.44, .53, .3); dark = float3(.2, .3, .24); }   // juniper
        c = mix(a.shade.rgb * dark * (u.clock.z > .5 ? .8 : .95), a.lit.rgb * lit * (u.clock.z > .5 ? .62 : 1.), u.clock.z > .5 ? .35 + .65 * s : s); into = 1.;
    } else if (sort == 2.) c = mix(a.shade.rgb * float3(.34, .32, .34), a.lit.rgb * float3(.66, .6, .54), floor(saturate(dot(face, lamp) * .8 + .2) * a.leaf.w * 4. + .5) / 4.) * (.75 + .4 * w.face.w);
    c += a.glow.rgb * a.glow.w * (sort == 2. ? .12 : .5) * into * smoothstep(.2, 1., -lamp.z) * smoothstep(.6, 1., w.at.z);   // the low sun catches the tips from behind
    c = mix(c, a.fog.rgb, saturate(f.own.z * (1.15 - .45 * up) * (.35 + .65 * a.fog.w)));
    return { pose(p, clamp(.9 - f.at.w * .8 - w.at.w * .05, .01, .99), u, a), c };
}
fragment float4 vista_needle(Needle in [[stage_in]]) { return float4(in.color, 1.); }

// MARK: Water and the near bank

fragment float4 vista_lake(Flat in [[stage_in]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]], texture2d<float> aboveT [[texture(0)]], texture2d<float> noiseT [[texture(5)]]) {
    float2 p = units(in.position.xy, u); float x = p.x, y = p.y, t = u.clock.x, night = u.clock.z, d = y - SHORE, deep = saturate(d / 210.);
    if (PLACE == VALLEY) {
        // Bare rock at the lip, then red sand, rippled by the wind.
        float edge = bank(x), over = y - edge; if (over < -1.) return aboveT.read(uint2(in.position.xy));
        float2 w_ = float2((x - 800.) * 2.2, 5200.) / (y - 740.); float spot = noiseT.sample(tile_, w_ * float2(.05, .022)).r - .5, fleck = noiseT.sample(tile_, w_ * .21).g - .5, rip = noiseT.sample(tile_, w_ * float2(.05, .36) + spot * .05).b - .5, joint = noiseT.sample(tile_, w_ * float2(.11, .05) + .4).a - .5, light = a.leaf.w;
        float slab = 1. - smoothstep(13., 24., over + spot * 40. + joint * 26.);
        float3 stone = mix(a.shade.rgb * float3(.6, .36, .3), a.lit.rgb * float3(.9, .56, .4), wash(saturate(light * .74 + spot * .7 + .06), 4., .1)) * (1. - .4 * smoothstep(.13, .17, joint)); stone = mix(stone, stone * 1.18, smoothstep(5., 1., over));
        float3 sand = mix(a.shade.rgb * float3(.66, .4, .33), a.lit.rgb * float3(.88, .52, .36), wash(saturate(light * .66 + rip * .55 + spot * .5 + .08), 5., .12)) * (1. - .2 * smoothstep(.13, .18, fleck));
        float3 g = mix(sand, stone, slab) * mix(1.04, .8, smoothstep(0., 220., over)); if (night > .5) g = mix(g, dot(g, float3(.3, .59, .11)) * float3(.78, .98, 1.5), .5) * .66; else g *= mix(float3(.74, .66, .74), float3(1.), smoothstep(.45, .95, light)); g += a.glow.rgb * a.glow.w * .1;
        return float4(mix(aboveT.read(uint2(in.position.xy)).rgb, g, saturate(over * a.size.z + .5)), 1.);
    }
    if (d < 0.) return aboveT.read(uint2(in.position.xy));
    float ground = bank(x), dry = saturate((y - ground) * a.size.z * .5), inside = river(p); if (PLACE == ZION) dry = saturate(.5 - inside * a.size.z * .7);
    float3 c;
    {
        // Laid out as it is seen: far water in thin lines, near water in broad ones.
        float2 q = float2((x - 800.) / (d + 26.) * 34., 2900. / (d + 26.)); float breeze = smoothstep(.47, .66, noiseT.sample(tile_, float2(q.x * .006 - t * .004, q.y * .009 + t * .003)).b) * (PLACE == TETONS ? .25 : 1.);
        float2 rip = noiseT.sample(tile_, q * float2(.0045, .045) + float2(t * .004, t * .011)).rg + noiseT.sample(tile_, q * float2(.0095, .083) - float2(t * .007, -t * .013)).ba - 1.;
        float long_ = sin(q.y * 1.35 + t * .9 + sin(q.x * .16 + t * .2) * 1.4) * .5 + sin(q.y * 2.3 - q.x * .11 + t * 1.3) * .3;
        float rough = (PLACE == ZION ? 1. + .6 * breeze : .2 + 1. * breeze) * (.5 + .6 * u.wind.x) * smoothstep(0., 14., d); float2 off = float2(rip.x * 6. + long_ * 1.1 * (.3 + deep), rip.y * 13. + long_ * 3. * (.15 + deep)) * rough * (.25 + deep);
        float3 ring = rings(p, u, deep) * smoothstep(0., 10., d); off += ring.xy * 1.6;
        if (a.ducks.w > 0. && PLACE == RAINIER) {   // the wake opens behind them
            float2 e = p - a.ducks.xy; float behind = -e.x * a.ducks.z, back = max(behind, 0.), arm = abs(e.y) - back * .085; float wake = step(0., behind) * exp(-back / 130.) * exp(-arm * arm / (3. + back * .04)); off.y += wake * 9.; ring.z += wake * .5;
        }
        if (a.ducks.w > 0. && PLACE == TETONS) { float2 e = p - a.ducks.xy; float back = max(-e.x * a.ducks.z - 40., 0.), arm = abs(e.y) - 3. - back * .06, wake = step(0., -e.x * a.ducks.z - 40.) * exp(-back / 210.) * exp(-arm * arm / (3. + back * .03)); off.y += wake * 8.; ring.z += wake * .4; }
        if (PLACE == ZION) { float run = noiseT.sample(tile_, q * float2(.012, .05) + float2(0., t * .03)).r; off += float2(run - .5, (run - .5) * 2.2) * 26. * (.2 + deep); ring.z += smoothstep(.62, .72, run) * (.35 + .5 * smoothstep(40., 0., inside)) * smoothstep(4., 30., d); }   // it runs, and breaks over the shallows
        float reach = PLACE == TETONS ? 1.72 * d : 1.2 * d + .0035 * d * d; float2 from = float2(x + off.x, abs(SHORE - 1. - max(reach + off.y * (1. + deep * 1.6), 0.))), uv = onto(from, u) / a.size.xy; float smear = (1.2 + 7. * breeze) * deep * rough / 1600.;
        c = 0.; for (int k = -2; k <= 2; k++) c += aboveT.sample(smooth_, uv + float2(.25 * float(k), 1.7 * float(k)) * smear).rgb * (k == 0 ? .3 : abs(k) == 1 ? .22 : .13);
        float3 body = mix(a.dim.rgb, a.high.rgb, .55) * (night > .5 ? .5 : .72); c = mix(c, body, mix(.06, .42, deep * deep) * (1. - .25 * breeze));
        c = mix(c, a.mid.rgb, breeze * .22 * (1. - deep * .5));
        float crest = rip.y * 2.2 + long_ * .35; c += (a.low.rgb - c) * .5 * smoothstep(.62, .95, crest) * rough * (.25 + deep) * .4 + ring.z * .16;
        c *= 1. - .1 * smoothstep(.3, .9, -crest) * rough;
        // The path of the light on the water.
        float3 lamp = night > .5 ? a.moon.xyz : a.sun.xyz; float ahead = step(0., -lamp.z);
        if (ahead > 0. && lamp.y > 0.) {
            float over = (x - 800. - a.land.w * atan2(lamp.x, -lamp.z)) / (26. + 120. * deep), glint = smoothstep(.25, .8, rip.x * 1.6 + rip.y * 1.4 + long_ * .5);
            c += (night > .5 ? float3(.62, .7, .86) * a.moon.w : a.glow.rgb * a.glow.w) * exp(-over * over) * (glint * .75 + .1) * smoothstep(0., 10., d) * smoothstep(PLACE == TETONS ? .15 : .05, PLACE == TETONS ? .2 : .1, lamp.y);   // gone once the ridge has it
        }
        c = mix(c, a.fog.rgb, a.fog.w * .55 * exp(-d / 17.) * (.5 + noiseT.sample(tile_, float2(x * .0013 - t * .006, .4 + t * .002)).r));   // breath off the far edge
        float wet = PLACE == ZION ? inside : ground - y;
        if (PLACE == ZION) {   // more sky in it than an even mirror would have, its bed showing at the edges, and white where it breaks
            float2 w_ = float2((x - 800.) * 6., 10188.) / (y - 700.); float run = noiseT.sample(tile_, w_ * float2(.05, .016) + float2(0., t * .012)).r * .6 + noiseT.sample(tile_, w_ * float2(.13, .04) + float2(.3, t * .021)).g * .4, bed_ = noiseT.sample(tile_, w_ * .12).b;
            c = mix(c, mix(a.mid.rgb, a.high.rgb, .35) * (night > .5 ? 1. : .92), .42 * smoothstep(0., 40., wet)); c = mix(c, mix(a.dim.rgb, a.shade.rgb * float3(.8, .62, .5), .6) * (.85 + .4 * bed_), .6 * smoothstep(34., 0., wet));
            float line = smoothstep(.62, .65, noiseT.sample(tile_, w_ * float2(.022, .085) + float2(t * .003, t * .018)).g * .7 + run * .3), shallow = smoothstep(.3, .75, noiseT.sample(tile_, w_ * .011 + .2).b * .9 + .45 * smoothstep(30., 4., wet));
            c = mix(c, mix(a.lit.rgb, a.low.rgb, .4) * (night > .5 ? .9 : 1.), line * (.12 + .75 * shallow) * smoothstep(1., 8., wet));
        }
        else
        c = mix(c, a.dim.rgb * .8, .6 * exp(-max(wet, 0.) / 9.));
        if (PLACE != ZION) c = mix(c, mix(a.low.rgb, a.lit.rgb, .5), .22 * smoothstep(1.1, .2, abs(wet - 2.6 - 1.3 * sin(x * .05 + t * .8) - .8 * sin(x * .13 - t * 1.1))));
    }
    if (dry > 0.) {
        float into = (y - ground) / 120., mottle = noiseT.sample(tile_, p * float2(.0032, .011)).r - .5;
        float3 g = mix(a.leaf.rgb * .8, a.dim.rgb * .72, wash(saturate(into * 1.3 + .3 + mottle), 5., .12)); g = mix(g * float3(1.02, .92, .84), g, smoothstep(0., .08, into));
        if (PLACE == ZION) {   // sand and cobbles by the water, then red earth going to grass
            float2 w_ = float2((x - 800.) * 6., 10188.) / (y - 700.); float off_ = landward(p), spot = (noiseT.sample(tile_, w_ * float2(.03, .012)).r - .5) * mix(.25, 1., smoothstep(725., 830., y)), fleck = noiseT.sample(tile_, w_ * .15).g - .5; float light = a.leaf.w;
            float3 sand = mix(a.shade.rgb * float3(.74, .58, .5), a.lit.rgb * float3(.86, .68, .52), wash(saturate(light * .62 + spot * .8 + .1), 4., .12)), earth = mix(a.shade.rgb * float3(.52, .33, .28), a.lit.rgb * float3(.66, .42, .3), wash(saturate(light * .6 + spot + fleck * .5), 4., .12));
            sand *= 1. - .3 * smoothstep(.1, .16, fleck) + .14 * smoothstep(-.1, -.16, fleck); g = mix(sand, earth, smoothstep(.75, 1.15, off_ + spot * 1.4)); g = mix(g, mix(a.dim.rgb * .8, a.leaf.rgb * .8, wash(saturate(light * .5 + spot + .1), 4., .1)), smoothstep(1.1, 1.7, min(off_, 2.) + spot * 5. - .1) * .8); g *= mix(.7, 1., smoothstep(0., .12, off_));
        }
        c = mix(c, g, dry);
    }
    return float4(c, 1.);
}

// MARK: Grass and flowers

static float2 rooted(uint n, uint many, thread float& deep, thread float& own) {
    own = hash1(float(n) * .731 + .3); deep = (float(n) + hash1(float(n) * 1.9 + 4.)) / float(many);
    float x = fract(float(n) * .6180339 + own * .13) * 1700. - 50.;
    if (PLACE == ZION) return float2(x, 722. + 330. * pow(deep, 1.25));
    return float2(x, bank(x) + 1. + 215. * deep * (.35 + .65 * deep));
}
// Gusts cross the meadow as waves; each blade follows, a little late and in its own way.
static float bowed(float2 at, float own, float t, float gust, texture2d<float> noiseT) {
    float wave = noiseT.sample(tile_, float2(at.x * .00075 - t * .055, at.y * .0021 + t * .006), level(1.)).r, more = noiseT.sample(tile_, float2(at.x * .003 - t * .12, at.y * .006), level(1.)).g;
    return (smoothstep(.36, .72, wave) * .95 + (more - .5) * .5) * (.5 + .6 * gust) + .07 * sin(t * (2.6 + 2. * own) + own * 50.) - .08;
}
struct Blade { float4 position [[position]]; float3 color; };
vertex Blade vista_grass(uint v [[vertex_id]], uint n [[instance_id]], constant uint& many [[buffer(2)]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]], texture2d<float> noiseT [[texture(5)]]) {
    float deep, own; float2 at = rooted(n, many, deep, own); float t = u.clock.x, thick = noiseT.sample(tile_, at * float2(.0021, .006), level(1.)).b;
    float tall = mix(17., 50., deep) * (.45 + .75 * hash1(float(n) * 3.7)) * smoothstep(.22, .6, thick + .1), s = float(v / 2) / 5., side = v % 2 ? 1. : -1.;
    if (PLACE == TETONS) tall *= .72;
    if (PLACE == ZION) { float2 w_ = float2((at.x - 800.) * 6., 10188.) / (at.y - 700.); thick = mix(.62, noiseT.sample(tile_, w_ * float2(.03, .012), level(1.)).r, smoothstep(725., 830., at.y)); tall = mix(4., 58., saturate((at.y - 716.) / 320.)) * (.35 + .8 * hash1(float(n) * 3.7)) * smoothstep(.9, 1.8, min(landward(at), 2.) + (thick - .5) * 8. - .1) * smoothstep(.35, .6, landward(at)) * smoothstep(.6, 1.1, length((at - float2(1236., 905.)) / float2(120., 34.))); }
    if (PLACE == VALLEY) tall *= .8 * smoothstep(.5, .62, noiseT.sample(tile_, at * float2(.004, .009) + .13, level(1.)).g + .1 * own) * smoothstep(8., 26., at.y - bank(at.x));   // in clumps, with sand between
    float set = (hash1(float(n) * 5.3) - .5) * .9, bow = set * .7 + bowed(at, own, t, u.wind.x, noiseT);
    float r = bow * (.35 + .65 * s); float2 p = at + tall * s * float2(sin(r), -cos(r)); p.x += side * mix(.75, 1.9, deep) * (1. - s * s) * .8;
    float dry = step(.74, hash1(float(n) * 8.1 + 1.)), face = saturate(.35 + .5 * own + .5 * bow * sign(a.sun.x) * (PLACE == RAINIER ? 1. : a.more.w));
    float3 tip = mix(mix(a.leaf.rgb, a.lit.rgb, .16), a.lit.rgb * float3(.86, .78, .5), dry * .75), c = mix(a.dim.rgb * .8, tip, saturate(s * (.35 + .8 * face)) * (.45 + .55 * a.leaf.w));
    if (PLACE != RAINIER) {   // cured grass, with sage in it
        float3 straw = mix(float3(.93, .77, .43), float3(.8, .62, .34), own), sage = float3(.62, .68, .56); float bush = smoothstep(.5, .56, thick);
        float3 lit = a.lit.rgb * mix(straw, sage, bush) * (u.clock.z > .5 ? .6 : .95), dark = a.shade.rgb * mix(float3(.6, .45, .28), float3(.32, .4, .38), bush); c = mix(dark, lit, saturate(s * (.35 + .8 * face)) * (.3 + .7 * a.leaf.w));
    }
    c += a.glow.rgb * a.glow.w * .28 * s * s;   // light through it from behind
    return { pose(p, .5, u, a), c * mix(1.06, .84, deep) };
}
fragment float4 vista_blade(Blade in [[stage_in]]) { return float4(in.color, 1.); }

struct Petal { float4 position [[position]]; float2 on; float3 color; float kind [[flat]], own [[flat]], light [[flat]]; };
vertex Petal vista_flower(uint v [[vertex_id]], uint n [[instance_id]], constant uint& many [[buffer(2)]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]], texture2d<float> noiseT [[texture(5)]]) {
    float deep, own; float2 at = rooted(n * 3 + 1, many * 3, deep, own); float patch_ = noiseT.sample(tile_, at * float2(.0016, .004) + .21, level(2.)).g, pick = saturate(patch_ * 1.9 - .45 + (own - .5) * .5);
    float kind = pick < .42 ? 0. : pick < .62 ? 1. : pick < .8 ? 2. : 3., tall = mix(16., 42., deep) * (.7 + .5 * hash1(float(n) * 2.3)), size = mix(2.6, 8.6, deep) * (.75 + .45 * own) * smoothstep(.36, .5, noiseT.sample(tile_, at * float2(.0024, .0065) + .6, level(1.)).a);
    if (PLACE == TETONS) { kind = own < .6 ? 2. : 3.; size *= .72 * step(.4, patch_); }
    if (PLACE == VALLEY) { kind = 2.; size *= .62 * step(.6, patch_) * smoothstep(12., 30., at.y - bank(at.x)); }
    if (PLACE == ZION) { kind = 2.; float near_ = saturate((at.y - 700.) / 320.); size *= smoothstep(1.3, 1.9, landward(at)) * step(.62, patch_) * .7 * near_; tall *= near_; }
    float r = (hash1(float(n) * 5.3) - .5) * .4 + bowed(at, own, u.clock.x, u.wind.x, noiseT) * .8; float2 top = at + tall * float2(sin(r), -cos(r));
    float2 on = float2(v & 1 ? 1. : -1., v & 2 ? 1. : -1.), s = on * size * (kind == 0. ? float2(.62, 1.55) : kind == 1. ? float2(.85, 1.) : float2(.72)); float turn = r * .8;
    float3 c = PLACE == ZION || PLACE == VALLEY ? mix(float3(.98, .82, .25), float3(.9, .5, .24), step(.8, own)) : PLACE == TETONS ? (kind == 2. ? float3(.97, .8, .22) : float3(.6, .48, .8)) : kind == 0. ? mix(float3(.38, .34, .74), float3(.58, .5, .87), own) : kind == 1. ? mix(float3(.86, .26, .16), float3(.95, .45, .2), own) : kind == 2. ? float3(.98, .96, .92) : float3(.72, .5, .82);
    float bright = .5 + .5 * a.leaf.w; c = u.clock.z > .5 ? mix(c * a.lit.rgb * .62, a.dim.rgb, .3) : c * mix(a.shade.rgb, a.lit.rgb, bright) * 1.04;
    return { pose(top + float2(s.x * cos(turn) - s.y * sin(turn), s.x * sin(turn) + s.y * cos(turn)), .5, u, a), on, c, kind, own, bright };
}
fragment float4 vista_petal(Petal in [[stage_in]]) {
    float2 q = in.on; float a = 0., tone = 1., soft = fwidth(q.x) * .9;
    if (in.kind == 0.) {   // lupine: whorls of small hoods, closing toward the top
        float up = .5 - q.y * .5, row = up * 8., k = floor(row), wide = mix(.95, .22, up * up), many = 3.; float2 e = float2((q.x / wide + 1.) * .5 * many + fract(k * .5), fract(row)) ; float2 o = float2(fract(e.x) - .5, e.y - .5);
        a = smoothstep(.52, .4, length(o * float2(1., .95))) * step(abs(q.x), wide) * step(.03, up) * step(up, .985); tone = .8 + .45 * step(o.y, -.02) * (1. - up * .4) + .16 * up;
    } else if (in.kind == 1.) {   // paintbrush: ragged bracts, spread like a hand
        for (int i = 0; i < 7; i++) { float r = (float(i) - 3.) * .3; float2 d = float2(sin(r), -cos(r)); float2 e = q - float2(0., .75); float l = dot(e, d), w = abs(dot(e, float2(-d.y, d.x))), len = 1.5 - .1 * abs(float(i) - 3.); float s = smoothstep(.17 * sin(saturate(l / len) * 3.14) + soft * .5, .17 * sin(saturate(l / len) * 3.14) - soft, w) * step(0., l) * step(l, len); if (s > a) { a = s; tone = .82 + .28 * float(i % 2) + .2 * l / len; } }
    } else {   // daisies: petals round a yellow eye
        float r = length(q * float2(1., 1.25)), t = atan2(q.y * 1.25, q.x) + in.own * 6., many = in.kind == 2. ? 8. : 13., edge = .62 + .34 * abs(cos(t * many * .5)); a = smoothstep(edge + soft, edge - soft, r); tone = .84 + .18 * r;
        float eye = smoothstep(.3 + soft, .3 - soft, r); return float4(mix(in.color * tone, float3(.95, .75, .25) * dot(in.color, float3(.4)) , eye) * a, a);
    }
    return float4(in.color * tone * a, a);
}

// MARK: Company

static float limb(float2 p, float2 a, float2 b, float r0, float r1) { float2 d = b - a, e = p - a; float k = saturate(dot(e, d) / dot(d, d)); return length(e - d * k) - mix(r0, r1, k); }
struct Body { float4 position [[position]]; float2 on; };
// A square with its foot on the ground at `box.xy`, as many units to a side as its last number says.
vertex Body vista_body(uint v [[vertex_id]], constant float4& box [[buffer(2)]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]]) {
    float2 on = float2(v & 1 ? 1. : -1., v & 2 ? 0.1 : -1.9); return { pose(box.xy + on * box.w * .5, .5, u, a), on * float2(box.z, -1.) };
}
static void add(thread float4& c, float d, float w, float3 color) { float s = smoothstep(w, -w, d); c = mix(c, float4(color, 1.), s); }
static float3 dressed(float3 color, float light, constant Look& u, constant Air& a) { return u.clock.z > .5 ? color * mix(a.shade.rgb, a.lit.rgb, light * .5) * .8 : color * mix(a.shade.rgb, a.lit.rgb, light) * 1.02; }

// Someone out walking, facing +x, with a pack and a stick. The knees bend as they should.
fragment float4 vista_walker(Body in [[stage_in]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]]) {
    float2 p = in.on; float w = fwidth(p.y) * .8, go = a.walker.z == 0. ? 0. : 1., s = a.walker.w, t = u.clock.x; float4 c = 0.;
    float breathing = go > 0. ? .022 * abs(sin(s)) : .006 * sin(t * 1.6), light = saturate(.5 + .5 * a.leaf.w * (.4 + sign(a.walker.z + .001) * a.sun.x + a.sun.z * .5));
    float2 hip = float2(0., .84 + breathing), neck = float2(.07 * go + .015, 1.42 + breathing); float3 cloth = dressed(float3(.24, .28, .38), light, u, a), coat = dressed(float3(.8, .27, .18), light, u, a), coat2 = coat * .74, skin = dressed(float3(.72, .5, .38), light, u, a), bag = dressed(float3(.38, .5, .34), light, u, a);
    for (int i = 1; i >= 0; i--) {   // the far side first
        float q = s + float(i) * 3.1416, swing = go * sin(q) * .46 + (1. - go) * (i ? -.06 : .1), bend = go * (.12 + .62 * smoothstep(-.2, 1., cos(q))) + .03; float shade = i ? .72 : 1.;
        float2 knee = hip + .42 * float2(sin(swing), -cos(swing)), foot = knee + .41 * float2(sin(swing - bend), -cos(swing - bend));
        add(c, limb(p, hip, knee, .1, .075), w, cloth * shade); add(c, limb(p, knee, foot, .075, .05), w, cloth * shade); add(c, limb(p, foot + float2(-.02, .02), foot + float2(.12, .0), .05, .035), w, dressed(float3(.35, .24, .17), light, u, a) * shade);
        float arm = go * -sin(q) * .5 + (1. - go) * .25 + .15; float2 elbow = neck + float2(-.02, -.1) + .27 * float2(sin(arm), -cos(arm)), hand = elbow + .25 * float2(sin(arm + .75), -cos(arm + .75));
        if (i == 0) {
            add(c, limb(p, hip + float2(0., .02), neck + float2(-.01, -.1), .135, .15), w, coat); add(c, limb(p, hip + float2(.07, .06), neck + float2(.07, -.14), .06, .07), w, coat * 1.16);
            float2 e = p - (neck + float2(-.24, -.24)); add(c, length(max(abs(e) - float2(.075, .2), 0.)) - .06, w, bag); add(c, length(max(abs(e - float2(-.01, .27)) - float2(.05, .01), 0.)) - .045, w, dressed(float3(.85, .72, .45), light, u, a)); add(c, length(max(abs(e - float2(-.09, -.06)) - float2(.01, .09), 0.)) - .035, w, bag * .78);
        }
        float2 tipped = hand + float2(.1 + .1 * go * sin(q), -.0); if (i == 0) add(c, limb(p, float2(hand.x + .02, hand.y + .1), float2(tipped.x + .06, .0 + go * .06 * max(0., cos(q))), .013, .011), w, dressed(float3(.4, .32, .25), light, u, a));
        add(c, limb(p, neck + float2(-.02, -.1), elbow, .065, .052), w, i ? coat2 : coat * .92); add(c, limb(p, elbow, hand, .052, .04), w, i ? coat2 : coat * .92); add(c, length(p - hand) - .045, w, skin);
    }
    float look = go > 0. ? 0. : .02; float2 head = neck + float2(.03 + look, .15); add(c, limb(p, neck, head, .05, .05), w, skin * .85); add(c, length((p - head) * float2(1.08, .95)) - .105, w, skin); add(c, length((p - head - float2(-.035, .02)) * float2(1., 1.)) - .1, w, dressed(float3(.3, .2, .15), light, u, a) + 0.);
    add(c, length((p - head - float2(.035, -.015)) * float2(1.2, 1.)) - .08, w, skin);
    float3 straw = dressed(float3(.93, .86, .7), light, u, a); add(c, limb(p, head + float2(-.2, .055), head + float2(.21, .075), .022, .02), w, straw * .85); add(c, max(length((p - head - float2(0., .07)) * float2(1., .9)) - .115, -(p.y - head.y - .06)), w, straw);
    return c;
}

// A tent with a lamp in it, and someone sitting out by a small fire.
fragment float4 vista_camp(Body in [[stage_in]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]], texture2d<float> noiseT [[texture(5)]]) {
    float2 p = in.on; float w = fwidth(p.y) * .8, t = u.clock.x; float4 c = 0.; float flick = .8 + .2 * sin(t * 9.) * sin(t * 5.3 + 1.) + .12 * sin(t * 17.);
    float2 fire = float2(-.42, .06);
    float2 q = p - float2(.3, 0.); float tent = max(abs(q.x) * .86 + q.y * (.72 + .12 * q.y) - .4, -q.y); float in_ = exp(-length(q - float2(-.02, .1)) * 3.4);
    add(c, tent, w, mix(float3(.55, .25, .1), float3(1., .78, .42), saturate(in_ * 1.5))); add(c, max(tent, -(q.x - .1 - q.y * .12)), w, float3(.42, .19, .1) + float3(.35, .2, .08) * in_);
    add(c, abs(q.x + .02) - .006 - max(0., .3 - q.y) * .1 + step(.5, q.y) + step(q.y, 0.), w, float3(1., .87, .58));
    float3 ink = a.dim.rgb * (PLACE == ZION || PLACE == VALLEY ? .12 : .55) + float3(.24, .11, .04) * flick; add(c, limb(p, float2(-.7, .1), float2(-.68, .3), .07, .06), w, ink); add(c, length(p - float2(-.665, .42)) - .055, w, ink * 1.1); add(c, limb(p, float2(-.69, .09), float2(-.57, .18), .042, .035), w, ink); add(c, limb(p, float2(-.57, .18), float2(-.55, .02), .034, .028), w, ink); add(c, limb(p, float2(-.67, .29), float2(-.55, .22), .028, .024), w, ink * 1.3);
    add(c, limb(p, fire + float2(-.07, -.03), fire + float2(.07, -.015), .016, .016), w, float3(.2, .1, .06)); add(c, limb(p, fire + float2(-.06, -.01), fire + float2(.06, -.035), .016, .014), w, float3(.24, .12, .07));
    float2 f = p - fire; float lick = noiseT.sample(tile_, float2(f.x * .35, f.y * .3 - t * .22)).r - .5; float tall = .17 * flick, flame = (abs(f.x + lick * f.y * 1.6) - .05 * (1. - f.y / tall) * smoothstep(-.03, .03, f.y)) + step(tall, f.y) + step(f.y, -.02);
    add(c, flame, w * 1.6, mix(float3(1., .86, .42), float3(1., .42, .1), saturate(f.y / tall)));
    float spark = 0.; for (int i = 0; i < 6; i++) { float k = fract(t * (.23 + .05 * float(i)) + hash1(float(i) + 2.)); float2 at = fire + float2(.05 * sin(t * 1.3 + float(i) * 4.) * (1. + 3. * k) + .1 * k, .1 + k * 1.1); spark += exp(-sq(length(p - at) / .011)) * (1. - k); }
    float3 warm = float3(1., .5, .18) * (.42 * flick * exp(-length(f) * 4.6) + .12 * exp(-length(q - float2(0., .15)) * 4.)) * smoothstep(1., .8, max(abs(p.x), abs(p.y - .9))) + float3(1., .6, .25) * spark;
    return float4(c.rgb + warm, c.a);
}

fragment float4 vista_duck(Body in [[stage_in]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]]) {
    float2 p = in.on - float2(0., .1 + .012 * sin(u.clock.x * 2.1)); float w = fwidth(p.y) * .8; float4 c = 0.; float light = .4 + .5 * a.leaf.w;
    float body = max(length(p * float2(.62, 1.35) - float2(0., .16)) - .34, -p.y); add(c, limb(p, float2(-.42, .3), float2(-.66, .46), .13, .02), w, dressed(float3(.35, .27, .22), light, u, a)); add(c, body, w, dressed(float3(.62, .5, .4), light, u, a)); add(c, max(length((p - float2(-.1, .26)) * float2(.7, 1.5)) - .24, -p.y), w, dressed(float3(.45, .35, .28), light, u, a));
    add(c, limb(p, float2(.4, .25), float2(.5, .62), .13, .1), w, dressed(float3(.2, .42, .34), light, u, a)); add(c, length(p - float2(.54, .72)) - .15, w, dressed(float3(.16, .4, .33), light, u, a)); add(c, limb(p, float2(.66, .7), float2(.84, .66), .05, .03), w, dressed(float3(.9, .7, .28), light, u, a)); add(c, limb(p, float2(.36, .42), float2(.52, .44), .035, .035), w, dressed(float3(.95), light, u, a));
    return c;
}

// MARK: Leaves let go

vertex Blade vista_fall(uint v [[vertex_id]], uint n [[instance_id]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]]) {
    float own = hash1(float(n) * 1.7 + 2.), other = hash1(float(n) * 3.1 + 5.), t = u.clock.x * (.045 + .03 * own) + other * 9., go = fract(t), each = hash1(floor(t) * 7.7 + float(n));
    float2 p = PLACE == ZION ? float2(1330. + 270. * each, 330. + 300. * other) : float2(20. + 330. * each, 300. + 200. * other);
    p += float2((PLACE == ZION ? -1. : 1.) * go * (160. + 240. * own) * (.5 + .7 * u.wind.x) + 26. * sin(go * 17. + own * 40.), go * (PLACE == ZION ? 420. : 520.) + 9. * sin(go * 34. + own * 80.));
    float turn = go * 26. + own * 20., wide = abs(cos(go * 41. + other * 30.)) * .8 + .2, size = (3.2 + 2.6 * own) * smoothstep(0., .04, go) * smoothstep(1., .94, go); float2 on = v == 0 ? float2(-1.3, 0.) : v == 1 ? float2(0., .62) : v == 2 ? float2(0., -.62) : float2(1.3, 0.); on.y *= wide;
    float3 c = mix(a.shade.rgb * float3(.6, .36, .16), a.lit.rgb * mix(float3(.98, .7, .22), float3(.92, .5, .2), other), .25 + .75 * a.leaf.w * wide) * (u.clock.z > .5 ? .7 : 1.);
    return { pose(p + size * float2(on.x * cos(turn) - on.y * sin(turn), on.x * sin(turn) + on.y * cos(turn)), .5, u, a), c };
}

// MARK: Zion

// A great blue heron, fishing. `own`: 1 for its reflection, then how far down it has struck.
fragment float4 vista_heron(Body in [[stage_in]], constant float4& own [[buffer(3)]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]]) {
    float2 p = in.on; float t = u.clock.x, down = own.y; if (own.x > 0.) p.x += .05 * sin(p.y * 17. + t * 3.) * smoothstep(0., .5, p.y); float w = fwidth(in.on.y) * .8, light = u.clock.z > .5 ? 1.5 : saturate(.4 + .6 * a.leaf.w); float4 c = 0.;
    float3 slate = dressed(float3(.52, .6, .7), light, u, a), deep = dressed(float3(.32, .38, .5), light, u, a), pale = dressed(float3(.93, .92, .9), light, u, a), bill = dressed(float3(.93, .68, .28), light, u, a), leg = dressed(float3(.42, .36, .32), light, u, a);
    for (int i = 0; i < 2; i++) { float o = i ? .13 : -.03; add(c, limb(p, float2(.0 + o * .4, .72), float2(-.04 + o, .4), .035, .022), w, leg); add(c, limb(p, float2(-.04 + o, .4), float2(.03 + o, -.02), .018, .016), w, leg); }
    float2 chest = float2(.2, .92), crook = mix(float2(.36, 1.18), float2(.5, .82), down), nape = mix(float2(.23, 1.42), float2(.72, .46), down), head = mix(float2(.3, 1.56), float2(.82, .26), down), tip = head + mix(float2(.36, -.05), float2(.17, -.3), down);
    add(c, limb(p, float2(-.36, .66), float2(-.52, .5), .07, .02), w, deep); add(c, min(limb(p, float2(-.3, .72), float2(.08, .88), .13, .17), limb(p, float2(.08, .88), chest, .16, .1)), w, slate); add(c, limb(p, float2(-.4, .62), float2(.0, .82), .05, .1), w, deep);
    add(c, min(limb(p, chest, crook, .085, .05), min(limb(p, crook, nape, .05, .042), limb(p, nape, head, .042, .045))), w, mix(slate, pale, .45)); add(c, length((p - head) * float2(.8, 1.)) - .062, w, pale); add(c, limb(p, head + float2(.05, .0), tip, .028, .005), w, bill); add(c, limb(p, head + float2(-.0, .04), head + mix(float2(-.24, .0), float2(-.2, .16), down), .026, .008), w, deep * .6);
    if (own.x > 0.) c *= .4 * smoothstep(1.6, .2, p.y);
    return c;
}

// MARK: The Tetons

static float blend(float a, float b, float k) { float h = max(k - abs(a - b), 0.) / k; return min(a, b) - h * h * k * .25; }

// A horse from the side, facing +x. `own`: its coat, how far its head is down, chance, 1 for the picture of it in the dark.
fragment float4 vista_horse(Body in [[stage_in]], constant float4& own [[buffer(3)]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]]) {
    float2 p = in.on * 1.12; float w = fwidth(p.y) * .8, t = u.clock.x + own.z * 60., down = own.y; float4 c = 0.;
    float light = saturate(.45 + .55 * a.leaf.w * (.5 + .5 * a.sun.y)); float3 coat = own.x < .5 ? float3(.52, .27, .15) : own.x < 1.5 ? float3(.93, .87, .78) : float3(.33, .2, .15), hair = own.x < .5 ? float3(.16, .1, .09) : own.x < 1.5 ? float3(.72, .63, .52) : float3(.12, .09, .1);
    float3 lit = dressed(coat, light, u, a), dark = dressed(coat * .6, light, u, a), mane = dressed(hair, light, u, a);
    float shift = .012 * sin(t * .5), lazy = .05 * smoothstep(.2, .8, sin(t * .21));
    for (int i = 1; i >= 0; i--) {   // the far legs first
        float3 leg = i ? dark * .8 : dark * 1.12; float o = i ? .1 : 0.;
        float2 stifle = float2(-.42 + o * .6, .62), hock = float2(-.56 + o + lazy * float(i), .36), pastern = float2(-.52 + o + lazy * float(i), .09); add(c, limb(p, stifle, hock, .13, .055), w, leg); add(c, limb(p, hock, pastern, .048, .032), w, leg); add(c, limb(p, pastern, pastern + float2(.035, -.055), .036, .045), w, mane * .9);
        float2 elbow = float2(.36 + o * .5, .6), knee = float2(.37 + o * .9 + .03 * down, .34), foot = float2(.355 + o + .05 * down, .09); add(c, limb(p, elbow, knee, .09, .05), w, leg); add(c, limb(p, knee, foot, .043, .03), w, leg); add(c, limb(p, foot, foot + float2(.035, -.055), .035, .045), w, mane * .9);
    }
    // The neck swings from the withers; the head hangs from it.
    float2 withers = float2(.4, .86), poll = mix(float2(.74, 1.3), float2(.88, .4), down) + float2(shift, 0.), nose = poll + mix(float2(.27, -.2), float2(.1, -.33), down);
    float swish = .16 * sin(t * 1.7) * smoothstep(.1, .8, sin(t * .37)); float2 dock = float2(-.62, .93), mid = float2(-.73 + swish * .3, .68), tip = float2(-.7 + swish, .32); add(c, min(limb(p, dock, mid, .035, .065), limb(p, mid, tip, .065, .02)), w, mane);
    float body = blend(limb(p, float2(-.4, .8), float2(.33, .78), .225, .2), length((p - float2(-.43, .83)) * float2(1., 1.02)) - .225, .1); body = blend(body, length(p - float2(.36, .8)) - .215, .1);
    float neck = limb(p, withers + float2(-.02, -.02), poll + float2(-.02, .0), .17, .078); float all = blend(body, neck, .14); float head = blend(limb(p, poll, mix(poll, nose, .45), .083, .085), limb(p, mix(poll, nose, .45), nose, .078, .05), .04);
    float top = saturate((p.y - .62) * 2.6 - .1), round_ = wash(saturate(top * .8 + .25 - saturate((-all - .1) * -1.2) * .35), 3., .12); add(c, all, w, mix(dark, lit, round_)); add(c, head, w, mix(dark, lit, .72));
    add(c, limb(p, mix(poll, nose, .8), nose, .05, .044), w, mix(mane, lit, own.x < 1.5 && own.x > .5 ? .6 : .25)); float flick = .02 * step(.97, sin(t * .9)); add(c, limb(p, poll + float2(-.0, .06), poll + float2(.015 - flick, .165), .034, .008), w, lit * .92);
    float2 along = normalize(poll - withers), over = float2(-along.y, along.x); add(c, limb(p, withers + over * .15 + along * .06, poll + over * .07 + float2(0., .03), .045, .04), w, mane); add(c, limb(p, poll + float2(.03, .06), poll + (nose - poll) * .3 + float2(.02, .02), .03, .018), w, mane);
    add(c, length(p - mix(poll, nose, .3) - over * .015) - .012, w * .8, float3(.05, .04, .05));
    if (PLACE == VALLEY) {   // a saddle, and by day someone in it
        float3 hide = dressed(float3(.4, .22, .13), light, u, a), wool = dressed(float3(.75, .2, .16), light, u, a); float sway = .008 * sin(t * .8);
        add(c, limb(p, float2(-.2, .96), float2(.17, .95), .075, .07), w, wool); add(c, limb(p, float2(-.13, 1.03), float2(.1, 1.02), .045, .045), w, hide); add(c, limb(p, float2(.13, 1.02), float2(.15, 1.1), .03, .022), w, hide);
        if (own.w > 0.) {
            float3 jean = dressed(float3(.25, .32, .48), light, u, a), coat_ = dressed(float3(.86, .74, .55), light, u, a), skin = dressed(float3(.6, .38, .26), light, u, a), felt = dressed(float3(.2, .15, .14), light, u, a); float2 seat = float2(-.03, 1.1), neck_ = float2(-.01 + sway, 1.5), head_ = float2(.02 + sway, 1.62), hand = float2(.24, 1.16);
            add(c, limb(p, seat, float2(.17, .9), .085, .065), w, jean); add(c, limb(p, float2(.17, .9), float2(.11, .62), .06, .042), w, jean * .92); add(c, limb(p, float2(.09, .59), float2(.2, .585), .035, .026), w, felt);
            add(c, limb(p, hand, poll + (nose - poll) * .8, .006, .006), w, hide * .8);
            add(c, limb(p, seat, neck_ - float2(0., .09), .095, .115), w, coat_); add(c, limb(p, neck_ - float2(.0, .1), float2(.08, 1.2), .05, .04), w, coat_ * .84); add(c, limb(p, float2(.08, 1.2), hand, .04, .03), w, coat_ * .84); add(c, length(p - hand) - .032, w, skin);
            add(c, limb(p, neck_, head_, .042, .042), w, skin * .85); add(c, length((p - head_) * float2(1.1, .95)) - .076, w, skin); add(c, limb(p, head_ + float2(-.15, .05), head_ + float2(.16, .045), .014, .012), w, felt); add(c, max(length((p - head_ - float2(0., .07)) * float2(1.05, .85)) - .082, -(p.y - head_.y - .045)), w, felt * 1.15);
        }
    }
    return c;
}

// Someone in a red canoe, going +x. Below it, upside down, what the water shows of it.
fragment float4 vista_canoe(Body in [[stage_in]], constant float4& own [[buffer(3)]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]]) {
    float2 p = in.on; float t = u.clock.x; if (own.x > 0.) p.x += .03 * sin(p.y * 26. + t * 2.2) * smoothstep(0., .5, p.y); p.y -= .008 * sin(t * 1.4) * (own.x > 0. ? -1. : 1.);
    float w = fwidth(p.y) * .8, light = saturate(.45 + .55 * a.leaf.w * (.5 + .5 * a.sun.y)), s = a.more.z; float4 c = 0.;
    float reach = cos(s), dip = sin(s), lean = .05 * reach; float2 hip = float2(-.16, .13), neck = hip + float2(.06 + lean, .33), head = neck + float2(.03, .1); bool wet = dip < 0.;
    float2 blade = float2(.17 + .27 * reach, wet ? -.05 : .1 + .12 * dip), grip = neck + float2(.13 + .08 * reach, .03), low = mix(grip, blade, .55);
    float3 coat = dressed(float3(.96, .72, .3), light, u, a), skin = dressed(float3(.72, .5, .38), light, u, a), red = dressed(float3(.8, .2, .14), light, u, a), wood = dressed(float3(.72, .52, .3), light, u, a);
    add(c, limb(p, hip, neck - float2(0., .04), .085, .09), w, coat); add(c, limb(p, neck, head, .03, .03), w, skin); add(c, length(p - head - float2(.005, .02)) - .062, w, skin); add(c, limb(p, head + float2(-.12, .05), head + float2(.13, .055), .013, .012), w, dressed(float3(.86, .74, .5), light, u, a)); add(c, max(length(p - head - float2(0., .055)) - .066, -(p.y - head.y - .05)), w, dressed(float3(.9, .78, .54), light, u, a));
    add(c, limb(p, grip, blade, .012, .012), w, wood); add(c, limb(p, mix(grip, blade, .74), blade, .02, .034), w, wood * .92); add(c, limb(p, neck - float2(0., .05), grip, .034, .026), w, coat * .85); add(c, limb(p, neck - float2(0., .07), low, .036, .026), w, coat * .94);
    add(c, limb(p, float2(.36, .12), float2(.5, .13), .07, .05), w, dressed(float3(.38, .5, .34), light, u, a));
    float x = abs(p.x), rim = .12 + .11 * smoothstep(.55, .97, x) * x, keel = -.01 + .2 * smoothstep(.72, .985, x); float hull = max(max(p.y - rim, keel - p.y), x - .97);
    add(c, hull, w, mix(red * .68, red, smoothstep(.035, .05, p.y - keel))); add(c, abs(p.y - rim) - .008 + step(.965, x), w, wood);
    if (own.x > 0.) c *= .42 * smoothstep(.75, .1, p.y); else if (wet) c = max(c, float4(1., 1., 1., 1.) * .5 * smoothstep(.09, .02, length((p - float2(blade.x, -.02)) * float2(1., 3.5))));
    return c;
}

// The Moulton barn on Mormon Row, seen across the water and a little from the side. Corners are given going round to the right.
static float beyond(float2 p, float2 a, float2 b) { float2 d = normalize(b - a); return dot(p - a, float2(-d.y, d.x)); }
static float four(float2 p, float2 a, float2 b, float2 c, float2 d) { return max(max(beyond(p, a, b), beyond(p, b, c)), max(beyond(p, c, d), beyond(p, d, a))); }
fragment float4 vista_barn(Body in [[stage_in]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]]) {
    float2 p = in.on * 1.04; float w = fwidth(p.y) * .7, lamp = a.more.y; float4 c = 0.; bool night = u.clock.z > .5; float3 sun = night ? a.moon.xyz : a.sun.xyz, warm = float3(1., .7, .3);
    // Three ways to face: the gable, the long side, and the roof over it.
    float front = saturate(.22 + a.leaf.w * .85 * saturate(dot(sun, float3(.45, .2, .87)))), flank = saturate(.16 + a.leaf.w * .8 * saturate(dot(sun, float3(-.87, .2, .45)))), above = saturate(.25 + a.leaf.w * .8 * saturate(dot(sun, float3(-.6, .72, .35))));
    float plank = hash1(floor(p.x * 46.) + 90.), logs = fract(p.y * 21.), course = fract(p.y * 34.), shingle = hash2(floor(float2(p.x * 40. + floor(p.y * 34.) * .37, p.y * 34.)));
    float3 boards = dressed(float3(.72, .44, .24) * (.78 + .34 * plank), front, u, a), beams = dressed(float3(.78, .52, .3) * (logs < .24 ? .62 : 1.), front, u, a), side = dressed(float3(.5, .42, .36) * (logs < .28 ? .55 : 1.), flank, u, a), roof = dressed(float3(.6, .52, .46) * (.86 + .22 * shingle) * (course < .2 ? .82 : 1.), above, u, a);
    float2 peak = float2(.342, .725), kneeR = float2(.505, .57), eaveR = float2(.583, .34), kneeL = float2(.165, .57), eaveL = float2(.083, .345), ridgeB = float2(-.354, .69), kneeB = float2(-.475, .555), eaveB = float2(-.52, .345);
    add(c, four(p, float2(-1., .23), float2(-.44, .21), float2(-.44, -.03), float2(-1., -.03)), w, side);
    float lower = min(four(p, float2(-.44, .21), eaveL, float2(.2, -.03), float2(-.44, -.03)), min(four(p, eaveL, eaveR, float2(.583, -.03), float2(.083, -.03)), four(p, eaveR, float2(1., .225), float2(1., -.03), float2(.4, -.03)))); add(c, lower, w, beams * (p.x > .583 ? .84 : 1.));   // laid over one another, so no seam shows
    float gable = max(max(beyond(p, kneeL, peak), beyond(p, peak, kneeR)), max(max(beyond(p, kneeR, eaveR), beyond(p, eaveL, kneeL)), .335 - p.y)); add(c, gable, w, boards);
    add(c, four(p, float2(-1.03, .235), eaveB, eaveL + float2(.02, 0.), float2(-.44, .205)), w, roof * .94);
    add(c, four(p, kneeB, kneeL, eaveL, eaveB), w, roof * .66); add(c, four(p, ridgeB, peak, kneeL, kneeB), w, roof);
    add(c, four(p, eaveR + float2(-.01, .02), float2(1.05, .245), float2(1.03, .185), eaveR + float2(-.01, -.045)), w, roof * .8);
    float trim = min(min(limb(p, eaveL, kneeL, .009, .009), limb(p, kneeL, peak, .009, .009)), min(limb(p, peak, kneeR, .009, .009), limb(p, kneeR, eaveR, .009, .009))); trim = min(trim, min(limb(p, eaveR, float2(1.03, .222), .011, .011), limb(p, eaveL, float2(-.44, .205), .011, .011))); add(c, trim, w, roof * .55);
    float2 d = abs(p - float2(.335, .48)) - float2(.042, .052); add(c, max(d.x, d.y), w, mix(boards * .3, warm, lamp)); d = abs(p - float2(.32, .09)) - float2(.062, .12); add(c, max(d.x, d.y), w, mix(beams * .28, warm * (.8 + .4 * smoothstep(.2, 0., p.y)), lamp));
    for (int k = 0; k < 2; k++) { d = abs(p - float2(k ? .52 : .12, .19)) - float2(.03, .032); add(c, max(d.x, d.y), w, mix(beams * .28, warm, lamp * .9)); }
    float3 glow = warm * lamp * (.34 * exp(-length((p - float2(.32, .02)) * float2(1., 1.5)) * 4.) + .1 * exp(-length(p - float2(.33, .48)) * 7.)) * smoothstep(1., .7, max(abs(in.on.x), abs(in.on.y - .9)));
    return float4(c.rgb + glow, c.a);
}

// MARK: Stones

struct Facet { float4 position [[position]]; float3 color [[flat]]; };
vertex Facet vista_stone(uint v [[vertex_id]], const device Twig* twigs [[buffer(2)]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]]) {
    Twig w = twigs[v]; float3 lamp = u.clock.z > .5 ? a.moon.xyz : a.sun.xyz; float light = saturate(dot(w.face.xyz, lamp) * .8 + .25) * a.leaf.w, k = floor(light * 4. + .5) / 4.;
    float3 c = mix(a.shade.rgb * float3(.5, .52, .56) * (.75 + .4 * w.face.y), a.lit.rgb * float3(.74, .7, .66), k * .85) * (.9 + .2 * w.face.w);
    if (PLACE == ZION) c = mix(a.shade.rgb * float3(.62, .42, .38) * (.8 + .4 * w.face.y), a.lit.rgb * float3(.84, .56, .42), k * .9) * (.88 + .24 * w.face.w);
    if (PLACE == VALLEY) c = mix(a.shade.rgb * float3(.6, .35, .3) * (.8 + .4 * w.face.y), a.lit.rgb * float3(.9, .54, .38), k * .9) * (.88 + .24 * w.face.w);
    if (PLACE != RAINIER && u.clock.z > .5) c *= .72;
    if (w.at.z > 0.) c = mix(a.shade.rgb * float3(.52, .47, .46), a.lit.rgb * float3(.78, .72, .64), k * (u.clock.z > .5 ? .35 : 1.)) * (.8 + .3 * w.face.w);   // old wood
    return { pose(w.at.xy, .5, u, a), c };
}
fragment float4 vista_facet(Facet in [[stage_in]]) { return float4(in.color, 1.); }

// MARK: The whole

fragment float4 vista_show(Flat in [[stage_in]], constant Look& u [[buffer(0)]], constant Air& a [[buffer(1)]], texture2d<float> wholeT [[texture(0)]], texture2d<float> noiseT [[texture(5)]]) {
    float2 uv = in.position.xy / a.size.xy, p = units(in.position.xy, u); float shown = u.clock.y;
    if (shown < 1.) {   // comes in on the wind, as the paintings do
        float lead = p.x / 1600. * .55 + noiseT.sample(tile_, p * float2(.0004, .0009)).r * .9 - .25; shown = smoothstep(lead * .7, lead * .7 + .3, shown);
        if (shown <= 0.) return 0.;
    }
    float3 c = wholeT.sample(soft_, uv, level(0.)).rgb, soft = wholeT.sample(soft_, uv, level(4.)).rgb * .5 + wholeT.sample(soft_, uv, level(5.5)).rgb * .5;
    float over = smoothstep(.72, 1.1, dot(soft, float3(.4, .4, .2))) * (u.clock.z > .5 ? 0. : .22) + (u.clock.z > .5 ? .13 : 0.); c += soft * soft * over * (u.clock.z > .5 ? 1. : .35);
    float2 v = uv - .5; c *= 1. - .22 * smoothstep(.25, .85, dot(v, v) * 1.7);
    return float4(c + (hash2(in.position.xy) - .5) / 200., 1.) * shown;
}
