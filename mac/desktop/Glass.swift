// A sheet of glass over the front window of Visual Studio Code, through which the painting behind it shows.
//
// Nothing in that program is changed. The sheet is this app's own window: it lets every click through, follows the
// other window about, and lies just above it, so whatever covers that window covers the glass too. macOS tells any
// app where windows are, and this asks for nothing more than that: not their titles, and not what is in them.
import AppKit
import MetalKit

@MainActor final class Glass: NSObject, MTKViewDelegate {
    static let app = "com.microsoft.VSCode"
    let stage: Stage, window: NSPanel, view: MTKView
    var strength: Float = 0 { didSet { follow() } }
    var moving = true { didSet { pace() } }
    private(set) var over: CGWindowID = 0
    private var scene: MTLTexture?, timer: Timer?, drawn = "", busy = Date.distantPast, light = SIMD2<Float>(-999, -999)
    var shows: Bool { over != 0 }

    init(stage: Stage) {
        self.stage = stage
        let box = NSRect(x: 0, y: 0, width: 800, height: 600)   // never none; see Desk.wall
        window = NSPanel(contentRect: box, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        view = MTKView(frame: box, device: stage.device)
        super.init()
        window.isReleasedWhenClosed = false; window.isOpaque = false; window.backgroundColor = .clear; window.hasShadow = false
        window.ignoresMouseEvents = true; window.hidesOnDeactivate = false; window.isFloatingPanel = false; window.level = .normal; window.animationBehavior = .none
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        view.colorPixelFormat = .bgra8Unorm; view.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        view.layer?.isOpaque = false; view.preferredFramesPerSecond = 30; view.isPaused = true; view.delegate = self
        window.contentView = view
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(follow), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(follow), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    }

    /// Looks for the window and lies down on it. Often while it is being moved, and seldom otherwise.
    @objc func follow() {
        timer?.invalidate(); timer = nil
        guard strength > 0 else { return leave() }
        defer {
            let next = Timer(timeInterval: busy.timeIntervalSinceNow > -0.6 ? 1 / 60 : over == 0 ? 0.5 : 0.1, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.follow() } }
            RunLoop.main.add(next, forMode: .common); timer = next   // also while a menu is open
        }
        let owners = Set(NSRunningApplication.runningApplications(withBundleIdentifier: Glass.app).map { Int($0.processIdentifier) })
        guard stage.now != nil, !owners.isEmpty, let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return leave() }
        let rows = list.filter { ($0[kCGWindowLayer as String] as? Int) == 0 }, number = { (row: [String: Any]) in row[kCGWindowNumber as String] as? CGWindowID ?? 0 }
        guard let at = rows.firstIndex(where: { row in
            guard owners.contains(row[kCGWindowOwnerPID as String] as? Int ?? -1), let box = Glass.box(row) else { return false }
            return box.width > 380 && box.height > 260
        }), let box = Glass.box(rows[at]), let first = NSScreen.screens.first else { return leave() }
        // Windows are listed from the top of the first screen, and placed from its foot.
        let frame = NSRect(x: box.minX, y: first.frame.maxY - box.maxY, width: box.width, height: box.height)
        if window.frame != frame { busy = Date(); window.setFrame(frame, display: true) }
        let id = number(rows[at])
        if over != id || at == 0 || number(rows[at - 1]) != CGWindowID(window.windowNumber) { window.order(.above, relativeTo: Int(id)); over = id }
        pace()
        // Held still, it is only drawn again when something about it has changed.
        let look = "\(frame) \(strength) \(stage.now.map { "\(ObjectIdentifier($0))" } ?? "")"
        if view.isPaused, look != drawn { drawn = look; view.draw() }
    }
    static func box(_ row: [String: Any]) -> CGRect? { (row[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) } }
    private func leave() { over = 0; drawn = ""; view.isPaused = true; if window.isVisible { window.orderOut(nil) } }
    private func pace() { view.isPaused = over == 0 || !moving; if !view.isPaused { drawn = "" } }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    func draw(in view: MTKView) {
        guard over != 0, let now = stage.now, let screen = window.screen, let target = view.currentRenderPassDescriptor, let drawable = view.currentDrawable, let buffer = stage.queue.makeCommandBuffer() else { return }
        encode(buffer, now, to: target, pane: window.frame, on: screen.frame, moved: moving && stage.beat(view.preferredFramesPerSecond))
        buffer.present(drawable); buffer.commit()
    }

    /// The painting as this screen has it, small, since it will be frosted, and then the glass.
    func encode(_ buffer: MTLCommandBuffer, _ now: Scene, to target: MTLRenderPassDescriptor, pane: NSRect, on screen: NSRect, moved: Bool) {
        let w = Int(screen.width * 0.75), h = Int(screen.height * 0.75)
        if scene?.width != w || scene?.height != h {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: true)
            d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private
            scene = stage.device.makeTexture(descriptor: d)
        }
        guard let scene else { return }
        let small = MTLRenderPassDescriptor()
        small.colorAttachments[0].texture = scene; small.colorAttachments[0].loadAction = .clear; small.colorAttachments[0].storeAction = .store
        stage.encode(buffer, to: small, size: CGSize(width: w, height: h), moved: moved)
        let mips = buffer.makeBlitCommandEncoder(); mips?.generateMipmaps(for: scene); mips?.endEncoding()

        // The pointer is a small lamp that runs along the rim, a little behind the hand.
        let mouse = NSEvent.mouseLocation, to = SIMD2(Float(mouse.x - pane.minX), Float(pane.maxY - mouse.y))
        light = light.x < -900 || !moving ? to : light + (to - light) * 0.22
        target.colorAttachments[0].loadAction = .clear; target.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
        guard let pen = buffer.makeRenderCommandEncoder(descriptor: target) else { return }
        var u = [SIMD4(Float(pane.minX - screen.minX), Float(screen.maxY - pane.maxY), Float(pane.width), Float(pane.height)),
                 SIMD4(Float(screen.width), Float(screen.height), strength, now.about.night ? 1 : 0), SIMD4(light.x, light.y, now.time, Float(target.colorAttachments[0].texture?.width ?? 1) / Float(pane.width))]
        pen.setRenderPipelineState(stage.glass); pen.setFragmentBytes(&u, length: 48, index: 0); pen.setFragmentTexture(scene, index: 0)
        pen.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3); pen.endEncoding()
    }
}
