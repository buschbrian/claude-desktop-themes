// Plays a painting with Metal, on as many screens as there are. scene.metal has the drawing itself.
import AppKit
import MetalKit

/// Must match Look in scene.metal.
struct Look {
    var frame = SIMD4<Float>(), clock = SIMD4<Float>(), land = SIMD4<Float>(), lights = SIMD4<Float>(-999, -999, -999, -999)
    var cloud = SIMD4<Float>(), tint = SIMD4<Float>(), sky = SIMD4<Float>(), wind = SIMD4<Float>(), bits = SIMD4<Float>(), flock = SIMD4<Float>()
    var rings = (SIMD4<Float>(), SIMD4<Float>(), SIMD4<Float>(), SIMD4<Float>(), SIMD4<Float>(), SIMD4<Float>(), SIMD4<Float>(), SIMD4<Float>())
}

/// What lives in each place, by day and by night. Kinds in the air: 1 seed, 2 leaf, 3 snow, 4 dust, 5 firefly.
struct Life {
    var first = (kind: 0, count: 0), second = (kind: 0, count: 0)
    var birds = 0, size: Float = 7, fly: Float = 260, circling = false
    var aurora: Float = 0, storm: Float = 0, rays: Float = 0, plume: Float = 0, shade: Float = 0.16, stars: Float = 34
    var rings: Double = 0   // seconds between touches on the water
    var cars = 0

    static func of(_ name: String, night: Bool) -> Life {
        var l = Life()
        switch name {
        case "tetons": l.rings = 3.5; if !night { l.birds = 9; l.fly = 150 }
        case "monument-valley": l.first = (4, 420); l.birds = 2; l.size = 15; l.circling = true; l.fly = 210; l.rays = 0.8
        case "delicate-arch": l.first = (4, 200); l.birds = 11; l.size = 6; l.fly = 300; l.stars = 18
        case "bristlecone": l.first = (3, 900); l.birds = 5; l.fly = 170; l.plume = 1; l.stars = 24
        case "rainier": l.rings = 4; l.plume = 0.9; l.rays = 0.6; l.aurora = 1; if !night { l.birds = 7; l.fly = 250 }
        case "zion": l.rings = 4; if !night { l.birds = 2; l.size = 13; l.circling = true; l.fly = 190 }
        case "golden-gate": l.birds = 9; l.size = 10; l.fly = 330; l.rays = 0.9; l.cars = 34; l.shade = 0.1
        default: l.stars = 11; l.shade = 0
        }
        return l
    }
}

/// A painting on the graphics chip, with its own clock.
final class Scene {
    static let layers = ["sky", "back", "mist", "front", "guide"]
    let about: Painting, life: Life, textures: [MTLTexture], bits: MTLBuffer?, count: Int
    var time: Float = 0, vista: Vista?, rings = [SIMD4<Float>](repeating: .zero, count: 8), nextRing = 1.0, turn = 0, seed: UInt64

    init(_ painting: Painting, textures: [MTLTexture], device: MTLDevice, seed: UInt64) {
        self.textures = textures; self.seed = seed
        life = .of(painting.name, night: painting.night); count = life.first.count + life.second.count
        bits = count > 0 ? device.makeBuffer(length: count * 48, options: .storageModeShared) : nil   // starts as zeros, which the shader takes to mean new
        var about = painting; about.layers = [:]; self.about = about
    }
    /// The same painting with its clock at the start.
    init(again old: Scene) { vista = old.vista; about = old.about; life = old.life; textures = old.textures; bits = old.bits; count = old.count; seed = old.seed &+ 1 }

    func chance() -> Float { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Float(seed >> 40) / Float(1 << 24) }

    func step(_ dt: Float) {
        time += dt
        for i in rings.indices where rings[i].w > 0 { rings[i].z += dt; if rings[i].z > 9 { rings[i].w = 0 } }
        guard life.rings > 0, let water = about.air["water"], water > 0, Double(time) > nextRing else { return }
        rings[turn] = SIMD4(chance() * 1600, water + 14 + chance() * (about.high - water - 40), 0, 0.5 + 0.5 * chance())
        turn = (turn + 1) % rings.count; nextRing = Double(time) + life.rings * Double(0.4 + 1.2 * chance())
    }

