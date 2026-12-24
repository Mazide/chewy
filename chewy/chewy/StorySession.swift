import Foundation
import Observation

/// Connects the saved camp, the clock and the meal analysis. Screens read `save` and call these methods.
@Observable final class CampSession {
    private(set) var save = CampSave()
    private(set) var now = Date()
    var error: String?
    /// The camera and the gallery offer the bundled example dishes instead of the person's own photos.
    let examples: Bool
    let photos: PhotoStore
    private let store: CampStore
    private var analyzer: any MealAnalyzer
    /// Answers when no server is connected.
    private let demo: any MealAnalyzer
    /// The analysis server this session asks. `nil`: the demo answers.
    private(set) var link: ServerLink?
    /// Why the saved camp does not open. The app shows a page about it instead of the camp, and until the person
    /// decides nothing is written over the file.
    nonisolated enum Trouble { case unreadable, newer }
    private(set) var trouble: Trouble?
    private var canWrite: Bool { trouble == nil }
    private let introduces: Bool
    /// Counts what the beta wants to know. `nil`: this build has no key for it.
    private let usage: (any UsageLog)?
    /// This visit is counted already.
    private(set) var counted = false
    /// Who sees the photos besides the analysis server.
    let partner: Consent.Partner?
    /// The person has asked for an analysis that needs their word first. The app opens the page about it.
    var asksConsent = false
    /// The analysis takes no more before this moment.
    private var opensAt: Date?
    /// The phone tells how much the person moves. Without that nobody gets anywhere on the walks nearby,
    /// so they are not offered.
    let followsActivity: Bool
    private var syncing = false
    private var visiting = false
    /// The person came back after a long break. It lasts until a photo or the end of the visit.
    private var returning = false
    /// The last photo of this visit, while the hero is still glad about it.
    private var lastPhotoAt: Date?
    /// The second for the hero. Screens follow the minute, the joy about a photo is shorter.
    @ObservationIgnored private var second = Date()
    /// The request whose photos are on their way right now.
    @ObservationIgnored private var leaving: (request: UUID, upload: Task<String, any Error>)?
    /// What the analysis refused to take back since this launch.
    private var refused: Set<Withdrawal> = []
    /// Photos the camera has stored but the camp does not name yet.
    private var arriving: Set<UUID> = []
    /// A meal's analysis has just recognised food, unclear parts included: at a stop, Chewy is glad about
    /// it when the camp shows next, as `ScreenStudy.jsx` celebrates a newly completed meal. Photos without
    /// food and failed analyses get no joy: the record explains them. Never for a journal opened later.
    var gladMeal = false

    /// - Parameter introduces: a camp nobody has had yet starts with the introduction.
    init(
        store: CampStore, analyzer: any MealAnalyzer, link: ServerLink? = nil, partner: Consent.Partner? = nil,
        examples: Bool = true, introduces: Bool = false, followsActivity: Bool = false,
        usage: (any UsageLog)? = nil
    ) {
        self.store = store
        demo = analyzer
        self.link = link
        self.partner = partner
        self.examples = examples
        self.introduces = introduces
        self.followsActivity = followsActivity
        self.usage = usage
        let photos = store.photos
        self.photos = photos
        self.analyzer = link.map { Self.server($0, photos: photos, partner: partner) } ?? analyzer
        open()
    }

    /// Reads the camp from the disk.
    private func open() {
        let new = store.isNew
        do {
            save = try store.load()
            trouble = nil
        } catch {
            trouble = error is CampStore.NewerVersion ? .newer : .unreadable
            // What the person has chosen about it cannot be read either.
            usage?.allow(false)
            return
        }
        usage?.allow(save.sharesUsage != false)
        if introduces && new { save.introduction = Introduction() }
        // The app was closed after the last photo had been removed, so there is nothing to continue.
        if save.draft?.input.photos.isEmpty == true { save.draft = nil }
        tidyPhotos()
    }
    /// The camp did not open. Maybe it does now.
    func reopen() {
        guard trouble != nil else { return }
        open()
        if trouble != nil { error = .localized("Couldn’t open your saved camp.") }
    }
    /// Puts a camp that cannot be read aside, whole, and starts from the beginning.
    func startOver(at date: Date = .now) {
        guard trouble == .unreadable else { return }
        do { try store.setAside(at: date) } catch {
            self.error = .localized("Couldn’t save the changes. Please try again.")
            return
        }
        open()
    }

