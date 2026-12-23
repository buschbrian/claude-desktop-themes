// Plays the paintings on the Mac desktop, behind the icons. install.sh builds it into an app.
//
// Each screen gets a window at the desktop's own level that shows live/quiet-west.html. It follows light and
// dark mode, and rests when a window fills the screen, in Low Power Mode, or when Reduce Motion is on.
import AppKit
import ServiceManagement
import WebKit

/// The painting on one screen. `sight` is empty and lies over all but the edges, so it is hidden when a window
/// fills the screen, though the painting still shows a little behind the menu bar and the Dock.
struct Wall { let window: NSWindow, view: WKWebView, sight: NSWindow }

@MainActor final class Desk: NSObject, NSApplicationDelegate, NSMenuDelegate, WKNavigationDelegate {
    let page: URL
    let proof: URL?   // where to save one picture and quit, for checking a build
    var walls: [CGDirectDisplayID: Wall] = [:]
    var places: [[String]] = []
    var item: NSStatusItem?

    init(page: URL, proof: URL?) { self.page = page; self.proof = proof }

    var kept: String {
        get { UserDefaults.standard.string(forKey: "place") ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: "place") }
    }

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
        hang()
        if proof != nil { DispatchQueue.main.asyncAfter(deadline: .now() + 60) { print("No picture after a minute"); exit(1) } }
    }

    // Keeps the painting on each screen that is still there, so plugging one in does not blink the others.
    @objc func hang() {
        var gone = walls
        for screen in NSScreen.screens {
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else { continue }
            let wall = gone.removeValue(forKey: id) ?? wall()
            walls[id] = wall
            if wall.window.frame != screen.frame { wall.window.setFrame(screen.frame, display: true) }
            wall.sight.setFrame(screen.visibleFrame.insetBy(dx: 30, dy: 30), display: true)
        }
        for (id, wall) in gone { wall.window.close(); wall.sight.close(); walls[id] = nil }
    }

    func wall() -> Wall {
        let view = WKWebView()
        view.navigationDelegate = self
        let wall = Wall(window: pane(), view: view, sight: pane())
        wall.window.contentView = view
        wall.sight.backgroundColor = .clear
        wall.sight.isOpaque = false
        load(view)
        return wall
    }

    func pane() -> NSWindow {
        let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.ignoresMouseEvents = true
        window.hasShadow = false
        window.canHide = false
        return window
    }

    // The page reads the place to keep from the end of its address.
    func load(_ view: WKWebView) { view.loadFileURL(URL(string: "#" + kept, relativeTo: page) ?? page, allowingReadAccessTo: page.deletingLastPathComponent()) }
    func tell(_ view: WKWebView, _ words: String) { view.evaluateJavaScript(words + ";0", completionHandler: nil) }
    func keep(_ view: WKWebView) { tell(view, "quietWest.keep('\(kept)')") }

    func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
        // The desktop picture shows until the painting is ready.
        let painted = "const c = document.querySelector('canvas'); while (c.width === 300) await new Promise(done => setTimeout(done, 50))"
        view.callAsyncJavaScript(painted, in: nil, in: .page) { [weak self] _ in self?.show(view) }
        view.evaluateJavaScript("quietWest.places") { [weak self] answer, _ in
            if let places = answer as? [[String]] { self?.places = places }
        }
        guard let proof else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
            view.takeSnapshot(with: nil) { image, problem in
                guard let data = image?.tiffRepresentation, let picture = NSBitmapImageRep(data: data)?.representation(using: .png, properties: [:]) else {
                    print("No picture: \(String(describing: problem))"); exit(1)
                }
                do { try picture.write(to: proof); exit(0) } catch { print(error); exit(1) }
            }
        }
    }

    func webView(_ view: WKWebView, didFail navigation: WKNavigation!, withError problem: Error) { failed(problem) }
    func webView(_ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError problem: Error) { failed(problem) }
    func failed(_ problem: Error) { print("The page did not load: \(problem)"); if proof != nil { exit(1) } }

    func show(_ view: WKWebView) {
        for wall in walls.values where wall.view === view { wall.window.orderFrontRegardless(); wall.sight.orderFrontRegardless() }
        rest()
    }

    // macOS can end the page's process, such as when memory is short.
    func webViewWebContentProcessDidTerminate(_ view: WKWebView) {
        view.window?.orderOut(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self, weak view] in if let view { self?.load(view) } }
    }

    @objc func rest() {
        let low = ProcessInfo.processInfo.isLowPowerModeEnabled
        for wall in walls.values { tell(wall.view, "window.quietWest?.still(\(low || !wall.sight.occlusionState.contains(.visible)))") }
    }
    // This one can arrive on another thread.
    @objc nonisolated func powerChanged() { DispatchQueue.main.async { self.rest() } }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, _ place: String? = nil) {
            let row = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            row.target = self
            row.representedObject = place
            if let place { row.state = place == kept ? .on : .off }
        }
        add("A New One Each Day", #selector(choose), "")
        menu.addItem(.separator())
        for place in places where place.count == 2 { add(place[1], #selector(choose), place[0]) }
        menu.addItem(.separator())
        if #available(macOS 13, *) {
            add("Start at Login", #selector(startAtLogin))
            menu.items.last?.state = SMAppService.mainApp.status == .enabled ? .on : .off
        }
        add("Quit Quiet West", #selector(quit))
    }
    @available(macOS 13, *) @objc func startAtLogin() {
        let me = SMAppService.mainApp
        do { if me.status == .enabled { try me.unregister() } else { try me.register() } } catch { NSApp.activate(ignoringOtherApps: true); NSApp.presentError(error) }
        // macOS can hold it back until the person allows it there.
        if me.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
    @objc func choose(_ row: NSMenuItem) {
        kept = row.representedObject as? String ?? ""
        for wall in walls.values { keep(wall.view) }
    }
    @objc func quit() { NSApp.terminate(nil) }
}

let words = CommandLine.arguments
let page = Bundle.main.url(forResource: "quiet-west", withExtension: "html") ?? URL(fileURLWithPath: "../live/quiet-west.html")
guard FileManager.default.fileExists(atPath: page.path) else { print("No page at \(page.path)"); exit(1) }
let proof = words.count > 2 && words[1] == "--picture" ? URL(fileURLWithPath: words[2]) : nil
// Another copy, such as one in a different folder, is already playing.
if proof == nil, let id = Bundle.main.bundleIdentifier, NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) { print("Already running"); exit(0) }
let app = NSApplication.shared
let desk = MainActor.assumeIsolated { Desk(page: page, proof: proof) }
app.delegate = desk
app.setActivationPolicy(.accessory)
app.run()
