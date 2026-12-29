import AppKit
import SwiftUI
import WebKit

/// YouTube on Safari's engine. It plays inside the panel; when the panel closes mid-video it moves to a small floating window.
/// Closing it stops playback and frees the page's memory.
@MainActor final class Tube: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, NSWindowDelegate {
    @Published var title = ""
    @Published var playing = false
    @Published var isOpen = false
    @Published var mini = false
    @Published var failed = false
    @Published var loading = false
    @Published var watching = false        // on a video page, not search or home
    @Published private(set) var floating = false   // in its own window rather than inside the panel
    private(set) var popped = false        // the user asked for the separate window
    private(set) var web: WKWebView?
    private var moving: Task<Void, Never>?
    private var window: NSPanel?, watch: [NSKeyValueObservation] = [], timer: Timer?
    private let full = NSSize(width: 390, height: 640), small = NSSize(width: 356, height: 291)
    private static let home = URL(string: "https://m.youtube.com/")!

    /// Creates the page if there is none.
    func start(home: Bool = true) {
        guard web == nil else { return }
        let c = WKWebViewConfiguration()
        c.mediaTypesRequiringUserActionForPlayback = []
        let v = WKWebView(frame: .zero, configuration: c)
        // The phone layout is far lighter than the desktop site and fits a small window.
        v.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 Safari/604.1"
        v.navigationDelegate = self; v.uiDelegate = self; v.allowsBackForwardNavigationGestures = true
        web = v
        watch = [v.observe(\.title) { [weak self] v, _ in Task { @MainActor in self?.title = (v.title ?? "").replacingOccurrences(of: " - YouTube", with: "") } },
                 v.observe(\.url) { [weak self] v, _ in Task { @MainActor in
                     let on = v.url?.path == "/watch"; if self?.watching != on { self?.watching = on }
                     if on, let u = v.url { UserDefaults.standard.set(u.absoluteString, forKey: "lastVideo") }
                 } }]
        isOpen = true
        if home { v.load(URLRequest(url: Self.home)) }
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in Task { @MainActor in
            guard let self, let v = self.web else { return }
            let p = (try? await v.evaluateJavaScript("[...document.querySelectorAll('video')].some(v=>!v.paused&&!v.ended)")) as? Bool ?? false; if self.moving == nil, self.playing != p { self.playing = p }
        } }
    }
    /// Moves the page to its own window.
    func float(mini m: Bool) {
        guard let v = web, window == nil else { return }
        let z = m ? small : full
        let w = NSPanel(contentRect: NSRect(origin: .zero, size: z), styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel], backing: .buffered, defer: false)
        w.title = "يوتيوب"; w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden; w.isMovableByWindowBackground = true
        w.level = .floating; w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]; w.isReleasedWhenClosed = false; w.hidesOnDeactivate = false
        w.minSize = NSSize(width: 300, height: 260); w.delegate = self
        mini = m; floating = true
        w.contentView = NSHostingView(rootView: TubeView(tube: self, web: v))
        if let s = NSScreen.main?.visibleFrame { w.setFrame(NSRect(x: s.maxX - z.width - 20, y: s.minY + 20, width: z.width, height: z.height), display: false) }
        window = w; w.orderFrontRegardless(); resume()
    }
    /// Changing windows pauses the page's video, so set it going again.
    private func resume() {
        guard playing else { return }
        moving?.cancel()
        moving = Task { [weak self] in
            for _ in 0..<4 {
                try? await Task.sleep(nanoseconds: 350_000_000)
                guard !Task.isCancelled, let v = self?.web else { return }
                _ = try? await v.evaluateJavaScript("document.querySelector('video')?.play();0")
            }
            self?.moving = nil
        }
    }
    func pop() { popped = true; float(mini: false) }
    /// Brings the page back inside the panel.
    func dock() {
        popped = false
        guard let w = window else { return }
        w.delegate = nil; window = nil; floating = false; w.orderOut(nil); w.contentView = nil; w.close(); resume()
    }
    func close() {
        dock(); moving?.cancel(); moving = nil; timer?.invalidate(); timer = nil; watch = []
        web?.stopLoading(); web?.closeAllMediaPresentations(); web?.navigationDelegate = nil; web?.uiDelegate = nil; web?.removeFromSuperview(); web = nil
        isOpen = false; playing = false; watching = false; loading = false; failed = false; title = ""
    }
    func windowWillClose(_ n: Notification) { close() }
    func toggle() {
        guard let v = web else { return }
        moving?.cancel(); moving = nil
        if playing { v.pauseAllMediaPlayback(); playing = false }
        else { v.evaluateJavaScript("document.querySelector('video')?.play();0"); playing = true }
    }
    func resize() {
        guard let w = window else { return }
        mini.toggle(); let z = mini ? small : full, f = w.frame, s = (w.screen ?? NSScreen.main!).visibleFrame
        w.setFrame(NSRect(x: min(f.maxX - z.width, s.maxX - z.width), y: max(s.minY, min(f.minY, s.maxY - z.height)), width: z.width, height: z.height), display: true, animate: true)
    }
    func go(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines); if t.isEmpty { return }
        start(home: false); failed = false; web?.load(URLRequest(url: Self.target(t)))
    }
    func last() { if let s = UserDefaults.standard.string(forKey: "lastVideo") { go(s) } }
    /// A YouTube link opens that video; anything else is a search.
    static func target(_ t: String) -> URL {
        let link = t.contains("://") ? t : "https://" + t
        if !t.contains(" "), let c = URLComponents(string: link), let h = c.host?.lowercased() {
            var id: String?
            let parts = c.path.split(separator: "/").map(String.init)
            if h == "youtu.be" { id = parts.first }
            else if h == "youtube.com" || h.hasSuffix(".youtube.com") {
                id = c.queryItems?.first { $0.name == "v" }?.value
                if id == nil, let f = parts.first, ["shorts", "live", "embed"].contains(f), parts.count > 1 { id = parts[1] }
                if id == nil { var m = c; m.scheme = "https"; m.host = "m.youtube.com"; return m.url ?? home }
            }
            if let id {
                var u = URLComponents(string: "https://m.youtube.com/watch")!; u.queryItems = [URLQueryItem(name: "v", value: id)]
                if let l = c.queryItems?.first(where: { $0.name == "list" }) { u.queryItems!.append(l) }
                if let l = c.queryItems?.first(where: { $0.name == "t" }) { u.queryItems!.append(l) }
                return u.url!
            }
        }
        var u = URLComponents(string: "https://m.youtube.com/results")!; u.queryItems = [URLQueryItem(name: "search_query", value: t)]; return u.url!
    }
    private static func inside(_ u: URL) -> Bool {
        guard let h = u.host?.lowercased() else { return u.scheme == "about" }
        return ["youtube.com", "google.com", "youtu.be"].contains { h == $0 || h.hasSuffix("." + $0) }
    }
    func webView(_ v: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let u = a.request.url, a.targetFrame?.isMainFrame != false else { return .allow }
        if Self.inside(u) { return .allow }
        if a.navigationType == .linkActivated, ["http", "https"].contains(u.scheme) { NSWorkspace.shared.open(u) }
        return .cancel
    }
    func webView(_ v: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let u = a.request.url, a.navigationType == .linkActivated { if Self.inside(u) { v.load(a.request) } else if ["http", "https"].contains(u.scheme) { NSWorkspace.shared.open(u) } }
        return nil
    }
    func webView(_ v: WKWebView, didStartProvisionalNavigation n: WKNavigation!) { loading = true; failed = false }
    func webView(_ v: WKWebView, didFinish n: WKNavigation!) { loading = false }
    func webView(_ v: WKWebView, didFail n: WKNavigation!, withError e: Error) { loading = false }
    func webView(_ v: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { loading = false; failed = (e as NSError).code != NSURLErrorCancelled && (e as NSError).code != 102 }
    func webViewWebContentProcessDidTerminate(_ v: WKWebView) { v.reload() }
}

