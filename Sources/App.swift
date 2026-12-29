import AppKit
import SwiftUI
import Combine
import UserNotifications

/// Card swipes, read straight from the mouse: SwiftUI's own drag gesture gets cancelled when focus or scrolling changes.
@MainActor final class Swipe: ObservableObject {
    @Published var drag: CGFloat = 0
    var area = CGRect.zero, done: () -> Void = {}   // the deck, measured from the panel's top left
    private var from: NSPoint?, on = false
    /// Returns the event to pass on.
    func handle(_ e: NSEvent, height: CGFloat) -> NSEvent {
        let p = e.locationInWindow
        switch e.type {
        case .leftMouseDown: from = area.contains(CGPoint(x: p.x, y: height - p.y)) ? p : nil; on = false
        case .leftMouseDragged:
            guard let f = from else { break }
            let dx = p.x - f.x; if !on, abs(dx) > 12, abs(dx) > abs(p.y - f.y) { on = true }
            if on { drag = dx }
        case .leftMouseUp:
            defer { from = nil; on = false }
            guard on else { break }
            if abs(drag) > 100 { done(); drag = 0 } else { withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) { drag = 0 } }
            // Let go far away, so a button under the finger is released without being clicked.
            return NSEvent.mouseEvent(with: .leftMouseUp, location: NSPoint(x: -9999, y: -9999), modifierFlags: e.modifierFlags, timestamp: e.timestamp, windowNumber: e.windowNumber, context: nil, eventNumber: e.eventNumber, clickCount: 1, pressure: 0) ?? e
        default: break
        }
        return e
    }
}

final class Floating: NSPanel {
    let swipe = Swipe()
    override func sendEvent(_ e: NSEvent) { super.sendEvent(swipe.handle(e, height: frame.height)) }
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { (NSApp.delegate as? App)?.hide() }
}

