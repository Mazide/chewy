import Foundation
import Testing

@testable import chewy

private final class FakeAnalyzer: MealAnalyzer {
    /// Stands for a server: meals leave the phone, so the person is asked first.
    let isAway: Bool
    /// The name of the phone, if the analysis asks for one.
    let phone: String?
    init(isAway: Bool = false, phone: String? = nil) {
        self.isAway = isAway
        self.phone = phone
    }
    /// The phone does not show its name now.
    @MainActor var hidesName = false
    func sender() throws -> String? {
        try MainActor.assumeIsolated {
            if hidesName { throw KeychainWord.Closed() }
            return phone
        }
    }
    @MainActor var online = true
    @MainActor var reply = AnalysisReply.working
    @MainActor private(set) var sent: [UUID] = []
    /// The analysis refuses every request with this code.
    @MainActor var refusal: String?
    /// The analysis takes nothing before this moment.
    @MainActor var opensAt: Date?
    @MainActor private(set) var cancelled: [String] = []
    @MainActor private(set) var forgotten: [UUID] = []
    /// What the person does while the request is on its way.
    @MainActor var meanwhile: () -> Void = {}
    /// The whole request is there before anything can stop it.
    @MainActor var arrivesAnyway = false
    @MainActor private(set) var stopped: [UUID] = []

