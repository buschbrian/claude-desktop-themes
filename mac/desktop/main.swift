// Plays the paintings on the Mac desktop, behind the icons. install.sh builds this folder into an app.
//
// Each screen gets a window at the desktop's own level, drawn with Metal. It follows light and dark mode, turns to a
// new place every few minutes, and holds still when a window fills the screen, in Low Power Mode, or when Reduce Motion is on.
import AppKit
import IOKit.ps
import MetalKit
import ServiceManagement

/// The painting on one screen. `sight` is empty and lies over all but the edges, so it is hidden when a window
/// fills the screen, though the painting still shows a little behind the menu bar and the Dock.
struct Wall { let window: NSWindow, view: MTKView, sight: NSWindow }

@MainActor final class Desk: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let stage: Stage, loader: Loader, glass: Glass
    var walls: [CGDirectDisplayID: Wall] = [:]
    var places: [[String]] = []
    var item: NSStatusItem?
    var hung = "", wanted = "", sizes: [CGSize] = [], begun: Date?, turn = 0, since = Date(), order: [String] = [], looks: NSKeyValueObservation?

    init(stage: Stage, loader: Loader) { self.stage = stage; self.loader = loader; glass = Glass(stage: stage) }

    var kept: String {
        get { UserDefaults.standard.string(forKey: "place") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "place") }
    }
    /// Minutes before the next place, or 0 for a new one each day.
    var every: Int {
        get { UserDefaults.standard.object(forKey: "every") as? Int ?? 5 }
        set { UserDefaults.standard.set(newValue, forKey: "every") }
    }
    /// How strongly the glass over Visual Studio Code shows the painting, or 0 for no glass.
    var clear: Float {
        get { UserDefaults.standard.float(forKey: "glass") }
        set { UserDefaults.standard.set(newValue, forKey: "glass"); glass.strength = newValue }
    }
    var night: Bool { NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }

    func applicationDidFinishLaunching(_ note: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "mountain.2", accessibilityDescription: "Quiet West")
        item.menu = NSMenu()
        item.menu?.delegate = self
        self.item = item
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(hang), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        center.addObserver(self, selector: #selector(rest), name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        center.addObserver(self, selector: #selector(powerChanged), name: .NSProcessInfoPowerStateDidChange, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(rest), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        looks = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in DispatchQueue.main.async { self?.choosePlace() } }
        Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.rest(); self?.choosePlace() } }
        hang()
        glass.strength = clear
    }

    // Keeps the painting on each screen that is still there, so plugging one in does not blink the others.
    @objc func hang() {
        var gone = walls
        for screen in NSScreen.screens {
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else { continue }
            let wall = gone.removeValue(forKey: id) ?? wall(screen.frame)
            walls[id] = wall
            if wall.window.frame != screen.frame { wall.window.setFrame(screen.frame, display: true) }
            wall.sight.setFrame(screen.visibleFrame.insetBy(dx: 30, dy: 30), display: true)
        }
        for (id, wall) in gone { wall.window.close(); wall.sight.close(); walls[id] = nil }
        choosePlace()
        if stage.now != nil { show() }
    }

    // Made at full size: on macOS 27 a Metal view that starts with no size never shows, even once it is given one.
    func wall(_ frame: NSRect) -> Wall {
        let view = MTKView(frame: NSRect(origin: .zero, size: frame.size), device: stage.device)
        view.colorPixelFormat = .bgra8Unorm
        view.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        view.delegate = stage
        view.isPaused = true
        let wall = Wall(window: pane(frame), view: view, sight: pane(frame))
        wall.window.contentView = view
        wall.sight.backgroundColor = .clear
        wall.sight.isOpaque = false
        return wall
    }

    func pane(_ frame: NSRect) -> NSWindow {
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true
        window.hasShadow = false
        window.canHide = false
        return window
    }

    // MARK: Which place

    /// The same place each day as the look in the Claude app, which leaves the town out.
    var today: String {
        let daily = places.map { $0[0] }.filter { $0 != "dust-and-starlight" }, day = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
        return daily[Int((utc.date(from: day) ?? Date()).timeIntervalSince1970 / 86400) % daily.count]
    }
    /// Goes through every place in a mixed order before any comes round again.
    func next() -> String {
        guard places.count > 1 else { return wanted }
        order.removeAll { $0 == wanted }
        if order.isEmpty { order = places.map { $0[0] }.filter { $0 != wanted }.shuffled() }
        return order.removeFirst()
    }

    /// Starts one piece of slow work, unless some is under way. The page can fail to answer, so after a minute it is given up.
    func begin(_ work: @escaping (Int) async throws -> Void) {
        if let begun, Date().timeIntervalSince(begun) < 60 { return }
        begun = Date(); turn += 1
        let mine = turn
        Task {
            do { try await work(mine) } catch { print("Did not load: \(error)"); if mine == turn { begun = nil }; return }   // the timer tries again
            if mine == turn { begun = nil; choosePlace() }
        }
    }

    @objc func choosePlace() {
        guard !walls.isEmpty else { return }
        if places.isEmpty { begin { [self] mine in let all = try await loader.places(); if mine == turn { places = all } }; return }
        if places.contains(where: { $0[0] == kept }) { wanted = kept }
        else if every == 0 { wanted = today }
        else if wanted.isEmpty || seen && Date().timeIntervalSince(since) >= Double(every) * 60 { wanted = next(); since = Date() }
        load()
    }

    /// Paints what is wanted if it is not what hangs. One at a time, and then looks again.
    func load() {
        let night = night, key = "\(wanted),\(night)", now = walls.values.map { $0.window.convertToBacking($0.window.frame).size }.sorted { ($0.width, $0.height) < ($1.width, $1.height) }
        guard key != hung || now != sizes else { return }
        begin { [self] mine in
            let painting = try await loader.painting(wanted, night: night) { Stage.fit(now, high: $0) }
            guard mine == turn else { return }
            try stage.show(painting, seed: .random(in: 1 ... .max), moving: moving)
            hung = key; sizes = now
            print("\(Date().formatted(date: .omitted, time: .standard)) \(key)")
            show()
        }
    }

    // MARK: Moving and resting

    var seen: Bool { glass.shows || walls.values.contains { $0.sight.occlusionState.contains(.visible) } }
    var moving: Bool { !ProcessInfo.processInfo.isLowPowerModeEnabled && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    func show() {
        for wall in walls.values where !wall.window.isVisible { wall.window.orderFrontRegardless(); wall.sight.orderFrontRegardless() }
        rest()
        for wall in walls.values where wall.view.isPaused { wall.view.draw() }
    }
    @objc func rest() {
        let plugged = IOPSGetProvidingPowerSourceType(IOPSCopyPowerSourcesInfo().takeRetainedValue()).takeUnretainedValue() as String == kIOPSACPowerValue
        for wall in walls.values {
            wall.view.preferredFramesPerSecond = plugged && stage.now?.vista == nil ? 60 : 30   // a place drawn live is more work, and moves slowly
            wall.view.isPaused = stage.now == nil || !moving || !wall.sight.occlusionState.contains(.visible)
        }
        glass.moving = moving
        if !moving, stage.settle() { for wall in walls.values { wall.view.draw() } }
    }
    // This one can arrive on another thread.
    @objc nonisolated func powerChanged() { DispatchQueue.main.async { self.rest() } }

    // MARK: The menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, _ what: Any? = nil, on: Bool = false, to menu: NSMenu) {
            let row = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            row.target = self
            row.representedObject = what
            row.state = on ? .on : .off
        }
        add("Next Scene", #selector(skip), to: menu)
        let turns = NSMenu(), row = menu.addItem(withTitle: "Change Scene", action: nil, keyEquivalent: "")
        for n in [2, 5, 10, 30, 60] { add(n == 60 ? "Every Hour" : "Every \(n) Minutes", #selector(turnEvery), n, on: kept.isEmpty && every == n, to: turns) }
        add("Each Day", #selector(turnEvery), 0, on: kept.isEmpty && every == 0, to: turns)
        row.submenu = turns
        let panes = NSMenu(), pane = menu.addItem(withTitle: "Glass over VS Code", action: nil, keyEquivalent: "")
        for (title, much) in [("Off", 0), ("Faint", 0.3), ("Medium", 0.55), ("Strong", 0.9)] as [(String, Float)] { add(title, #selector(glaze), much, on: clear == much, to: panes) }
        pane.submenu = panes
        menu.addItem(.separator())
        for place in places where place.count == 2 { add(place[1], #selector(choose), place[0], on: place[0] == kept, to: menu) }
        menu.addItem(.separator())
        if #available(macOS 13, *) { add("Start at Login", #selector(startAtLogin), on: SMAppService.mainApp.status == .enabled, to: menu) }
        add("Quit Quiet West", #selector(quit), to: menu)
    }
    @available(macOS 13, *) @objc func startAtLogin() {
        let me = SMAppService.mainApp
        do { if me.status == .enabled { try me.unregister() } else { try me.register() } } catch { NSApp.activate(ignoringOtherApps: true); NSApp.presentError(error) }
        // macOS can hold it back until the person allows it there.
        if me.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
    @objc func skip() { if every == 0 { every = 5 }; kept = ""; wanted = next(); since = Date(); if !wanted.isEmpty { load() } }
    @objc func turnEvery(_ row: NSMenuItem) { every = row.representedObject as? Int ?? 5; kept = ""; since = Date(); choosePlace() }
    @objc func glaze(_ row: NSMenuItem) { clear = row.representedObject as? Float ?? 0 }
    @objc func choose(_ row: NSMenuItem) { kept = row.representedObject as? String ?? ""; since = Date(); choosePlace() }
    @objc func quit() { NSApp.terminate(nil) }
}

func here(_ name: String, _ type: String, _ folder: String) -> URL {
    let file = Bundle.main.url(forResource: name, withExtension: type) ?? URL(fileURLWithPath: "\(folder)/\(name).\(type)")
    guard FileManager.default.fileExists(atPath: file.path) else { print("No file at \(file.path)"); exit(1) }
    return file
}

setvbuf(stdout, nil, _IOLBF, 0)
let words = CommandLine.arguments, proof = words.count > 2 && words[1] == "--picture"
// Another copy, such as one in a different folder, is already playing.
if !proof, let id = Bundle.main.bundleIdentifier, NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) { print("Already running"); exit(0) }
let app = NSApplication.shared
app.setActivationPolicy(proof ? .prohibited : .accessory)
let (stage, loader): (Stage, Loader) = MainActor.assumeIsolated {
    do { return (try Stage(shaders: [here("scene", "metal", "."), here("vista", "metal", ".")]), try Loader(page: here("quiet-west", "html", "../../live"), script: here("layers", "js", "."))) } catch { print(error); exit(1) }
}
let desk = MainActor.assumeIsolated { Desk(stage: stage, loader: loader) }
if proof {
    // For checking a build:  --picture <file.png> [place] [day or night] [seconds in] [width] [height]
    let at = { (n: Int, other: String) in words.count > n ? words[n] : other }
    let size = CGSize(width: Double(at(6, "3024")) ?? 3024, height: Double(at(7, "1964")) ?? 1964)
    DispatchQueue.main.asyncAfter(deadline: .now() + 100) { print("No picture in time"); exit(1) }
    Task { @MainActor in
        do {
            let painting = try await loader.painting(at(3, "tetons"), night: at(4, "day") == "night") { Stage.fit([size], high: $0) }
            try stage.show(painting, seed: 7, moving: false)
            try stage.picture(size, after: Double(at(5, "20")) ?? 20, to: URL(fileURLWithPath: words[2]))
            exit(0)
        } catch { print(error); exit(1) }
    }
} else { app.delegate = desk }
app.run()
