import SwiftUI
import ServiceManagement

@MainActor enum Art {
    static var cache: [String: NSImage] = [:]
    static func image(_ n: String) -> NSImage? {
        if let i = cache[n] { return i }
        guard let u = Bundle.main.resourceURL?.appendingPathComponent(n), let i = NSImage(contentsOf: u) else { return nil }
        cache[n] = i; return i
    }
}

struct Tile: View {
    let p: Project; var size: CGFloat = 40
    var body: some View {
        ZStack {
            p.tint.brightness(0.05)
            if let n = p.icon, let i = Art.image(n) {
                Image(nsImage: i).resizable().aspectRatio(contentMode: .fill)
                    .frame(width: size, height: size)
            } else {
                Image(systemName: p.symbol).font(.system(size: size * 0.42, weight: .medium)).foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.27, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: size * 0.27, style: .continuous).strokeBorder(.white.opacity(0.2), lineWidth: 0.5))
        .accessibilityHidden(true)
    }
}

struct Press: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.scaleEffect(c.isPressed ? 0.94 : 1).animation(.spring(response: 0.25, dampingFraction: 0.6), value: c.isPressed)
    }
}

struct Card: View {
    let s: Session, front: Bool, drag: CGFloat
    let open: () -> Void, done: () -> Void, nap: (Nap) -> Void
    @State private var picking = false
    private let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)

    var body: some View {
        let p = s.project
        ZStack(alignment: .bottom) {
            p.tint
            art(p)
            LinearGradient(stops: [.init(color: .clear, location: 0.22), .init(color: p.tint.opacity(0.88), location: 0.5), .init(color: p.tint, location: 0.62)], startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 4) {
                Text(s.name).font(.system(size: s.message == s.name ? 15 : 18, weight: .semibold)).lineLimit(s.message == s.name ? 4 : 2).help(s.name)
                if s.message != s.name {
                    Text(s.message).font(.system(size: 13)).foregroundStyle(.white.opacity(0.9)).lineLimit(3).help(s.message)
                }
                Group { if picking { naps } else { actions } }.frame(height: 40).padding(.top, 8)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
        .foregroundStyle(.white)
        .overlay(alignment: .topLeading) {
            Label(Say.ago(s.date), systemImage: s.category == "review_ready" ? "eye" : "hourglass")
                .font(.system(size: 12, weight: .medium)).padding(.horizontal, 10).padding(.vertical, 5)
                .foregroundStyle(.white).background(p.tint.opacity(0.92), in: Capsule()).padding(12)
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.22), lineWidth: 0.5))
        .shadow(color: .black.opacity(front ? 0.28 : 0.12), radius: 10, y: 6)
        .offset(x: drag).rotationEffect(.degrees(drag / 30))
        .onChange(of: front) { picking = false }
    }
    @ViewBuilder private func art(_ p: Project) -> some View {
        GeometryReader { g in
            if let a = p.art, let i = Art.image(a) {
                Image(nsImage: i).resizable().aspectRatio(contentMode: .fill)
                    .frame(width: g.size.width, height: p.artHeight, alignment: p.artAlign)
                    .clipped().environment(\.layoutDirection, .leftToRight)
            } else {
                Tile(p: p, size: 76).shadow(color: .black.opacity(0.3), radius: 12, y: 6)
                    .frame(width: g.size.width, height: 124).frame(height: g.size.height, alignment: .top)
                    .background(RadialGradient(colors: [.white.opacity(0.26), .clear], center: .init(x: 0.5, y: 0.2), startRadius: 0, endRadius: 200))
            }
        }
    }
    private var actions: some View {
        HStack(spacing: 8) {
            Button(action: open) {
                Label("افتح الشات", systemImage: "bubble.left.fill").font(.system(size: 13, weight: .semibold))
                    .frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(.black.opacity(0.85))
                    .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }.keyboardShortcut(front ? .defaultAction : nil)
            small("moon.zzz.fill", "أجّل") { withAnimation(.snappy(duration: 0.25)) { picking = true } }
            small("checkmark", "خلصت، شيله من القايمة", done)
        }.buttonStyle(Press())
    }
    private var naps: some View {
        HStack(spacing: 8) {
            ForEach(Nap.allCases, id: \.self) { n in
                Button { nap(n) } label: {
                    Label(n.label, systemImage: n.icon).font(.system(size: 12, weight: .medium)).lineLimit(1)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            small("xmark", "رجوع") { withAnimation(.snappy(duration: 0.25)) { picking = false } }
        }.buttonStyle(Press())
    }
    private func small(_ icon: String, _ tip: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: icon).font(.system(size: 14, weight: .semibold)).frame(width: 44).frame(maxHeight: .infinity)
                .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }.help(tip).accessibilityLabel(tip)
    }
}