    @discardableResult func change(_ update: (inout CampSave) -> Void) -> Bool {
        guard canWrite else {
            error = .localized("Couldn’t open your saved camp.")
            return false
        }
        var next = save
        update(&next)
        guard next != save else { return true }
        do {
            try store.write(next)
            save = next
            // Corrected, cancelled, deleted or not allowed any more: the photos stop half way.
            if let leaving, !next.awaits(leaving.request) { leaving.upload.cancel() }
            return true
        } catch {
            self.error = .localized("Couldn’t save the changes. Please try again.")
            return false
        }
    }

    // MARK: Clock and camp

    /// Screens follow the minute and the local day.
    func refresh(at date: Date = .now) {
        if CampCalendar.key(date) != today || !Calendar.current.isDate(date, equalTo: now, toGranularity: .minute) {
            now = date
        }
        second = date
        // The joy passes by itself. Forgetting the photo is what tells the screens.
        if let lastPhotoAt, !(0..<GameConfig.happyTime).contains(date.timeIntervalSince(lastPhotoAt)) {
            self.lastPhotoAt = nil
        }
    }
    var today: String { CampCalendar.key(now) }
    /// The light of the camp and the night of the hero go by the clock of the phone.
    var campHour: Int {
        #if DEBUG
            // A review or a test need not wait for the evening.
            if let hour = ProcessInfo.processInfo.environment["CHEWY_STORY_HOUR"].flatMap({ Int($0) }) { return hour }
        #endif
        return Calendar.autoupdatingCurrent.component(.hour, from: now)
    }
    var campComponents: [StoryDesign.Component] { save.campComponents }
    var progress: Int { min(save.days.count, StoryDesign.current.stops.count - 1) }
    var stop: StoryDesign.Stop { StoryDesign.current.stops[progress] }
    var multiplierText: String {
        let tenths = RewardRules.multiplier(save.multiplierTenths, lastDay: save.days.max(), on: today)
        return (Double(tenths) / 10).formatted(.number.locale(Language.locale))
    }

    // MARK: Introduction

    func showExample() { change { $0.introduction?.step = .example } }
    func showWelcome() { change { $0.introduction?.step = .welcome } }
    func chooseExample(_ product: Direction) { change { $0.introduction?.product = product } }
    /// The person's own camp starts here. The example leaves nothing in it.
    func finishIntroduction() {
        let example = save.introduction?.step == .example
        let done = change {
            $0.introduction = nil
            $0.firstDays = FirstDays()
        }
        if done { count(.onboardingDone(example: example)) }
    }
    /// From the first screen again, whatever the camp.
    func restartIntroduction() { change { $0.introduction = Introduction() } }

    // MARK: First days and the reminder

    /// What a note over the camp says in the first days.
    nonisolated enum CampNote { case invitation, newDay }
    var note: CampNote? {
        guard let first = save.firstDays else { return nil }
        if !first.renewed, save.days.contains(where: { $0 < today }) { return .newDay }
        if !first.invited, save.meals.isEmpty, save.draft == nil { return .invitation }
        return nil
    }
    /// The person has read a note, or answered it with a photo.
    func closeNote(_ note: CampNote) {
        change {
            switch note {
            case .invitation: $0.firstDays?.invited = true
            case .newDay: $0.firstDays?.renewed = true
            }
        }
    }
    /// The question about the reminder comes with the first result: by then the person knows what the photos are for.
    var offersReminder: Bool { save.reminder != nil || save.meals.contains { $0.accepted != nil } }
    var reminderPlan: ReminderPlan { ReminderPlan(for: save, at: now) }
    func setReminder(_ choice: Reminder.Choice, at minute: Int? = nil) -> Bool {
        change {
            $0.reminder = Reminder(
                choice: choice, minute: minute ?? $0.reminder?.minute ?? GameConfig.reminderTime)
        }
    }

