import AppKit
import WebKit
/// Takes the README pictures from the real app, running on made-up sessions. See tools/screenshots.sh.
extension App {
    func selfTest(_ dir: String) async {
        testing = true; setbuf(stdout, nil)
        func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
        func click(_ x: CGFloat, _ y: CGFloat) async {   // y from the top
            for t in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                panel.sendEvent(NSEvent.mouseEvent(with: t, location: NSPoint(x: x, y: panel.frame.height - y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: panel.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!); await wait(0.08)
            }
            await wait(1)
        }
        /// The panel on a plain backdrop, so nothing from the desktop shows.
        func shot(_ name: String, dark: Bool) async {
            panel.appearance = NSAppearance(named: dark ? .darkAqua : .aqua); await wait(1)
            let v = panel.contentView!, z = v.bounds.size, r = v.bitmapImageRepForCachingDisplay(in: v.bounds)!; v.cacheDisplay(in: v.bounds, to: r)
            var film: (NSImage, NSRect)?
            if let w = tube.web, w.window === panel, let box = w.superview, let i = try? await w.takeSnapshot(configuration: nil) { film = (i, w.convert(w.bounds, to: v)); _ = box }
            let pad: CGFloat = 36, W = z.width + pad * 2, H = z.height + pad * 2
            let out = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W * 2), pixelsHigh: Int(H * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
            out.size = NSSize(width: W, height: H)
            NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: out)
            NSGradient(colors: dark ? [NSColor(red: 0.10, green: 0.20, blue: 0.30, alpha: 1), NSColor(red: 0.32, green: 0.15, blue: 0.26, alpha: 1)] : [NSColor(red: 0.98, green: 0.82, blue: 0.68, alpha: 1), NSColor(red: 0.66, green: 0.82, blue: 0.90, alpha: 1)])!.draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -60)
            let at = NSRect(x: pad, y: pad, width: z.width, height: z.height), shape = NSBezierPath(roundedRect: at, xRadius: 28, yRadius: 28)
            NSGraphicsContext.saveGraphicsState(); let sh = NSShadow(); sh.shadowBlurRadius = 24; sh.shadowOffset = NSSize(width: 0, height: -8); sh.shadowColor = .black.withAlphaComponent(0.35); sh.set()
            (dark ? NSColor(white: 0.14, alpha: 1) : NSColor(white: 0.96, alpha: 1)).setFill(); shape.fill(); NSGraphicsContext.restoreGraphicsState()
            shape.addClip(); r.draw(in: at)
            if let (i, f) = film, let b = tube.web?.superview {
                let c = b.convert(b.bounds, to: v); NSBezierPath(roundedRect: c.offsetBy(dx: pad, dy: pad), xRadius: 10, yRadius: 10).addClip(); i.draw(in: f.offsetBy(dx: pad, dy: pad))
            }
            NSGraphicsContext.restoreGraphicsState()
            try? out.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/\(name).png")); print(name, z, "scale", Double(r.pixelsWide) / z.width, "waiting", store.waiting.count, "running", store.running.count)
        }
        for _ in 0..<40 where !store.loaded { await wait(0.25) }
        deen.count = 12; show(); await wait(1.5)
        await shot("cards-dark", dark: true)
        await click(102, 310); await shot("snooze", dark: true); await click(330, 310)
        await click(300, 463); await shot("prayer", dark: true); await click(300, 463)
        UserDefaults.standard.set(true, forKey: "asList"); await wait(1); await shot("list", dark: false); UserDefaults.standard.set(false, forKey: "asList")
        tube.go("https://www.youtube.com/watch?v=aqz-KE-bpKQ")   // Big Buck Bunny, CC BY 3.0
        for _ in 0..<40 { _ = try? await tube.web?.evaluateJavaScript("document.querySelectorAll('video').forEach(v=>v.muted=true);0"); await wait(0.3) }
        _ = try? await tube.web?.evaluateJavaScript("document.querySelector('video').currentTime=62;0"); await wait(4)
        await shot("youtube", dark: true); tube.close(); NSApp.terminate(nil)
    }
}
