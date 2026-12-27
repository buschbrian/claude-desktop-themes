// A place drawn live by vista.metal, with a real sun and moon crossing real ground. Everything that is decided once a frame is here:
// where the light stands, what color it is, and where those who live there have got to.
import AppKit
import MetalKit
import simd

/// Must match Air in vista.metal.
struct Air {
    var sun = SIMD4<Float>(), moon = SIMD4<Float>(), high = SIMD4<Float>(), mid = SIMD4<Float>(), low = SIMD4<Float>(), lit = SIMD4<Float>(), shade = SIMD4<Float>(), fog = SIMD4<Float>(), glow = SIMD4<Float>()
    var leaf = SIMD4<Float>(), dim = SIMD4<Float>(), land = SIMD4<Float>(), bend = SIMD4<Float>(), size = SIMD4<Float>(), walker = SIMD4<Float>(), ducks = SIMD4<Float>()
}
struct Twig { var at, face: SIMD4<Float> }
struct Fir { var at, own: SIMD4<Float> }

/// Chance that comes out the same each time, so the trees stand where they stood.
struct Dice {
    var seed: UInt64
    mutating func roll(_ a: Float = 0, _ b: Float = 1) -> Float { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return a + (b - a) * Float(seed >> 40) / Float(1 << 24) }
}

/// The colors of one moment, by how high the sun stands.
private struct Hue {
    let at: Float, high, mid, low, lit, shade, fog, glow, leaf, dim: SIMD3<Float>, mist: Float, blaze: Float
    init(_ at: Float, _ c: [Int], mist: Float, blaze: Float) {
        let c = c.map { SIMD3(Float($0 >> 16), Float($0 >> 8 & 255), Float($0 & 255)) / 255 }
        self.at = at; high = c[0]; mid = c[1]; low = c[2]; lit = c[3]; shade = c[4]; fog = c[5]; glow = c[6]; leaf = c[7]; dim = c[8]; self.mist = mist; self.blaze = blaze
    }
}

@MainActor final class Vista {
    static let high: Float = 1040, day: Double = 720   // seconds from one sunrise to the next
    private static let hues = [   // high, mid, low, light, shade, mist, by the sun, green lit, green dim
        Hue(-7, [0x1b2f5e, 0x5267a1, 0xc99bab, 0x8a97c4, 0x43578f, 0x8792bf, 0xe89a86, 0x3d5a6b, 0x1c3143], mist: 0.8, blaze: 0.35),
        Hue(-1, [0x345a9b, 0x8f9ccb, 0xf4bda9, 0xff9a83, 0x5f74ac, 0xc3b1cc, 0xffab74, 0x60776f, 0x25414d], mist: 0.8, blaze: 0.8),
        Hue(4, [0x4a78bd, 0xb3bbe0, 0xffd2a6, 0xffcb98, 0x6886bd, 0xe0d0d2, 0xffc685, 0x8f9d62, 0x2c5151], mist: 0.72, blaze: 1),
        Hue(12, [0x4685c8, 0x98c3e8, 0xf5e2cb, 0xffeccf, 0x7099cb, 0xe6e4e8, 0xffdca6, 0x8fae6a, 0x2f5d54], mist: 0.6, blaze: 0.7),
        Hue(35, [0x3579c4, 0x84b9e6, 0xd9e9f2, 0xf6f5f1, 0x7ba4d6, 0xe2ecf4, 0xffffff, 0x83ad68, 0x33665a], mist: 0.42, blaze: 0),
        Hue(70, [0x2f72c0, 0x7cb4e4, 0xd3e6f2, 0xf3f4f3, 0x86aeda, 0xe4eef5, 0xffffff, 0x86b06a, 0x376b5c], mist: 0.34, blaze: 0)]
    private static let dark = [   // by how high the moon stands
        Hue(-6, [0x050a1c, 0x0d1c3e, 0x24406b, 0x5f7bab, 0x2a4474, 0x3a5686, 0x7f97c8, 0x2a4d58, 0x0e2231], mist: 0.62, blaze: 0),
        Hue(3, [0x070f27, 0x142a55, 0x37568a, 0x7f98c4, 0x274170, 0x44608f, 0x9db3dd, 0x2f535c, 0x0d2130], mist: 0.66, blaze: 0),
        Hue(25, [0x0a1534, 0x1a3565, 0x44669a, 0x8fa8d4, 0x1f3863, 0x587aa8, 0xb9cbec, 0x456f70, 0x12293a], mist: 0.62, blaze: 0),
        Hue(70, [0x0b1838, 0x1d3a6c, 0x4a6da1, 0x93add9, 0x213c69, 0x6283b0, 0xb9cbec, 0x4b7675, 0x142d3e], mist: 0.55, blaze: 0)]

