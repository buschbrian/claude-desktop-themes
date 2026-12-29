// A place drawn live by vista.metal, with a real sun and moon crossing real ground. Everything that is decided once a frame is here:
// where the light stands, what color it is, and where those who live there have got to.
import AppKit
import MetalKit
import simd

/// Must match Air in vista.metal.
struct Air {
    var sun = SIMD4<Float>(), moon = SIMD4<Float>(), high = SIMD4<Float>(), mid = SIMD4<Float>(), low = SIMD4<Float>(), lit = SIMD4<Float>(), shade = SIMD4<Float>(), fog = SIMD4<Float>(), glow = SIMD4<Float>()
    var leaf = SIMD4<Float>(), dim = SIMD4<Float>(), land = SIMD4<Float>(), bend = SIMD4<Float>(), size = SIMD4<Float>(), walker = SIMD4<Float>(), ducks = SIMD4<Float>(), more = SIMD4<Float>()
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

/// The places drawn this way. The numbers are the ones vista.metal knows them by.
enum Place: Int32 {
    case rainier, tetons, zion, valley
    init(_ name: String) throws { switch name { case "rainier": self = .rainier; case "tetons": self = .tetons; case "zion": self = .zion; case "monument-valley": self = .valley; default: throw Trouble("Nothing is known of \(name)") } }
    var north: Float { self == .rainier ? 46.77 : self == .tetons ? 43.66 : self == .zion ? 37.22 : 36.98 }   // latitude
    fileprivate var hues: [Hue] { self == .tetons ? Place.fall : self == .zion ? Place.canyon : self == .valley ? Place.desert : Place.summer }
    /// The row nothing beyond the near ground reaches below.
    var foot: Float { self == .valley ? 862 : 720 }

    /// Where the near bank meets the water. The shader has the same.
    func bank(_ x: Float) -> Float {
        if self == .zion { return 905 }
        if self == .valley { return 834 + 9 * sin(x / 143 + 1) + 5 * sin(x / 47) + 3 * sin(x / 19 + 2) - 34 * exp(-pow((x - 1480) / 300, 2)) - 20 * exp(-pow((x - 60) / 260, 2)) }
        if self == .tetons { return 992 + 8 * sin(x / 211 + 2) + 5 * sin(x / 83) - 74 * exp(-pow((x - 20) / 300, 2)) - 64 * exp(-pow((x - 1500) / 330, 2)) }
        return 962 + 12 * sin(x / 187) + 7 * sin(x / 71 + 1) - 88 * exp(-pow((x - 1560) / 290, 2)) - 60 * exp(-pow((x + 10) / 270, 2))
    }

    private static let summer = [   // high, mid, low, light, shade, mist, by the sun, green lit, green dim
        Hue(-7, [0x1b2f5e, 0x5267a1, 0xc99bab, 0x8a97c4, 0x43578f, 0x8792bf, 0xe89a86, 0x3d5a6b, 0x1c3143], mist: 0.8, blaze: 0.35),
        Hue(-1, [0x345a9b, 0x8f9ccb, 0xf4bda9, 0xff9a83, 0x5f74ac, 0xc3b1cc, 0xffab74, 0x60776f, 0x25414d], mist: 0.8, blaze: 0.8),
        Hue(4, [0x4a78bd, 0xb3bbe0, 0xffd2a6, 0xffcb98, 0x6886bd, 0xe0d0d2, 0xffc685, 0x8f9d62, 0x2c5151], mist: 0.72, blaze: 1),
        Hue(12, [0x4685c8, 0x98c3e8, 0xf5e2cb, 0xffeccf, 0x7099cb, 0xe6e4e8, 0xffdca6, 0x8fae6a, 0x2f5d54], mist: 0.6, blaze: 0.7),
        Hue(35, [0x3579c4, 0x84b9e6, 0xd9e9f2, 0xf6f5f1, 0x7ba4d6, 0xe2ecf4, 0xffffff, 0x83ad68, 0x33665a], mist: 0.42, blaze: 0),
        Hue(70, [0x2f72c0, 0x7cb4e4, 0xd3e6f2, 0xf3f4f3, 0x86aeda, 0xe4eef5, 0xffffff, 0x86b06a, 0x376b5c], mist: 0.34, blaze: 0)]
    fileprivate static let dark = [   // by how high the moon stands
        Hue(-6, [0x050a1c, 0x0d1c3e, 0x24406b, 0x5f7bab, 0x2a4474, 0x3a5686, 0x7f97c8, 0x2a4d58, 0x0e2231], mist: 0.62, blaze: 0),
        Hue(3, [0x070f27, 0x142a55, 0x37568a, 0x7f98c4, 0x274170, 0x44608f, 0x9db3dd, 0x2f535c, 0x0d2130], mist: 0.66, blaze: 0),
        Hue(25, [0x0a1534, 0x1a3565, 0x44669a, 0x8fa8d4, 0x1f3863, 0x587aa8, 0xb9cbec, 0x456f70, 0x12293a], mist: 0.62, blaze: 0),
        Hue(70, [0x0b1838, 0x1d3a6c, 0x4a6da1, 0x93add9, 0x213c69, 0x6283b0, 0xb9cbec, 0x4b7675, 0x142d3e], mist: 0.55, blaze: 0)]
    private static let canyon = [   // Zion, in November
        Hue(-7, [0x1b2a5c, 0x51609f, 0xcf9aac, 0x9a92c2, 0x4b5188, 0x8f8fb8, 0xee9a80, 0x55585a, 0x1e2f3e], mist: 0.35, blaze: 0.35),
        Hue(-1, [0x335a9c, 0x8e9ccc, 0xf6bda6, 0xf49a80, 0x6a6ca4, 0xc4aec4, 0xffa870, 0x857552, 0x2c4044], mist: 0.35, blaze: 0.8),
        Hue(4, [0x4279c2, 0xa8bce4, 0xffd8ac, 0xffb274, 0x7078b0, 0xdccbcc, 0xffc282, 0xa39656, 0x354e46], mist: 0.3, blaze: 1),
        Hue(12, [0x3a80cb, 0x90c0ea, 0xf1e4d2, 0xffdcac, 0x7682b8, 0xe2dcde, 0xffd89c, 0xa7a45a, 0x395a48], mist: 0.22, blaze: 0.5),
        Hue(35, [0x2a70c4, 0x74afe6, 0xd6e8f2, 0xfff0dc, 0x7c8cc0, 0xdde6ee, 0xffffff, 0xa3a85e, 0x3d6048], mist: 0.14, blaze: 0),
        Hue(70, [0x266ac0, 0x6eace4, 0xd0e4f2, 0xfff4e6, 0x8494c4, 0xdfe9f2, 0xffffff, 0xa6ac62, 0x40644a], mist: 0.12, blaze: 0)]
    private static let desert = [   // Monument Valley, in October
        Hue(-7, [0x1d2a5e, 0x5a5f9f, 0xd98f96, 0x9a8cbc, 0x4d4c82, 0x9a86ac, 0xf08c6c, 0x5d5a52, 0x222f3a], mist: 0.35, blaze: 0.45),
        Hue(-1, [0x35589c, 0x9a98c8, 0xffb48c, 0xff9468, 0x6f6699, 0xd8a8a8, 0xffa05c, 0x8a744c, 0x323f3e], mist: 0.42, blaze: 0.95),
        Hue(4, [0x4478bf, 0xb2bbdf, 0xffd29a, 0xffb06c, 0x7a72a6, 0xeec6a8, 0xffbd70, 0xa8935a, 0x3b4c42], mist: 0.38, blaze: 1),
        Hue(12, [0x3c7dc8, 0x94bfe6, 0xf6e2c4, 0xffd8a4, 0x8080b0, 0xecd8c4, 0xffd592, 0xaaa060, 0x415646], mist: 0.26, blaze: 0.55),
        Hue(35, [0x2b6cc0, 0x76aee4, 0xdce8ec, 0xfff0da, 0x8a8cba, 0xe6e0da, 0xffffff, 0xa6a464, 0x465c48], mist: 0.16, blaze: 0),
        Hue(70, [0x2766bc, 0x70aae2, 0xd6e5ee, 0xfff4e4, 0x9292be, 0xe6e4e0, 0xffffff, 0xa8a868, 0x496049], mist: 0.14, blaze: 0)]
    private static let fall = [   // the Tetons, late in September
        Hue(-7, [0x1a2c5a, 0x4d639f, 0xd49aa8, 0x8c95c6, 0x435486, 0x8b93bd, 0xee9a80, 0x5a5a5c, 0x1f3044], mist: 0.75, blaze: 0.35),
        Hue(-1, [0x31579a, 0x8a98cc, 0xf8b8a4, 0xff8e72, 0x5b6faa, 0xc7b1ca, 0xffa26a, 0x8f7758, 0x2b4350], mist: 0.8, blaze: 0.9),
        Hue(4, [0x4276bf, 0xa9b9e2, 0xffd09c, 0xffc088, 0x6482bc, 0xe2d0d0, 0xffbe78, 0xb09a58, 0x35524f], mist: 0.75, blaze: 1),
        Hue(12, [0x3a7fc9, 0x8fc0ea, 0xf3e4cd, 0xffe8c4, 0x6a93c8, 0xe6e4e6, 0xffd89c, 0xb2a85e, 0x3b5e52], mist: 0.55, blaze: 0.6),
        Hue(35, [0x2c72c4, 0x76b1e6, 0xd4e7f3, 0xfaf4e8, 0x7099cd, 0xe0ebf4, 0xffffff, 0xa9a862, 0x426757], mist: 0.3, blaze: 0),
        Hue(70, [0x286bc0, 0x70ade4, 0xcfe4f3, 0xf7f3ea, 0x7ba4d4, 0xe2edf5, 0xffffff, 0xaaaa66, 0x466c5a], mist: 0.25, blaze: 0)]
}

@MainActor final class Vista {
    static let high: Float = 1040, day: Double = 720   // seconds from one sunrise to the next
    struct Facts: Decodable { let heading, wide, near, far, level, eye: Float, arc: [Float], ridge: [Float]; let lift: Float? }
    let facts: Facts, place: Place, ground: [MTLTexture]
    private let device: MTLDevice, far, lay, lake, show, fir, stone, grass, flower, walker, camp, duck: MTLRenderPipelineState, horse, canoe, barn, heron, fall: MTLRenderPipelineState?, front, free: MTLDepthStencilState
    private let kinds: [(MTLBuffer, Int)], woods: [(kind: Int, firs: MTLBuffer, count: Int, row: Int)], stones: (MTLBuffer, Int), beyond: (MTLBuffer, Int)?
    private struct Sheet { let size: SIMD2<Int>, leaving: Bool, far, above, whole, thick, depth: MTLTexture; var used: Double }
    private var sheets: [Sheet] = []