    // MARK: Hero

    /// Time and photos only: food never changes the hero for the worse.
    var hero: HeroState {
        HeroRules.state(hour: campHour, now: second, lastPhotoAt: lastPhotoAt, returning: returning)
    }
    /// The app is in front of the person.
    func enter(at date: Date = .now) {
        guard !visiting else { return }
        // The system can start the app before the phone is unlocked for the first time, when no file opens.
        if trouble != nil { open() }
        visiting = true
        counted = false
        returning = HeroRules.isReturning(lastSeenAt: save.lastSeenAt, now: date)
        lastPhotoAt = nil
        second = date
        remember(date)
    }
    /// The app went out of sight. The break is counted from here.
    func leave(at date: Date = .now) {
        guard visiting else { return }
        visiting = false
        remember(date)
    }
    /// A photo joined an entry. The hero is glad whatever is on it.
    func reactToPhoto(at date: Date = .now) {
        lastPhotoAt = date
        second = date
        returning = false
    }
    /// Bookkeeping the person did not ask for: a failed write is not worth an alert.
    private func remember(_ date: Date) {
        guard canWrite else { return }
        var next = save
        next.lastSeenAt = date
        if (try? store.write(next)) != nil { save = next }
    }

    // MARK: Meals

    /// Coins for the first photo, or `nil` if the entry was not saved.
    func startDraft(_ input: MealInput) -> Int? {
        var reward: Reward?
        return change { reward = $0.startDraft(input, at: .now) } ? reward?.coins : nil
    }
    /// An entry of an earlier day that was never sent. What is photographed today belongs to today,
    /// so this one is settled first. Without photos there is nothing to settle.
    var leftover: MealDraft? {
        save.draft.flatMap { $0.day < CampCalendar.key(.now) && !$0.input.photos.isEmpty ? $0 : nil }
    }
    /// Forgets an entry of an earlier day whose photos were all removed: the next photo begins one of today.
    /// `false`: there is no such entry.
    func dropEmptyLeftover() -> Bool {
        guard let draft = save.draft, draft.input.photos.isEmpty, draft.day < CampCalendar.key(.now) else {
            return false
        }
        discardDraft()
        return save.draft == nil
    }
    func updateDraft(_ input: MealInput) { change { $0.draft?.input = input } }
    func discardDraft() { change { $0.draft = nil } }
    func submitDraft(_ input: MealInput) -> Bool {
        let before = save.meals.count
        guard submit({ $0.submitDraft(input, at: .now) }) else { return false }
        if save.meals.count > before { count(.feed(portion: input.portion, photos: input.photos.count)) }
        return true
    }
    func revise(_ id: UUID, with input: MealInput) -> Bool { submit { $0.revise(id, with: input, at: .now) } }
    func retry(_ id: UUID) { _ = submit { $0.retry(id, at: .now) } }
    /// A change that gives the analysis something to do. Without the person's word it waits, and they are asked.
    private func submit(_ update: (inout CampSave) -> Void) -> Bool {
        let held = needsConsent
        guard
            change({
                update(&$0)
                if held { $0.hold() }
            })
        else { return false }
        asksConsent = held
        return true
    }
    func cancelPending(_ id: UUID) {
        change { $0.cancelPending(id) }
        tidyPhotos()
    }
    func delete(_ id: UUID) -> Bool {
        defer { tidyPhotos() }
        return change { $0.removeMeal(id) }
    }
    func markSeen(_ id: UUID) { change { $0.markSeen(id) } }

    // MARK: Consent

    /// Meals leave the phone for the analysis. The demo keeps them here, so there is nothing to ask about.
    var sendsMeals: Bool { analyzer.isAway }
    var needsConsent: Bool { sendsMeals && save.consent?.covers(partner) != true }
    func giveConsent(at date: Date = .now) -> Bool {
        change { $0.allow(Consent(partner: partner, date: date)) }
    }
    /// Nothing is sent any more, not even the rest of a meal on its way, and the server deletes what it has.
    func withdrawConsent() -> Bool { change { $0.disallow() } }

