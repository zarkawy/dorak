import AppKit
import SwiftUI
import UserNotifications

struct City: Hashable {
    let name: String, lat: Double, lon: Double, egypt: Bool
    var zone: TimeZone { TimeZone(identifier: egypt ? "Africa/Cairo" : "Asia/Riyadh")! }
    static let all: [City] = [
        .init(name: "الرياض", lat: 24.7136, lon: 46.6753, egypt: false), .init(name: "مكة المكرمة", lat: 21.4225, lon: 39.8262, egypt: false),
        .init(name: "المدينة المنورة", lat: 24.4672, lon: 39.6111, egypt: false), .init(name: "جدة", lat: 21.5433, lon: 39.1728, egypt: false),
        .init(name: "الدمام", lat: 26.4207, lon: 50.0888, egypt: false), .init(name: "الطائف", lat: 21.2703, lon: 40.4158, egypt: false),
        .init(name: "بريدة", lat: 26.3260, lon: 43.9750, egypt: false), .init(name: "تبوك", lat: 28.3838, lon: 36.5550, egypt: false),
        .init(name: "أبها", lat: 18.2164, lon: 42.5053, egypt: false),
        .init(name: "القاهرة", lat: 30.0444, lon: 31.2357, egypt: true), .init(name: "الإسكندرية", lat: 31.2001, lon: 29.9187, egypt: true)]
}

struct Prayer: Equatable { let name: String, time: Date }

/// Worked out on this Mac, no network. Saudi cities: Umm al-Qura (Fajr 18.5°, Isha 90 minutes after Maghrib, 120 in Ramadan).
/// Egyptian cities: Egyptian survey authority (19.5° and 17.5°). Asr is when a shadow equals the object's height.
enum Times {
    static func day(_ d: Date, _ c: City) -> [Prayer] {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = c.zone
        let k = cal.dateComponents([.year, .month, .day], from: d)
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
        let base = utc.date(from: k)!                       // that civil day at 00:00 UTC
        let jd = base.timeIntervalSince1970 / 86400 + 2440587.5
        func rad(_ x: Double) -> Double { x * .pi / 180 }
        func deg(_ x: Double) -> Double { x * 180 / .pi }
        func turn(_ x: Double, _ m: Double) -> Double { x - m * floor(x / m) }
        func sun(_ h: Double) -> (dec: Double, eqt: Double) {   // h = UTC hours into the day
            let n = jd + h / 24 - 2451545, g = rad(turn(357.529 + 0.98560028 * n, 360)), q = turn(280.459 + 0.98564736 * n, 360)
            let l = rad(q + 1.915 * sin(g) + 0.020 * sin(2 * g)), e = rad(23.439 - 0.00000036 * n)
            return (asin(sin(e) * sin(l)), q / 15 - turn(deg(atan2(cos(e) * sin(l), cos(l))) / 15, 24))
        }
        func noon(_ h: Double) -> Double { var q = sun(h).eqt; if q > 12 { q -= 24 }; if q < -12 { q += 24 }; return 12 - q - c.lon / 15 }
        /// UTC hour when the sun stands at the altitude (degrees) that `alt` gives for that moment's declination.
        func at(_ guess: Double, _ side: Double, _ alt: (Double) -> Double) -> Double {
            var h = guess
            for _ in 0..<4 {
                let dec = sun(h).dec, p = rad(c.lat)
                h = noon(h) + side * deg(acos((sin(rad(alt(dec))) - sin(p) * sin(dec)) / (cos(p) * cos(dec)))) / 15
            }
            return h
        }
        let mid = noon(12 - c.lon / 15)
        let fajr = at(mid - 7, -1) { _ in c.egypt ? -19.5 : -18.5 }, dusk = at(mid + 6, 1) { _ in -0.833 }
        let asr = at(mid + 3, 1) { dec in deg(atan(1 / (1 + tan(abs(rad(c.lat) - dec))))) }
        var isl = Calendar(identifier: .islamicUmmAlQura); isl.timeZone = c.zone
        let ramadan = isl.component(.month, from: base.addingTimeInterval(mid * 3600)) == 9
        let isha = c.egypt ? at(mid + 7.5, 1) { _ in -17.5 } : dusk + (ramadan ? 2 : 1.5)
        let friday = utc.component(.weekday, from: base) == 6
        return zip(["الفجر", friday ? "الجمعة" : "الضهر", "العصر", "المغرب", "العشا"], [fajr, mid, asr, dusk, isha]).map {
            Prayer(name: $0, time: Date(timeIntervalSince1970: ((base.timeIntervalSince1970 + $1 * 3600) / 60).rounded() * 60))
        }
    }
}

