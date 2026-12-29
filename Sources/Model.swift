import Foundation
import SwiftUI

struct Session: Identifiable, Equatable {
    var id = "", cliId = "", title = "", cwd = "", parentTitle = ""
    var lastActivity: Double = 0            // ms since 1970
    var archived = false
    var scheduled: String?
    var category = "", detail = "", ask = ""
    var failed = false
    var live = ""                           // busy / idle / waiting, from the running process
    var turnOpen = false

    var isRunning: Bool { live == "busy" }
    var needsYou: Bool {
        if live == "waiting" { return true }
        return !isRunning && (!ask.isEmpty || category == "blocked" || category == "review_ready" || failed)
    }
    var message: String {
        if live == "waiting" { return "كلود واقف ومستني موافقتك على خطوة." }
        if !ask.isEmpty { return ask }
        if !detail.isEmpty { return detail }
        return failed ? "التاسك وقف بسبب خطأ، افتحه وشوف." : ""
    }
    /// Project-spawned sessions all share one generic title, so use what they are about.
    var name: String {
        title.hasPrefix("Local session") || title.isEmpty ? (detail.isEmpty ? "جلسة في \((cwd as NSString).lastPathComponent)" : detail) : title
    }
    var date: Date { Date(timeIntervalSince1970: lastActivity / 1000) }
    var project: Project { Project.match(self) }
    var url: URL { URL(string: "claude://code/continue?session=\(id)")! }
}

struct AutoTask: Identifiable { let id: String; let title: String; let last: Session; let hoursAgo: [Double] }

/// Reads Claude's own session files. Never writes to them.
final class Reader {
    private var cache: [String: (Date, Session)] = [:]
    private let home = FileManager.default.homeDirectoryForCurrentUser
    private func json(_ u: URL) -> [String: Any]? {
        guard let d = try? Data(contentsOf: u) else { return nil }
        return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
    }
    func read() -> [Session] {
        let root = home.appendingPathComponent("Library/Application Support/Claude/claude-code-sessions")
        var files: [(URL, Date)] = []
        if let e = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.contentModificationDateKey]) {
            for case let u as URL in e where u.lastPathComponent.hasPrefix("local_") && u.pathExtension == "json" {
                files.append((u, (try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast))
            }
        }
        let stale = files.filter { cache[$0.0.path]?.0 != $0.1 }
        var parsed = [Session?](repeating: nil, count: stale.count)
        parsed.withUnsafeMutableBufferPointer { buf in
            let b = UnsafeMutableBufferPointer(rebasing: buf[...])
            DispatchQueue.concurrentPerform(iterations: stale.count) { i in
                autoreleasepool { if let d = self.json(stale[i].0) { b[i] = Self.parse(d) } }
            }
        }
        // A file caught mid-write fails to parse: keep the previous copy and retry next time.
        for (i, s) in parsed.enumerated() { if let s { cache[stale[i].0.path] = (stale[i].1, s) } }
        let present = Set(files.map { $0.0.path })
        cache = cache.filter { present.contains($0.key) }

        var live: [String: String] = [:]
        let dir = home.appendingPathComponent(".claude/sessions")
        for u in (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [] where u.pathExtension == "json" {
            guard let d = json(u), let pid = d["pid"] as? Int32 ?? (d["pid"] as? Int).map(Int32.init), kill(pid, 0) == 0 else { continue }
            let st = d["status"] as? String ?? ""
            for k in ["hostSessionId", "sessionId"] { if let id = d[k] as? String { live[id] = st } }
        }
        return cache.values.map { var s = $0.1; s.live = live[s.id] ?? live[s.cliId] ?? ""; return s }
    }
    static func parse(_ d: [String: Any]) -> Session {
        var s = Session()
        s.id = d["sessionId"] as? String ?? ""
        s.cliId = d["cliSessionId"] as? String ?? ""
        s.title = d["title"] as? String ?? ""
        s.cwd = d["cwd"] as? String ?? ""
        s.lastActivity = (d["lastActivityAt"] as? NSNumber)?.doubleValue ?? 0
        s.archived = d["isArchived"] as? Bool ?? false
        s.scheduled = d["scheduledTaskId"] as? String
        s.parentTitle = (d["spawnedFrom"] as? [String: Any])?["title"] as? String ?? ""
        if let p = d["postTurnSummary"] as? [String: Any] {
            s.category = p["status_category"] as? String ?? ""
            s.detail = p["status_detail"] as? String ?? ""
            s.ask = p["needs_action"] as? String ?? ""
        }
        if s.ask.isEmpty, let w = d["turnWrapUp"] as? [String: Any] { s.ask = w["needsUser"] as? String ?? "" }
        s.ask = s.ask.replacingOccurrences(of: "`", with: ""); s.detail = s.detail.replacingOccurrences(of: "`", with: "")
        s.failed = d["error"] is String
        s.turnOpen = d["turnOpenAt"] is NSNumber
        return s
    }
}