    // MARK: Photos

    /// Stores a photo from the camera or the library. `nil` if it is not an image.
    func addPhoto(_ original: Data) async -> MealPhoto? {
        let photo = MealPhoto(id: UUID())
        arriving.insert(photo.id)
        let photos = photos
        let stored = await Task.detached(priority: .userInitiated) { photos.add(original, as: photo.id) }.value
        if !stored { arriving.remove(photo.id) }
        return stored ? photo : nil
    }
    /// The camera is closed: every photo it stored is either in the camp or not needed.
    func closeCamera() {
        arriving = []
        tidyPhotos()
    }
    /// Removes the files of photos that no entry names any more.
    /// A camp that could not be read names nothing, so its photos are left alone.
    private func tidyPhotos() {
        guard canWrite else { return }
        photos.sweep(keeping: save.ownPhotos.union(arriving))
    }

    /// Moves every unfinished analysis one step. The app repeats it while it is open,
    /// so a meal that waited for the network leaves by itself.
    func sync() async {
        guard !syncing else { return }
        syncing = true
        defer { syncing = false }
        // After the person took everything back nothing new leaves before the analysis has been told.
        if save.withdrawals?.contains(.everything) == true {
            guard await tellWithdrawals() else { return }
        }
        for id in save.meals.filter({ $0.pending != nil }).map(\.id) {
            // Taken back since this round began, and maybe allowed again.
            guard save.withdrawals?.contains(.everything) != true else { break }
            // The person could change this meal while the previous one was on its way.
            guard let meal = save.meals.first(where: { $0.id == id }), let request = meal.pending else { continue }
            guard !needsConsent else {
                change { $0.hold() }
                break
            }
            switch request.state {
            case .waitingToSend, .needsConsent, .postponed:
                if case .postponed(let until) = request.state, until > .now { continue }
                if let opensAt, opensAt > .now {
                    change { $0.markPostponed(request.id, until: opensAt) }
                    continue
                }
                do {
                    if let name = try analyzer.sender() {
                        guard change({ $0.addSender(name) }) else { return }
                    }
                    let job = try await deliver(request, of: meal)
                    change { $0.markDelivered(request.id, of: id, job: job) }
                } catch is AnalysisRejected {
                    // The analysis has the request and will not take it. Only the person can change it.
                    change { $0.markFailed(request.id, .error) }
                } catch let refusal as AnalysisPostponed {
                    // The other entries wait with this one instead of asking too.
                    opensAt = refusal.until
                    change { $0.markPostponed(request.id, until: refusal.until) }
                } catch is CancellationError {
                    // The app was left, or nobody waits for this request any more: the network may be fine.
                    guard !Task.isCancelled else { return }
                } catch {
                    change { $0.markUndelivered(request.id) }
                }
            case .analyzing(let job):
                switch try? await analyzer.reply(to: request, job: job) {
                case .finished(let evidence):
                    change { $0.accept(evidence, for: request.id) }
                    if evidence.outcome == .food { gladMeal = true }
                case .failed(let reason): change { $0.markFailed(request.id, reason) }
                case .working, nil: break
                }
            case .failed, .notFood: break
            }
        }
        // What the person took back is told last: a request that has just left may be among it.
        _ = await tellWithdrawals()
    }
    /// Leaving the app stops an upload; it begins again later. So does a change after which nobody waits for it.
    private func deliver(_ request: Submission, of meal: Meal) async throws -> String {
        let analyzer = analyzer
        let upload = Task { try await analyzer.send(request, for: meal) }
        leaving = (request.id, upload)
        defer { leaving = nil }
        return try await withTaskCancellationHandler {
            do { return try await upload.value } catch  where upload.isCancelled { throw CancellationError() }
        } onCancel: {
            upload.cancel()
        }
    }
    /// Goes on for the few seconds the system gives an app that was left: whoever has taken everything back
    /// may not open it again.
    private func tellWithdrawals() async -> Bool { await Task { await tellEach() }.value }
    /// `false`: the analysis was not reached. Everything left stays in the camp until the next time.
    private func tellEach() async -> Bool {
        for note in save.withdrawals ?? [] where !refused.contains(note) {
            do {
                switch note {
                case .cancel(let job): try await analyzer.cancel(job: job)
                case .forget(let meal): try await analyzer.forget(meal: meal)
                case .everything: try await analyzer.forgetEverything(from: save.senders ?? [])
                }
            } catch is AnalysisRejected {
                // The analysis answered and did not do it. Asking every second changes nothing:
                // the note stays in the camp and is told again after the next launch.
                refused.insert(note)
                continue
            } catch {
                return false
            }
            change { $0.markTold(note) }
        }
        return true
    }

