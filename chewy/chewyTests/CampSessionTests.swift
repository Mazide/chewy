import Foundation
import Testing

@testable import chewy

private final class FakeAnalyzer: MealAnalyzer {
    @MainActor var online = true
    @MainActor var reply = AnalysisReply.working
    @MainActor private(set) var sent: [UUID] = []
    /// What the person does while the request is on its way.
    @MainActor var meanwhile: () -> Void = {}

    @MainActor func send(_ request: Submission, for meal: Meal) async throws -> String {
        sent.append(request.id)
        await Task.yield()
        meanwhile()
        guard online else { throw URLError(.notConnectedToInternet) }
        return "job-\(sent.count)"
    }
    @MainActor func reply(to request: Submission, job: String) async throws -> AnalysisReply {
        await Task.yield()
        meanwhile()
        guard online else { throw URLError(.networkConnectionLost) }
        return reply
    }
}

@MainActor struct CampSessionTests {
    private let store = CampStore(url: URL.temporaryDirectory.appending(path: "camp-\(UUID().uuidString).json"))
    private let analyzer = FakeAnalyzer()
    private let session: CampSession
    private let answer = AnalysisReply.finished(evidence(["яблоко"], .vegetablesFruit))
    init() { session = CampSession(store: store, analyzer: analyzer) }

    private func addMeal(_ key: String = "meal") -> UUID {
        let input = photos(key)
        #expect(session.startDraft(input) != nil)
        #expect(session.submitDraft(input))
        return session.save.meals.last!.id
    }

    @Test func sendsOnceAndWaitsForTheAnswer() async {
        let id = addMeal()
        await session.sync()
        await session.sync()
        #expect(analyzer.sent.count == 1)
        #expect(session.save.meal(id)?.pending?.state == .analyzing(job: "job-1"))
        analyzer.reply = answer
        await session.sync()
        #expect(session.save.meal(id)?.isNew == true)
        #expect(try! store.load() == session.save, "every step is on disk")
    }
    @Test func waitsForTheNetworkAndSendsByItself() async {
        analyzer.online = false
        let id = addMeal()
        await session.sync()
        #expect(session.save.meal(id)?.pending?.state == .waitingToSend(offline: true))

        // The app is closed and opened again with a network.
        analyzer.online = true
        analyzer.reply = answer
        let reopened = CampSession(store: store, analyzer: analyzer)
        await reopened.sync()
        await reopened.sync()
        #expect(reopened.save.meal(id)?.isNew == true)
        #expect(Set(analyzer.sent).count == 1, "the same key every time")
        #expect(reopened.save.coins == 11)
    }
    @Test func lostConnectionDoesNotStopARunningAnalysis() async {
        let id = addMeal()
        await session.sync()
        analyzer.online = false
        await session.sync()
        #expect(session.save.meal(id)?.pending?.state == .analyzing(job: "job-1"))
    }
    @Test func failedAnalysisWaitsForThePerson() async {
        let id = addMeal()
        analyzer.reply = .failed(.error)
        for _ in 0..<4 { await session.sync() }
        #expect(session.save.meal(id)?.pending?.state == .failed(reason: .error))
        #expect(analyzer.sent.count == 1)
        session.retry(id)
        await session.sync()
        #expect(Set(analyzer.sent).count == 2, "a new request with a new key")
    }
    @Test func cancelledMealDoesNotReturnWithTheAnswer() async {
        let id = addMeal()
        analyzer.reply = answer
        analyzer.meanwhile = { [session] in session.cancelPending(id) }
        await session.sync()
        await session.sync()
        #expect(session.save.meals.isEmpty)
    }
    @Test func correctionOnTheWayIsNotOverwritten() async {
        let id = addMeal()
        await session.sync()
        analyzer.reply = answer
        analyzer.meanwhile = { [session, analyzer] in
            analyzer.meanwhile = {}
            #expect(session.revise(id, with: photos("chicken")))
        }
        await session.sync()
        #expect(session.save.meal(id)?.accepted == nil)
        #expect(session.save.meal(id)?.input.photos.first?.demoKey == "chicken")
        await session.sync()
        await session.sync()
        #expect(session.save.meal(id)?.accepted?.input.photos.first?.demoKey == "chicken")
    }
    @Test func mealDeletedBeforeItsTurnIsNotSent() async {
        _ = addMeal()
        let second = addMeal("chicken")
        analyzer.meanwhile = { [session] in _ = session.delete(second) }
        await session.sync()
        #expect(analyzer.sent.count == 1)
    }
    @Test func leavingTheAppIsNotALostConnection() async {
        let id = addMeal()
        let task = Task { await session.sync() }
        analyzer.online = false
        analyzer.meanwhile = { task.cancel() }
        await task.value
        #expect(session.save.meal(id)?.pending?.state == .waitingToSend(offline: false))
        analyzer.online = true
        analyzer.meanwhile = {}
        await session.sync()
        #expect(session.save.meal(id)?.pending?.state == .analyzing(job: "job-2"))
    }