    @MainActor func send(_ request: Submission, for meal: Meal) async throws -> String {
        sent.append(request.id)
        await Task.yield()
        meanwhile()
        if Task.isCancelled, !arrivesAnyway {
            stopped.append(request.id)
            throw CancellationError()
        }
        guard online else { throw URLError(.notConnectedToInternet) }
        if let refusal { throw AnalysisRejected(code: refusal) }
        if let opensAt { throw AnalysisPostponed(until: opensAt) }
        return "job-\(sent.count)"
    }
    /// How many times the analysis was asked to take something back, answered or not.
    @MainActor private(set) var asked = 0
    @MainActor func cancel(job: String) async throws {
        try await takeBack()
        cancelled.append(job)
    }
    @MainActor func forget(meal: UUID) async throws {
        try await takeBack()
        forgotten.append(meal)
    }
    /// How many times everything was taken back, and how many requests had come before each time.
    @MainActor private(set) var emptied: [Int] = []
    @MainActor private(set) var emptiedPhones: [String] = []
    @MainActor func forgetEverything(from senders: [String]) async throws {
        try await takeBack()
        emptied.append(sent.count)
        emptiedPhones += senders
    }
    @MainActor private func takeBack() async throws {
        await Task.yield()
        asked += 1
        guard online else { throw URLError(.notConnectedToInternet) }
        if let refusal { throw AnalysisRejected(code: refusal) }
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

    /// Chewy is glad about every meal whose analysis recognised food, unclear parts included; never about
    /// photos without food or a failed analysis, which the record explains instead.
    @Test func chewyIsGladAboutAnyRecognisedMeal() async {
        let unclear = evidence(.food, [
            .init(label: "суп", directions: [.vegetablesFruit], certainty: .clear),
            .init(label: "соус", directions: [.unsaturatedFats], certainty: .uncertain),
        ])
        let cases: [(AnalysisReply, Bool)] = [
            (answer, true), (.finished(unclear), true), (.finished(evidence(.nonFood, [])), false),
            (.finished(evidence(.insufficient, [])), false), (.failed(.error), false), (.failed(.timeout), false),
        ]
        for (reply, glad) in cases {
            let session = CampSession(
                store: CampStore(url: URL.temporaryDirectory.appending(path: "camp-\(UUID().uuidString).json")),
                analyzer: analyzer)
            let input = photos("meal")
            #expect(session.startDraft(input) != nil)
            #expect(session.submitDraft(input))
            analyzer.reply = .working
            await session.sync()
            await session.sync()
            #expect(!session.gladMeal)
            analyzer.reply = reply
            await session.sync()
            #expect(session.gladMeal == glad, "\(reply)")
        }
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
    @Test func refusedRequestWaitsForThePerson() async {
        analyzer.refusal = "photo_too_large"
        let id = addMeal()
        for _ in 0..<3 { await session.sync() }
        #expect(session.save.meal(id)?.pending?.state == .failed(reason: .error))
        #expect(analyzer.sent.count == 1, "the same request is not sent again")
        analyzer.refusal = nil
        session.retry(id)
        await session.sync()
        #expect(session.save.meal(id)?.pending?.state == .analyzing(job: "job-2"))
    }

    // MARK: Taking back

    /// A meal with an accepted answer and a correction that is being analysed.
    private func correctedMeal() async -> UUID {
        let id = addMeal()
        analyzer.reply = answer
        await session.sync()
        await session.sync()
        #expect(session.save.meal(id)?.isReady == true)
        analyzer.reply = .working
        #expect(session.revise(id, with: photos("chicken")))
        return id
    }
    @Test func deletedMealIsForgottenByTheAnalysisEvenAfterTimeOffline() async {
        let id = addMeal()
        await session.sync()
        analyzer.online = false
        #expect(session.delete(id))
        await session.sync()
        #expect(analyzer.forgotten.isEmpty)
        #expect(session.save.withdrawals == [.forget(meal: id)])

        // The app is closed and opened again with a network.
        analyzer.online = true
        let reopened = CampSession(store: store, analyzer: analyzer)
        #expect(reopened.save.withdrawals == [.forget(meal: id)])
        await reopened.sync()
        await reopened.sync()
        #expect(analyzer.forgotten == [id], "told once")
        #expect(reopened.save.withdrawals == nil)
        #expect(try! store.load() == reopened.save)
    }
    @Test func cancelledCorrectionStopsItsJobAndKeepsTheAnswer() async {
        let id = await correctedMeal()
        await session.sync()
        #expect(session.save.meal(id)?.pending?.state == .analyzing(job: "job-2"))
        session.cancelPending(id)
        await session.sync()
        #expect(analyzer.cancelled == ["job-2"])
        #expect(analyzer.forgotten.isEmpty)
        #expect(session.save.withdrawals == nil)
        #expect(session.save.meal(id)?.isReady == true)
    }
    @Test func correctionTakenBackOnItsWayIsStoppedWhenItArrives() async {
        let id = await correctedMeal()
        analyzer.arrivesAnyway = true
        analyzer.meanwhile = { [session, analyzer] in
            analyzer.meanwhile = {}
            session.cancelPending(id)
        }
        await session.sync()
        #expect(analyzer.sent.count == 2)
        #expect(analyzer.cancelled == ["job-2"], "nobody waits for the job that has just been created")
        #expect(session.save.meal(id)?.isReady == true)
        #expect(session.save.withdrawals == nil)
    }
    @Test func cancellingTheFirstRequestForgetsTheWholeMeal() async {
        let id = addMeal()
        await session.sync()
        session.cancelPending(id)
        await session.sync()
        #expect(analyzer.forgotten == [id])
        #expect(analyzer.cancelled.isEmpty)
        #expect(session.save.meals.isEmpty)
    }
    @Test func refusedTakingBackIsNotRepeatedEverySecond() async {
        let first = addMeal(), second = addMeal("chicken")
        await session.sync()
        analyzer.refusal = "invalid_host"
        #expect(session.delete(first))
        for _ in 0..<5 { await session.sync() }
        #expect(analyzer.asked == 1, "asked once, not with every pass")
        #expect(session.save.withdrawals == [.forget(meal: first)], "and still not forgotten")

        // Another note is not held back by the refused one.
        analyzer.refusal = nil
        #expect(session.delete(second))
        await session.sync()
        #expect(analyzer.forgotten == [second])
        #expect(session.save.withdrawals == [.forget(meal: first)])

        // After the next launch the analysis is asked again.
        let reopened = CampSession(store: store, analyzer: analyzer)
        await reopened.sync()
        #expect(analyzer.forgotten == [second, first])
        #expect(reopened.save.withdrawals == nil)
    }
    @Test func nothingIsTakenBackForADraft() async {
        #expect(session.startDraft(photos("meal")) != nil)
        session.discardDraft()
        await session.sync()
        #expect(session.save.withdrawals == nil)
        #expect(analyzer.forgotten.isEmpty)
    }

    @Test func mealDeletedBeforeItsTurnIsNotSent() async {
        _ = addMeal()
        let second = addMeal("chicken")
        analyzer.meanwhile = { [session] in _ = session.delete(second) }
        await session.sync()
        #expect(analyzer.sent.count == 1)
    }
    /// Nobody waits for that answer any more, so the rest of the photos stays on the phone.
    @Test func photosOfAChangedMealStopHalfWay() async {
        let changes: [(CampSession, UUID) -> Void] = [
            { _ = $0.delete($1) }, { $0.cancelPending($1) }, { _ = $0.revise($1, with: photos("chicken")) },
        ]
        for change in changes {
            let analyzer = FakeAnalyzer()
            let store = CampStore(url: URL.temporaryDirectory.appending(path: "camp-\(UUID().uuidString).json"))
            let session = CampSession(store: store, analyzer: analyzer)
            #expect(session.startDraft(photos("meal")) != nil && session.submitDraft(photos("meal")))
            let id = session.save.meals[0].id
            analyzer.meanwhile = { [analyzer] in
                analyzer.meanwhile = {}
                change(session, id)
            }
            await session.sync()
            #expect(analyzer.stopped.count == 1)
            #expect(session.save.meal(id)?.pending?.state != .waitingToSend(offline: true), "the network is fine")
        }
        // Anything else in the camp lets them go on.
        let id = addMeal()
        analyzer.meanwhile = { [session] in _ = session.setReminder(.later) }
        await session.sync()
        #expect(analyzer.stopped.isEmpty)
        #expect(session.save.meal(id)?.pending?.state == .analyzing(job: "job-1"))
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

    // MARK: Consent

    private let server = FakeAnalyzer(isAway: true)
    /// The camp with a server that shows the photos to `partner`.
    private func away(_ partner: Consent.Partner? = .gemini) -> CampSession {
        CampSession(store: store, analyzer: server, partner: partner)
    }
    private func send(_ key: String = "meal", in session: CampSession) throws -> UUID {
        #expect(session.startDraft(photos(key)) != nil)
        #expect(session.submitDraft(photos(key)))
        return try #require(session.save.meals.last?.id)
    }

    @Test func nothingLeavesThePhoneWithoutThePersonsWord() async throws {
        let session = away()
        #expect(session.needsConsent)
        #expect(!session.asksConsent, "the question comes with the first meal, not with the camp")
        let id = try send(in: session)
        #expect(session.asksConsent)
        for _ in 0..<3 { await session.sync() }
        #expect(server.sent.isEmpty)
        #expect(session.save.meal(id)?.pending?.state == .needsConsent)
        #expect(session.save.coins == 11, "the entry, its day and its coins are there already")

        // Without an answer it goes on waiting, through closing the app too.
        let reopened = away()
        await reopened.sync()
        #expect(server.sent.isEmpty)
        #expect(!reopened.asksConsent, "nobody is asked again by themselves")
        #expect(reopened.giveConsent())
        #expect(!reopened.needsConsent)
        #expect(reopened.save.consent?.partner == .gemini)
        await reopened.sync()
        #expect(server.sent.count == 1)
        #expect(reopened.save.meal(id)?.pending?.state == .analyzing(job: "job-1"))

        // One word is enough for the meals that follow.
        _ = try send("breakfast", in: reopened)
        #expect(!reopened.asksConsent)
        await reopened.sync()
        #expect(server.sent.count == 2)
    }
    @Test func theDemoAsksNothing() async {
        #expect(!session.needsConsent)
        _ = addMeal()
        #expect(!session.asksConsent)
        await session.sync()
        #expect(analyzer.sent.count == 1)
    }
    /// The word was about one receiver. Another one is another question, for meals on their way too.
    @Test func theWordIsAboutWhoSeesThePhotos() async throws {
        let first = away(nil)
        #expect(first.giveConsent())
        let id = try send(in: first)
        #expect(!first.asksConsent)

        let second = away(.gemini)
        #expect(second.needsConsent)
        await second.sync()
        #expect(server.sent.isEmpty)
        #expect(second.save.meal(id)?.pending?.state == .needsConsent)
        #expect(second.giveConsent())
        await second.sync()
        #expect(server.sent.count == 1)
        #expect(!away(nil).needsConsent, "whoever allows the partner allows the server alone")
    }
    @Test func takingTheWordBackTakesEverythingBack() async throws {
        let session = away()
        #expect(session.giveConsent())
        let ready = try send(in: session)
        server.reply = answer
        await session.sync()
        await session.sync()
        #expect(session.save.meal(ready)?.isReady == true)
        server.reply = .working
        let waiting = try send("breakfast", in: session)
        await session.sync()
        #expect(session.save.meal(waiting)?.pending?.state == .analyzing(job: "job-2"))

        server.online = false
        #expect(session.withdrawConsent())
        #expect(session.needsConsent)
        #expect(session.save.meal(waiting)?.pending?.state == .needsConsent)
        #expect(session.save.withdrawals == [.everything])
        await session.sync()
        #expect(server.emptied.isEmpty)

        // The server hears about it when it can, after the next launch at the latest.
        server.online = true
        server.reply = answer
        let reopened = away()
        await reopened.sync()
        await reopened.sync()
        #expect(server.emptied == [2], "told once")
        #expect(server.sent.count == 2, "nothing more was sent")
        #expect(reopened.save.withdrawals == nil)
        #expect(reopened.save.meal(waiting)?.accepted == nil, "nobody waits for that answer any more")
        #expect(reopened.save.meal(ready)?.isReady == true, "the journal stays")
    }
    /// The request left before the person took the word back and arrives after it.
    @Test func aRequestOnItsWayGoesWithEverythingElse() async throws {
        let session = away()
        #expect(session.giveConsent())
        let id = try send(in: session)
        server.arrivesAnyway = true
        server.meanwhile = { [server] in
            server.meanwhile = {}
            #expect(session.withdrawConsent())
        }
        await session.sync()
        #expect(server.sent.count == 1)
        #expect(server.emptied == [1], "the server deletes after it has got the last request")
        #expect(session.save.meal(id)?.pending?.state == .needsConsent)
        #expect(session.save.withdrawals == nil)
    }
    /// Photos take their time on a slow connection. After the word is taken back none of them goes on.
    @Test func takingTheWordBackStopsPhotosOnTheirWay() async throws {
        let session = away()
        #expect(session.giveConsent())
        _ = try send(in: session)
        _ = try send("breakfast", in: session)
        server.meanwhile = { [server] in
            server.meanwhile = {}
            #expect(session.withdrawConsent())
        }
        await session.sync()
        #expect(server.sent.count == 1, "the second meal does not leave at all")
        #expect(server.stopped == server.sent)
        #expect(server.emptied == [1], "the server is told at once")
        #expect(session.save.meals.allSatisfy { $0.pending?.state == .needsConsent })
    }
    /// The person takes the word back and gives it again before the photos have arrived.
    @Test(arguments: [true, false]) func whatIsAllowedAgainLeavesAgain(arrivesAnyway: Bool) async throws {
        let session = away()
        #expect(session.giveConsent())
        let id = try send(in: session)
        server.arrivesAnyway = arrivesAnyway
        server.meanwhile = { [server] in
            server.meanwhile = {}
            #expect(session.withdrawConsent() && session.giveConsent())
        }
        await session.sync()
        #expect(server.emptied == [1])
        #expect(
            session.save.meal(id)?.pending?.state == .waitingToSend(offline: false),
            "a job that got there is deleted, and the network is fine")
        await session.sync()
        #expect(server.sent.count == 2)
        #expect(session.save.meal(id)?.pending?.state == .analyzing(job: "job-2"))
    }
    /// The camp moved to a new phone with the journal and the person's word. The name of the old one did not.
    @Test func everyPhoneOfTheCampIsForgotten() async throws {
        let old = FakeAnalyzer(isAway: true, phone: "old"), new = FakeAnalyzer(isAway: true, phone: "new")
        let first = CampSession(store: store, analyzer: old)
        #expect(first.giveConsent())
        _ = try send(in: first)
        _ = try send("breakfast", in: first)
        await first.sync()
        #expect(first.save.senders == ["old"])

        let second = CampSession(store: store, analyzer: new)
        _ = try send("chicken", in: second)
        await second.sync()
        #expect(second.withdrawConsent())
        #expect(second.save.senders == ["old", "new"], "until the server has been told")
        await second.sync()
        #expect(new.emptiedPhones == ["old", "new"])
        #expect(second.save.senders == nil)
    }
    /// What leaves under no name or a wrong one could not be found again.
    @Test func nothingLeavesWhileThePhoneHidesItsName() async throws {
        let server = FakeAnalyzer(isAway: true, phone: "phone")
        let session = CampSession(store: store, analyzer: server)
        #expect(session.giveConsent())
        let id = try send(in: session)
        server.hidesName = true
        await session.sync()
        #expect(server.sent.isEmpty)
        #expect(session.save.meal(id)?.pending?.state == .waitingToSend(offline: true))
        server.hidesName = false
        await session.sync()
        #expect(server.sent.count == 1)
        #expect(session.save.senders == ["phone"])
    }
    /// The person changed their mind twice while the server was out of reach.
    @Test func theServerForgetsBeforeItGetsAnythingNew() async throws {
        let session = away()
        #expect(session.giveConsent())
        _ = try send(in: session)
        await session.sync()
        server.online = false
        #expect(session.withdrawConsent())
        await session.sync()
        #expect(session.giveConsent())
        await session.sync()
        #expect(server.sent.count == 1, "new requests wait for the old ones to be forgotten")
        server.online = true
        await session.sync()
        #expect(server.emptied == [1])
        #expect(server.sent.count == 2)
        #expect(session.save.withdrawals == nil)
    }

    // MARK: The limit of a day

    @Test func mealsOverTheLimitLeaveByThemselvesLater() async throws {
        let moment = Date.now.addingTimeInterval(3600)
        analyzer.opensAt = moment
        let first = addMeal(), second = addMeal("chicken")
        for _ in 0..<3 { await session.sync() }
        #expect(analyzer.sent.count == 1, "the others wait without asking")
        for id in [first, second] { #expect(session.save.meal(id)?.pending?.state == .postponed(until: moment)) }
        #expect(session.save.meals.allSatisfy { $0.pending?.hasProblem == false }, "nothing has gone wrong")
        #expect(try store.load() == session.save)

        // The moment has passed.
        analyzer.opensAt = nil
        session.change { camp in
            for id in [first, second] { camp.markPostponed(camp.request(of: id), until: .now.addingTimeInterval(-1)) }
        }
        let reopened = CampSession(store: store, analyzer: analyzer)
        await reopened.sync()
        #expect(analyzer.sent.count == 3)
        #expect(Set(analyzer.sent).count == 2, "the same requests as before")
        #expect(reopened.save.meal(first)?.pending?.state == .analyzing(job: "job-2"))
        #expect(reopened.save.meal(second)?.pending?.state == .analyzing(job: "job-3"))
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
    /// The photo of today must not stay on the day of an entry nobody sent.
    @Test func entryOfAnEarlierDayIsSettledBeforeANewOne() throws {
        #expect(session.startDraft(photos("meal")) != nil)
        #expect(session.leftover == nil, "an entry of today goes on")

        var camp = CampSave()
        let yesterday = Date.now.addingTimeInterval(-36 * 3600)
        #expect(camp.startDraft(photos("meal"), at: yesterday) != nil)
        try store.write(camp)
        let sent = CampSession(store: store, analyzer: analyzer)
        let leftover = try #require(sent.leftover)
        #expect(sent.submitDraft(leftover.input))
        #expect(sent.leftover == nil)
        #expect(sent.startDraft(photos("breakfast")) != nil, "the day of today counts")
        #expect(sent.save.days == [leftover.day, sent.today])
        #expect(sent.save.meals.map(\.day) == [leftover.day])

        try store.write(camp)
        let removed = CampSession(store: store, analyzer: analyzer)
        removed.discardDraft()
        #expect(removed.leftover == nil && removed.save.meals.isEmpty)
        #expect(removed.save.coins == camp.coins, "the coins stay")
        #expect(removed.startDraft(photos("breakfast")) != nil)
        #expect(removed.save.draft?.day == removed.today)
    }
    /// The last photo was removed, and the app was left with the camera open until the next day.
    @Test func aPhotoOfTodayDoesNotJoinAnEmptyEntryOfYesterday() throws {
        var camp = CampSave()
        #expect(camp.startDraft(photos("meal"), at: .now.addingTimeInterval(-36 * 3600)) != nil)
        try store.write(camp)
        let session = CampSession(store: store, analyzer: analyzer)
        #expect(session.leftover != nil && !session.dropEmptyLeftover(), "its photos are settled first")
        session.updateDraft(MealInput(notes: "Соус отдельно"))
        #expect(session.leftover == nil, "there is nothing to send")
        #expect(session.dropEmptyLeftover())
        #expect(session.startDraft(photos("breakfast")) != nil, "today has coins of its own")
        #expect(session.save.draft?.day == session.today)
        session.updateDraft(MealInput())
        #expect(!session.dropEmptyLeftover(), "an entry of today goes on")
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

    // MARK: A camp that does not open yet

    /// The system may start the app before the phone is unlocked for the first time after a restart.
    @Test func aCampThatOpensLaterIsTheSameCamp() throws {
        _ = addMeal()
        func lock(_ locked: Bool) throws {
            try FileManager.default.setAttributes(
                [.posixPermissions: locked ? 0 : 0o600], ofItemAtPath: store.url.path)
        }
        try lock(true)
        let early = CampSession(store: store, analyzer: analyzer)
        #expect(early.trouble == .unreadable)
        early.enter()
        #expect(early.trouble == .unreadable, "it is still locked")
        early.leave()
        try lock(false)
        early.enter()
        #expect(early.trouble == nil && early.error == nil)
        #expect(early.save.meals == session.save.meals)
    }

    // MARK: Introduction

    @Test func newCampStartsWithTheIntroductionAndKeepsItsPlace() {
        let first = CampSession(store: store, analyzer: analyzer, introduces: true)
        #expect(first.save.introduction == Introduction())
        first.showExample()
        first.chooseExample(.fiberRichCarbs)

        // Closed in the middle: the example goes on where it was left.
        let reopened = CampSession(store: store, analyzer: analyzer, introduces: true)
        #expect(reopened.save.introduction == Introduction(step: .example, product: .fiberRichCarbs))
        reopened.showWelcome()
        #expect(reopened.save.introduction == Introduction(step: .welcome, product: .fiberRichCarbs))
        reopened.finishIntroduction()
        #expect(reopened.save.introduction == nil)
        #expect(CampSession(store: store, analyzer: analyzer, introduces: true).save.introduction == nil, "once")
    }
    @Test func exampleLeavesNothingInTheCamp() {
        let session = CampSession(store: store, analyzer: analyzer, introduces: true)
        session.showExample()
        for product in Direction.allCases { session.chooseExample(product) }
        session.finishIntroduction()
        var empty = CampSave()
        empty.firstDays = FirstDays()
        #expect(session.save == empty, "no entry, no coins, no day")
        #expect(try! store.load() == empty)
    }
    @Test func campThatExistsIsNotIntroduced() throws {
        #expect(session.save.introduction == nil, "nobody asked for an introduction")
        // A camp saved before the introduction existed.
        try store.write(CampSave())
        #expect(CampSession(store: store, analyzer: analyzer, introduces: true).save.introduction == nil)
        // A camp that cannot be read is not a new one either, and it is left alone.
        let broken = Data("{broken".utf8)
        try broken.write(to: store.url)
        let unreadable = CampSession(store: store, analyzer: analyzer, introduces: true)
        #expect(unreadable.save.introduction == nil)
        unreadable.restartIntroduction()
        #expect(unreadable.save.introduction == nil)
        #expect(try Data(contentsOf: store.url) == broken)
    }
    @Test func introductionCanBeShownAgain() {
        _ = addMeal()
        session.restartIntroduction()
        #expect(session.save.introduction == Introduction())
        session.finishIntroduction()
        #expect(session.save.meals.count == 1, "the camp is as it was")
    }

    // MARK: First days and the reminder

    @Test func theCampInvitesToTheFirstMealOnce() {
        #expect(session.note == nil, "a camp from before the notes knows its person")
        let session = CampSession(store: store, analyzer: analyzer, introduces: true)
        session.finishIntroduction()
        #expect(session.note == .invitation)
        session.closeNote(.invitation)
        #expect(session.note == nil)
        #expect(CampSession(store: store, analyzer: analyzer, introduces: true).note == nil)
    }
    @Test func theFirstMealAnswersTheInvitation() {
        let session = CampSession(store: store, analyzer: analyzer, introduces: true)
        session.finishIntroduction()
        #expect(session.startDraft(photos("meal")) != nil)
        #expect(session.note == nil)
        #expect(session.submitDraft(photos("meal")))
        #expect(session.note == nil)
    }
    @Test func theFirstNewDayIsExplainedOnce() {
        let session = CampSession(store: store, analyzer: analyzer, introduces: true)
        session.finishIntroduction()
        let day: TimeInterval = 24 * 3600
        session.refresh(at: .now + day)
        #expect(session.note == .invitation, "nothing was put up yesterday, so nothing starts over")
        session.refresh()
        #expect(session.startDraft(photos("meal")) != nil && session.submitDraft(photos("meal")))
        #expect(session.note == nil)
        session.refresh(at: .now + day)
        #expect(session.note == .newDay)
        session.closeNote(.newDay)
        #expect(session.note == nil)
        session.refresh(at: .now + 2 * day)
        #expect(session.note == nil)
    }
    @Test func theReminderIsOfferedAfterTheFirstResultAndKeepsItsTime() async {
        #expect(!session.offersReminder)
        _ = addMeal()
        analyzer.reply = answer
        await session.sync()
        #expect(!session.offersReminder)
        await session.sync()
        #expect(session.offersReminder)

        #expect(session.setReminder(.later))
        #expect(session.save.reminder == Reminder(choice: .later, minute: GameConfig.reminderTime))
        #expect(session.reminderPlan.days.isEmpty)
        #expect(session.setReminder(.on, at: 19 * 60 + 30))
        #expect(!session.reminderPlan.days.contains(session.today), "today has a photo already")
        #expect(session.reminderPlan.days.count == GameConfig.reminderDays - 1)
        #expect(session.setReminder(.off))
        #expect(session.save.reminder?.minute == 19 * 60 + 30)
        #expect(CampSession(store: store, analyzer: analyzer).save.reminder == session.save.reminder)
    }

    // MARK: Hero

    @Test func heroIsGladAboutAPhotoForAMinute() {
        session.refresh(at: moment(5, 12))
        session.enter(at: moment(5, 12))
        #expect(session.hero == .idle, "the first visit is not a return")
        session.reactToPhoto(at: moment(5, 12, 1))
        #expect(session.hero == .happy)
        session.refresh(at: moment(5, 12, 1).addingTimeInterval(59))
        #expect(session.hero == .happy)
        session.refresh(at: moment(5, 12, 2))
        #expect(session.hero == .idle)
    }
    @Test func heroGreetsAfterALongBreakUntilAPhoto() {
        session.enter(at: moment(5, 9))
        session.leave(at: moment(5, 9, 30))
        #expect(session.save.lastSeenAt == moment(5, 9, 30))

        // The break is counted from leaving, and it survives a relaunch.
        let reopened = CampSession(store: store, analyzer: analyzer)
        reopened.refresh(at: moment(5, 15, 30))
        reopened.enter(at: moment(5, 15, 30))
        #expect(reopened.hero == .returning)
        #expect(reopened.save.lastSeenAt == moment(5, 15, 30))
        // The app switcher covers the app and uncovers it: the same visit.
        reopened.enter(at: moment(5, 15, 40))
        reopened.refresh(at: moment(5, 16))
        #expect(reopened.hero == .returning)
        reopened.reactToPhoto(at: moment(5, 16))
        #expect(reopened.hero == .happy)
        reopened.refresh(at: moment(5, 16, 1))
        #expect(reopened.hero == .idle, "the greeting does not come back after the joy")
    }
    @Test func shortBreakIsNotAReturn() {
        session.enter(at: moment(5, 9))
        session.leave(at: moment(5, 9, 30))
        session.refresh(at: moment(5, 15, 29))
        session.enter(at: moment(5, 15, 29))
        #expect(session.hero == .idle)
        // A greeting ends with the visit.
        session.leave(at: moment(5, 15, 31))
        session.change { $0.lastSeenAt = moment(5, 9) }
        session.enter(at: moment(5, 15, 32))
        #expect(session.hero == .returning)
        session.leave(at: moment(5, 15, 33))
        session.enter(at: moment(5, 15, 34))
        #expect(session.hero == .idle)
    }
    @Test func heroSleepsAtNightWhateverHappens() {
        session.change { $0.lastSeenAt = moment(4, 9) }
        session.refresh(at: moment(5, 23))
        session.enter(at: moment(5, 23))
        #expect(session.hero == .sleeping)
        session.reactToPhoto(at: moment(5, 23))
        #expect(session.hero == .sleeping, "a night photo does not wake the hero")
        // The light chosen by hand is the hero's time of day too.
        session.change { $0.lighting = "day" }
        #expect(session.hero == .happy)
        session.change { $0.lighting = "night" }
        session.refresh(at: moment(6, 12))
        #expect(session.hero == .sleeping)
    }
    @Test func visitsOfAnUnreadableCampAreNotWritten() throws {
        let broken = Data("{broken".utf8)
        try broken.write(to: store.url)
        let session = CampSession(store: store, analyzer: analyzer)
        session.error = nil
        session.enter(at: moment(5, 9))
        session.leave(at: moment(5, 10))
        #expect(session.error == nil, "nothing the person has to know about")
        #expect(try Data(contentsOf: store.url) == broken)
    }

    // MARK: File

    @Test func unreadableCampIsNeverOverwritten() throws {
        let broken = Data("{broken".utf8)
        try broken.write(to: store.url)
        let session = CampSession(store: store, analyzer: analyzer)
        #expect(session.trouble == .unreadable)
        #expect(session.startDraft(photos("meal")) == nil)
        #expect(session.save == CampSave())
        #expect(try Data(contentsOf: store.url) == broken)
    }
    @Test func campThatCouldNotBeReadOpensWhenItCan() throws {
        let id = addMeal()
        let good = try Data(contentsOf: store.url)
        try Data("{".utf8).write(to: store.url)
        let session = CampSession(store: store, analyzer: analyzer, introduces: true)
        #expect(session.error == nil, "the page tells everything")
        session.reopen()
        #expect(session.trouble == .unreadable)
        #expect(session.error != nil, "the person asked, so there is an answer")

        try good.write(to: store.url)
        session.reopen()
        #expect(session.trouble == nil)
        #expect(session.save.meal(id) != nil)
        #expect(session.save.introduction == nil)
        session.change { $0.coins += 1 }
        #expect(try store.load().coins == session.save.coins, "it is written again")
    }
    @Test func startingOverSetsTheOldCampAside() async throws {
        let photo = try await shoot()
        #expect(session.startDraft(MealInput(photos: [photo])) != nil)
        try Data("{".utf8).write(to: store.url)
        let session = CampSession(store: store, analyzer: analyzer, introduces: true)
        session.startOver(at: moment(5))
        #expect(session.trouble == nil)
        #expect(session.save.introduction == Introduction(), "a new camp from the first screen")
        #expect(session.save.draft == nil && session.save.coins == 0)
        session.finishIntroduction()
        #expect(CampSession(store: store, analyzer: analyzer, introduces: true).save == session.save)
        let folder = store.url.deletingLastPathComponent()
        let name = store.url.deletingPathExtension().lastPathComponent + "-aside-"
        let kept = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasPrefix(name) }
        #expect(kept.count == 2, "the file and its photos: \(kept)")
    }
    @Test func campOfANewerVersionWaitsForTheUpdate() throws {
        let newer = Data("{\"version\": \(CampSave.currentVersion + 1)}".utf8)
        try newer.write(to: store.url)
        let session = CampSession(store: store, analyzer: analyzer)
        #expect(session.trouble == .newer)
        session.startOver()
        #expect(session.trouble == .newer, "it is not broken, so it is not set aside")
        #expect(try Data(contentsOf: store.url) == newer)
    }

    // MARK: Own photos

    private func stored(_ photo: MealPhoto) -> Bool {
        FileManager.default.fileExists(atPath: session.photos.url(of: photo.id).path)
    }
    private func shoot() async throws -> MealPhoto {
        try #require(await session.addPhoto(cameraFile(width: 600, height: 400)))
    }

    @Test func ownPhotoIsAFileBeforeTheCampNamesIt() async throws {
        let photo = try await shoot()
        #expect(photo.demoKey == nil)
        #expect(stored(photo))
        #expect(await session.addPhoto(Data("not a photo".utf8)) == nil)
    }
    @Test func photosLeaveWithTheirMeal() async throws {
        let kept = try await shoot(), deleted = try await shoot(), cancelled = try await shoot()
        for photo in [kept, deleted, cancelled] {
            let input = MealInput(photos: [photo])
            #expect(session.startDraft(input) != nil)
            #expect(session.submitDraft(input))
        }
        session.closeCamera()
        let meals = session.save.meals.map(\.id)
        #expect(session.delete(meals[1]))
        session.cancelPending(meals[2])
        #expect(stored(kept))
        #expect(!stored(deleted))
        #expect(!stored(cancelled))
    }
    @Test func photosThatDidNotEnterTheMealAreRemovedWithTheCamera() async throws {
        let other = addMeal()
        let sent = try await shoot(), removed = try await shoot()
        #expect(session.startDraft(MealInput(photos: [sent, removed])) != nil)
        // An answer for another meal arrives while the camera is open: nothing of this entry may go.
        analyzer.reply = answer
        await session.sync()
        await session.sync()
        #expect(session.save.meal(other)?.isReady == true)
        session.updateDraft(MealInput(photos: [sent]))
        #expect(stored(removed), "the person can still take the photo back")
        #expect(session.submitDraft(MealInput(photos: [sent])))
        session.closeCamera()
        #expect(stored(sent))
        #expect(!stored(removed))
    }
    @Test func leavingTheCameraRemovesItsPhotos() async throws {
        let photo = try await shoot()
        #expect(session.startDraft(MealInput(photos: [photo])) != nil)
        session.discardDraft()
        session.closeCamera()
        #expect(!stored(photo))
    }
    @Test func photosOfADraftSurviveClosingTheApp() async throws {
        let photo = try await shoot(), lost = try await shoot()
        #expect(session.startDraft(MealInput(photos: [photo])) != nil)
        let reopened = CampSession(store: store, analyzer: analyzer)
        #expect(reopened.save.draft?.input.photos == [photo])
        #expect(stored(photo))
        #expect(!stored(lost), "a photo that was stored when the app closed belongs to nothing")
    }
    @Test func photosOfAnUnreadableCampAreLeftAlone() async throws {
        let photo = try await shoot()
        #expect(session.startDraft(MealInput(photos: [photo])) != nil)
        try Data("{".utf8).write(to: store.url)
        let broken = CampSession(store: store, analyzer: analyzer)
        #expect(broken.trouble == .unreadable)
        broken.closeCamera()
        #expect(!broken.delete(UUID()))
        #expect(stored(photo))
    }
}

struct DemoAnalyzerTests {
    private func answer(_ input: MealInput, _ reply: DemoReply = .success, attempt: Int = 1) async throws -> AnalysisReply {
        let request = Submission(id: UUID(), input: input, createdAt: .now, attempt: attempt)
        let analyzer = DemoAnalyzer(delay: 0, firstReply: reply)
        let meal = Meal(id: UUID(), firstPhotoAt: .now, day: "", timeZone: "", pending: request)
        return try await analyzer.reply(to: request, job: analyzer.send(request, for: meal))
    }
    @Test(.russian) func demoSeesNothingOnOwnPhotos() {
        let input = ownPhotos()
        #expect(DemoAnalyzer.evidence(for: input).outcome == .insufficient)
        #expect(input.title == "Блюдо")
        #expect(photos("chicken").title == "Курица с картофелем")
        #expect(MealInput(photos: (0..<4).map { _ in MealPhoto(id: UUID()) }).room == GameConfig.mealPhotos - 4)
        #expect(ownPhotos(GameConfig.mealPhotos + 1).room == 0)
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
    @Test(.russian) func onlyAnUnchangedDishKeepsItsProducts() {
        var input = photos("meal")
        #expect(DemoAnalyzer.evidence(for: input).components.count == 5)
        input.notes = " Соус отдельно "
        #expect(DemoAnalyzer.evidence(for: input).components.count == 5)
        input.notes = "С оливковым маслом"
        #expect(DemoAnalyzer.evidence(for: input).assessment.directions[.unsaturatedFats] == .present)
        input.notes = "With olive oil"
        #expect(
            DemoAnalyzer.evidence(for: input).components.last?.label == "оливковое масло", "either language is known")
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