struct Mark: Codable { var until: Double?; var activity: Double }   // until == nil means "done"

@MainActor final class Store: ObservableObject {
    @Published var waiting: [Session] = []
    @Published var older: [Session] = []
    @Published var running: [Session] = []
    @Published var napping: [(Session, Date)] = []
    @Published var auto: [AutoTask] = []
    @Published var loaded = false
    var watched = false, tick = 0
    var onNew: ((Session, Bool) -> Void)?
    private var marks: [String: Mark] = [:]
    private var all: [Session] = []
    private var known: Set<String>?
    private let reader = Reader(), queue = DispatchQueue(label: "reader", qos: .utility)
    private var busy = false
    private let file: URL = {
        if let t = ProcessInfo.processInfo.environment["DORAK_STATE"] { return URL(fileURLWithPath: t) }
        let d = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Dorak")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d.appendingPathComponent("marks.json")
    }()

    init() { if let d = try? Data(contentsOf: file), let m = try? JSONDecoder().decode([String: Mark].self, from: d) { marks = m } }
    func start() {
        refresh()
        // Every 3 seconds while the panel is open, every 9 while it is closed.
        let t = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { _ in Task { @MainActor in
            self.tick += 1; if self.watched || self.tick % 3 == 0 { self.refresh() }
        } }
        t.tolerance = 1
    }
    func refresh() {
        if busy { return }; busy = true
        queue.async { let r = self.reader.read(); Task { @MainActor in self.busy = false; self.all = r; self.sort() } }
    }
    func sort() {
        let now = Date(), open = all.filter { !$0.archived && !$0.id.isEmpty }.sorted { $0.lastActivity > $1.lastActivity }
        // Of a repeating task, only the newest run can ask for you.
        var seen = Set<String>(), runs: [String: [Session]] = [:], latest: [Session] = []
        for s in open {
            if let k = s.scheduled { runs[k, default: []].append(s); if !seen.insert(k).inserted { continue } }
            latest.append(s)
        }
        var w: [Session] = [], o: [Session] = [], z: [(Session, Date)] = [], woke = Set<String>()
        for s in latest where s.needsYou {
            if let m = marks[s.id], m.activity >= s.lastActivity {
                guard let u = m.until else { continue }
                let d = Date(timeIntervalSince1970: u)
                if d > now { z.append((s, d)); continue }
                woke.insert(s.id)
            }
            if now.timeIntervalSince(s.date) < 7 * 86400 || woke.contains(s.id) { w.append(s) } else { o.append(s) }
        }
        let ids = Set(w.map(\.id))
        if let known { for s in w where !known.contains(s.id) { onNew?(s, woke.contains(s.id)) } }
        known = ids
        withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
            if waiting != w { waiting = w }
            if older != o { older = o }
            let r = open.filter(\.isRunning); if running != r { running = r }
            let n = z.sorted { $0.1 < $1.1 }; if n.map(\.0) != napping.map(\.0) || n.map(\.1) != napping.map(\.1) { napping = n }
            auto = runs.compactMap { k, v in
                let h = v.map { now.timeIntervalSince($0.date) / 3600 }.filter { $0 <= 24 }
                return h.isEmpty ? nil : AutoTask(id: k, title: v[0].title, last: v[0], hoursAgo: h)
            }.sorted { $0.last.lastActivity > $1.last.lastActivity }
            if !loaded { loaded = true }
        }
    }
    private func mark(_ s: Session, _ m: Mark?) {
        marks[s.id] = m; known?.insert(s.id)
        try? JSONEncoder().encode(marks).write(to: file, options: .atomic)
        sort()
    }
    func snooze(_ s: Session, until d: Date) { mark(s, Mark(until: d.timeIntervalSince1970, activity: s.lastActivity)) }
    func done(_ s: Session) { mark(s, Mark(until: nil, activity: s.lastActivity)) }
    func wake(_ s: Session) { mark(s, Mark(until: 0, activity: s.lastActivity)) }
    func find(_ id: String) -> Session? { all.first { $0.id == id } }
}