    // MARK: Draft

    @Test func draftSurvivesClosingTheApp() throws {
        var input = photos("meal")
        #expect(session.startDraft(input) == 11)
        input.photos += photos("chicken").photos
        input.notes = "Соус отдельно"
        session.updateDraft(input)
        let reopened = CampSession(store: store, analyzer: analyzer)
        #expect(reopened.save.draft?.input == input)
        #expect(reopened.startDraft(input) == nil, "no second reward for the same entry")
        #expect(reopened.submitDraft(input))
        #expect(reopened.save.coins == 11)
    }
    @Test func draftWithoutPhotosIsForgotten() {
        #expect(session.startDraft(photos("meal")) == 11)
        session.updateDraft(MealInput(notes: "без фото"))
        #expect(CampSession(store: store, analyzer: analyzer).save.draft == nil)
    }
    @Test func leavingTheCameraDropsTheDraftButNotTheCoins() {
        #expect(session.startDraft(photos("meal")) == 11)
        session.discardDraft()
        #expect(session.save.draft == nil)
        #expect(session.save.coins == 11)
        #expect(session.save.meals.isEmpty)
    }

    // MARK: File

    @Test func unreadableCampIsNeverOverwritten() throws {
        let broken = Data("{broken".utf8)
        try broken.write(to: store.url)
        let session = CampSession(store: store, analyzer: analyzer)
        #expect(session.error != nil)
        #expect(session.startDraft(photos("meal")) == nil)
        #expect(session.save == CampSave())
        #expect(try Data(contentsOf: store.url) == broken)
    }
}

struct DemoAnalyzerTests {
    private func answer(_ input: MealInput, _ reply: DemoReply = .success, attempt: Int = 1) async throws -> AnalysisReply {
        let request = Submission(id: UUID(), input: input, createdAt: .now, attempt: attempt)
        let analyzer = DemoAnalyzer(delay: 0, firstReply: reply)
        let meal = Meal(id: UUID(), firstPhotoAt: .now, day: "", timeZone: "", pending: request)
        return try await analyzer.reply(to: request, job: analyzer.send(request, for: meal))
    }
    @Test func answersAfterTheDelayEvenInANewProcess() async throws {
        let request = Submission(id: UUID(), input: photos("meal"), createdAt: .now)
        let meal = Meal(id: UUID(), firstPhotoAt: .now, day: "", timeZone: "", pending: request)
        let job = try await DemoAnalyzer(delay: 60).send(request, for: meal)
        #expect(try await DemoAnalyzer().reply(to: request, job: job) == .working)
        #expect(try await DemoAnalyzer().reply(to: request, job: "success/0") != .working)
        #expect(try await DemoAnalyzer().reply(to: request, job: "unknown") == .failed(.error))
    }
    @Test func problemsHappenOnce() async throws {
        #expect(try await answer(photos("meal"), .error) == .failed(.error))
        #expect(try await answer(photos("meal"), .timeout) == .failed(.timeout))
        await #expect(throws: URLError.self) { try await answer(photos("meal"), .offline) }
        let input = photos("meal")
        for reply in [DemoReply.error, .timeout, .offline, .notFood, .uncertain] {
            let second = try await answer(input, reply, attempt: 2)
            #expect(second == .finished(DemoAnalyzer.evidence(for: input)))
        }
    }
    @Test func onlyAnUnchangedDishKeepsItsProducts() {
        var input = photos("meal")
        #expect(DemoAnalyzer.evidence(for: input).components.count == 5)
        input.notes = " Соус отдельно "
        #expect(DemoAnalyzer.evidence(for: input).components.count == 5)
        input.notes = "С оливковым маслом"
        #expect(DemoAnalyzer.evidence(for: input).assessment.directions[.unsaturatedFats] == .present)
        input.notes = "Внутри мясо вместо нута"
        #expect(DemoAnalyzer.evidence(for: input).outcome == .insufficient)
        input.notes = ""
        input.name = "Другое блюдо"
        #expect(DemoAnalyzer.evidence(for: input).outcome == .insufficient)
        #expect(DemoAnalyzer.evidence(for: input).components.isEmpty)
    }
    @Test func partialAnswerCountsOnlyKnownProducts() {
        let known = DemoAnalyzer.evidence(for: photos("chicken"))
        let partial = DemoAnalyzer.evidence(for: photos("chicken"), partial: true)
        #expect(MealRules.headline(of: partial) == .partial)
        #expect(
            MealRules.contribution(of: partial, portion: .regular)
                == MealRules.contribution(of: known, portion: .regular))
        #expect(partial.assessment.directions[.unsaturatedFats] == .unknown)
        #expect(known.assessment.directions[.unsaturatedFats] == .notObserved)
    }
}
