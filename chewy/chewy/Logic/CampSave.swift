import Foundation

nonisolated struct CampExploration: Codable, Equatable, Sendable {
    var progress: [String: Int] = [:]
    var dayPeaks: [String: Int] = [:]
    var origins: [String: Int] = [:]
    var found: [String] = []
    var seen: [String] = []
    var equipped: String?
    /// The two walks around a stop.
    static let routes = ["quiet-shore", "pine-trail"]
    static func name(of route: String) -> String {
        route == routes[0] ? .localized("Quiet Shore") : .localized("Pine Trail")
    }
    /// The hat that waits at the end of a walk.
    static func item(_ route: String) -> (name: String, asset: String) {
        route == routes[0] ? (.localized("Shore bucket hat"), "brook") : (.localized("Trail hat"), "pines")
    }
}

/// The first meeting with the hero. The camp keeps it only until it is over.
nonisolated struct Introduction: Codable, Equatable, Sendable {
    nonisolated enum Step: String, Codable, Sendable { case welcome, example }
    var step = Step.welcome
    /// The product of the example the person looked at last.
    var product: Direction?
}

/// What the first days still have to say after the introduction: a note over the camp, each of them once.
/// The meals themselves tell when a note is due.
nonisolated struct FirstDays: Codable, Equatable, Sendable {
    /// The invitation to add the first meal has been answered.
    var invited = false
    /// The first new day has been explained: the pieces start over, everything else stays.
    var renewed = false
}

/// Everything that survives a relaunch. `CampStore` writes it as one file, so a meal,
/// its day and its coins can never separate.
nonisolated struct CampSave: Codable, Equatable, Sendable {
    /// 3: a meal may have the person's own photos.
    /// 4: what the person took back waits until the analysis has been told.
    /// 5: the walks, the time of day and the look are named by IDs instead of Russian words.
    static let currentVersion = 5

    private(set) var version = currentVersion
    var meals: [Meal] = []
    var draft: MealDraft?
    var rewards: [Reward] = []
    var coins = 0
    var multiplierTenths = GameConfig.baseMultiplier
    /// Days with at least one first photo. Each moves the camp one stop further.
    var days: [String] = []
    var owned = ["garden-base"]
    var garden = "garden-base"
    var equipment: [String: String]?
    /// The time of day the person has chosen for the camp, a raw value of `CampPhase`. `nil` follows the clock.
    var lighting: String?
    /// The look of the hero: options of `MirrorCatalog` by their fields, and `name`. What is absent is the default.
    var mirror: [String: String] = [:]
    /// The person's choice about the icon on the Home Screen. `nil`: nobody changed it, and it wears the look of the hero.
    var dressesIcon: Bool?
    /// One of `CampExploration.routes`.
    var route: String?
    var exploration: CampExploration?
    /// When the person last had the app open. A long break makes the hero greet them.
    var lastSeenAt: Date?
    /// Where the person is in the introduction. `nil` after it, and in every camp saved before it existed.
    var introduction: Introduction?
    /// `nil` in a camp that began before the first days had notes: its person knows the camp.
    var firstDays: FirstDays?
    /// `nil` until the person has answered whether Chewy may remind about photos.
    var reminder: Reminder?
    /// The person's word that photos may be sent for analysis. `nil`: never asked, or taken back.
    private(set) var consent: Consent?
    /// The person's choice about the counts of the beta. `nil`: nobody changed it, and they are on.
    var sharesUsage: Bool?
    /// Cancelled requests and deleted meals the analysis has not been told about yet.
    /// They wait here through closing the app and a lost connection.
    private(set) var withdrawals: [Withdrawal]?
    /// The names of the phones this camp has sent meals from. A camp moves to a new phone and the name stays behind,
    /// so without them what the old phone has sent could not be taken back.
    private(set) var senders: [String]?

    /// A camp read from an older file is written in the current format from now on.
    var inCurrentFormat: CampSave {
        var save = self
        if save.version < 5 {
            save.nameByID()
            save.keepBoughtHats()
        }
        save.version = Self.currentVersion
        // Until 20 December 2026 a light stood in the place of the supplies. It is decor of its own now.
        if let look = save.equipment?["provisions"], Self.lights.contains(look) {
            save.equipment?["provisions"] = nil
            if save.equipment?["light"] == nil { save.equipment?["light"] = look }
        }
        return save
    }
    /// The lights of StoryDesign.json, as older camps may name them.
    static let lights: Set = ["lantern", "firefly-jar", "paper-lantern"]
    /// The light that decorates the camp, if the person put one up.
    var light: String? { equipment?["light"] }
}