enum Nap: CaseIterable {
    case hour, tonight, tomorrow
    var label: String { self == .hour ? "بعد ساعة" : self == .tonight ? "الليلة 9" : "بكرة 10" }
    var icon: String { self == .hour ? "clock" : self == .tonight ? "moon.stars" : "sunrise" }
    var date: Date {
        let c = Calendar.current, n = Date()
        switch self {
        case .hour: return n.addingTimeInterval(3600)
        case .tonight:
            let t = c.date(bySettingHour: 21, minute: 0, second: 0, of: n)!
            return t > n ? t : n.addingTimeInterval(3 * 3600)
        case .tomorrow: return c.date(bySettingHour: 10, minute: 0, second: 0, of: c.date(byAdding: .day, value: 1, to: n)!)!
        }
    }
}

enum Say {
    static func plural(_ n: Int, _ one: String, _ two: String, _ few: String) -> String {
        n <= 1 ? one : n == 2 ? two : n <= 10 ? "\(n) \(few)" : "\(n) \(one)"
    }
    static func ago(_ d: Date) -> String {
        let m = Int(Date().timeIntervalSince(d) / 60)
        if m < 1 { return "دلوقتي" }
        if m < 60 { return "من " + plural(m, "دقيقة", "دقيقتين", "دقايق") }
        if m < 1440 { return "من " + plural(m / 60, "ساعة", "ساعتين", "ساعات") }
        return m < 2880 ? "من امبارح" : "من " + plural(m / 1440, "يوم", "يومين", "أيام")
    }
    static func at(_ d: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US"); f.dateFormat = "h:mm"
        let t = f.string(from: d), c = Calendar.current
        if c.isDateInToday(d) { return "النهارده \(t)" }
        if c.isDateInTomorrow(d) { return "بكرة \(t)" }
        f.locale = Locale(identifier: "ar_EG"); f.dateFormat = "EEEE"; return "\(f.string(from: d)) \(t)"
    }
    static func waiting(_ n: Int) -> String { n == 0 ? "كله تمام" : n == 1 ? "واحد مستني دورك" : n == 2 ? "اتنين مستنيين دورك" : "\(n) مستنيين دورك" }
}

struct Project: Equatable {
    var key: String, words: [String], art: String?, icon: String?, tint: Color, symbol = "bubble.left.and.text.bubble.right.fill", artHeight: CGFloat = 175, artAlign = Alignment.bottom
    static func c(_ h: UInt32) -> Color { Color(red: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) }
    /// Your own projects, if you want them to have a picture. Put the image in Resources and add a line such as:
    /// .init(key: "shop", words: ["shop", "متجر"], art: nil, icon: "shop.png", tint: c(0x0b5a78))
    /// `words` are looked for in the chat's title, its folder name and its text. Everything else gets a colour per folder.
    static let all: [Project] = []
    static func match(_ s: Session) -> Project {
        // Strongest hint first: the title, then where it came from, then its text.
        for t in [s.title, s.parentTitle, (s.cwd as NSString).lastPathComponent, s.detail + " " + s.ask] {
            let l = " " + t.lowercased() + " "
            if let p = all.first(where: { $0.words.contains { l.contains($0) } }) { return p }
        }
        // A steady colour per folder.
        let f = (s.cwd as NSString).lastPathComponent
        let tints: [UInt32] = [0x0b5a78, 0x3a1a2c, 0x6e4021, 0x1f327e, 0x0b4234, 0xa84410, 0x35507a, 0x5b2a6e]
        return Project(key: f, words: [], art: nil, icon: nil, tint: c(tints[f.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 9973 } % tints.count]))
    }
}
