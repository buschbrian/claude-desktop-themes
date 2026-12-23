// Plays the paintings on the Mac desktop, behind the icons. install.sh builds it into an app.
//
// Each screen gets a window at the desktop's own level that shows live/quiet-west.html. It follows light and
// dark mode, and rests when it is covered, in Low Power Mode, or when Reduce Motion is on.
import AppKit
import ServiceManagement
import WebKit

@MainActor final class Desk: NSObject, NSApplicationDelegate, NSMenuDelegate, WKNavigationDelegate {
    let page: URL
    let proof: URL?   // where to save one picture and quit, for checking a build
    var windows: [NSWindow] = []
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
    }

    @objc func hang() {
        windows.forEach { $0.close() }
        windows = NSScreen.screens.map { screen in
            let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.ignoresMouseEvents = true
            window.hasShadow = false
            window.canHide = false
            let view = WKWebView(frame: NSRect(origin: .zero, size: screen.frame.size))
            view.navigationDelegate = self
            view.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
            window.contentView = view
            window.setFrame(screen.frame, display: true)
            window.orderFrontRegardless()
            return window
        }
    }

    func tell(_ view: WKWebView, _ words: String) { view.evaluateJavaScript(words + ";0", completionHandler: nil) }
    func keep(_ view: WKWebView) { tell(view, "quietWest.keep('\(kept)')") }

    func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
        if !kept.isEmpty { keep(view) }
        rest()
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

    @objc func rest() {
        let low = ProcessInfo.processInfo.isLowPowerModeEnabled
        for window in windows {
            guard let view = window.contentView as? WKWebView else { continue }
            tell(view, "window.quietWest?.still(\(low || !window.occlusionState.contains(.visible)))")
        }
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
        do { if me.status == .enabled { try me.unregister() } else { try me.register() } } catch { print(error) }
        // macOS can hold it back until the person allows it there.
        if me.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
    @objc func choose(_ row: NSMenuItem) {
        kept = row.representedObject as? String ?? ""
        for window in windows { if let view = window.contentView as? WKWebView { keep(view) } }
    }
    @objc func quit() { NSApp.terminate(nil) }
}

let words = CommandLine.arguments
let page = Bundle.main.url(forResource: "quiet-west", withExtension: "html") ?? URL(fileURLWithPath: "../live/quiet-west.html")
guard FileManager.default.fileExists(atPath: page.path) else { print("No page at \(page.path)"); exit(1) }
let app = NSApplication.shared
let proof = words.count > 2 && words[1] == "--picture" ? URL(fileURLWithPath: words[2]) : nil
let desk = MainActor.assumeIsolated { Desk(page: page, proof: proof) }
app.delegate = desk
app.setActivationPolicy(.accessory)
app.run()
