import Foundation

nonisolated struct MealPhoto: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    /// A bundled example instead of the person's own photo: the demo and the tests.
    /// An own photo is a file of `PhotoStore` named by `id`.
    var demoKey: String?
}

nonisolated enum Portion: String, Codable, CaseIterable, Sendable { case small, regular, large }

/// Everything the person entered about a meal.
nonisolated struct MealInput: Codable, Equatable, Sendable {
    var photos: [MealPhoto] = []
    /// Empty until the person names the dish; the analysis suggests a name then.
    var name = ""
    var notes = ""
    var portion = Portion.regular

    /// How many photos can still be added.
    var room: Int { max(0, GameConfig.mealPhotos - photos.count) }
}

/// One request for an analysis. Corrections and repeats after a failure are new requests.
nonisolated struct Submission: Codable, Equatable, Identifiable, Sendable {
    nonisolated enum Failure: String, Codable, Sendable { case timeout, error }
    nonisolated enum State: Codable, Equatable, Sendable {
        /// Only on the phone, and stays there until the person allows sending it.
        case needsConsent
        /// Only on the phone so far. Sending repeats by itself until the server has the request.
        case waitingToSend(offline: Bool)
        /// The analysis takes no more today. The request leaves by itself after this moment.
        case postponed(until: Date)
        case analyzing(job: String)
        /// The analysis gave up. Only the person repeats it.
        case failed(reason: Failure)
        case notFood
    }
    /// Also the server's `Idempotency-Key`: sending twice never creates a second analysis.
    let id: UUID
    let input: MealInput
    let createdAt: Date
    /// 1 for a new request, one more for every try after a problem.
    var attempt = 1
    var state = State.waitingToSend(offline: false)
    /// The language to name the products in. It stays with the request: the same request sent again after
    /// the person has changed the language of the phone must be the same to the letter.
    var language: String? = Language.code

    var hasProblem: Bool {
        switch state {
        case .waitingToSend(let offline): offline
        case .needsConsent, .postponed, .analyzing: false
        case .failed, .notFood: true
        }
    }
}

/// The answer the journal and the camp show.
nonisolated struct AcceptedResult: Codable, Equatable, Sendable {
    /// The request this answer belongs to.
    let submission: UUID
    let input: MealInput
    let evidence: Evidence
    /// Counted once, when the answer arrived. Later rule changes do not rewrite past days.
    let contribution: Contribution
    /// Camp stages of the meal's day around this answer.
    let before, after: Stages
    var seen = false
}

/// One meal in the journal. It always has an accepted answer, a pending request, or both.
nonisolated struct Meal: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let firstPhotoAt: Date
    /// Local date of the first photo. Later photos, answers and time zones do not move it.
    let day: String
    let timeZone: String
    var accepted: AcceptedResult?
    var pending: Submission?

    /// What the person sent last.
    var input: MealInput { pending?.input ?? accepted?.input ?? MealInput() }
    var isReady: Bool { pending == nil && accepted != nil }
    var isNew: Bool { isReady && accepted?.seen == false }
}

/// Something the person took back while the analysis may still hold it.
nonisolated enum Withdrawal: Codable, Hashable, Sendable {
    /// A request nobody waits for any more.
    case cancel(job: String)
    /// A deleted meal. Its photos and answers go from the analysis too.
    case forget(meal: UUID)
    /// All of it: the person does not allow sending any more.
    case everything
}

/// Photos that are not sent yet. The entry, its day and its coins already exist.
nonisolated struct MealDraft: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let firstPhotoAt: Date
    let day: String
    let timeZone: String
    var input: MealInput
}