    static func has(_ name: String) -> Bool { folder(name) != nil }
    private static func folder(_ name: String) -> URL? {
        [Bundle.main.resourceURL?.appendingPathComponent("relief"), URL(fileURLWithPath: "relief")].compactMap { $0 }.first { FileManager.default.fileExists(atPath: $0.appendingPathComponent("\(name).json").path) }
    }

    init(_ name: String, stage: Stage) throws {
        guard let folder = Vista.folder(name) else { throw Trouble("No ground for \(name)") }
        let device = stage.device, place = try Place(name); self.device = device; self.place = place
        let facts = try JSONDecoder().decode(Facts.self, from: Data(contentsOf: folder.appendingPathComponent("\(name).json"))); self.facts = facts
        ground = try ["land.jpg", "far.png", "sun.jpg"].map { try Vista.picture(folder.appendingPathComponent("\(name)-\($0)"), stage, mips: $0 == "land.jpg") } + [Vista.line(facts.ridge.map { $0 / 900 }, device)]
        func pipe(_ from: String, _ to: String, thick: Bool = true, clear: Bool = false, _ format: MTLPixelFormat = .rgb10a2Unorm) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor(); d.vertexFunction = try stage.part(from, of: place); d.fragmentFunction = try stage.part(to, of: place)
            let c = d.colorAttachments[0]!; c.pixelFormat = format; d.rasterSampleCount = thick ? 4 : 1; if thick { d.depthAttachmentPixelFormat = .depth32Float }
            if clear { c.isBlendingEnabled = true; c.sourceRGBBlendFactor = .one; c.sourceAlphaBlendFactor = .one; c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha }
            return try stage.device.makeRenderPipelineState(descriptor: d)
        }
        far = try pipe("cover", "vista_far", thick: false); lay = try pipe("cover", "vista_lay"); lake = try pipe("cover", "vista_lake"); show = try pipe("cover", "vista_show", thick: false, clear: true, .bgra8Unorm)
        fir = try pipe("vista_fir", "vista_needle"); stone = try pipe("vista_stone", "vista_facet"); grass = try pipe("vista_grass", "vista_blade"); flower = try pipe("vista_flower", "vista_petal", clear: true)
        walker = try pipe("vista_body", "vista_walker", clear: true); camp = try pipe("vista_body", "vista_camp", clear: true); duck = try pipe("vista_body", "vista_duck", clear: true)
        func body(_ name: String, _ only: Place) throws -> MTLRenderPipelineState? { place == only ? try pipe("vista_body", name, clear: true) : nil }
        horse = place == .valley ? try body("vista_horse", .valley) : try body("vista_horse", .tetons); canoe = try body("vista_canoe", .tetons); barn = try body("vista_barn", .tetons); heron = try body("vista_heron", .zion); fall = place == .rainier || place == .valley ? nil : try pipe("vista_fall", "vista_blade")
        func depth(_ on: Bool) throws -> MTLDepthStencilState {
            let d = MTLDepthStencilDescriptor(); d.depthCompareFunction = on ? .less : .always; d.isDepthWriteEnabled = on
            guard let s = stage.device.makeDepthStencilState(descriptor: d) else { throw Trouble("Metal is out of room") }; return s
        }
        front = try depth(true); free = try depth(false)
        func buffer<T: BitwiseCopyable>(_ all: [T]) throws -> MTLBuffer { guard let b = stage.device.makeBuffer(bytes: all, length: MemoryLayout<T>.stride * all.count) else { throw Trouble("Metal is out of room") }; return b }
        var dice = Dice(seed: 59), stand: [Int: [Fir]] = [:], close: [Int: [Fir]] = [:]
        var grown = (0..<9).map { Vista.grow(&dice, full: $0 < 5 ? 1 : $0 < 6 ? 0.25 : 0.42, bare: $0 == 5) }   // five for near by, a dead one, three plainer ones for far off
        if place == .tetons {
            Vista.park(&dice, &grown, &stand, &close, bank: place.bank); try Vista.slopes(&dice, &grown, &stand, folder.appendingPathComponent(name), facts, aspens: true)
        } else if place == .zion {
            Vista.grove(&dice, &grown, &stand, &close); try Vista.slopes(&dice, &grown, &stand, folder.appendingPathComponent(name), facts, aspens: false)
        } else if place == .valley {
            Vista.rim(&dice, &grown, &close, bank: place.bank); try Vista.slopes(&dice, &grown, &stand, folder.appendingPathComponent(name), facts, aspens: false, foot: place.foot)
        } else {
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
        }
        kinds = try grown.map { (try buffer($0), $0.count) }
        var woods = try stand.sorted { $0.key < $1.key }.map { ($0.key, try buffer($0.value), $0.value.count, -1) }   // row: the strip of meadow they stand in, or -1 beyond the water
        for (kind, all) in close.sorted(by: { $0.key < $1.key }) {
            let rows = Dictionary(grouping: all) { place == .zion ? min(7, Int(pow(max(0, $0.at.y - 722) / 330, 0.8) * 8)) : place == .valley ? min(7, Int((sqrt(0.1225 + 2.6 * max(0, $0.at.y - place.bank($0.at.x)) / 215) - 0.35) / 1.3 * 8)) : 1 }
            for (row, some) in rows.sorted(by: { $0.key < $1.key }) { woods.append((kind, try buffer(some), some.count, row)) }
        }
        self.woods = woods
        var rubble = Vista.rubble(&dice, place)
        if place == .tetons {
            rubble += Vista.fence(&dice, from: 1010, to: 1640, step: 74, high: 46) { place.bank($0) + 13 }
            let far = Vista.fence(&dice, from: 905, to: 1056, step: 17, high: 9.5) { 706 + 0.8 * sin($0 / 40) } + Vista.fence(&dice, from: 1388, to: 1500, step: 17, high: 9.5) { 706 + 0.8 * sin($0 / 40) } + Vista.corral(&dice); beyond = (try buffer(far), far.count)
        } else { beyond = nil }
        stones = (try buffer(rubble), rubble.count)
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