struct Row<Trail: View>: View {
    let s: Session; var sub: String
    let act: () -> Void
    @ViewBuilder var trail: Trail
    @State private var over = false
    var body: some View {
        HStack(spacing: 10) {
            Button(action: act) {
                HStack(spacing: 10) {
                    Tile(p: s.project, size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(s.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                        Text(sub).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).help(s.message)
            trail
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(.primary.opacity(over ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onHover { over = $0 }
    }
}

struct Pulse: View {   // four bars that move while Claude is working
    @Environment(\.accessibilityReduceMotion) var still
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 12, paused: still)) { t in
            HStack(spacing: 2.5) {
                ForEach(0..<4, id: \.self) { i in
                    let v = 0.35 + 0.65 * abs(sin(t.date.timeIntervalSinceReferenceDate * 2.6 + Double(i) * 0.9))
                    Capsule().fill(.green).frame(width: 3, height: 18 * v)
                }
            }.frame(height: 18)
        }.accessibilityLabel("شغال")
    }
}

struct Ticks: View {
    let hours: [Double]
    var body: some View {
        Canvas { c, z in
            c.fill(Path(CGRect(x: 0, y: z.height - 1, width: z.width, height: 1)), with: .color(.secondary.opacity(0.35)))
            for h in hours { c.fill(Path(roundedRect: CGRect(x: (z.width - 2) * (1 - h / 24), y: 1, width: 1.5, height: z.height - 3), cornerRadius: 1), with: .color(.primary.opacity(0.75))) }
        }.frame(width: 84, height: 15).help("مرات التشغيل في آخر 24 ساعة").environment(\.layoutDirection, .leftToRight)
    }
}

struct Panel: View {
    @ObservedObject var store: Store
    @ObservedObject var tube: Tube
    let deen: Deen
    @ObservedObject var swipe: Swipe
    let open: (Session) -> Void
    let resize: (CGFloat) -> Void
    @AppStorage("asList") private var asList = false
    @State private var showOlder = false
    @State private var turn = 0
    @State private var atLogin = SMAppService.mainApp.status == .enabled

    private var deck: [Session] {
        let w = store.waiting; guard !w.isEmpty else { return [] }
        let k = turn % w.count; return Array(w[k...] + w[..<k])
    }
    private var browsing: Bool { tube.isOpen && !tube.floating && !tube.watching }
    var body: some View {
        ScrollView(.vertical, showsIndicators: false) { content }.scrollBounceBehavior(.basedOnSize)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, Locale(identifier: "ar_EG@numbers=latn"))
    }
    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.horizontal, 6).padding(.bottom, 12)
            if browsing { EmptyView() }   // choosing a video needs the room; the cards return once it plays
            else if !store.loaded { ProgressView().frame(maxWidth: .infinity, minHeight: 260) }
            else if store.waiting.isEmpty { empty }
            else if asList { list(store.waiting, max: 330) }
            else { cards }
            TubeRow(tube: tube)
            DeenRow(deen: deen)
            if !store.running.isEmpty {
                title("شغال دلوقتي", store.running.count)
                ForEach(store.running.prefix(4)) { s in Row(s: s, sub: "كلود شغال عليه", act: { open(s) }) { Pulse() } }
            }
            if !store.napping.isEmpty {
                title("مؤجل", store.napping.count)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { ForEach(store.napping, id: \.0.id) { nap($0.0, $0.1) } }
                }
            }
            if !store.auto.isEmpty {
                title("تلقائي النهارده", nil)
                ForEach(store.auto.prefix(3)) { a in
                    Row(s: a.last, sub: "\(Say.plural(a.hoursAgo.count, "مرة", "مرتين", "مرات"))، آخرها \(Say.ago(a.last.date))", act: { open(a.last) }) { Ticks(hours: a.hoursAgo) }
                }
            }
            if !store.older.isEmpty {
                Divider().padding(.top, 10)
                Button { withAnimation(.snappy) { showOlder.toggle() } } label: {
                    HStack {
                        Text("مستنيين من أكتر من أسبوع"); Spacer(); Text("\(store.older.count)").monospacedDigit()
                        Image(systemName: "chevron.down").rotationEffect(.degrees(showOlder ? 180 : 0)).font(.system(size: 10, weight: .semibold))
                    }.font(.system(size: 12)).foregroundStyle(.secondary).padding(.horizontal, 8).padding(.top, 10).padding(.bottom, 4).contentShape(Rectangle())
                }.buttonStyle(.plain)
                if showOlder { list(store.older, max: 190) }
            }
        }
        .padding(14).frame(width: 392)
        .fixedSize(horizontal: false, vertical: true)
        .background(GeometryReader { g in Color.clear.onAppear { resize(g.size.height) }.onChange(of: g.size.height) { _, h in resize(h) } })
    }
    private var header: some View {
        HStack(spacing: 6) {
            Text(store.loaded ? Say.waiting(store.waiting.count) : "بقرا جلساتك").font(.system(size: 20, weight: .bold)).contentTransition(.numericText())
            Spacer()
            if store.waiting.count > 1 {
                if !asList { tool("chevron.forward", "الكارت اللي بعده") { withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) { turn += 1 } } }
                tool(asList ? "rectangle.stack" : "list.bullet", asList ? "كروت" : "قايمة") { withAnimation(.snappy) { asList.toggle() } }
            }
            Menu {
                Toggle("افتحه مع تشغيل الماك", isOn: Binding(get: { atLogin }, set: { on in
                    do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { NSSound.beep() }
                    atLogin = SMAppService.mainApp.status == .enabled
                }))
                DeenMenu(deen: deen)
                Button("حدّث دلوقتي") { store.refresh() }
                Divider()
                Button("اقفل البرنامج") { NSApp.terminate(nil) }
            } label: { Image(systemName: "ellipsis").font(.system(size: 13, weight: .semibold)).frame(width: 30, height: 30).background(.primary.opacity(0.08), in: Circle()) }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().accessibilityLabel("إعدادات")
        }
    }
    private func tool(_ i: String, _ tip: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Image(systemName: i).font(.system(size: 13, weight: .semibold)).frame(width: 30, height: 30).background(.primary.opacity(0.08), in: Circle()) }
            .buttonStyle(Press()).help(tip).accessibilityLabel(tip)
    }
    private var cards: some View {
        ZStack(alignment: .top) {
            ForEach(Array(deck.prefix(3).enumerated()), id: \.element.id) { i, s in
                Card(s: s, front: i == 0, drag: i == 0 ? -swipe.drag : 0, open: { open(s) }, done: { store.done(s) }, nap: { store.snooze(s, until: $0.date) })
                    .frame(height: 288)
                    .brightness(i == 0 ? 0 : -0.06 * Double(i))
                    .scaleEffect(1 - 0.05 * Double(i), anchor: .bottom).offset(y: 10 * Double(i))
                    .zIndex(Double(-i)).allowsHitTesting(i == 0).accessibilityHidden(i > 0)
                    .transition(.asymmetric(insertion: .scale(scale: 0.86).combined(with: .opacity),
                                            removal: .scale(scale: 0.25, anchor: .bottomLeading).combined(with: .offset(y: 170)).combined(with: .opacity)))
            }
        }
        .background(GeometryReader { g in Color.clear
            .onAppear { swipe.area = g.frame(in: .global); swipe.done = { if let s = deck.first { store.snooze(s, until: Nap.tomorrow.date) } } }
            .onChange(of: g.frame(in: .global)) { _, f in swipe.area = f }
            .onChange(of: deck.first?.id) { swipe.done = { if let s = deck.first { store.snooze(s, until: Nap.tomorrow.date) } } }
            .onDisappear { swipe.area = .zero } })
        .padding(.bottom, 24)
    }
    private var empty: some View {
        VStack(spacing: 6) {
            Image(systemName: "sun.horizon.fill").symbolRenderingMode(.hierarchical).font(.system(size: 40)).foregroundStyle(.orange)
            Text("مفيش حاجة مستنياك").font(.system(size: 16, weight: .semibold))
            Text("هناديك أول ما تاسك يحتاجك").font(.system(size: 13)).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, minHeight: 170).background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
    private func list(_ l: [Session], max: CGFloat) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(l) { s in
                    Row(s: s, sub: s.message == s.name ? Say.ago(s.date) : s.message, act: { open(s) }) {
                        Menu {
                            ForEach(Nap.allCases, id: \.self) { n in Button { store.snooze(s, until: n.date) } label: { Label(n.label, systemImage: n.icon) } }
                        } label: { Image(systemName: "moon.zzz").frame(width: 24, height: 28) }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().accessibilityLabel("أجّل")
                        Button { store.done(s) } label: { Image(systemName: "checkmark").frame(width: 24, height: 28).contentShape(Rectangle()) }.buttonStyle(.plain).help("خلصت، شيله").accessibilityLabel("خلصت")
                    }.foregroundStyle(.primary)
                }
            }
        }.frame(height: min(max, CGFloat(l.count) * 46))
    }
    private func nap(_ s: Session, _ d: Date) -> some View {
        Button { store.wake(s) } label: {
            HStack(spacing: 8) {
                Tile(p: s.project, size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(s.name).font(.system(size: 12, weight: .medium)).lineLimit(1).frame(maxWidth: 130, alignment: .leading).fixedSize(horizontal: true, vertical: false)
                    Label(Say.at(d), systemImage: "moon.zzz.fill").font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }.padding(6).padding(.trailing, 6).background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }.buttonStyle(Press()).help("دوس عشان ترجّعه دلوقتي")
    }
    private func title(_ t: String, _ n: Int?) -> some View {
        HStack { Text(t); Spacer(); if let n { Text("\(n)").monospacedDigit() } }
            .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary).padding(.horizontal, 8).padding(.top, 12).padding(.bottom, 4)
    }
}