    struct Facts: Decodable { let heading, wide, near, far, level, eye: Float, arc: [Float], ridge: [Float] }
    let facts: Facts, ground: [MTLTexture]
    private let device: MTLDevice, far, lay, lake, show, fir, stone, grass, flower, walker, camp, duck: MTLRenderPipelineState, front, free: MTLDepthStencilState
    private let kinds: [(MTLBuffer, Int)], woods: [(kind: Int, firs: MTLBuffer, count: Int, near: Bool)], stones: (MTLBuffer, Int)
    private struct Sheet { let size: SIMD2<Int>, leaving: Bool, far, above, whole, thick, depth: MTLTexture; var used: Double }
    private var sheets: [Sheet] = []

    static func has(_ name: String) -> Bool { folder(name) != nil }
    private static func folder(_ name: String) -> URL? {
        [Bundle.main.resourceURL?.appendingPathComponent("relief"), URL(fileURLWithPath: "relief")].compactMap { $0 }.first { FileManager.default.fileExists(atPath: $0.appendingPathComponent("\(name).json").path) }
    }

    init(_ name: String, stage: Stage) throws {
        guard let folder = Vista.folder(name) else { throw Trouble("No ground for \(name)") }
        let device = stage.device; self.device = device
        let facts = try JSONDecoder().decode(Facts.self, from: Data(contentsOf: folder.appendingPathComponent("\(name).json"))); self.facts = facts
        ground = try ["land.jpg", "far.png", "sun.jpg"].map { try Vista.picture(folder.appendingPathComponent("\(name)-\($0)"), stage, mips: $0 == "land.jpg") } + [Vista.line(facts.ridge.map { $0 / 900 }, device)]
        func pipe(_ from: String, _ to: String, thick: Bool = true, clear: Bool = false, _ format: MTLPixelFormat = .rgb10a2Unorm) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor(); d.vertexFunction = try stage.part(from); d.fragmentFunction = try stage.part(to)
            let c = d.colorAttachments[0]!; c.pixelFormat = format; d.rasterSampleCount = thick ? 4 : 1; if thick { d.depthAttachmentPixelFormat = .depth32Float }
            if clear { c.isBlendingEnabled = true; c.sourceRGBBlendFactor = .one; c.sourceAlphaBlendFactor = .one; c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha }
            return try stage.device.makeRenderPipelineState(descriptor: d)
        }
        far = try pipe("cover", "vista_far", thick: false); lay = try pipe("cover", "vista_lay"); lake = try pipe("cover", "vista_lake"); show = try pipe("cover", "vista_show", thick: false, clear: true, .bgra8Unorm)
        fir = try pipe("vista_fir", "vista_needle"); stone = try pipe("vista_stone", "vista_facet"); grass = try pipe("vista_grass", "vista_blade"); flower = try pipe("vista_flower", "vista_petal", clear: true)
        walker = try pipe("vista_body", "vista_walker", clear: true); camp = try pipe("vista_body", "vista_camp", clear: true); duck = try pipe("vista_body", "vista_duck", clear: true)
        func depth(_ on: Bool) throws -> MTLDepthStencilState {
            let d = MTLDepthStencilDescriptor(); d.depthCompareFunction = on ? .less : .always; d.isDepthWriteEnabled = on
            guard let s = stage.device.makeDepthStencilState(descriptor: d) else { throw Trouble("Metal is out of room") }; return s
        }
        front = try depth(true); free = try depth(false)
        func buffer<T: BitwiseCopyable>(_ all: [T]) throws -> MTLBuffer { guard let b = stage.device.makeBuffer(bytes: all, length: MemoryLayout<T>.stride * all.count) else { throw Trouble("Metal is out of room") }; return b }
        var dice = Dice(seed: 59)
        let grown = (0..<9).map { Vista.grow(&dice, full: $0 < 5 ? 1 : $0 < 6 ? 0.25 : 0.42, bare: $0 == 5) }   // five for near by, a dead one, three plainer ones for far off
        kinds = try grown.map { (try buffer($0), $0.count) }
        var stand: [Int: [Fir]] = [:], close: [Int: [Fir]] = [:]
        for row in 0..<3 {   // the far shore, in ranks, the farthest lost in mist
            for _ in 0..<[250, 210, 130][row] {
                let x = dice.roll(-20, 1620), middle = exp(-pow((x - 760) / 330, 2)), tall = [Float(92), 76, 58][row] * dice.roll(0.55, 1.2) * (1 - 0.3 * middle) * (0.82 + 0.18 * sin(x * 0.021 + Float(row) * 2))
                stand[6 + Int(dice.roll(0, 2.99)), default: []].append(Fir(at: [x, [Float(699), 701.5, 704][row] + dice.roll(-1.5, 1.5), tall, [Float(0.05), 0.1, 0.16][row] + dice.roll(0, 0.02)], own: [dice.roll(-0.02, 0.02), dice.roll(), [Float(0.48), 0.28, 0.13][row] * dice.roll(0.85, 1.1), dice.roll() < 0.5 ? 0 : 1]))
            }
        }
        for (x, tall) in [(12, 268), (58, 330), (101, 292), (137, 214), (176, 246), (214, 168), (249, 128), (290, 98), (322, 70), (618, 66), (640, 84), (1096, 62), (1282, 92), (1326, 126), (1361, 176), (1402, 226), (1441, 296), (1489, 262), (1531, 342), (1583, 300)] as [(Float, Float)] {
            stand[Int(dice.roll(0, 4.99)), default: []].append(Fir(at: [x + dice.roll(-5, 5), 705.5 + dice.roll(-1.5, 2), tall * dice.roll(0.94, 1.08), 0.3 + dice.roll(0, 0.1)], own: [dice.roll(-0.035, 0.035), dice.roll(), 0.16, dice.roll() < 0.5 ? 0 : 1]))
        }
        for (x, tall) in [(194, 150), (1306, 118)] as [(Float, Float)] { stand[5, default: []].append(Fir(at: [x, 706, tall, 0.42], own: [0.05, dice.roll(), 0.14, 0])) }
        for (x, y, tall, kind) in [(1622, 905, 640, 0), (1546, 893, 415, 3), (-14, 925, 560, 2), (62, 918, 300, 4)] as [(Float, Float, Float, Int)] { close[kind, default: []].append(Fir(at: [x, y, tall, 0.7], own: [dice.roll(-0.03, 0.03), dice.roll(), 0, 0])) }
        woods = try stand.sorted { $0.key < $1.key }.map { ($0.key, try buffer($0.value), $0.value.count, false) } + close.sorted { $0.key < $1.key }.map { ($0.key, try buffer($0.value), $0.value.count, true) }
        let rubble = Vista.rubble(&dice); stones = (try buffer(rubble), rubble.count)
    }

    /// Plain numbers from a picture, with no colors matched.
    private static func picture(_ file: URL, _ stage: Stage, mips: Bool) throws -> MTLTexture {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw Trouble("No picture at \(file.path)") }
        let deep = image.bitsPerComponent == 16, one = image.colorSpace?.numberOfComponents == 1, w = image.width, h = image.height, row = w * (deep ? 2 : one ? 1 : 4)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: deep ? .r16Unorm : one ? .r8Unorm : .rgba8Unorm, width: w, height: h, mipmapped: mips)
        let info = deep ? CGImageAlphaInfo.none.rawValue | CGBitmapInfo.byteOrder16Little.rawValue : one ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
        // Drawn in its own colors, so the numbers come through as they were kept.
        guard let space = image.colorSpace, let t = stage.device.makeTexture(descriptor: d), let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: deep ? 16 : 8, bytesPerRow: row, space: space, bitmapInfo: info), let data = c.data else { throw Trouble("No room for \(file.lastPathComponent)") }
        c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h)); t.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: data, bytesPerRow: row)
        if mips { stage.blur(t) }
        return t
    }
    private static func line(_ all: [Float], _ device: MTLDevice) throws -> MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r16Float, width: all.count, height: 1, mipmapped: false)
        guard let t = device.makeTexture(descriptor: d) else { throw Trouble("Metal is out of room") }
        t.replace(region: MTLRegionMake2D(0, 0, all.count, 1), mipmapLevel: 0, withBytes: all.map { Float16($0) }, bytesPerRow: all.count * 2); return t
    }

    // MARK: Growing things

    /// A subalpine fir, one high: a thin spire of short boughs, each hung with twigs.
    private static func grow(_ dice: inout Dice, full: Float, bare: Bool) -> [Twig] {
        var out: [Twig] = []
        func leaf(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ along: SIMD3<Float>, _ face: SIMD3<Float>, _ tone: Float) {
            // Seen from a little above, so what is nearer hangs lower.
            for (p, s) in [(a, along.x), (b, along.y), (c, along.z)] { out.append(Twig(at: [p.x, p.y - 0.14 * p.z, s, p.z], face: SIMD4(face, tone))) }
        }
        let bark = bare ? Float(0.75) : 0.2, thick: Float = bare ? 0.011 : 0.013
        for i in 0..<10 { let a = Float(i) / 10, b = Float(i + 1) / 10, wa = thick * (1.03 - a), wb = thick * (1.03 - b)
            leaf([-wa, a, 0], [wa, a, 0], [-wb, b, 0], .zero, [-0.4, 0.2, 0.8], bark); leaf([wa, a, 0], [wb, b, 0], [-wb, b, 0], .zero, [0.6, 0.2, 0.7], bark) }
        let lean = [dice.roll(0.75, 1.15), dice.roll(0.75, 1.15)], swell = dice.roll(0, 6), foot = dice.roll(0.035, 0.09), wide = dice.roll(0.125, 0.165)
        var down: Float = 0.012
        while down < 1 - foot {
            let count = bare ? 1 : max(3, Int((4.5 + 3 * down) * sqrt(full)))
            let turn = dice.roll(0, 6.28)
            for i in 0..<count {
                let r = turn + (Float(i) + dice.roll(-0.3, 0.3)) / Float(count) * 6.2832, dir = SIMD3<Float>(cos(r), 0, sin(r)), side = SIMD3<Float>(-sin(r), 0, cos(r))
                let reach = (0.007 + wide * pow(down, 0.78)) * dice.roll(0.62, 1.12) * lean[dir.x < 0 ? 0 : 1] * (1 + 0.14 * sin(down * 21 + swell)) * (bare ? 0.5 : 1), droop = dice.roll(0.3, 0.62) + 0.3 * down, from = 1 - down + dice.roll(-0.006, 0.006)
                let spot = { (s: Float) -> SIMD3<Float> in dir * (s * reach) + SIMD3(0, from - reach * droop * (s * 0.55 + s * s * 0.75 - s * s * s * 0.42), 0) }
                let face = normalize(dir + SIMD3(0, 0.75, 0)), tone = dice.roll(0.2, 0.8)
                if bare { leaf(spot(0) + [0, 0.004, 0], spot(0) - [0, 0.004, 0], spot(1), [0, 0, 1], face, 0.7); continue }
                // The bough itself, and under it the shaded mass that hangs down.
                let hang = SIMD3<Float>(0, -min(reach * 0.34, 0.03), 0), w = reach * 0.13
                leaf(spot(0) + side * w, spot(0) + hang, spot(0.62), [0, 0, 0.6], face, tone - 0.42); leaf(spot(0.1), spot(0.45) + hang * 1.1, spot(0.95), [0, 0.45, 0.95], face, tone - 0.3)
                leaf(spot(0) - side * w, spot(0) + side * w, spot(1.04), [0, 0, 1], face, tone + 0.1)
                let twigs = max(2, Int((3 + 7 * min(1, reach / 0.1)) * sqrt(full)))
                for k in 0..<twigs { for hand in [Float(-1), 1] {
                    let s = (Float(k) + dice.roll(0.25, 0.95)) / Float(twigs), long = reach * (0.46 - 0.24 * s) * dice.roll(0.75, 1.2), out_ = dir * 0.72 + side * hand * 0.75
                    let root = spot(s), tip = root + out_ * long + SIMD3(0, -long * dice.roll(0.22, 0.6), 0), half = dir * (reach * 0.055 / sqrt(full)) + SIMD3(0, 0.0016, 0)
                    leaf(root - half, root + half, tip, [s, s, min(1, s + 0.2)], normalize(out_ + SIMD3(0, 0.8, 0)), tone + dice.roll(-0.12, 0.22))
                } }
            }
            down += (0.0105 + 0.0125 * down) * dice.roll(0.8, 1.25) / full.squareRoot() * (bare ? 1.6 : 1)
        }
        return out
    }

    static func bank(_ x: Float) -> Float { 962 + 12 * sin(x / 187) + 7 * sin(x / 71 + 1) - 88 * exp(-pow((x - 1560) / 290, 2)) - 60 * exp(-pow((x + 10) / 270, 2)) }

    /// Stones along the water, in flat faces.
    private static func rubble(_ dice: inout Dice) -> [Twig] {
        var out: [Twig] = []
        for (x, wide, lift) in [(388, 30, 2), (430, 17, 4), (366, 13, 6), (742, 15, 3), (905, 34, 1), (948, 20, 4), (870, 14, 5), (1168, 24, 2), (1196, 13, 5)] as [(Float, Float, Float)] {
            let foot = bank(x) + lift + 3, high = wide * dice.roll(0.5, 0.72), n = 9, r = dice.roll(0, 1)
            func ring(_ out: Float, _ up: Float) -> [SIMD3<Float>] { (0..<n).map { i in let a = (Float(i) + r + dice.roll(-0.2, 0.2)) / Float(n) * 6.2832; return SIMD3(cos(a) * wide * out * dice.roll(0.86, 1.1), high * up * dice.roll(0.9, 1.1), sin(a) * wide * 0.7 * out) } }
            let low = ring(1, 0), middle = ring(0.95, 0.48), top = ring(0.52, 0.93), cap = SIMD3<Float>(wide * dice.roll(-0.1, 0.1), high * 1.04, 0)
            func face(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>) {
                var f = cross(b - a, c - a); guard length(f) > 0.001 else { return }; f = normalize(f); if dot(f, (a + b + c) / 3 - SIMD3(0, high * 0.3, 0)) < 0 { f = -f }
                guard f.z > -0.05 || f.y > 0.35 else { return }; let tone = dice.roll()
                for p in [a, b, c] { out.append(Twig(at: [x + p.x, foot - p.y + 0.22 * p.z, 0, 0], face: SIMD4(f, tone))) }
            }
            let order = (0..<n).sorted { low[$0].z < low[$1].z }
            for i in order { let j = (i + 1) % n; face(low[i], low[j], middle[i]); face(low[j], middle[j], middle[i]) }
            for i in order { let j = (i + 1) % n; face(middle[i], middle[j], top[i]); face(middle[j], top[j], top[i]); face(top[i], top[j], cap) }
        }
        return out
    }

    // MARK: One moment

    private static func hue(_ list: [Hue], _ at: Float) -> (Hue, Hue, Float) {
        let i = min(max(list.lastIndex { $0.at <= at } ?? 0, 0), list.count - 2), a = list[i], b = list[i + 1], k = min(max((at - a.at) / (b.at - a.at), 0), 1)
        return (a, b, k)
    }
    /// Where something stands in the sky, in degrees, from its hour and how far north it runs.
    private static func stands(_ hour: Float, _ north: Float) -> (turn: Float, height: Float) {
        let r = Float.pi / 180, lat = 46.77 * r, d = north * r, h = hour * r, up = asin(sin(lat) * sin(d) + cos(lat) * cos(d) * cos(h))
        return (atan2(-cos(d) * sin(h), sin(d) * cos(lat) - cos(d) * cos(h) * sin(lat)) / r, up / r)   // turn from north, by way of east
    }

    func air(_ look: Look, _ size: CGSize, time: Double, seed: UInt64) -> Air {
        var a = Air(); let night = look.clock.z > 0.5
        // A visit begins at first light or in the afternoon, and by night as the moon climbs or is about to set, so most see something turn.
        let start = (night ? [0.49, 0.72] : [0.045, 0.665])[Int(seed % 2)], gone = (start + time / Vista.day).truncatingRemainder(dividingBy: 1), s = Float(gone * 2 - 1), slow = 1.42 * s - 0.42 * s * s * s
        func ease(_ a: Float, _ b: Float, _ x: Float) -> Float { let k = min(max((x - a) / (b - a), 0), 1); return k * k * (3 - 2 * k) }
        // The sun rises behind the viewer, onto the face of the mountain, and sets in the picture. Both run farther north than they truly do, to clear the trees.
        let sun = Vista.stands(slow < 0 ? 98 * slow : 159 * slow, -2 + 36 * ease(-0.3, 0.42, s)), moon = Vista.stands(night ? -150 + 360 * Float(gone) : 180, 36), up = night ? moon.height : sun.height
        func way(_ at: (turn: Float, height: Float)) -> SIMD3<Float> { let t = (at.turn - facts.heading) * .pi / 180, h = at.height * .pi / 180; return [sin(t) * cos(h), sin(h), -cos(t) * cos(h)] }
        let (from, to, k) = Vista.hue(night ? Vista.dark : Vista.hues, up); func mix(_ of: (Hue) -> SIMD3<Float>) -> SIMD3<Float> { of(from) + (of(to) - of(from)) * k }
        let t = Float(time), own = Float(seed % 1000), wander = { (n: Float) in 0.5 + 0.5 * sin(t * 0.011 * n + own * n) }
        // One day ends with the sun down on the left and the next begins with it down on the right. Its glow goes out first, and then it goes round unseen.
        let edge = Float(min(gone, 1 - gone)), under = 1 - ease(0, 0.015, edge)
        let blaze = (from.blaze + (to.blaze - from.blaze) * k) * ease(0.015, 0.035, edge), west = Float(slow > 0 ? 1 : 0.82)
        a.sun = SIMD4(night ? way(sun) : normalize(way(sun) * (1 - under) + SIMD3(0, -0.12, 1) * under), night ? 0 : ease(-4, 6, up)); a.moon = SIMD4(way(moon), ease(-2, 10, moon.height))
        a.high = SIMD4(mix { $0.high }, night ? 1 - 0.35 * ease(0, 30, moon.height) : 0.5 * ease(-3, -7, up)); a.mid = SIMD4(mix { $0.mid }, (night ? 0.5 : 0.85) * (0.45 + 0.55 * wander(1.3))); a.low = SIMD4(mix { $0.low }, ease(0.45, 0.9, wander(0.8)) * (night ? 0.8 : 1))
        a.lit = SIMD4(mix { $0.lit }, 1); a.shade = SIMD4(mix { $0.shade }, 1); a.fog = SIMD4(mix { $0.fog }, (from.mist + (to.mist - from.mist) * k) * (0.8 + 0.35 * wander(0.6))); a.glow = SIMD4(mix { $0.glow }, blaze * west)
        a.leaf = SIMD4(mix { $0.leaf }, night ? 0.35 + 0.65 * ease(-2, 20, moon.height) : 0.3 + 0.7 * ease(-2, 9, up)); a.dim = SIMD4(mix { $0.dim }, 1)
        a.land = [facts.near, facts.far, facts.eye, 1600 / (facts.wide * .pi / 180)]
        let turn = { (at: Float) in ((at + 360).truncatingRemainder(dividingBy: 360) - self.facts.arc[0]) / (self.facts.arc[1] - self.facts.arc[0]) * 15 }
        a.bend = [turn(night ? moon.turn : sun.turn), sun.height, moon.height, t / Float(Vista.day) * 1.9]
        a.size = [Float(size.width), Float(size.height), look.frame.x / 1600, night ? ease(14, -3, moon.height) * (0.55 + 0.45 * wander(1.7)) : 0]

        // One walker goes along the shore, stopping twice to look, and is then gone a while.
        if !night {
            let round = 210.0, trip = floor(time / round), at = Float(time - trip * round) + (trip == 0 ? 34 : 0), left = (Int(trip) + Int(seed % 2)) % 2 == 0
            let stops: [(Float, Float)] = [(24 + Float(seed % 7), 15), (71, 22)]; var walked: Float = 0, still = false, clock = at
            for (when, long) in stops { if clock > when { let rest = min(clock - when, long); if rest < long { still = true }; walked += when; clock -= when + rest } ; if still { clock = 0; break } }
            walked += clock
            let x = -60 + walked * 14.5, place = left ? 1600 - x : x; a.walker = [place, Vista.bank(place) + 4, still ? 0 : left ? -1 : 1, walked * 14.5 / 54 * 2 * 2.35]
        } else { a.walker = [1236, Vista.bank(1236) + 2, 0, 0] }
        let swim = Float((time + 40).truncatingRemainder(dividingBy: 260)), dir: Float = Int((time + 40) / 260) % 2 == 0 ? 1 : -1
        a.ducks = [dir > 0 ? -80 + swim * 7.4 : 1680 - swim * 7.4, 786 + 10 * sin(swim * 0.05), dir, night ? 0 : 1]
        return a
    }

    // MARK: Drawing

    private func sheet(_ size: CGSize, _ leaving: Bool) -> Sheet? {   // two of the same place can show at once, one fading into the other
        let want = SIMD2(Int(size.width), Int(size.height)), now = CACurrentMediaTime()
        if let i = sheets.firstIndex(where: { $0.size == want && $0.leaving == leaving }) { sheets[i].used = now; return sheets[i] }
        sheets.removeAll { now - $0.used > 5 }   // a screen that has gone
        func make(_ format: MTLPixelFormat, _ use: MTLTextureUsage, thick: Bool = false, mips: Bool = false) -> MTLTexture? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: want.x, height: want.y, mipmapped: mips); d.usage = use; d.storageMode = thick && device.supportsFamily(.apple2) ? .memoryless : .private   // Intel Macs have no such thing
            if thick { d.textureType = .type2DMultisample; d.sampleCount = 4 }
            return device.makeTexture(descriptor: d)
        }
        guard want.x > 0, want.y > 0, let far = make(.rgb10a2Unorm, [.renderTarget, .shaderRead]), let above = make(.rgb10a2Unorm, [.renderTarget, .shaderRead]), let whole = make(.rgb10a2Unorm, [.renderTarget, .shaderRead], mips: true),
              let thick = make(.rgb10a2Unorm, .renderTarget, thick: true), let depth = make(.depth32Float, .renderTarget, thick: true) else { return nil }
        let new = Sheet(size: want, leaving: leaving, far: far, above: above, whole: whole, thick: thick, depth: depth, used: now); sheets.append(new); return new
    }

    /// Lets go of what it draws on while another place is up.
    func rest() { if !sheets.isEmpty { sheets = [] } }

    /// Draws the whole place out of sight, and hands back what `lay` needs to show it.
    func paint(_ buffer: MTLCommandBuffer, _ look: Look, _ air: Air, _ size: CGSize, noise: MTLTexture) -> MTLTexture? {
        guard let s = sheet(size, look.wind.z > 0.5) else { return nil }
        var look = look, air = air
        func pass(_ to: MTLTexture, thick: Bool, _ draw: (MTLRenderCommandEncoder) -> Void) {
            let d = MTLRenderPassDescriptor(), c = d.colorAttachments[0]!
            c.texture = thick ? s.thick : to; c.resolveTexture = thick ? to : nil; c.loadAction = .dontCare; c.storeAction = thick ? .multisampleResolve : .store
            if thick { d.depthAttachment.texture = s.depth; d.depthAttachment.loadAction = .clear; d.depthAttachment.clearDepth = 1; d.depthAttachment.storeAction = .dontCare }
            guard let pen = buffer.makeRenderCommandEncoder(descriptor: d) else { return }
            for set in [pen.setVertexBytes, pen.setFragmentBytes] { set(&look, MemoryLayout<Look>.stride, 0); set(&air, MemoryLayout<Air>.stride, 1) }
            pen.setFragmentTexture(noise, index: 5); pen.setVertexTexture(noise, index: 5); draw(pen); pen.endEncoding()
        }
        func all(_ pen: MTLRenderCommandEncoder, _ pipe: MTLRenderPipelineState, _ t: [MTLTexture]) { pen.setRenderPipelineState(pipe); pen.setFragmentTextures(t, range: 0..<t.count); pen.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3) }
        func trees(_ pen: MTLRenderCommandEncoder, near: Bool) {
            pen.setRenderPipelineState(fir); pen.setDepthStencilState(front)
            for wood in woods where wood.near == near { pen.setVertexBuffer(kinds[wood.kind].0, offset: 0, index: 2); pen.setVertexBuffer(wood.firs, offset: 0, index: 3); pen.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: kinds[wood.kind].1, instanceCount: wood.count) }
            pen.setDepthStencilState(free)
        }
        // Nothing below the far shore is kept from the first two.
        let shore = min(s.size.y, max(1, Int((720 * look.frame.y / look.land.w - look.frame.w).rounded(.up)))), upper = MTLScissorRect(x: 0, y: 0, width: s.size.x, height: shore)
        pass(s.far, thick: false) { $0.setScissorRect(upper); all($0, far, ground) }
        pass(s.above, thick: true) { $0.setScissorRect(upper); $0.setDepthStencilState(free); all($0, lay, [s.far]); trees($0, near: false) }
        pass(s.whole, thick: true) { pen in
            pen.setDepthStencilState(free); all(pen, lake, [s.above])
            func body(_ pipe: MTLRenderPipelineState, _ box: SIMD4<Float>) { var box = box; pen.setRenderPipelineState(pipe); pen.setVertexBytes(&box, length: 16, index: 2); pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4) }
            if air.ducks.w > 0 { for (back, side) in [(Float(0), Float(0)), (34, 7), (52, -5)] { body(duck, [air.ducks.x - back * air.ducks.z, air.ducks.y + side, air.ducks.z, 15 + side * 0.25]) } }
            pen.setRenderPipelineState(stone); pen.setVertexBuffer(stones.0, offset: 0, index: 2); pen.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: stones.1)
            // The meadow is sown from back to front, in strips, so that things can stand in it.
            let blades = 26000, heads = 900, strips = 8
            for i in 0..<strips {
                if i == 1 { trees(pen, near: true); body(look.clock.z > 0.5 ? camp : walker, [air.walker.x, air.walker.y, air.walker.z < 0 ? -1 : 1, look.clock.z > 0.5 ? 104 : 54]) }
                var many = UInt32(blades); pen.setRenderPipelineState(grass); pen.setVertexBytes(&many, length: 4, index: 2)
                pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 12, instanceCount: blades / strips, baseInstance: i * (blades / strips))
                many = UInt32(heads); pen.setRenderPipelineState(flower); pen.setVertexBytes(&many, length: 4, index: 2)
                pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: heads / strips, baseInstance: i * (heads / strips))
            }
        }
        let mips = buffer.makeBlitCommandEncoder(); mips?.generateMipmaps(for: s.whole); mips?.endEncoding()
        return s.whole
    }
    func lay(_ pen: MTLRenderCommandEncoder, _ whole: MTLTexture, _ air: Air) {
        var air = air; pen.setRenderPipelineState(show); pen.setFragmentBytes(&air, length: MemoryLayout<Air>.stride, index: 1); pen.setFragmentTexture(whole, index: 0)
        pen.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }
}