    /// Zion: cottonwoods down both sides of the river, smaller as it goes, and one over the near bank.
    private static func grove(_ dice: inout Dice, _ grown: inout [[Twig]], _ stand: inout [Int: [Fir]], _ close: inout [Int: [Fir]]) {
        for i in 0..<7 { grown.append(spread(&dice, full: i < 1 ? 1 : i < 4 ? 0.6 : 0.24, bend: i == 0 ? -0.3 : dice.roll(-0.2, 0.2))) }   // 9 the near one, 10 to 12 along the river, the rest small
        func put(_ x: Float, _ y: Float, _ tall: Float, _ kind: Int, mist: Float = 0) {
            let one = Fir(at: [x, y, tall, 0.1 + min(0.7, (y - 698) / 320)], own: [dice.roll(-0.03, 0.03), dice.roll(), mist, dice.roll() < 0.5 ? 0 : 1])
            let (middle, half) = stream(y); if abs(x - middle) < half * 1.26 + 6 { return }
            if y < 719 { stand[kind, default: []].append(one) } else { close[kind, default: []].append(one) }
        }
        for row in 0..<4 { for _ in 0..<[190, 160, 100, 60][row] {
            let x = dice.roll(-20, 1620), gap = exp(-pow((x - 815) / Float(26 + row * 12), 2)); let copse = sin(x * 0.0121 + Float(row) * 1.3) + 0.7 * sin(x * 0.031 + Float(row)); if dice.roll() < gap * 1.4 || dice.roll() > 0.55 + 0.4 * copse { continue }
            put(x, [Float(700), 703, 707, 712][row] + dice.roll(-1.5, 1.5), [Float(26), 34, 46, 60][row] * dice.roll(0.4, 1.0) * (1.2 + 0.25 * copse), 13 + Int(dice.roll(0, 2.99)), mist: [Float(0.4), 0.28, 0.16, 0.08][row])
        } }
        for (x, y, tall, kind) in [(596, 722, 92, 11), (540, 727, 116, 10), (668, 721, 74, 12), (470, 734, 138, 12), (956, 721, 88, 10), (1012, 726, 112, 12), (1082, 732, 140, 11), (398, 746, 176, 10), (1168, 742, 178, 10), (300, 764, 236, 11), (1282, 760, 232, 12), (182, 792, 330, 12), (40, 838, 420, 10), (1236, 728, 118, 11), (1352, 738, 150, 10), (1404, 778, 288, 12), (1118, 722, 84, 12), (886, 721, 70, 11), (424, 724, 96, 10), (350, 732, 128, 12), (244, 740, 160, 11), (110, 752, 214, 10), (1470, 748, 190, 11)] as [(Float, Float, Float, Int)] { put(x, y, tall * dice.roll(0.92, 1.08), kind) }
        for _ in 0..<3 { grown.append(bush(&dice, 620)) }   // 16 to 18
        let feet = close.values.flatMap { $0 }
        for foot in feet { for _ in 0..<3 {   // brush about the foot of each
            let tall = foot.at.z * dice.roll(0.09, 0.2); close[16 + Int(dice.roll(0, 2.99)), default: []].append(Fir(at: [foot.at.x + dice.roll(-0.14, 0.16) * foot.at.z, foot.at.y + dice.roll(0, 3), tall, foot.at.w + 0.02], own: [0, dice.roll() < 0.4 ? 1.5 : dice.roll(0.3, 1), 0, dice.roll() < 0.5 ? 0 : 1]))
        } }
        for _ in 0..<150 {   // and a thicket where the slopes come down
            let x = dice.roll(-20, 1620); if abs(x - stream(717).0) < 24 { continue }
            stand[16 + Int(dice.roll(0, 2.99)), default: []].append(Fir(at: [x, dice.roll(704, 716), dice.roll(7, 22), 0.17], own: [0, dice.roll() < 0.6 ? dice.roll(2, 3) : dice.roll(0, 1), 0.12, dice.roll() < 0.5 ? 0 : 1]))
        }
        for _ in 0..<170 {
            let e = 20 * pow(Float(14), dice.roll()), x = dice.roll(-40, 1640), (middle, half) = stream(700 + e); if abs(x - middle) < half * 1.35 + 8 || (abs(x - 1236) < 130 && abs(e - 205) < 40) { continue }
            close[16 + Int(dice.roll(0, 2.99)), default: []].append(Fir(at: [x, 700 + e, e * dice.roll(0.16, 0.42), 0.1 + min(0.7, (e + 2) / 320)], own: [0, dice.roll() < 0.45 ? 1.5 : dice.roll(0, 0.9), 0, dice.roll() < 0.5 ? 0 : 1]))
        }
        put(1606, 950, 790, 9)
    }
    /// Monument Valley: one old juniper leaning over the rim, and sage on the sand.
    private static func rim(_ dice: inout Dice, _ grown: inout [[Twig]], _ close: inout [Int: [Fir]], bank: (Float) -> Float) {
        grown.append(juniper(&dice)); for _ in 0..<3 { grown.append(bush(&dice, 620)) }   // 9, and 10 to 12
        close[9, default: []].append(Fir(at: [1520, bank(1520) + 62, 250, 0.7], own: [0, 2.5, 0, 0]))
        for _ in 0..<120 {
            let x = dice.roll(-30, 1630), e = 14 + 190 * pow(dice.roll(), 1.4); if abs(x - 1010) < 150, e < 70 { continue }
            close[10 + Int(dice.roll(0, 2.99)), default: []].append(Fir(at: [x, bank(x) + e, (12 + e * 0.27) * dice.roll(0.6, 1.25), 0.3 + e / 500], own: [0, dice.roll() < 0.62 ? 1.5 : dice.roll(0.3, 0.95), 0, dice.roll() < 0.5 ? 0 : 1]))
        }
    }
    /// An old Utah juniper, one high: stout twisted stems parting at the ground, one of them long dead, under a broad ragged crown.
    private static func juniper(_ dice: inout Dice) -> [Twig] {
        var wood: [Twig] = [], leaves: [Twig] = []
        func put(_ out: inout [Twig], _ p: SIMD3<Float>, _ loose: Float, _ face: SIMD3<Float>, _ tone: Float) { out.append(Twig(at: [p.x, p.y - 0.14 * p.z, loose, p.z], face: SIMD4(face, tone))) }
        for (x, up, thick, live) in [(Float(-0.4), Float(0.5), Float(0.05), true), (-0.13, 0.72, 0.062, true), (0.16, 0.66, 0.055, true), (0.44, 0.42, 0.046, true), (-0.6, 0.78, 0.034, false), (0.66, 0.6, 0.026, false)] {
            var a = SIMD2<Float>(x * 0.16, -0.02), w = thick; let parts = 9, lean = dice.roll(0, 6)
            for i in 0..<parts {
                let s = Float(i + 1) / Float(parts), b = SIMD2(x * (0.16 + 0.84 * s) + 0.045 * sin(s * 7 + lean) * s, up * s), n = thick * (1 - 0.8 * s), z: Float = live ? 0.02 : -0.04
                for (u, v, face, tone) in [(Float(-1), Float(0.1), SIMD3<Float>(-0.8, 0, 0.5), Float(20.7)), (0.1, 1, [0.7, 0, 0.7], 20.3)] {
                    let t = tone + dice.roll(-0.08, 0.08) + (live ? 0 : 0.2)
                    for (p, half, k) in [(a, w, u), (a, w, v), (b, n, u), (a, w, v), (b, n, v), (b, n, u)] { put(&wood, [p.x + half * k, p.y, z], 0, normalize(face), t) }
                }
                a = b; w = n
            }
        }
        for i in 0..<34 {
            let r = Float(i) * 2.39996, far = (Float(i) / 34).squareRoot(), puff = SIMD3(cos(r) * far * 0.62, 0.62 + 0.27 * (1 - far * far) + 0.1 * sin(r * 3) - 0.13 * far, sin(r) * far * 0.32), wide = dice.roll(0.1, 0.19), own = dice.roll(-0.2, 0.2)
            for _ in 0..<520 {
                let a = dice.roll(0, 6.2832), u = dice.roll(-1, 1), s = (1 - u * u).squareRoot(), off = SIMD3(cos(a) * s * 1.2, u * 0.8, sin(a) * s), at = puff + off * wide * pow(dice.roll(), 0.4)
                let q = dice.roll(0.5, 2.6), l = dice.roll(0.008, 0.017), one = SIMD3(cos(q), sin(q), 0) * l, two = SIMD3(-sin(q), cos(q), 0) * (l * 0.55), tone = 10.5 + max(-0.45, min(0.45, own + dice.roll(-0.18, 0.18) + 0.36 * u)), face = normalize(off + SIMD3(puff.x * 0.7, 0.3, 0.1))
                for (p, loose) in [(at - one, Float(0.2)), (at + two, 0.5), (at - two, 0.5), (at + two, 0.5), (at + one, 0.7), (at - two, 0.5)] { put(&leaves, p, loose, face, tone) }
            }
        }
        return wood + leaves
    }
    /// Junipers on the slopes, each standing where the real ground is level enough to hold it, or aspens in the draws.
    private static func slopes(_ dice: inout Dice, _ grown: inout [[Twig]], _ stand: inout [Int: [Fir]], _ ground: URL, _ facts: Facts, aspens: Bool, foot: Float = 698) throws {
        let first = grown.count; for _ in 0..<3 { grown.append(bush(&dice, aspens ? 45 : 180, solid: aspens ? 3.6 : 1.5)) }
        func look(_ end: String) throws -> NSBitmapImageRep { guard let b = NSBitmapImageRep(data: try Data(contentsOf: URL(fileURLWithPath: ground.path + end))) else { throw Trouble("No picture at \(ground.path + end)") }; return b }
        let land = try look("-land.jpg"), far = try look("-far.png"), k = Float(land.pixelsWide) / 1600; var some: [(Float, Int, Fir)] = [], pixel = [Int](repeating: 0, count: 4)
        for _ in 0..<(aspens ? 16000 : 5200) {
            let x = dice.roll(0, 1599), y = dice.roll(aspens ? 470 : 0, foot), pick = dice.roll(), size = dice.roll(0.4, 1) + pow(dice.roll(), 4) * 0.9, kind = first + Int(dice.roll(0, 2.99)), own = aspens ? dice.roll(0, 0.55) : dice.roll(2, 3), turned: Float = dice.roll() < 0.5 ? 0 : 1
            if y < facts.ridge[min(facts.ridge.count - 1, Int(x / 1600 * Float(facts.ridge.count)))] + 3 { continue }
            far.getPixel(&pixel, atX: Int(x * k), y: Int(y * k)); let d = facts.near * pow(facts.far / facts.near, Float(pixel[0]) / 65535)
            land.getPixel(&pixel, atX: Int(x * k), y: Int(y * k)); let a = Float(pixel[0]) / 127.5 - 1, b = Float(pixel[1]) / 127.5 - 1, level = (max(0.02, 1 - a * a - b * b)).squareRoot(), hollow = Float(pixel[2]) / 127.5 - 1
            let tall = 3.7 * size * 1600 / (facts.wide * .pi / 180) / d, copse = 0.5 + 0.5 * sin(x * 0.023 + y * 0.011) * sin(y * 0.031 - x * 0.007)
            if aspens {
                let h = facts.eye + d * (700 - y) / (1600 / (facts.wide * .pi / 180)) / (facts.lift ?? 1), grove = 0.5 + 0.28 * sin(x * 0.027 + y * 0.019) + 0.28 * sin(x * 0.011 - y * 0.023 + 2) + 0.2 * sin(x * 0.071 + 1), high = 17 * size * 1600 / (facts.wide * .pi / 180) / d * (facts.lift ?? 1)
                guard h > 2085, pick < 0.9, grove + 0.55 * hollow - max(0, h - 2180) / 460 > 0.5, level > 0.6 else { continue }
                some.append((d, kind, Fir(at: [x, y + high * 0.15, high, 0.02], own: [0, own, 0.22, turned]))); continue
            }
            guard d < 2600, tall > 2, level > 0.66, pick < min(1, d / 900) * (0.25 + 0.6 * copse + 0.5 * hollow) else { continue }
            some.append((d, kind, Fir(at: [x, y + tall * 0.12, min(tall, 40), 0.02], own: [0, own, min(0.3, d / 9000), turned])))
        }
        for (_, kind, one) in some.sorted(by: { $0.0 > $1.0 }) { stand[kind, default: []].append(one) }
    }
    /// The Tetons: spruce and turning cottonwoods along the far shore, open about the barn, and one great old tree near by.
    private static func park(_ dice: inout Dice, _ grown: inout [[Twig]], _ stand: inout [Int: [Fir]], _ close: inout [Int: [Fir]], bank: (Float) -> Float) {
        for i in 0..<6 { grown.append(spread(&dice, full: i < 1 ? 1 : i < 3 ? 0.42 : 0.24, bend: i == 0 ? 0.42 : dice.roll(-0.12, 0.12))) }   // 9 the near one, 10 and 11 across the water, the rest small
        for row in 0..<3 {
            for _ in 0..<[190, 130, 80][row] {
                let x = dice.roll(-20, 1620), clear = exp(-pow((x - 1165) / 150, 2)), copse = 0.5 + 0.5 * sin(x * 0.013 + Float(row) * 1.7) * sin(x * 0.0047 + 2)
                if row > 0, dice.roll() < clear * 1.3 { continue }
                let broad = dice.roll() < 0.3 + 0.6 * copse, tall = [Float(50), 44, 36][row] * dice.roll(0.55, 1.25) * (broad ? 0.95 : 1.15) * (1 - 0.35 * clear)
                stand[(broad ? 12 : 6) + Int(dice.roll(0, 2.99)), default: []].append(Fir(at: [x, [Float(699), 701.5, 704][row] + dice.roll(-1.5, 1.5), tall, [Float(0.05), 0.1, 0.16][row] + dice.roll(0, 0.02)], own: [dice.roll(-0.02, 0.02), dice.roll(), [Float(0.42), 0.24, 0.1][row] * dice.roll(0.85, 1.1), dice.roll() < 0.5 ? 0 : 1]))
            }
        }
        for (x, tall, kind) in [(410, 118, 10), (462, 92, 11), (498, 124, 0), (522, 96, 2), (1004, 104, 11), (1304, 118, 10), (1352, 150, 11), (1398, 168, 3), (1430, 132, 1), (1474, 176, 10), (1530, 214, 4), (1566, 178, 11), (1604, 236, 0)] as [(Float, Float, Int)] {
            stand[kind, default: []].append(Fir(at: [x + dice.roll(-4, 4), 705.5 + dice.roll(-1.5, 2), tall * dice.roll(0.94, 1.08), 0.3 + dice.roll(0, 0.1)], own: [dice.roll(-0.03, 0.03), dice.roll(0, 0.7), 0.1, dice.roll() < 0.5 ? 0 : 1]))
        }
        close[9, default: []].append(Fir(at: [36, bank(36) + 26, 760, 0.7], own: [0, 0.2, 0, 0]))
    }