    func look(_ size: CGSize, shown: Float, dt: Float, leaving: Bool) -> Look {
        var u = Look(); let air = { (key: String) in self.about.air[key] ?? 0 }, night: Float = about.night ? 1 : 0
        let lie = Stage.lie(about, size)
        u.frame = SIMD4(Float(lie.W), Float(lie.H), Float(lie.left), Float(lie.top))
        u.clock = SIMD4(time, shown, night, dt)
        u.land = SIMD4(air("water"), air("mist"), air("haze"), about.high)
        if let moon = about.moon { u.lights.x = moon.x; u.lights.y = moon.y }
        if let sun = about.sun { u.lights.z = sun.x; u.lights.w = sun.y }
        u.cloud = about.cloud; u.tint = about.tint; u.tint.w = life.plume
        u.sky = SIMD4(night * life.aurora, night * life.storm, about.sun == nil ? 0 : (1 - night) * life.rays, life.stars)
        // The wind rises and falls over minutes, so no two visits are quite alike.
        let own = Float(seed0 % 1000), slow = sin(time * 0.021 + own) + 0.6 * sin(time * 0.0137 + own * 1.7)
        u.wind = SIMD4(0.85 + 0.3 * slow, textures[1].width == 1 && textures[3].width == 1 ? 1 : 0, leaving ? 1 : 0, (1 - night) * life.shade)
        u.bits = SIMD4(Float(life.first.kind), Float(life.second.kind), Float(life.first.count), Float(seed0 % 997) / 997)
        u.flock = SIMD4(Float(life.birds), life.size, life.fly, life.circling ? 1 : 0)
        u.rings = (rings[0], rings[1], rings[2], rings[3], rings[4], rings[5], rings[6], rings[7])
        return u
    }
    fileprivate(set) lazy var seed0 = seed
}

@MainActor final class Stage: NSObject, MTKViewDelegate {
    static let fade: Float = 4, long: Float = 3 * 3600   // seconds. A clock that runs on for days would lose its fine steps.
    let device: MTLDevice, queue: MTLCommandQueue, noise: MTLTexture, blank: [MTLTexture]
    let paint, bit, bird, car, glass: MTLRenderPipelineState, drift: MTLComputePipelineState
    var now: Scene?, before: Scene?, shown: Float = 1, last: CFTimeInterval = 0, step: Float = 0

    private let library: MTLLibrary
    private var vistas: [String: Vista] = [:]

    /// One part of the shader, made for one place, so that no place pays for another.
    func part(_ name: String, of place: Place) throws -> MTLFunction {
        let which = MTLFunctionConstantValues(); var n = place.rawValue; which.setConstantValue(&n, type: .int, index: 0); return try library.makeFunction(name: name, constantValues: which)
    }

    init(shaders: [URL]) throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { throw Trouble("This Mac has no Metal") }
        self.device = device; self.queue = queue
        let library = try device.makeLibrary(source: shaders.map { try String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n"), options: nil)
        self.library = library
        func part(_ name: String) throws -> MTLFunction { guard let f = library.makeFunction(name: name) else { throw Trouble("No \(name) in the shader") }; return f }
        func pipe(_ from: String, _ to: String) throws -> MTLRenderPipelineState {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = try part(from); d.fragmentFunction = try part(to)
            let c = d.colorAttachments[0]!
            c.pixelFormat = .bgra8Unorm; c.isBlendingEnabled = true
            c.sourceRGBBlendFactor = .one; c.sourceAlphaBlendFactor = .one; c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            return try device.makeRenderPipelineState(descriptor: d)
        }
        paint = try pipe("cover", "paint"); bit = try pipe("bit", "speck"); bird = try pipe("bird", "feather"); car = try pipe("car", "lamp"); glass = try pipe("cover", "glass")
        drift = try device.makeComputePipelineState(function: part("drift"))

        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Unorm, width: 1024, height: 1024, mipmapped: true)
        d.usage = [.shaderRead, .shaderWrite]; d.storageMode = .private
        let make = try device.makeComputePipelineState(function: part("noise"))
        guard let noise = device.makeTexture(descriptor: d), let buffer = queue.makeCommandBuffer(), let work = buffer.makeComputeCommandEncoder() else { throw Trouble("Metal would not start") }
        work.setComputePipelineState(make); work.setTexture(noise, index: 0)
        work.dispatchThreadgroups(MTLSize(width: 128, height: 128, depth: 1), threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1)); work.endEncoding()
        let mips = buffer.makeBlitCommandEncoder(); mips?.generateMipmaps(for: noise); mips?.endEncoding()
        buffer.commit(); self.noise = noise