/// The life of a meal: draft → request → accepted answer. Every step is one change of the camp.
nonisolated extension CampSave {
    func meals(on day: String) -> [Meal] {
        meals.filter { $0.day == day }.sorted { $0.firstPhotoAt > $1.firstPhotoAt }
    }
    func contributions(on day: String) -> [Contribution] {
        meals.filter { $0.day == day }.compactMap { $0.accepted?.contribution }
    }
    func stages(on day: String) -> Stages { MealRules.stages(contributions(on: day)) }

    /// The person's photos that an entry, a request or an answer still names.
    var ownPhotos: Set<UUID> {
        let inputs = meals.flatMap { [$0.accepted?.input, $0.pending?.input] } + [draft?.input]
        return Set(inputs.compactMap(\.self).flatMap(\.photos).filter { $0.demoKey == nil }.map(\.id))
    }

    // MARK: Entry

    /// The first photo fixes the day and brings the coins. Neither depends on the analysis.
    mutating func startDraft(_ input: MealInput, at date: Date) -> Reward? {
        guard draft == nil else { return nil }
        let entry = MealDraft(
            id: UUID(), firstPhotoAt: date, day: CampCalendar.key(date), timeZone: TimeZone.current.identifier,
            input: input)
        let reward = RewardRules.reward(for: entry.id, on: entry.day, days: days, multiplier: multiplierTenths)
        if !days.contains(entry.day) {
            days.append(entry.day)
            multiplierTenths = reward.multiplierTenths
        }
        coins += reward.coins
        rewards.append(reward)
        draft = entry
        return reward
    }

    mutating func submitDraft(_ input: MealInput, at date: Date) {
        guard let entry = draft, !input.photos.isEmpty else { return }
        meals.append(
            Meal(
                id: entry.id, firstPhotoAt: entry.firstPhotoAt, day: entry.day, timeZone: entry.timeZone,
                pending: Submission(id: UUID(), input: input, createdAt: date)))
        draft = nil
    }

    /// A correction. The accepted answer stays in the journal until a new one arrives.
    mutating func revise(_ id: UUID, with input: MealInput, at date: Date) {
        guard !input.photos.isEmpty, let i = meals.firstIndex(where: { $0.id == id }) else { return }
        let failed = meals[i].pending.flatMap { $0.hasProblem ? $0.attempt : nil } ?? 0
        meals[i].pending = Submission(id: UUID(), input: input, createdAt: date, attempt: failed + 1)
    }

    /// Repeats a request that stopped. One that was never delivered keeps its ID:
    /// the server may have it even though the answer was lost.
    mutating func retry(_ id: UUID, at date: Date) {
        guard let i = meals.firstIndex(where: { $0.id == id }), let old = meals[i].pending else { return }
        switch old.state {
        case .waitingToSend:
            meals[i].pending?.attempt += 1
            meals[i].pending?.state = .waitingToSend(offline: false)
        case .failed:
            meals[i].pending = Submission(id: UUID(), input: old.input, createdAt: date, attempt: old.attempt + 1)
        case .needsConsent, .postponed, .analyzing, .notFood: break
        }
    }

    /// Drops the request. Without an accepted answer the meal goes too; its coins and day stay.
    mutating func cancelPending(_ id: UUID) {
        guard let i = meals.firstIndex(where: { $0.id == id }), let request = meals[i].pending else { return }
        guard meals[i].accepted != nil else { return removeMeal(id) }
        if case .analyzing(let job) = request.state { withdraw(.cancel(job: job)) }
        meals[i].pending = nil
        meals[i].accepted?.seen = true
    }

    /// The analysis may hold the meal even before any answer: a request can be on its way.
    mutating func removeMeal(_ id: UUID) {
        guard meals.contains(where: { $0.id == id }) else { return }
        meals.removeAll { $0.id == id }
        withdraw(.forget(meal: id))
    }

    private mutating func withdraw(_ note: Withdrawal) {
        if withdrawals?.contains(note) != true { withdrawals = (withdrawals ?? []) + [note] }
    }
    /// The analysis knows now.
    mutating func markTold(_ note: Withdrawal) {
        withdrawals?.removeAll { $0 == note }
        if withdrawals?.isEmpty == true { withdrawals = nil }
        if note == .everything { senders = nil }
    }
    mutating func addSender(_ name: String) {
        if senders?.contains(name) != true { senders = (senders ?? []) + [name] }
    }

    mutating func markSeen(_ id: UUID) {
        guard let i = meals.firstIndex(where: { $0.id == id }), meals[i].isReady else { return }
        meals[i].accepted?.seen = true
    }

    // MARK: Consent

    /// Without the person's word nothing is sent and nobody waits for an answer.
    mutating func hold() {
        for i in meals.indices {
            switch meals[i].pending?.state {
            case .waitingToSend, .postponed, .analyzing: meals[i].pending?.state = .needsConsent
            case .needsConsent, .failed, .notFood, nil: break
            }
        }
    }
    /// The person allows it: what was held leaves.
    mutating func allow(_ consent: Consent) {
        self.consent = consent
        for i in meals.indices where meals[i].pending?.state == .needsConsent {
            meals[i].pending?.state = .waitingToSend(offline: false)
        }
    }
    /// Whether a meal waits for this request and the person allows sending it.
    func awaits(_ request: UUID) -> Bool {
        meals.contains { $0.pending?.id == request && $0.pending?.state != .needsConsent }
    }
    /// The person takes the word back, and with it everything the analysis holds.
    mutating func disallow() {
        consent = nil
        hold()
        withdrawals = [.everything]
    }

    // MARK: Analysis
    // An event names the request it belongs to. If the person has corrected, cancelled or deleted
    // the meal meanwhile, no meal waits for that request and the late event changes nothing.

    mutating func markSent(_ request: UUID, job: String) {
        guard let i = meals.firstIndex(where: { $0.pending?.id == request }) else { return }
        meals[i].pending?.state = .analyzing(job: job)
    }
    /// The request reached the analysis. If the person has corrected or cancelled it meanwhile,
    /// nobody waits for this job, so the analysis is asked to stop it.
    /// A deleted meal is forgotten as a whole, with this job.
    mutating func markDelivered(_ request: UUID, of meal: UUID, job: String) {
        // Taken back while it was on its way: it goes from the analysis with everything else. If the person allows
        // sending again meanwhile, it leaves once more after that.
        guard withdrawals?.contains(.everything) != true else { return }
        if let waiting = meals.first(where: { $0.pending?.id == request }) {
            if waiting.pending?.state != .needsConsent { markSent(request, job: job) }
        } else if meals.contains(where: { $0.id == meal }) {
            withdraw(.cancel(job: job))
        }
    }
    mutating func markUndelivered(_ request: UUID) {
        guard let i = meals.firstIndex(where: { $0.pending?.id == request }),
            meals[i].pending?.state != .needsConsent
        else { return }
        meals[i].pending?.state = .waitingToSend(offline: true)
    }
    mutating func markPostponed(_ request: UUID, until date: Date) {
        guard let i = meals.firstIndex(where: { $0.pending?.id == request }),
            meals[i].pending?.state != .needsConsent
        else { return }
        meals[i].pending?.state = .postponed(until: date)
    }
    mutating func markFailed(_ request: UUID, _ reason: Submission.Failure) {
        guard let i = meals.firstIndex(where: { $0.pending?.id == request }) else { return }
        meals[i].pending?.state = .failed(reason: reason)
    }
    /// Replaces the previous answer, so a correction never adds its contribution twice.
    mutating func accept(_ evidence: Evidence, for request: UUID) {
        guard let i = meals.firstIndex(where: { $0.pending?.id == request }), let input = meals[i].pending?.input
        else { return }
        guard evidence.outcome != .nonFood else {
            meals[i].pending?.state = .notFood
            return
        }
        let day = meals[i].day
        let before = stages(on: day)
        let contribution = MealRules.contribution(of: evidence, portion: input.portion)
        let others = meals.filter { $0.day == day && $0.id != meals[i].id }.compactMap { $0.accepted?.contribution }
        meals[i].accepted = AcceptedResult(
            submission: request, input: input, evidence: evidence, contribution: contribution,
            before: before, after: MealRules.stages(others + [contribution]))
        meals[i].pending = nil
    }
}