    /// Stones along the water, in flat faces.
    private static func rubble(_ dice: inout Dice, _ place: Place) -> [Twig] {
        var out: [Twig] = []
        let red: [(Float, Float, Float)] = place != .zion ? [] : (0..<64).map { i in
            let e = 34 * pow(Float(8.6), Float(i) / 63), (middle, half) = stream(700 + e), edge = i % 4 != 0, side: Float = dice.roll() < 0.5 ? -1 : 1   // most along the edges, a few midstream
            return (middle + side * half * (edge ? dice.roll(0.86, 1.2) : dice.roll(0, 0.7)), e * (edge ? dice.roll(0.03, 0.13) : dice.roll(0.03, 0.08)), 700 + e)
        }
        for (x, wide, lift) in place == .zion ? red : [(388, 30, 2), (430, 17, 4), (366, 13, 6), (742, 15, 3), (905, 34, 1), (948, 20, 4), (870, 14, 5), (1168, 24, 2), (1196, 13, 5)] {
            let foot = place == .zion ? lift : place.bank(x) + lift + 3, high = wide * dice.roll(0.5, 0.72), n = 9, r = dice.roll(0, 1)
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

    /// A cottonwood in the fall, one high: boughs that part and part again, with leaves in clouds at the ends.
    private static func spread(_ dice: inout Dice, full: Float, bend: Float) -> [Twig] {
        var out: [Twig] = [], tips: [(SIMD3<Float>, Float)] = []
        func put(_ p: SIMD3<Float>, _ loose: Float, _ face: SIMD3<Float>, _ tone: Float) { out.append(Twig(at: [p.x, p.y - 0.14 * p.z, loose, p.z], face: SIMD4(face, tone))) }
        func bough(_ from: SIMD3<Float>, _ way: SIMD3<Float>, _ long: Float, _ thick: Float, _ left: Int) {
            var a = from, d = way, w = thick; let parts = full > 0.5 ? 7 : 3, curl = SIMD3(dice.roll(-0.3, 0.3), dice.roll(0.02, 0.3), dice.roll(-0.25, 0.25))
            for i in 0..<parts {
                let next = a + d * (long / Float(parts)), b = next + d * (w * 0.3), n = thick * (1 - 0.42 * Float(i + 1) / Float(parts)), side = normalize(SIMD3(d.y, -d.x, 0) + SIMD3(1e-4, 0, 0)), front = SIMD3<Float>(0, 0, w * 0.8)
                for (u, v, face, tone) in [(-side, SIMD3<Float>.zero, -side * 0.8 + [0, 0, 0.5], Float(20.75)), (.zero, side, side * 0.7 + [0, 0, 0.7], 20.35)] as [(SIMD3<Float>, SIMD3<Float>, SIMD3<Float>, Float)] {
                    let t = tone + dice.roll(-0.05, 0.05), f = normalize(face), fa = u == .zero ? front : .zero, fb = v == .zero ? front : .zero
                    put(a + u * w + fa, 0, f, t); put(a + v * w + fb, 0, f, t); put(b + u * n + fa, 0, f, t); put(a + v * w + fb, 0, f, t); put(b + v * n + fb, 0, f, t); put(b + u * n + fa, 0, f, t)
                }
                a = next; w = n; d = normalize(d + curl * (1 / Float(parts)) + SIMD3(dice.roll(-0.1, 0.1), dice.roll(-0.02, 0.09), dice.roll(-0.1, 0.1)))
                if left <= 1 || (left == 2 && i > parts / 2), dice.roll() < 0.6 { tips.append((a, long)) }
            }
            guard left > 0 else { tips.append((a, long)); return }
            let many = left > 2 ? 3 : 2 + Int(dice.roll(0, 1.4)), turn = dice.roll(0, 6.28)
            for i in 0..<many {
                let r = turn + Float(i) / Float(many) * 6.28 + dice.roll(-0.4, 0.4), open = dice.roll(0.42, 0.85), out_ = SIMD3(cos(r), 0, sin(r) * 0.8)
                bough(a, normalize(d + out_ * open + SIMD3(0, 0.08, 0)), long * dice.roll(0.66, 0.88), w * dice.roll(0.6, 0.78), left - 1)
            }
        }
        let trunk = dice.roll(0.17, 0.24); bough([0, -0.012, 0], normalize([bend, 1, 0]), trunk, 0.021 + 0.007 * full, full > 0.5 ? 4 : 3)
        let high = tips.map(\.0.y).max() ?? 1, middle = tips.map(\.0).reduce(.zero, +) / Float(max(1, tips.count)), k = 0.93 / high
        for i in out.indices { out[i].at.x *= k; out[i].at.y *= k; out[i].at.w *= k }
        let each = max(3, Int(27000 * full * full / Float(tips.count))), size = 0.005 / full.squareRoot()
        var leaves: [Twig] = []
        for (tip, long) in tips.sorted(by: { $0.0.z < $1.0.z }) {
            let puff = (0.018 + long * 0.3) * dice.roll(0.55, 1.35), own = dice.roll(-0.22, 0.22)
            for _ in 0..<each {
                let a = dice.roll(0, 6.2832), u = dice.roll(-1, 1), r = pow(dice.roll(), 0.42), s = (1 - u * u).squareRoot(), off = SIMD3(cos(a) * s * 1.25, u * 0.72, sin(a) * s) * r
                let at = (tip + off * puff) * k, face = normalize(off * 1.1 + normalize(at - middle * k) * 0.45 + SIMD3(0, 0.35, 0.1)), q = dice.roll(0, 6.28), l = size * dice.roll(0.6, 1.3), one = SIMD3(cos(q), sin(q), 0) * l, two = SIMD3(-sin(q), cos(q), 0) * (l * 0.62), tone = 10.5 + max(-0.45, min(0.45, own + dice.roll(-0.22, 0.22) + 0.34 * u - 0.2 * (1 - r)))
                for (p, loose) in [(at - one, Float(0.4)), (at + two, 1), (at - two, 1), (at + two, 1), (at + one, 1.4), (at - two, 1)] { leaves.append(Twig(at: [p.x, p.y - 0.14 * p.z, loose, p.z + 0.02], face: SIMD4(face, tone))) }
            }
        }
        return out + leaves
    }

    /// Sawn and split wood, in flat faces: a log from one spot to another.
    private static func log(_ out: inout [Twig], _ a: SIMD2<Float>, _ b: SIMD2<Float>, _ thick: Float, _ tone: Float) {
        let d = normalize(b - a), side = SIMD2(d.y, -d.x) * (side(d) * thick * 0.5)
        for (from, to, face) in [(Float(-1), Float(-0.1), SIMD3<Float>(-0.1, -0.3, 0.8)), (-0.1, 1, [0.1, 0.8, 0.5])] {
            for p in [a + side * from, a + side * to, b + side * from, a + side * to, b + side * to, b + side * from] { out.append(Twig(at: [p.x, p.y, 1, 0], face: SIMD4(normalize(face), tone))) }
        }
    }
    private static func side(_ d: SIMD2<Float>) -> Float { d.x > 0 ? 1 : -1 }   // toward the sky, whichever way it runs
    /// A buck-and-rail fence, which stands on its own where the ground is too hard to dig.
    private static func fence(_ dice: inout Dice, from: Float, to: Float, step: Float, high: Float, foot: (Float) -> Float) -> [Twig] {
        var out: [Twig] = [], x = from
        while x <= to {
            let y = foot(x), lean = high * dice.roll(0.34, 0.42), next = x + step, end = foot(next)
            if next <= to { for up in [Float(0.3), 0.62, 0.93] { log(&out, [x - step * 0.07, y - high * up + dice.roll(-1, 1) * high * 0.03], [next + step * 0.07, end - high * up + dice.roll(-1, 1) * high * 0.03], high * 0.085, dice.roll()) } }
            log(&out, [x - lean, y], [x + lean * 0.72, y - high * 1.12], high * 0.1, dice.roll()); log(&out, [x + lean, y + high * 0.03], [x - lean * 0.72, y - high * 1.1], high * 0.1, dice.roll())
            x = next
        }
        return out
    }

    /// Posts and rails before the barn.
    private static func corral(_ dice: inout Dice) -> [Twig] {
        var out: [Twig] = []; let posts = stride(from: Float(1218), through: 1372, by: 14).map { $0 + dice.roll(-1.5, 1.5) }
        for (i, x) in posts.enumerated() { if i + 1 < posts.count { for up in [Float(3.5), 8, 12.5, 17] { log(&out, [x - 1.5, 713 - up + dice.roll(-0.8, 0.8)], [posts[i + 1] + 1.5, 713 - up + dice.roll(-0.8, 0.8)], 2.1, dice.roll()) } }; log(&out, [x, 714.5], [x + dice.roll(-0.8, 0.8), (i == 5 || i == 7 ? 672 : 691) + dice.roll(-2, 2)], 3.2, dice.roll()) }
        log(&out, [posts[5] - 3, 674], [posts[7] + 3, 673], 2.8, 0.5)
        return out
    }
    /// Sage and rabbitbrush: a low heap of leaves.
    private static func bush(_ dice: inout Dice, _ count: Int, solid: Float = 1.5) -> [Twig] {
        var out: [Twig] = []
        for _ in 0..<9 {
            let r = dice.roll(0, 6.2832), far = dice.roll(0, 0.62), puff = SIMD3(cos(r) * far, 0.3 + 0.32 * (1 - far) + dice.roll(-0.08, 0.1), sin(r) * far * 0.6), wide = dice.roll(0.2, 0.34), own = dice.roll(-0.16, 0.16)
            for _ in 0..<(count / 9) {
                let a = dice.roll(0, 6.2832), u = dice.roll(-1, 1), s = (1 - u * u).squareRoot(), off = SIMD3(cos(a) * s, u, sin(a) * s), at = puff + off * wide * pow(dice.roll(), 0.4); if at.y < -0.02 { continue }
                let q = dice.roll(0.9, 2.2), l = dice.roll(0.03, 0.065) * min(solid, (620 / Float(count)).squareRoot()), one = SIMD3(cos(q), sin(q), 0) * l, two = SIMD3(-sin(q), cos(q), 0) * (l * 0.42), tone = 10.5 + max(-0.45, min(0.45, own + dice.roll(-0.2, 0.2) + 0.3 * u - 0.35 * (0.5 - at.y))), face = normalize(off + [0, 0.3, 0.1])
                for (p, loose) in [(at - one, Float(0.4)), (at + two, 1), (at - two, 1), (at + two, 1), (at + one, 1.4), (at - two, 1)] { out.append(Twig(at: [p.x, p.y - 0.14 * p.z, loose, p.z], face: SIMD4(face, tone))) }
            }
        }
        return out
    }
    /// Where the river is, as the shader has it: its middle and half its width.
    private static func stream(_ y: Float) -> (Float, Float) { let e = max(y - 700, 1); return (800 + e * 1.5 * sin(10188 / e * 0.045 + 2.2), e * 1.12) }

    // MARK: One moment

    private static func hue(_ list: [Hue], _ at: Float) -> (Hue, Hue, Float) {
        let i = min(max(list.lastIndex { $0.at <= at } ?? 0, 0), list.count - 2), a = list[i], b = list[i + 1], k = min(max((at - a.at) / (b.at - a.at), 0), 1)
        return (a, b, k)
    }
    /// Where something stands in the sky, in degrees, from its hour and how far north it runs.
    private static func stands(_ hour: Float, _ north: Float, _ place: Place) -> (turn: Float, height: Float) {
        let r = Float.pi / 180, lat = place.north * r, d = north * r, h = hour * r, up = asin(sin(lat) * sin(d) + cos(lat) * cos(d) * cos(h))
        return (atan2(-cos(d) * sin(h), sin(d) * cos(lat) - cos(d) * cos(h) * sin(lat)) / r, up / r)   // turn from north, by way of east
    }

    func air(_ look: Look, _ size: CGSize, time: Double, seed: UInt64) -> Air {
        var a = Air(); let night = look.clock.z > 0.5
        // A visit begins at first light or in the afternoon, and by night as the moon climbs or is about to set, so most see something turn.
        let start = (night ? place == .zion ? [0.47, 0.54] : place == .valley ? [0.145, 0.3] : [0.49, place == .tetons ? 0.67 : 0.72] : [0.045, 0.665])[Int(seed % 2)], gone = (start + time / Vista.day).truncatingRemainder(dividingBy: 1), s = Float(gone * 2 - 1), slow = 1.42 * s - 0.42 * s * s * s
        func ease(_ a: Float, _ b: Float, _ x: Float) -> Float { let k = min(max((x - a) / (b - a), 0), 1); return k * k * (3 - 2 * k) }
        // The sun rises behind the viewer, onto the face of the mountain, and sets in the picture. Both run farther north than they truly do, to clear the trees.
        let sun = Vista.stands((slow < 0 ? place == .zion || place == .valley ? 93 : 98 : place == .rainier ? 159 : place == .tetons ? 112 : 93) * slow, place == .zion ? -7 : place == .valley ? 1 : -2 + (place == .rainier ? 36 : 14) * ease(-0.3, 0.42, s), place), moon = Vista.stands(night ? (place == .zion ? -186 : -150) + 360 * Float(gone) : 180, place == .rainier ? 36 : place == .tetons ? 32 : place == .valley ? 12 : -35, place), up = night ? moon.height : sun.height
        func way(_ at: (turn: Float, height: Float)) -> SIMD3<Float> { let t = (at.turn - facts.heading) * .pi / 180, h = at.height * .pi / 180; return [sin(t) * cos(h), sin(h), -cos(t) * cos(h)] }
        let (from, to, k) = Vista.hue(night ? Place.dark : place.hues, up); func mix(_ of: (Hue) -> SIMD3<Float>) -> SIMD3<Float> { of(from) + (of(to) - of(from)) * k }
        let t = Float(time), own = Float(seed % 1000), wander = { (n: Float) in 0.5 + 0.5 * sin(t * 0.011 * n + own * n) }
        // One day ends with the sun down on the left and the next begins with it down on the right. Its glow goes out first, and then it goes round unseen.
        let edge = Float(min(gone, 1 - gone)), under = 1 - ease(0, 0.015, edge)
        let blaze = (from.blaze + (to.blaze - from.blaze) * k) * ease(0.015, 0.035, edge), west = Float(slow > 0 || place == .valley ? 1 : 0.82)
        a.sun = SIMD4(night ? way(sun) : normalize(way(sun) * (1 - under) + SIMD3(0, -0.12, 1) * under), night ? 0 : ease(-4, 6, up)); a.moon = SIMD4(way(moon), ease(-2, 10, moon.height))
        a.high = SIMD4(mix { $0.high }, night ? 1 - 0.35 * ease(0, 30, moon.height) : 0.5 * ease(-3, -7, up)); a.mid = SIMD4(mix { $0.mid }, (night ? 0.5 : 0.85) * (0.45 + 0.55 * wander(1.3))); a.low = SIMD4(mix { $0.low }, place == .zion || place == .valley ? 0 : ease(0.45, 0.9, wander(0.8)) * (night ? 0.8 : 1))
        a.lit = SIMD4(mix { $0.lit }, 1); a.shade = SIMD4(mix { $0.shade }, 1); a.fog = SIMD4(mix { $0.fog }, (from.mist + (to.mist - from.mist) * k) * (0.8 + 0.35 * wander(0.6)) * (night && place == .zion ? 0.45 : 1)); a.glow = SIMD4(mix { $0.glow }, blaze * west)
        a.leaf = SIMD4(mix { $0.leaf }, night ? 0.35 + 0.65 * ease(-2, 20, moon.height) : 0.3 + 0.7 * ease(-2, 9, up)); a.dim = SIMD4(mix { $0.dim }, 1)
        a.land = [facts.near, facts.far, facts.eye, 1600 / (facts.wide * .pi / 180)]
        a.more = [facts.lift ?? 1, night ? 1 : ease(7, -1, up), t * 1.9, { $0.z > 0 ? ease(0, 0.15, abs($0.x)) : 1 }(night ? a.moon : a.sun)]   // the last goes to 0 as the light passes behind the viewer, where it changes sides
        let turn = { (at: Float) in ((at + 360).truncatingRemainder(dividingBy: 360) - self.facts.arc[0]) / (self.facts.arc[1] - self.facts.arc[0]) * 15 }
        a.bend = [turn(night ? moon.turn : sun.turn), sun.height, moon.height, t / Float(Vista.day) * 1.9]
        a.size = [Float(size.width), Float(size.height), look.frame.x / 1600, night && place != .zion && place != .valley ? ease(14, -3, moon.height) * (0.55 + 0.45 * wander(1.7)) : 0]

        // One walker goes along the shore, stopping twice to look, and is then gone a while.
        if !night {
            let round = 210.0, trip = floor(time / round), at = Float(time - trip * round) + (trip == 0 ? 34 : 0), left = (Int(trip) + Int(seed % 2)) % 2 == 0
            let stops: [(Float, Float)] = [(24 + Float(seed % 7), 15), (71, 22)]; var walked: Float = 0, still = false, clock = at
            for (when, long) in stops { if clock > when { let rest = min(clock - when, long); if rest < long { still = true }; walked += when; clock -= when + rest } ; if still { clock = 0; break } }
            walked += clock
            let x = -60 + walked * 14.5, place = left ? 1600 - x : x; a.walker = [place, self.place.bank(place) + 4, still ? 0 : left ? -1 : 1, walked * 14.5 / 54 * 2 * 2.35]
        } else { let x: Float = place == .valley ? 1016 : 1236; a.walker = [x, place.bank(x) + (place == .valley ? 34 : 2), 0, 0] }
        let swim = Float((time + 40).truncatingRemainder(dividingBy: 260)), dir: Float = Int((time + 40) / 260) % 2 == 0 ? 1 : -1
        a.ducks = [dir > 0 ? -80 + swim * 7.4 : 1680 - swim * 7.4, 786 + 10 * sin(swim * 0.05), dir, night ? 0 : 1]
        if place == .tetons { a.ducks = [dir > 0 ? -110 + swim * 7 : 1710 - swim * 7, 802, dir, night ? 0 : 1] }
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
        func trees(_ pen: MTLRenderCommandEncoder, _ row: Int) {
            pen.setRenderPipelineState(fir); pen.setDepthStencilState(front)
            for wood in woods where wood.row == row { pen.setVertexBuffer(kinds[wood.kind].0, offset: 0, index: 2); pen.setVertexBuffer(wood.firs, offset: 0, index: 3); pen.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: kinds[wood.kind].1, instanceCount: wood.count) }
            pen.setDepthStencilState(free)
        }
        // Nothing below the far shore is kept from the first two.
        let shore = min(s.size.y, max(1, Int((place.foot * look.frame.y / look.land.w - look.frame.w).rounded(.up)))), upper = MTLScissorRect(x: 0, y: 0, width: s.size.x, height: shore)
        pass(s.far, thick: false) { $0.setScissorRect(upper); all($0, far, ground) }
        func body(_ pen: MTLRenderCommandEncoder, _ pipe: MTLRenderPipelineState, _ box: SIMD4<Float>, _ own: SIMD4<Float> = .zero) { var box = box, own = own; pen.setFragmentBytes(&own, length: 16, index: 3); pen.setRenderPipelineState(pipe); pen.setVertexBytes(&box, length: 16, index: 2); pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4) }
        func facets(_ pen: MTLRenderCommandEncoder, _ all: (MTLBuffer, Int)) { pen.setRenderPipelineState(stone); pen.setVertexBuffer(all.0, offset: 0, index: 2); pen.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: all.1) }
        pass(s.above, thick: true) {
            $0.setScissorRect(upper); $0.setDepthStencilState(free); all($0, lay, [s.far]); trees($0, -1)
            if let barn { body($0, barn, [1165, 709, 1, 196]) }; if let beyond { facets($0, beyond) }
        }
        pass(s.whole, thick: true) { pen in
            pen.setDepthStencilState(free); all(pen, lake, [s.above])
            if let canoe, air.ducks.w > 0 { for under in [Float(1), 0] { body(pen, canoe, [air.ducks.x, air.ducks.y, under > 0 ? -air.ducks.z : air.ducks.z, under > 0 ? -118 : 118], [under, 0, 0, 0]) } }
            if let heron {
                let t = look.clock.x, strike = pow(max(0, sin(t * 0.17 + 2)), 60), low = max(strike, 0.16 * simd_smoothstep(0.2, 0.9, sin(t * 0.11)))
                for under in [Float(1), 0] { body(pen, heron, [676, 880, under > 0 ? 1 : -1, under > 0 ? -96 : 96], [under, low, 0, 0]) }
            }
            if place == .rainier, air.ducks.w > 0 { for (back, side) in [(Float(0), Float(0)), (34, 7), (52, -5)] { body(pen, duck, [air.ducks.x - back * air.ducks.z, air.ducks.y + side, air.ducks.z, 15 + side * 0.25]) } }
            facets(pen, stones)
            // The meadow is sown from back to front, in strips, so that things can stand in it.
            let blades = 26000, heads = 900, strips = 8
            for i in 0..<strips {
                trees(pen, i)
                if place == .rainier ? i == 1 : place == .zion && i == 6 && look.clock.z > 0.5 { body(pen, look.clock.z > 0.5 ? camp : walker, [air.walker.x, air.walker.y, air.walker.z < 0 ? -1 : 1, look.clock.z > 0.5 ? (place == .zion ? 140 : 104) : 54]) }
                if let horse, place == .valley, i == 2 {
                    let night = look.clock.z > 0.5, t = look.clock.x, x: Float = night ? 806 : 1010
                    if night { body(pen, camp, [air.walker.x, air.walker.y, 1, 205]) }
                    body(pen, horse, [x, place.bank(x) + 32, -1, 142], [0, night ? 0.35 + 0.03 * sin(t * 1.1) : 0.05 + 0.03 * sin(t * 0.9), 0.3, night ? 0 : 1])
                } else if let horse, i < 3, place == .tetons {
                    let (x, coat, chance, way, tall) = [(Float(1196), Float(0), Float(0.31), Float(-1), Float(150)), (1532, 1, 0.77, -1, 166), (1352, 2, 0.12, 1, 184)][i], t = look.clock.x
                    let graze = simd_smoothstep(-0.45, -0.15, sin(t * 0.083 + chance * 20) + 0.25 * sin(t * 0.21 + chance * 9)), nod = 0.03 * sin(t * 1.3 + chance * 7)
                    body(pen, horse, [x, place.bank(x) + [Float(20), 30, 44][i], way, tall], [coat, look.clock.z > 0.5 ? 0.3 + nod * 0.4 : (i == 1 ? 0.08 + nod : graze * (0.97 + nod)) , chance, 0])
                }
                var many = UInt32(blades); pen.setRenderPipelineState(grass); pen.setVertexBytes(&many, length: 4, index: 2)
                pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 12, instanceCount: blades / strips, baseInstance: i * (blades / strips))
                many = UInt32(heads); pen.setRenderPipelineState(flower); pen.setVertexBytes(&many, length: 4, index: 2)
                pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: heads / strips, baseInstance: i * (heads / strips))
            }
            if let fall { pen.setRenderPipelineState(fall); pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: 12) }
        }
        let mips = buffer.makeBlitCommandEncoder(); mips?.generateMipmaps(for: s.whole); mips?.endEncoding()
        return s.whole
    }
    func lay(_ pen: MTLRenderCommandEncoder, _ whole: MTLTexture, _ air: Air) {
        var air = air; pen.setRenderPipelineState(show); pen.setFragmentBytes(&air, length: MemoryLayout<Air>.stride, index: 1); pen.setFragmentTexture(whole, index: 0)
        pen.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }
}