    // MARK: Analysis server

    private static func server(
        _ link: ServerLink, photos: PhotoStore, partner: Consent.Partner?
    ) -> ServerAnalyzer {
        ServerAnalyzer(
            base: link.base, file: { photos.file(of: $0) }, token: link.token, installation: Installation.name,
            partner: partner)
    }

    /// Asks another analysis from now on; `nil` goes back to the demo. Meals still on their way
    /// are sent again, because the new analysis has never heard of them.
    func connect(_ next: ServerLink?) {
        guard next != link else { return }
        link = next
        opensAt = nil
        analyzer = next.map { Self.server($0, photos: photos, partner: partner) } ?? demo
        let waiting = save.meals.compactMap(\.pending).filter {
            if case .analyzing = $0.state { true } else { false }
        }
        if !waiting.isEmpty { change { camp in waiting.forEach { camp.markUndelivered($0.id) } } }
    }

    /// Who answers at a link, before the session trusts it with meals.
    func greet(_ link: ServerLink) async -> ServerAnalyzer.Greeting {
        await Self.server(link, photos: photos, partner: partner).greet()
    }

    // MARK: Things of the camp

    func buy(_ item: CampShopItem) -> Bool {
        guard item.isForSale, !item.owned(save), save.coins >= item.cost,
            change({
                $0.coins -= item.cost
                $0.owned.append(item.id)
            })
        else { return false }
        count(.shopBuy(zone: item.zone))
        return true
    }
    func use(_ item: CampShopItem) -> Bool {
        guard change({ item.apply(to: &$0) }) else { return false }
        if item.zone == "background" { count(.themeSwitch(item.id)) }
        return true
    }

    // MARK: Counts of the beta