@main @MainActor final class App: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    static func main() { let a = NSApplication.shared, d = App(); a.delegate = d; a.setActivationPolicy(.accessory); withExtendedLifetime(d) { a.run() } }
    let store = Store(), tube = Tube(), deen = Deen(), host = NSHostingView(rootView: AnyView(EmptyView()))
    var shown = false
    var item: NSStatusItem!, panel: Floating!, bag = Set<AnyCancellable>(), monitor: Any?, height: CGFloat = 500

    func applicationDidFinishLaunching(_ n: Notification) {
        let id = Bundle.main.bundleIdentifier ?? ""
        if !CommandLine.arguments.contains("--selftest"), NSRunningApplication.runningApplications(withBundleIdentifier: id).count > 1 { NSApp.terminate(nil); return }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self; item.button?.action = #selector(toggle)
        build()
        store.$waiting.combineLatest(store.$running).receive(on: RunLoop.main).sink { [weak self] w, r in self?.badge(w.count, r.count) }.store(in: &bag)
        let c = UNUserNotificationCenter.current(); c.delegate = self
        c.setNotificationCategories([UNNotificationCategory(identifier: "ask", actions: [
            UNNotificationAction(identifier: "open", title: "افتح الشات", options: .foreground),
            UNNotificationAction(identifier: "nap", title: "بعد ساعة")], intentIdentifiers: [])])
        if !CommandLine.arguments.contains("--selftest") {
            c.requestAuthorization(options: [.alert, .sound]) { _, e in if let e { NSLog("Dorak notifications: \(e)") }; Task { @MainActor in self.deen.start() } }
        }
        store.onNew = { [weak self] s, woke in self?.notify(s, woke) }
        store.start()
        #if TESTING
        if let i = CommandLine.arguments.firstIndex(of: "--selftest") { Task { await selfTest(CommandLine.arguments[i + 1]) }; return }
        #endif
        if CommandLine.arguments.contains("--show") { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.show() } }
    }
    func badge(_ n: Int, _ running: Int) {
        guard let b = item.button else { return }
        let i = NSImage(systemSymbolName: "rectangle.stack.fill", accessibilityDescription: nil)!.withSymbolConfiguration(.init(pointSize: 14, weight: .medium))!
        i.isTemplate = true; b.image = i; b.imagePosition = .imageLeading
        b.setAccessibilityLabel("\(Say.waiting(n))، \(running) شغالين")
        b.toolTip = Say.waiting(n)
        guard n > 0 || running > 0 else { b.attributedTitle = NSAttributedString(); return }
        let text = NSAttributedString(string: n > 0 ? "\(n)" : "", attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold), .foregroundColor: NSColor.white])
        let w = n > 0 ? max(17, text.size().width + 10) : 7, h: CGFloat = n > 0 ? 16 : 7
        let pill = NSImage(size: NSSize(width: w, height: h), flipped: false) { r in
            (n > 0 ? NSColor.systemRed : NSColor.systemGreen).setFill(); NSBezierPath(roundedRect: r, xRadius: h / 2, yRadius: h / 2).fill()
            text.draw(at: NSPoint(x: (r.width - text.size().width) / 2, y: (r.height - text.size().height) / 2)); return true
        }
        let a = NSTextAttachment(); a.image = pill; a.bounds = NSRect(x: 0, y: n > 0 ? -3 : 1, width: w, height: h)
        let t = NSMutableAttributedString(string: " "); t.append(NSAttributedString(attachment: a)); b.attributedTitle = t
    }
    /// The panel's views exist only while it is open, so a closed panel animates nothing and costs nothing.
    func mount(_ on: Bool) {
        shown = on; store.watched = on
        host.rootView = on ? AnyView(Panel(store: store, tube: tube, deen: deen, swipe: panel.swipe, open: { [weak self] in self?.open($0) }, resize: { [weak self] h in DispatchQueue.main.async { if self?.shown == true { self?.fit(h) } } })) : AnyView(EmptyView())
    }
    func build() {
        panel = Floating(contentRect: NSRect(x: 0, y: 0, width: 392, height: height), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = true; panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]; panel.isReleasedWhenClosed = false
        host.sizingOptions = []
        let fx = NSVisualEffectView(); fx.material = .popover; fx.blendingMode = .behindWindow; fx.state = .active
        fx.wantsLayer = true; fx.layer?.cornerRadius = 28; fx.layer?.cornerCurve = .continuous; fx.layer?.masksToBounds = true
        let mask = NSImage(size: NSSize(width: 57, height: 57), flipped: false) { NSColor.black.setFill(); NSBezierPath(roundedRect: $0, xRadius: 28, yRadius: 28).fill(); return true }
        mask.capInsets = NSEdgeInsets(top: 28, left: 28, bottom: 28, right: 28); mask.resizingMode = .stretch; fx.maskImage = mask
        host.frame = fx.bounds; host.autoresizingMask = [.width, .height]; fx.addSubview(host); panel.contentView = fx
    }
    func fit(_ h: CGFloat) { height = h; place() }
    func place() {
        guard let b = item?.button, let w = b.window, let s = w.screen ?? NSScreen.main else { return }
        let f = w.frame, v = s.visibleFrame, hh = min(height, v.height - 16)
        let x = min(max(f.midX - 196, v.minX + 8), v.maxX - 400)
        panel.setFrame(NSRect(x: x, y: v.maxY - 6 - hh, width: 392, height: hh), display: true); panel.invalidateShadow()
    }
    @objc func toggle() { panel.isVisible ? hide() : show() }
    func show() {
        if tube.isOpen, !tube.popped { tube.dock() }
        mount(true); store.refresh(); deen.check(); place()
        // Fade only: animating the frame here would undo the height the views report while opening.
        panel.alphaValue = 0; panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { c in c.duration = 0.2; c.timingFunction = CAMediaTimingFunction(name: .easeOut); panel.animator().alphaValue = 1 }
        item.button?.highlight(true)
        if !testing { monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in Task { @MainActor in self?.hide() } } }
    }
    func hide() {
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
        item.button?.highlight(false); shown = false; store.watched = false
        if tube.playing, tube.watching { tube.float(mini: true) }   // keep watching in the corner
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.13; panel.animator().alphaValue = 0 }) { Task { @MainActor in if !self.shown { self.panel.orderOut(nil); self.mount(false) } } }
    }
    var testing = false
    func open(_ s: Session) { if testing { print("OPEN", s.url); return }; hide(); NSWorkspace.shared.open(s.url) }
    func notify(_ s: Session, _ woke: Bool) {
        let c = UNMutableNotificationContent()
        c.title = s.name; c.subtitle = woke ? "رجعلك زي ما طلبت" : "دورك"; c.body = s.message; c.sound = .default; c.categoryIdentifier = "ask"; c.userInfo = ["id": s.id]
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: s.id, content: c, trigger: nil))
    }
    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        let id = r.notification.request.content.userInfo["id"] as? String ?? "", act = r.actionIdentifier, deen = r.notification.request.identifier.hasPrefix("deen")
        await MainActor.run {
            if deen { if act == UNNotificationDefaultActionIdentifier, !shown { show() }; return }
            guard act != UNNotificationDismissActionIdentifier, let s = store.find(id) else { return }
            if act == "nap" { store.snooze(s, until: Nap.hour.date) } else { open(s) }
        }
    }
}
