import Foundation
import Observation

/// Connects the saved camp, the clock and the meal analysis. Screens read `save` and call these methods.
@Observable final class CampSession {
    private(set) var save = CampSave()
    private(set) var now = Date()
    var error: String?
    private let store: CampStore
    private let analyzer: any MealAnalyzer
    private var canWrite = true
    private var syncing = false

    init(store: CampStore, analyzer: any MealAnalyzer) {
        self.store = store
        self.analyzer = analyzer
        do { save = try store.load() } catch {
            canWrite = false
            self.error = "Не удалось открыть сохранённый лагерь."
        }
        // The app was closed after the last photo had been removed, so there is nothing to continue.
        if save.draft?.input.photos.isEmpty == true { save.draft = nil }
    }

    @discardableResult func change(_ update: (inout CampSave) -> Void) -> Bool {
        guard canWrite else {
            error = "Не удалось открыть сохранённый лагерь."
            return false
        }
        var next = save
        update(&next)
        guard next != save else { return true }
        do {
            try store.write(next)
            save = next
            return true
        } catch {
            self.error = "Не удалось сохранить изменения. Попробуй ещё раз."
            return false
        }
    }

    // MARK: Clock and camp

    /// Screens follow the minute and the local day.
    func refresh(at date: Date = .now) {
        if CampCalendar.key(date) != today || !Calendar.current.isDate(date, equalTo: now, toGranularity: .minute) {
            now = date
        }
    }
    var today: String { CampCalendar.key(now) }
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
    var progress: Int { min(save.days.count, StoryDesign.current.stops.count - 1) }
    var stop: StoryDesign.Stop { StoryDesign.current.stops[progress] }
    var multiplierText: String {
        let tenths = RewardRules.multiplier(save.multiplierTenths, lastDay: save.days.max(), on: today)
        return (Double(tenths) / 10).formatted(.number.locale(CampCalendar.russian))
    }

    // MARK: Meals

    /// Coins for the first photo, or `nil` if the entry was not saved.
    func startDraft(_ input: MealInput) -> Int? {
        var reward: Reward?
        return change { reward = $0.startDraft(input, at: .now) } ? reward?.coins : nil
    }
    func updateDraft(_ input: MealInput) { change { $0.draft?.input = input } }
    func discardDraft() { change { $0.draft = nil } }
    func submitDraft(_ input: MealInput) -> Bool { change { $0.submitDraft(input, at: .now) } }
    func revise(_ id: UUID, with input: MealInput) -> Bool { change { $0.revise(id, with: input, at: .now) } }
    func retry(_ id: UUID) { change { $0.retry(id, at: .now) } }
    func cancelPending(_ id: UUID) { change { $0.cancelPending(id) } }
    func delete(_ id: UUID) -> Bool { change { $0.removeMeal(id) } }
    func markSeen(_ id: UUID) { change { $0.markSeen(id) } }

    /// Moves every unfinished analysis one step. The app repeats it while it is open,
    /// so a meal that waited for the network leaves by itself.
    func sync() async {
        guard !syncing else { return }
        syncing = true
        defer { syncing = false }
        for id in save.meals.filter({ $0.pending != nil }).map(\.id) {
            // The person could change this meal while the previous one was on its way.
            guard let meal = save.meals.first(where: { $0.id == id }), let request = meal.pending else { continue }
            switch request.state {
            case .waitingToSend:
                do {
                    let job = try await analyzer.send(request, for: meal)
                    change { $0.markSent(request.id, job: job) }
                } catch {
                    // Leaving the app stops a request too, but says nothing about the network.
                    guard !Task.isCancelled else { return }
                    change { $0.markUndelivered(request.id) }
                }
            case .analyzing(let job):
                switch try? await analyzer.reply(to: request, job: job) {
                case .finished(let evidence): change { $0.accept(evidence, for: request.id) }
                case .failed(let reason): change { $0.markFailed(request.id, reason) }
                case .working, nil: break
                }
            case .failed, .notFood: break
            }
        }
    }

    // MARK: Findings

    var exploration: CampExploration { save.exploration ?? CampExploration() }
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
            let remaining = GameConfig.discoveryProgress - (e.progress[route] ?? 0)
            e.progress[route, default: 0] += min(remaining, normalizedTotal - peak)
            if e.progress[route] == GameConfig.discoveryProgress { e.found.append(route) }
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

    // MARK: Launch

    /// The session of the running app. Xcode can present the alternative Storybook examples
    /// through the environment without adding controls to the app.
    static func launch() -> CampSession {
        let folder = URL.applicationSupportDirectory
        var store = CampStore(
            url: folder.appending(path: "chewy-camp.json"), legacyURL: folder.appending(path: "chewy-story-v1.json"))
        var analyzer = DemoAnalyzer()
        #if DEBUG
            let env = ProcessInfo.processInfo.environment
            // Give each UI test its own durable session, including across relaunches.
            if let raw = env["CHEWY_TEST_SESSION"], let id = UUID(uuidString: raw) {
                store = CampStore(
                    url: folder.appending(path: "chewy-camp-test-\(id.uuidString).json"),
                    legacyURL: folder.appending(path: "chewy-test-\(id.uuidString).json"))
                if env["CHEWY_TEST_SLOW_ANALYSIS"] == "1" { analyzer.delay = 20 }
            }
            analyzer.firstReply = env["CHEWY_STORY_OUTCOME"].flatMap(DemoReply.init) ?? .success
        #endif
        let session = CampSession(store: store, analyzer: analyzer)
        #if DEBUG
            // Storybook supplies sample activity from its inspector; the native review
            // accepts the same cumulative daily sample from the Xcode scheme.
            if let raw = env["CHEWY_STORY_ACTIVITY_TOTAL"], let amount = Int(raw) {
                let kind = env["CHEWY_STORY_ACTIVITY_KIND"] ?? "steps"
                if ["steps", "cycling", "swimming", "other"].contains(kind), amount >= 0, amount <= Int.max / 100 {
                    session.observeActivity(kind == "steps" ? amount : amount * 100)
                }
            }
        #endif
        return session
    }
}