@MainActor final class Deen: ObservableObject {
    static let adhkar = [
        "سبحان الله وبحمده، سبحان الله العظيم",
        "سبحان الله، والحمد لله، ولا إله إلا الله، والله أكبر",
        "لا حول ولا قوة إلا بالله",
        "أستغفر الله وأتوب إليه",
        "اللهم صلِّ وسلِّم على نبينا محمد",
        "لا إله إلا الله وحده لا شريك له، له الملك وله الحمد، وهو على كل شيء قدير",
        "سبحان الله وبحمده، عدد خلقه، ورضا نفسه، وزنة عرشه، ومداد كلماته",
        "لا إله إلا أنت سبحانك إني كنت من الظالمين",
        "حسبي الله لا إله إلا هو، عليه توكلت وهو رب العرش العظيم",
        "اللهم إني أسألك العفو والعافية في الدنيا والآخرة"]
    /// The hundred said after prayer: 33, 33, 33, then the closing one.
    static let hundred: [(String, Int)] = [("سبحان الله", 33), ("الحمد لله", 33), ("الله أكبر", 33), ("لا إله إلا الله وحده لا شريك له، له الملك وله الحمد، وهو على كل شيء قدير", 1)]

    private let d = UserDefaults.standard
    @Published var city: City { didSet { d.set(city.name, forKey: "city"); schedule() } }
    @Published var prayers: Bool { didSet { d.set(prayers, forKey: "prayers"); schedule() } }
    @Published var early: Bool { didSet { d.set(early, forKey: "early"); schedule() } }
    @Published var every: Int { didSet { d.set(every, forKey: "dhikrEvery"); next = Date().addingTimeInterval(Double(every) * 60) } }   // minutes, 0 = off
    @Published var count: Int { didSet { d.set(count, forKey: "tasbih") } }
    @Published var blocked = false
    private var next = Date.distantFuture, timer: Timer?, planned = ""

    init() {
        let n = d.string(forKey: "city"); city = City.all.first { $0.name == n } ?? City.all.first { $0.egypt == (TimeZone.current.identifier == "Africa/Cairo") }!
        prayers = d.object(forKey: "prayers") as? Bool ?? true
        early = d.object(forKey: "early") as? Bool ?? true
        every = d.object(forKey: "dhikrEvery") as? Int ?? 30
        count = d.integer(forKey: "tasbih")
    }
    func start() {
        guard timer == nil else { return }
        next = Date().addingTimeInterval(Double(every) * 60); check(); schedule()
        let t = Timer(timeInterval: 60, repeats: true) { [weak self] _ in Task { @MainActor in self?.beat() } }
        t.tolerance = 10; RunLoop.main.add(t, forMode: .common); timer = t
    }
    func check() { UNUserNotificationCenter.current().getNotificationSettings { s in let b = s.authorizationStatus == .denied; Task { @MainActor in if self.blocked != b { self.blocked = b } } } }

    /// Prayers from now through the next two days.
    func coming(_ now: Date = Date()) -> [Prayer] { (0..<3).flatMap { Times.day(now.addingTimeInterval(Double($0) * 86400), city) }.filter { $0.time > now } }

    private func beat() {
        if planned != stamp() { schedule() }   // a new day
        guard every > 0, Date() >= next else { return }
        // Only while someone is at the Mac, and never right on top of a prayer alert.
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
        guard idle < 120, !(Times.day(Date(), city).contains { abs($0.time.timeIntervalSinceNow) < 300 }) else { return }
        next = Date().addingTimeInterval(Double(every) * 60); remind()
    }
    func remind() {
        let i = d.integer(forKey: "dhikrAt"); d.set(i + 1, forKey: "dhikrAt")
        let c = UNMutableNotificationContent(); c.title = "ذكر"; c.body = Self.adhkar[i % Self.adhkar.count]   // silent
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "deen-dhikr", content: c, trigger: nil))   // same id: replaces the last one
    }
    private func stamp() -> String { Date().formatted(.iso8601.year().month().day()) }
    /// Handed to macOS ahead of time, so the alert arrives on the minute.
    private func schedule() {
        guard timer != nil || planned.isEmpty, Bundle.main.bundleIdentifier != nil, !CommandLine.arguments.contains("--selftest") else { return }
        planned = stamp()
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: (0..<15).flatMap { ["deen-p\($0)", "deen-e\($0)"] })
        guard prayers else { return }
        for (i, p) in coming().enumerated() {
            add("deen-p\(i)", p.time, "حان وقت صلاة \(p.name)", "\(city.name)، \(clock(p.time))", sound: true)
            if early { add("deen-e\(i)", p.time.addingTimeInterval(-600), "باقي 10 دقايق على \(p.name)", "الوقت \(clock(p.time))", sound: false) }
        }
    }
    private func add(_ id: String, _ t: Date, _ title: String, _ body: String, sound: Bool) {
        let s = t.timeIntervalSinceNow; guard s > 1 else { return }
        let c = UNMutableNotificationContent(); c.title = title; c.body = body; if sound { c.sound = .default }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        var k = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: t); k.timeZone = cal.timeZone; k.calendar = cal
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: UNCalendarNotificationTrigger(dateMatching: k, repeats: false)))
    }
    func clock(_ t: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "ar_EG@numbers=latn"); f.timeZone = city.zone; f.dateFormat = "h:mm a"; return f.string(from: t)
    }
    static func left(_ s: TimeInterval) -> String {
        let m = max(1, Int((s / 60).rounded(.up))), h = m / 60, r = m % 60
        return h == 0 ? "\(m) د" : r == 0 ? "\(h) س" : "\(h) س و\(r) د"
    }
    /// Which phrase the counter is on, and how far into it.
    var bead: (text: String, at: Int, of: Int) {
        var n = count % 100
        for (t, k) in Self.hundred { if n < k { return (t, n, k) }; n -= k }
        return (Self.hundred[0].0, 0, 33)
    }
}

