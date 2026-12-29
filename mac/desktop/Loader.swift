// Opens the page of paintings out of sight, has layers.js take one apart, and lets the page go again.
import AppKit
import WebKit

/// One painting in layers, and what is known about it.
struct Painting {
    var name = "", title = "", night = false, high: Float = 900, foot = false, live = false   // live: drawn by Vista, with no picture behind it
    var air: [String: Float] = [:]
    var moon: SIMD2<Float>?, sun: SIMD2<Float>?, lamps: [SIMD2<Float>] = []
    var cloud = SIMD4<Float>(), tint = SIMD4<Float>(1, 1, 1, 0)
    var layers: [String: CGImage] = [:]
}

struct Trouble: Error, CustomStringConvertible { let description: String; init(_ words: String) { description = words } }

@MainActor final class Loader: NSObject, WKNavigationDelegate {
    let page: URL, script: String
    private var opened: CheckedContinuation<Void, Error>?

    init(page: URL, script: URL) throws { self.page = page; self.script = try String(contentsOf: script, encoding: .utf8) }

    private func open() async throws -> WKWebView {
        let view = WKWebView(frame: .zero)   // with no size, the page's own player has nothing to do
        view.navigationDelegate = self
        try await withCheckedThrowingContinuation { finish(.failure(Trouble("Another page was opened"))); opened = $0; view.loadFileURL(page, allowingReadAccessTo: page) }
        return view
    }
    private func finish(_ result: Result<Void, Error>) { opened?.resume(with: result); opened = nil }
    func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) { finish(.success(())) }
    func webView(_ view: WKWebView, didFail navigation: WKNavigation!, withError problem: Error) { finish(.failure(problem)) }
    func webView(_ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError problem: Error) { finish(.failure(problem)) }
    func webViewWebContentProcessDidTerminate(_ view: WKWebView) { finish(.failure(Trouble("The page ended early"))) }

    func places() async throws -> [[String]] {
        let answer = try await open().evaluateJavaScript("quietWest.places")
        guard let places = answer as? [[String]], !places.isEmpty else { throw Trouble("The page has no paintings") }
        return places
    }

    /// `fit` gives the size to paint the whole picture at, from how high it is for 1600 across.
    func painting(_ name: String, night: Bool, fit: (Float) -> (Int, Int)) async throws -> Painting {
        if Vista.has(name) {
            var out = Painting(); out.name = name; out.night = night; out.title = name.replacingOccurrences(of: "-", with: " ").capitalized; out.high = Vista.high; out.live = true; out.air = ["water": 716]; return out
        }
        let view = try await open()
        let box = try await view.evaluateJavaScript("(SCENES['\(name)']?.svg.match(/viewBox=\"0 0 (\\d+) (\\d+)/) || []).slice(1).map(Number)") as? [Double] ?? []
        guard box.count == 2 else { throw Trouble("No painting called \(name)") }
        let (w, h) = fit(Float(1600 * box[1] / box[0]))
        guard let all = try await view.callAsyncJavaScript(script, arguments: ["name": name, "night": night, "w": w, "h": h], contentWorld: .page) as? [String: Any] else { throw Trouble("\(name) did not come apart") }
        func pair(_ any: Any?) -> SIMD2<Float>? { (any as? [Double]).flatMap { $0.count == 2 ? SIMD2(Float($0[0]), Float($0[1])) : nil } }
        var out = Painting()
        out.name = name; out.night = night; out.title = all["title"] as? String ?? name
        out.high = Float(all["high"] as? Double ?? 900); out.foot = all["foot"] as? String == "Max"
        out.air = (all["air"] as? [String: Double] ?? [:]).mapValues { Float($0) }
        out.moon = pair(all["moon"]); out.sun = pair(all["sun"]); out.lamps = (all["lamps"] as? [Any] ?? []).compactMap(pair)
        if let cloud = (all["clouds"] as? [[String: Any]])?.first, let color = cloud["color"] as? [Double], color.count == 3 {
            let read = { (key: String) in Float(cloud[key] as? Double ?? 0) }
            out.cloud = SIMD4(read("from"), read("to"), read("strength"), read("cut")); out.tint = SIMD4(Float(color[0]), Float(color[1]), Float(color[2]), 0)
        }
        let packed = all.compactMapValues { $0 as? String }.filter { ["sky", "back", "mist", "front", "guide"].contains($0.key) }
        out.layers = await Task.detached {
            packed.compactMapValues { text in Data(base64Encoded: text).flatMap { CGImageSourceCreateWithData($0 as CFData, nil) }.flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) } }
        }.value
        guard out.layers["sky"] != nil else { throw Trouble("\(name) has no sky") }
        return out
    }
}
