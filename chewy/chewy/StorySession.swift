import Foundation
import Observation

// The art, copy and authored assessments come from the finished Storybook story.
struct StoryDesign: Decodable {
    struct Supply: Codable {
        var amount: Double
        var source: String
        init(from decoder: Decoder) throws {
            var values = try decoder.unkeyedContainer()
            amount = try values.decode(Double.self)
            source = try values.decode(String.self)
        }
        func encode(to encoder: Encoder) throws {
            var values = encoder.unkeyedContainer()
            try values.encode(amount)
            try values.encode(source)
        }
    }
    struct Assessment: Codable {
        let label, short, reason, next, tone: String
        let groups: [String: String]?
        let qualities: [String]
        let supplies: [String: Supply]?
    }
    struct Dish: Decodable {
        let key, name, label: String
        let assessment: Assessment
    }
    struct Component: Decodable, Identifiable {
        let id, metric, zone, board, name, mapping: String
        let ratio: CGFloat
        let states: [String]
        let file: String?
        let sceneWidth: CGFloat?
        var asset: String { file ?? board.lowercased() }
        func image(_ stage: Int) -> String { "\(asset)-\(stage)" }
    }
    struct Stop: Decodable {
        let name, biome, place: String
        let x, y: Double
    }
    struct Garden: Decodable, Identifiable {
        let id, name, description: String
        let cost: Int
    }
    let frames: [String: [String: [Double]]]
    let stops: [Stop]
    let dishes: [Dish]
    let gardens: [Garden]
    let components, alternatives: [Component]
    let unknown, oil: Assessment

    static let current: Self = {
        guard let url = Bundle.main.url(forResource: "StoryDesign", withExtension: "json"),
            let design = try? JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        else { preconditionFailure("Missing bundled StoryDesign") }
        return design
    }()
    func dish(_ key: String) -> Dish { dishes.first { $0.key == key } ?? dishes[0] }
}

struct MealDraft: Codable {
    var photos: [String] = []
    var name = ""
    var notes = ""
    var portion = 1
    var cover: String { photos.first ?? "meal" }
    var title: String { name.isEmpty ? StoryDesign.current.dish(cover).name : name }
    var assessment: StoryDesign.Assessment {
        let design = StoryDesign.current
        let dish = design.dish(cover)
        guard title == dish.name else { return design.unknown }
        let note = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if cover == "meal" && note == "С оливковым маслом" { return design.oil }
        return note.isEmpty || note == "Соус отдельно" ? dish.assessment : design.unknown
    }
}

enum DemoReply: String, Codable {
    case success, uncertain, offline, error, timeout, notFood

    var issue: (title: String, message: String)? {
        switch self {
        case .offline: ("Нет связи", "Когда появится связь, отправь сохранённые снимки ещё раз.")
        case .error: ("Не получилось разобрать", "Во время разбора произошёл сбой. Можно повторить с теми же снимками.")
        case .timeout: ("Ответ пока не пришёл", "Разбор не ответил вовремя. Можно попробовать ещё раз.")
        case .notFood:
            (
                "Не удалось узнать еду",
                "На этих снимках пока не получилось распознать еду. Добавь детали или замени фото."
            )
        default: nil
        }
    }
}

struct CampRecord: Codable, Identifiable {
    let id: UUID
    let day: String
    let created: Date
    var submitted: MealDraft
    var due: Date?
    var accepted: MealDraft?
    var assessment: StoryDesign.Assessment?
    var before: [String: Int] = [:]
    var after: [String: Int] = [:]
    var reply: DemoReply?
    var seen = false
    var issue: (title: String, message: String)? { due == nil ? reply?.issue : nil }
    var ready: Bool { due == nil && issue == nil && accepted != nil }
    var status: String {
        if issue != nil {
            if reply == .notFood { return "Нужны детали" }
            return accepted == nil ? "Разбор ждёт повтора" : "Уточнение ждёт повтора"
        }
        if due != nil { return accepted == nil ? "Разбираем еду" : "Уточняем запись" }
        return seen ? "Разбор просмотрен" : "Результат готов"
    }
}

struct CampExploration: Codable {
    var progress: [String: Int] = [:]
    var dayPeaks: [String: Int] = [:]
    var origins: [String: Int] = [:]
    var found: [String] = []
    var seen: [String] = []
    var equipped: String?
    static let routes = ["Тихий берег", "Сосновая тропа"]
    static func item(_ route: String) -> (name: String, asset: String) {
        route == routes[0] ? ("Панама у берега", "brook") : ("Походная шляпа", "pines")
    }
}

struct CampSave: Codable {
    var records: [CampRecord] = []
    var coins = 0
    var multiplierTenths = 10
    var days: [String] = []
    var owned = ["garden-base"]
    var garden = "garden-base"
    var equipment: [String: String]?
    var lighting: String?
    var mirror = [
        "Пол": "Мальчик", "Оттенок кожи": "Персиковый", "Причёска": "Короткие", "Рубашка": "Молочный", "Брюки": "Синий",
    ]
    var route: String?
    var exploration: CampExploration?
    var campComponents: [StoryDesign.Component] {
        StoryDesign.current.components.map { base in
            let id = equipment?[base.zone]
            return StoryDesign.current.alternatives.first { $0.zone == base.zone && $0.id == id } ?? base
        }
    }

}