struct DeenRow: View {
    @ObservedObject var deen: Deen
    @State private var more = false
    private let green = Color(red: 0.05, green: 0.45, blue: 0.36)
    var body: some View {
        let b = deen.bead
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button { withAnimation(.snappy) { more.toggle() } } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "moon.stars.fill").font(.system(size: 16)).foregroundStyle(.white).frame(width: 34, height: 34).background(green, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        TimelineView(.everyMinute) { t in
                            if let p = deen.coming(t.date).first {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("\(p.name) \(deen.clock(p.time))").font(.system(size: 13, weight: .medium))
                                    Text("باقي \(Deen.left(p.time.timeIntervalSince(t.date)))، \(deen.city.name)").font(.system(size: 11.5)).foregroundStyle(.secondary)
                                }.lineLimit(1)
                            }
                        }
                        Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary).rotationEffect(.degrees(more ? 180 : 0))
                        Spacer(minLength: 0)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).help("مواقيت النهارده").accessibilityHint("مواقيت النهارده والتسبيح")
                if !more {
                    Text(b.of == 1 ? "لا إله إلا الله وحده" : b.text).font(.system(size: 12.5, weight: .medium)).lineLimit(1).fixedSize()
                    bead(b, 38)
                }
            }
            if more {
                TimelineView(.everyMinute) { t in
                    let next = deen.coming(t.date).first
                    HStack(spacing: 4) {
                        ForEach(Times.day(t.date, deen.city), id: \.name) { p in
                            let on = p == next
                            VStack(spacing: 3) {
                                Text(p.name).font(.system(size: 11.5)).foregroundStyle(on ? .white.opacity(0.9) : .secondary)
                                Text(deen.clock(p.time)).font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(on ? .white : .primary)
                            }.lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).padding(.vertical, 8)
                                .background(on ? AnyShapeStyle(green) : AnyShapeStyle(.primary.opacity(0.06)), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }
                HStack(spacing: 12) {
                    bead(b, 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(b.text).font(.system(size: b.of == 1 ? 13 : 18, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                        Text("\(deen.count % 100) من 100").font(.system(size: 11.5)).monospacedDigit().foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    if deen.count > 0 {
                        Button { deen.count = 0 } label: { Image(systemName: "arrow.counterclockwise").font(.system(size: 13, weight: .semibold)).frame(width: 30, height: 30).background(.primary.opacity(0.08), in: Circle()) }.buttonStyle(Press()).help("ابدأ من الأول").accessibilityLabel("ابدأ من الأول")
                    }
                }
            }
            if deen.blocked {
                Button { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!) } label: {
                    Label("إشعارات دورك مقفولة. دوس عشان تفتحها", systemImage: "bell.slash.fill").font(.system(size: 12, weight: .medium)).foregroundStyle(.orange)
                }.buttonStyle(.plain)
            }
        }.padding(8).background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous)).padding(.top, 8)
    }
    private func bead(_ b: (text: String, at: Int, of: Int), _ z: CGFloat) -> some View {
        Button { deen.count += 1; NSHapticFeedbackManager.defaultPerformer.perform(b.at + 1 == b.of ? .levelChange : .generic, performanceTime: .now) } label: {
            ZStack {
                Circle().fill(green.opacity(0.18))
                Circle().stroke(.primary.opacity(0.1), lineWidth: 3).padding(1.5)
                Circle().trim(from: 0, to: Double(b.at) / Double(b.of)).stroke(green, style: .init(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90)).padding(1.5)
                Text("\(b.at)").font(.system(size: z * 0.36, weight: .bold)).monospacedDigit()
            }.frame(width: z, height: z).contentShape(Circle())
        }.buttonStyle(Press()).help("سبّح").accessibilityLabel("سبّح: \(b.text)، \(b.at) من \(b.of)")
    }
}

struct DeenMenu: View {
    @ObservedObject var deen: Deen
    var body: some View {
        Menu("الصلاة والأذكار") {
            Toggle("تنبيه وقت الصلاة", isOn: $deen.prayers)
            Toggle("وتنبيه قبلها بـ10 دقايق", isOn: $deen.early).disabled(!deen.prayers)
            Picker("المدينة", selection: $deen.city) { ForEach(City.all, id: \.self) { Text($0.name).tag($0) } }
            Picker("ذكر كل", selection: $deen.every) { Text("ربع ساعة").tag(15); Text("نص ساعة").tag(30); Text("ساعة").tag(60); Text("مقفول").tag(0) }
        }
    }
}