/// Holds the shared page. `tall` keeps the page taller than the visible box (YouTube shrinks the video on wide pages);
/// `crop` hides that many points at the top. A real clipping view, so the hidden part never takes clicks.
final class WebBox: NSView {
    var tall: CGFloat?, crop: CGFloat = 0
    override func layout() {
        super.layout(); let h = max(tall ?? bounds.height, bounds.height)
        subviews.first?.frame = NSRect(x: 0, y: bounds.height - h + crop, width: bounds.width, height: h)
    }
}
private struct Web: NSViewRepresentable {
    let web: WKWebView; var tall: CGFloat?; var crop: CGFloat = 0
    func makeNSView(context: Context) -> WebBox { let b = WebBox(); b.clipsToBounds = true; b.tall = tall; b.crop = crop; b.addSubview(web); return b }
    func updateNSView(_ b: WebBox, context: Context) { b.tall = tall; b.crop = crop; b.needsLayout = true }
}

struct Offline: View {
    let tube: Tube
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "wifi.slash").font(.system(size: 30)).foregroundStyle(.secondary)
            Text("مقدرتش أوصل ليوتيوب").font(.headline)
            Button("جرّب تاني") { tube.go("https://m.youtube.com/") }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(.background)
    }
}

struct TubeView: View {
    @ObservedObject var tube: Tube
    let web: WKWebView
    @State private var text = ""
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Color.clear.frame(width: 18, height: 1)   // room for the close button
                icon("chevron.backward", "رجوع") { web.goBack() }
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("دوّر أو الصق رابط", text: $text).textFieldStyle(.plain).environment(\.layoutDirection, .rightToLeft)
                        .onSubmit { tube.go(text); text = "" }
                    if tube.loading { ProgressView().controlSize(.mini) }
                }.font(.system(size: 13)).padding(.horizontal, 10).frame(height: 28).background(.primary.opacity(0.08), in: Capsule())
                icon(tube.mini ? "arrow.up.left.and.arrow.down.right" : "arrow.down.right.and.arrow.up.left", tube.mini ? "كبّر" : "صغّر") { tube.resize() }
            }.padding(.horizontal, 10).frame(height: 42)
            ZStack {
                Web(web: web, tall: tube.mini ? 440 : nil)
                if tube.failed { Offline(tube: tube) }
            }
        }.ignoresSafeArea().background(.regularMaterial)
    }
    private func icon(_ n: String, _ tip: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Image(systemName: n).font(.system(size: 12, weight: .semibold)).frame(width: 28, height: 28).background(.primary.opacity(0.08), in: Circle()) }.buttonStyle(Press()).help(tip).accessibilityLabel(tip)
    }
}