enum CampCalendar {
    static let russian = Locale(identifier: "ru_RU")
    static func key(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
    static func date(_ key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
    static func label(_ key: String) -> String {
        date(key)?.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(russian)) ?? key
    }
    static func coins(_ n: Int) -> String {
        let suffix =
            (11...14).contains(n % 100)
            ? "монет" : n % 10 == 1 ? "монета" : (2...4).contains(n % 10) ? "монеты" : "монет"
        return "\(n) \(suffix)"
    }
}

@Observable final class CampSession {
    private(set) var save = CampSave()
    private(set) var now = Date()
    var error: String?
    private var analysisDelay: TimeInterval = 2
    private let url: URL
    private var canWrite = true

    // Xcode can present the alternative Storybook examples without adding controls to the app.
    private var nextReply: DemoReply {
        #if DEBUG
            if let raw = ProcessInfo.processInfo.environment["CHEWY_STORY_OUTCOME"] {
                return DemoReply(rawValue: raw) ?? .success
            }
        #endif
        return .success
    }
    init() {
        var filename = "chewy-story-v1.json"
        #if DEBUG
            // Give each UI test its own durable session, including across relaunches.
            if let raw = ProcessInfo.processInfo.environment["CHEWY_TEST_SESSION"], let id = UUID(uuidString: raw) {
                filename = "chewy-test-" + id.uuidString + ".json"
                if ProcessInfo.processInfo.environment["CHEWY_TEST_SLOW_ANALYSIS"] == "1" {
                    analysisDelay = 20
                }
            }
        #endif
        url = URL.applicationSupportDirectory.appending(path: filename)
        if FileManager.default.fileExists(atPath: url.path) {
            do { save = try JSONDecoder().decode(CampSave.self, from: Data(contentsOf: url)) } catch {
                canWrite = false
                self.error = "Не удалось открыть сохранённый лагерь."
            }
        }
        refresh()
        #if DEBUG
            // Storybook supplies sample activity from its inspector; the native review
            // accepts the same cumulative daily sample from the Xcode scheme.
            let env = ProcessInfo.processInfo.environment
            if let raw = env["CHEWY_STORY_ACTIVITY_TOTAL"], let amount = Int(raw) {
                let kind = env["CHEWY_STORY_ACTIVITY_KIND"] ?? "steps"
                if ["steps", "cycling", "swimming", "other"].contains(kind), amount >= 0, amount <= Int.max / 100 {
                    observeActivity(kind == "steps" ? amount : amount * 100)
                }
            }
        #endif
    }
    @discardableResult func change(_ update: (inout CampSave) -> Void) -> Bool {
        guard canWrite else {
            error = "Не удалось открыть сохранённый лагерь."
            return false
        }
        var next = save
        update(&next)
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(next).write(to: url, options: .atomic)
            save = next
            return true
        } catch {
            self.error = "Не удалось сохранить изменения. Попробуй ещё раз."
            return false
        }
    }
    var exploration: CampExploration { save.exploration ?? CampExploration() }
    var campHour: Int {
        switch save.lighting {
        case "Утро": 8
        case "День": 12
        case "Вечер": 19
        case "Ночь": 23
        default: Calendar.autoupdatingCurrent.component(.hour, from: now)
        }
    }
    var campComponents: [StoryDesign.Component] { save.campComponents }
    func chooseRoute(_ name: String) {
        var e = exploration
        if e.origins[name] == nil { e.origins[name] = progress }
        change {
            $0.route = name
            $0.exploration = e
        }
    }
    private func observeActivity(_ normalizedTotal: Int) {
        var e = exploration
        let peak = e.dayPeaks[today] ?? 0
        guard normalizedTotal > peak else { return }
        e.dayPeaks[today] = normalizedTotal
        if let route = save.route, !e.found.contains(route) {
            let remaining = 2000 - (e.progress[route] ?? 0)
            e.progress[route, default: 0] += min(remaining, normalizedTotal - peak)
            if e.progress[route] == 2000 { e.found.append(route) }
        }
        change { $0.exploration = e }
    }
    func equip(_ route: String?) -> Bool {
        let e = exploration
        if let route, !e.found.contains(route) { return false }
        return change { $0.wearHat(route.map(CampSave.findingHat) ?? "none") }
    }
    func markFindingsSeen() {
        var e = exploration
        guard e.seen != e.found else { return }
        e.seen = e.found
        change { $0.exploration = e }
    }
    var today: String { CampCalendar.key(now) }
    var progress: Int { min(save.days.count, StoryDesign.current.stops.count - 1) }
    var stop: StoryDesign.Stop { StoryDesign.current.stops[progress] }
    func multiplier(at date: Date) -> Int {
        guard let key = save.days.max(), let last = CampCalendar.date(key) else { return 10 }
        let distance =
            Calendar.current.dateComponents([.day], from: last, to: Calendar.current.startOfDay(for: date)).day ?? 0
        return max(10, save.multiplierTenths - max(0, distance - 3))
    }
    var multiplierText: String {
        (Double(multiplier(at: now)) / 10).formatted(.number.locale(CampCalendar.russian))
    }
    func startEntry(at date: Date) -> Int? {
        let day = CampCalendar.key(date)
        let fresh = !save.days.contains(day)
        let reward = min(20, multiplier(at: date) + (fresh ? 1 : 0))
        return change {
            if fresh {
                $0.days.append(day)
                $0.multiplierTenths = reward
            }
            $0.coins += reward
        } ? reward : nil
    }
    func entries(_ day: String) -> [CampRecord] {
        save.records.filter { $0.day == day }.sorted { $0.created > $1.created }
    }
    static func amount(_ records: [CampRecord], _ metric: String) -> Double {
        records.reduce(0) { sum, record in
            sum + (record.assessment?.supplies?[metric]?.amount ?? 0) * [0.75, 1, 1.25][record.accepted?.portion ?? 1]
        }
    }
    static func stages(_ records: [CampRecord]) -> [String: Int] {
        Dictionary(
            uniqueKeysWithValues: StoryDesign.current.components.map { component in
                let amount = Self.amount(records, component.metric)
                return (component.metric, amount >= 65 ? 2 : amount >= 25 ? 1 : 0)
            })
    }
    func refresh(at date: Date = .now) {
        if CampCalendar.key(date) != today || !Calendar.current.isDate(date, equalTo: now, toGranularity: .minute) {
            now = date
        }
        guard save.records.contains(where: { ($0.due ?? .distantFuture) <= date }) else { return }
        change { state in
            for i in state.records.indices.sorted(by: {
                (state.records[$0].due ?? .distantFuture) < (state.records[$1].due ?? .distantFuture)
            }) where (state.records[i].due ?? .distantFuture) <= date {
                let day = state.records[i].day
                state.records[i].due = nil
                state.records[i].seen = false
                guard state.records[i].issue == nil else { continue }
                state.records[i].before = Self.stages(state.records.filter { $0.day == day })
                state.records[i].accepted = state.records[i].submitted
                let snapshot = state.records[i].submitted.assessment
                if state.records[i].reply == .uncertain && snapshot.tone != "unknown" {
                    state.records[i].assessment = StoryDesign.Assessment(
                        label: "Состав понятен частично", short: "Есть что уточнить",
                        reason: "Известные продукты учтены. Остальную часть состава пока нельзя уверенно определить.",
                        next: "Можно уточнить ингредиенты и то, что осталось за кадром.", tone: "unknown",
                        groups: snapshot.groups, qualities: snapshot.qualities, supplies: snapshot.supplies)
                } else {
                    state.records[i].assessment = snapshot
                }
                state.records[i].after = Self.stages(state.records.filter { $0.day == day })
            }
        }
    }
    func submit(id: UUID, created: Date, day: String, draft: MealDraft, revision: Bool) -> Bool {
        guard !draft.photos.isEmpty else { return false }
        let due = Date.now.addingTimeInterval(analysisDelay)
        if revision {
            guard let i = save.records.firstIndex(where: { $0.id == id }) else { return false }
            let outcome: DemoReply = save.records[i].issue != nil ? .success : nextReply
            return change {
                $0.records[i].submitted = draft
                $0.records[i].due = due
                $0.records[i].reply = outcome
                $0.records[i].seen = false
            }
        }
        guard !save.records.contains(where: { $0.id == id }) else { return true }
        return change {
            $0.records.append(
                CampRecord(id: id, day: day, created: created, submitted: draft, due: due, reply: nextReply))
        }
    }
    func retry(_ id: UUID) {
        guard let i = save.records.firstIndex(where: { $0.id == id && $0.issue != nil && $0.reply != .notFood }) else {
            return
        }
        change {
            $0.records[i].reply = .success
            $0.records[i].due = Date.now.addingTimeInterval(analysisDelay)
            $0.records[i].seen = false
        }
    }
    func markSeen(_ id: UUID) {
        guard let i = save.records.firstIndex(where: { $0.id == id && !$0.seen && $0.ready }) else { return }
        change { $0.records[i].seen = true }
    }
    func remove(_ id: UUID, cancelling: Bool) -> Bool {
        refresh()
        guard let i = save.records.firstIndex(where: { $0.id == id }), !cancelling || !save.records[i].ready else {
            return false
        }
        return change {
            if cancelling, let prior = $0.records[i].accepted {
                $0.records[i].submitted = prior
                $0.records[i].due = nil
                $0.records[i].reply = .success
                $0.records[i].seen = true
            } else {
                $0.records.remove(at: i)
            }
        }
    }
}