        let one = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 1, height: 1, mipmapped: false)
        blank = try [UInt32(0), 0xff000000].map { color in
            guard let t = device.makeTexture(descriptor: one) else { throw Trouble("Metal is out of room") }
            var color = color; t.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &color, bytesPerRow: 4); return t
        }
    }

    /// How a painting lies on a screen, as live/player.js has it: the whole size, and how much is off the left and the top.
    nonisolated static func lie(_ p: Painting, _ size: CGSize) -> (W: Double, H: Double, left: Double, top: Double) {
        let w = Double(size.width), h = Double(size.height), high = Double(p.high)
        if p.live {   // keeps the summit and the water, whatever the shape of the screen
            let k = max(w / 1600, h / high), lost = high * k - h, rim = p.name == "monument-valley" ? lost - 60 * k : 0   // there the sky can go before the rim
            return (1600 * k, high * k, ((1600 * k - w) * 0.6).rounded(), max(min(lost * 0.7, 130 * k), rim).rounded())
        }
        let k = max(w / 1600, h / high), W = max(w, (1600 * k - 0.01).rounded(.up)), H = max(h, (high * k - 0.01).rounded(.up))
        func lean(_ full: Double, _ part: Double, _ at: Double) -> Double {
            let lost = full - part, to = min(max(full * at - part / 2, 0), lost), pull = min(1, 2 * lost / full)
            return (lost / 2 + (to - lost / 2) * pull * pull).rounded()
        }
        return (W, H, lean(W, w, Double(p.air["across"] ?? 800) / 1600), p.foot ? H - h : lean(H, h, Double(p.air["down"] ?? 450) / 900))
    }
    /// Large enough for every screen.
    nonisolated static func fit(_ sizes: [CGSize], high: Float) -> (Int, Int) {
        let k = min(sizes.map { max(Double($0.width) / 1600, Double($0.height) / Double(high)) }.max() ?? 2, 16384 / max(1600, Double(high)))
        return (Int((1600 * k).rounded(.up)), Int((Double(high) * k).rounded(.up)))
    }

    func texture(_ image: CGImage, mips: Bool) throws -> MTLTexture {
        let w = image.width, h = image.height, d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: mips)
        guard let t = device.makeTexture(descriptor: d),
              let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), let data = c.data else { throw Trouble("No room for a painting") }
        c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        t.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: data, bytesPerRow: w * 4)
        if mips { blur(t) }
        return t
    }
    /// Fills in the smaller, softer copies of a picture.
    func blur(_ t: MTLTexture) { if let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() { blit.generateMipmaps(for: t); blit.endEncoding(); buffer.commit() } }

    func show(_ painting: Painting, seed: UInt64, moving: Bool) throws {
        let textures = try Scene.layers.map { key in try painting.layers[key].map { try texture($0, mips: key == "guide") } ?? blank[key == "guide" ? 1 : 0] }
        let next = Scene(painting, textures: textures, device: device, seed: seed)
        if painting.live { if vistas[painting.name] == nil { vistas[painting.name] = try Vista(painting.name, stage: self) }; next.vista = vistas[painting.name] }
        let same = now?.about.name == painting.name && now?.about.night == painting.night
        if same, let now { next.time = now.time }   // the same place at a new size
        turnTo(next, fading: moving && !same)
    }
    private func turnTo(_ next: Scene, fading: Bool) { before = fading ? now : nil; shown = before == nil ? 1 : 0; now = next }

    /// Ends a fade at once. True if there was one.
    func settle() -> Bool { guard before != nil else { return false }; before = nil; shown = 1; return true }

    private func advance(_ dt: Float) {
        step = dt; now?.step(dt); before?.step(dt)
        if before != nil { shown += dt / Stage.fade; if shown >= 1 { shown = 1; before = nil } }
        if let now, before == nil, now.time > Stage.long { turnTo(Scene(again: now), fading: true) }
    }

    func encode(_ buffer: MTLCommandBuffer, to target: MTLRenderPassDescriptor, size: CGSize, moved: Bool) {
        let scenes = [(before, Float(1), true), (now, shown, false)].compactMap { s, a, leaving in s.map { ($0, $0.look(size, shown: a, dt: step, leaving: leaving)) } }
        // The air is the same on every screen, so it moves once for them all.
        if moved, let work = buffer.makeComputeCommandEncoder() {
            work.setComputePipelineState(drift); work.setTexture(noise, index: 5)
            for (scene, look) in scenes where scene.bits != nil && (scene !== before || scene.bits !== now?.bits) {
                var look = look
                work.setBytes(&look, length: MemoryLayout<Look>.stride, index: 0); work.setBuffer(scene.bits, offset: 0, index: 1)
                work.dispatchThreadgroups(MTLSize(width: (scene.count + 63) / 64, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
            }
            work.endEncoding()
        }
        var live: [ObjectIdentifier: (MTLTexture, Air)] = [:]
        for (scene, look) in scenes { if let vista = scene.vista { let air = vista.air(look, size, time: Double(scene.time), seed: scene.seed0); if let whole = vista.paint(buffer, look, air, size, noise: noise) { live[ObjectIdentifier(scene)] = (whole, air) } } }
        for vista in vistas.values where !scenes.contains(where: { $0.0.vista === vista }) { vista.rest() }
        guard let pen = buffer.makeRenderCommandEncoder(descriptor: target) else { return }
        var screen = SIMD2(Float(size.width), Float(size.height))
        for (scene, look) in scenes {
            var look = look
            pen.setVertexBytes(&look, length: MemoryLayout<Look>.stride, index: 0); pen.setFragmentBytes(&look, length: MemoryLayout<Look>.stride, index: 0); pen.setVertexBytes(&screen, length: 8, index: 2)
            pen.setFragmentTextures(scene.textures + [noise], range: 0..<6)
            if let (whole, air) = live[ObjectIdentifier(scene)] { scene.vista?.lay(pen, whole, air) }
            else { pen.setRenderPipelineState(paint); pen.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3) }
            func each(_ pipe: MTLRenderPipelineState, _ count: Int) { pen.setRenderPipelineState(pipe); pen.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: count) }
            if scene.life.cars > 0, scene.about.night, let road = scene.road {
                pen.setVertexBytes(road, length: road.count * 8, index: 3); var count = Int32(road.count); pen.setVertexBytes(&count, length: 4, index: 4)
                each(car, scene.life.cars)
            }
            if scene.life.birds > 0, !scene.about.night { each(bird, scene.life.birds) }
            if let bits = scene.bits { pen.setVertexBuffer(bits, offset: 0, index: 1); each(bit, scene.count) }
        }
        pen.endEncoding()
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    func draw(in view: MTKView) {
        guard now != nil, let target = view.currentRenderPassDescriptor, let drawable = view.currentDrawable, let buffer = queue.makeCommandBuffer() else { return }
        encode(buffer, to: target, size: view.drawableSize, moved: beat(view.preferredFramesPerSecond))
        buffer.present(drawable); buffer.commit()
    }
    /// Moves the clock on. With more than one window, only the first to ask in each frame does, and is told so.
    func beat(_ fps: Int) -> Bool {
        let time = CACurrentMediaTime(), gone = time - last
        guard gone > 0.6 / Double(max(fps, 1)) else { return false }
        last = time; advance(Float(min(gone, 0.1))); return true
    }

    /// Runs the clock on by some seconds and draws one picture, for checking a build.
    func picture(_ size: CGSize, after seconds: Double, to file: URL) throws {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: Int(size.width), height: Int(size.height), mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared
        guard let t = device.makeTexture(descriptor: d) else { throw Trouble("No room for a picture") }
        let target = MTLRenderPassDescriptor()
        target.colorAttachments[0].texture = t; target.colorAttachments[0].loadAction = .clear; target.colorAttachments[0].storeAction = .store
        let run = now?.vista == nil ? seconds : min(seconds, 40), frames = max(1, Int(run * 30)); var spent = 0.0
        now?.time = Float(max(0, seconds - run))   // a place drawn live can start late in its day
        for n in 0..<frames {
            guard let buffer = queue.makeCommandBuffer() else { throw Trouble("Metal stopped") }
            advance(1 / 30)
            if n < frames - 20 { air(buffer) } else { encode(buffer, to: target, size: size, moved: true) }
            buffer.commit(); buffer.waitUntilCompleted()
            if let problem = buffer.error { throw problem }
            if n >= frames - 20 { spent += buffer.gpuEndTime - buffer.gpuStartTime }
        }
        let row = d.width * 4; var bytes = [UInt8](repeating: 0, count: row * d.height)
        t.getBytes(&bytes, bytesPerRow: row, from: MTLRegionMake2D(0, 0, d.width, d.height), mipmapLevel: 0)
        guard let from = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: d.width, height: d.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: row, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: from, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else { throw Trouble("No picture") }
        try png.write(to: file)
        print("\(now?.about.name ?? "") \(String(format: "%.2f", spent / Double(min(frames, 20)) * 1000)) ms a frame")
    }
    private func air(_ buffer: MTLCommandBuffer) {
        guard let now, let bits = now.bits, let work = buffer.makeComputeCommandEncoder() else { return }
        var look = now.look(CGSize(width: 1600, height: 900), shown: 1, dt: step, leaving: false)
        work.setComputePipelineState(drift); work.setTexture(noise, index: 5); work.setBytes(&look, length: MemoryLayout<Look>.stride, index: 0); work.setBuffer(bits, offset: 0, index: 1)
        work.dispatchThreadgroups(MTLSize(width: (now.count + 63) / 64, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1)); work.endEncoding()
    }
}

extension Scene {
    /// The lamps along the bridge, which mark its road.
    var road: [SIMD2<Float>]? {
        let deck = about.lamps.filter { $0.y > 640 && $0.y < 745 }.sorted { $0.x < $1.x }
        return deck.count > 2 ? Array(deck.prefix(120)) : nil
    }
}