/// YouTube inside the main panel: a search strip, and the player itself once something is open.
struct TubeRow: View {
    @ObservedObject var tube: Tube
    @State private var text = ""
    private let red = Color(red: 0.93, green: 0.16, blue: 0.16)
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 7) {
                if !tube.isOpen {
                    Button { tube.start() } label: { logo }.buttonStyle(Press()).help("افتح يوتيوب").accessibilityLabel("افتح يوتيوب")
                    TextField("يوتيوب: دوّر أو الصق رابط", text: $text).textFieldStyle(.plain).font(.system(size: 13)).onSubmit { tube.go(text); text = "" }
                    if UserDefaults.standard.string(forKey: "lastVideo") != nil { b("arrow.counterclockwise", "آخر فيديو") { tube.last() } }
                } else if tube.watching || tube.floating {
                    if !tube.floating { b("chevron.backward", "رجوع") { if tube.web?.canGoBack == true { tube.web?.goBack() } else { tube.go("https://m.youtube.com/") } } } else { logo }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(tube.title.isEmpty ? "يوتيوب" : tube.title).font(.system(size: 13, weight: .medium)).lineLimit(1).help(tube.title)
                        Text(tube.playing ? "شغال" : tube.loading ? "بيفتح" : "واقف").font(.system(size: 11.5)).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    b(tube.playing ? "pause.fill" : "play.fill", tube.playing ? "وقّف" : "شغّل") { tube.toggle() }
                    tube.floating ? b("arrow.down.left.square", "رجّعه جوه اللوحة") { tube.dock() } : b("macwindow", "شباك لوحده") { tube.pop() }
                    b("xmark", "اقفل يوتيوب") { tube.close() }
                } else {
                    logo
                    TextField("دوّر أو الصق رابط", text: $text).textFieldStyle(.plain).font(.system(size: 13)).onSubmit { tube.go(text); text = "" }
                    if tube.loading { ProgressView().controlSize(.mini) }
                    b("xmark", "اقفل يوتيوب") { tube.close() }
                }
            }
            if tube.isOpen, !tube.floating, let w = tube.web {
                ZStack {
                    // On a video page: just the video, without YouTube's own 48-point top bar.
                    Web(web: w, tall: tube.watching ? 500 : nil, crop: tube.watching ? 48 : 0)
                    if tube.failed { Offline(tube: tube) }
                }
                .frame(height: tube.watching ? 196 : 400)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }.padding(8).background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous)).padding(.top, 12)
    }
    private var logo: some View {
        Image(systemName: "play.rectangle.fill").font(.system(size: 16)).foregroundStyle(.white).frame(width: 34, height: 34).background(red, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
    private func b(_ n: String, _ tip: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Image(systemName: n).font(.system(size: 13, weight: .semibold)).frame(width: 30, height: 30).background(.primary.opacity(0.08), in: Circle()) }.buttonStyle(Press()).help(tip).accessibilityLabel(tip)
    }
}