    /// This build can count, so the person is told about it and may turn it off.
    var canCount: Bool { usage != nil }
    var sharesUsage: Bool { usage != nil && canWrite && save.sharesUsage != false }
    func shareUsage(_ shares: Bool) { if change({ $0.sharesUsage = shares }) { usage?.allow(shares) } }
    private func count(_ event: UsageEvent) { if sharesUsage { usage?.record(event) } }
    /// Once for a visit. The app asks a moment after it began, when it knows what opened it.
    /// `notified`: the phone lets reminders through.
    func countVisit(from source: UsageEvent.Source, notified: Bool = true) {
        guard visiting, !counted else { return }
        counted = true
        let name = save.mirror["name"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        count(.appOpen(source, named: !name.isEmpty, reminded: notified && save.reminder?.choice == .on))
    }

    // MARK: Findings

    var exploration: CampExploration { save.exploration ?? CampExploration() }
    func chooseRoute(_ route: String) {
        var e = exploration
        if e.origins[route] == nil { e.origins[route] = progress }
        change {
            $0.route = route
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

    /// A Release build takes the person's own photos and nothing else. In a Debug build the simulator has no camera,
    /// and the demo analysis knows only the example dishes; a scheme can choose with
    /// `CHEWY_STORY_PHOTOS=examples|own`, and UI tests use the examples.
    private static var usesExamples: Bool {
        #if DEBUG
            let env = ProcessInfo.processInfo.environment
            if let choice = env["CHEWY_STORY_PHOTOS"] ?? (env["CHEWY_TEST_SESSION"] == nil ? nil : "examples") {
                return choice != "own"
            }
            #if targetEnvironment(simulator)
                return true
            #else
                return false
            #endif
        #else
            return false
        #endif
    }

    /// A Release build asks the server of `Config/Chewy.xcconfig`.
    /// A Debug build can ask the analysis server from `server/` instead of the demo. A scheme names it
    /// with `CHEWY_ANALYSIS_SERVER=http://127.0.0.1:8787`; without that, the link kept on this device
    /// through «Analysis server» in the camp is used, so a phone keeps its server when opened from
    /// the home screen. UI tests always get the demo.
    private static var serverLink: ServerLink? {
        #if DEBUG
            let env = ProcessInfo.processInfo.environment
            if let line = env["CHEWY_ANALYSIS_SERVER"] { return ServerLink(line: line) }
            return env["CHEWY_TEST_SESSION"] == nil ? ServerLink.kept : nil
        #else
            return BuildSetup.current.server
        #endif
    }

    /// The session of the running app. Xcode can present the alternative Storybook examples
    /// through the environment without adding controls to the app.
    static func launch() -> CampSession {
        let folder = URL.applicationSupportDirectory
        var store = CampStore(
            url: folder.appending(path: "chewy-camp.json"), legacyURL: folder.appending(path: "chewy-story-v1.json"))
        var partner = BuildSetup.current.partner
        #if DEBUG
            var analyzer = DemoAnalyzer()
            let env = ProcessInfo.processInfo.environment
            if let named = env["CHEWY_ANALYSIS_PARTNER"] { partner = Consent.Partner(rawValue: named) }
            // Give each UI test its own durable session, including across relaunches.
            if let raw = env["CHEWY_TEST_SESSION"], let id = UUID(uuidString: raw) {
                store = CampStore(
                    url: folder.appending(path: "chewy-camp-test-\(id.uuidString).json"),
                    legacyURL: folder.appending(path: "chewy-test-\(id.uuidString).json"))
                if env["CHEWY_TEST_SLOW_ANALYSIS"] == "1" { analyzer.delay = 20 }
            }
            analyzer.firstReply = env["CHEWY_STORY_OUTCOME"].flatMap(DemoReply.init) ?? .success
        #else
            let analyzer = NoAnalyzer()
        #endif
        #if DEBUG
            // UI tests with their own session start in the camp, as they did before the introduction existed.
            let introduces = env["CHEWY_TEST_SESSION"] == nil
        #else
            let introduces = true
        #endif
        #if DEBUG
            // Storybook supplies sample activity from its inspector; the native review
            // accepts the same cumulative daily sample from the Xcode scheme.
            let activity = env["CHEWY_STORY_ACTIVITY_TOTAL"].flatMap(Int.init)
            // A UI test can start with a file of its own, one that cannot be read included.
            if env["CHEWY_TEST_SESSION"] != nil, let save = env["CHEWY_TEST_SAVE"] {
                // An app that has just been installed has no folder yet.
                try? FileManager.default.createDirectory(
                    at: store.url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? Data(save.utf8).write(to: store.url)
            }
        #else
            let activity: Int? = nil
        #endif
        #if DEBUG
            // Tests count nothing. What a Debug build counts, TelemetryDeck keeps apart as a test.
            let usage: (any UsageLog)? =
                env["CHEWY_TEST_SESSION"] == nil
                ? UsageCounter(BuildSetup.current.telemetry) : env["CHEWY_TEST_USAGE"] == "1" ? SilentLog() : nil
        #else
            let usage = UsageCounter(BuildSetup.current.telemetry)
        #endif
        let session = CampSession(
            store: store, analyzer: analyzer, link: serverLink, partner: partner, examples: usesExamples,
            introduces: introduces, followsActivity: activity != nil, usage: usage)
        #if DEBUG
            // To look at the introduction again: it starts over at this launch, whatever the camp.
            if env["CHEWY_STORY_INTRO"] == "1" { session.restartIntroduction() }
            if let amount = activity {
                let kind = env["CHEWY_STORY_ACTIVITY_KIND"] ?? "steps"
                if ["steps", "cycling", "swimming", "other"].contains(kind), amount >= 0, amount <= Int.max / 100 {
                    session.observeActivity(kind == "steps" ? amount : amount * 100)
                }
            }
        #endif
        return session
    }
}
