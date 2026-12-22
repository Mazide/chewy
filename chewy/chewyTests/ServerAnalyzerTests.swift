import Foundation
import Testing

@testable import chewy

/// The answers of a server, in order, and the calls that asked for them.
private final class Wire: @unchecked Sendable {
    typealias Answer = Result<(Int, String), URLError>
    private let lock = NSLock()
    private var answers: [Answer]
    private var asked: [URLRequest] = []
    private let headers: [String: String]
    init(_ answers: Answer..., headers: [String: String] = [:]) {
        self.answers = answers
        self.headers = headers
    }

    var calls: [URLRequest] { lock.withLock { asked } }
    var transport: ServerAnalyzer.Transport {
        { [self] request in
            let answer: Answer = lock.withLock {
                asked.append(request)
                return answers.isEmpty ? .failure(URLError(.unknown)) : answers.removeFirst()
            }
            let (status, body) = try answer.get()
            let response = HTTPURLResponse(
                url: request.url!, statusCode: status, httpVersion: nil, headerFields: headers)!
            return (Data(body.utf8), response)
        }
    }
}
/// A clock the test moves by hand.
private final class Hands: @unchecked Sendable {
    private let lock = NSLock()
    private var date = Date(timeIntervalSinceReferenceDate: 0)
    var now: Date { lock.withLock { date } }
    func pass(_ seconds: TimeInterval) { lock.withLock { date += seconds } }
}

private func refusal(_ code: String) -> String { #"{"error":{"code":"\#(code)","message":"\#(code)"}}"# }
private func job(_ status: String, result: String = "null", error: String = "null") -> String {
    """
    {"id":"job-1","mealId":"m","revision":1,"status":"\(status)","provider":"mock","model":"mock-no-recognition-v1",\
    "attempts":1,"result":\(result),"error":\(error),"userInput":{"dishName":"","notes":"","portion":""},"photos":[]}
    """
}
/// What the mock of `server/` answers, letter for letter.
private let mockResult = """
    {"schemaVersion":1,"outcome":"insufficient_evidence","dishName":"","components":[],\
    "unknowns":["Локальный mock не распознаёт содержимое фотографий."],\
    "assessment":{"directions":{"protein":"unknown","fiberRichCarbs":"unknown","unsaturatedFats":"unknown","vegetablesFruit":"unknown"}},\
    "provenance":{"provider":"mock","model":"mock-no-recognition-v1","promptVersion":"food-evidence-v1","rulesVersion":"evidence-presence-v1"}}
    """
private let foodResult = """
    {"schemaVersion":1,"outcome":"food","dishName":"Курица с картофелем","components":[\
    {"label":"курица","directions":["protein"],"photoIds":["P1"],"source":"image","certainty":"clear"},\
    {"label":"сметана","directions":["unsaturatedFats"],"photoIds":[],"source":"user","certainty":"uncertain"}],\
    "unknowns":["соус"],\
    "assessment":{"directions":{"protein":"present","fiberRichCarbs":"not_observed","unsaturatedFats":"unknown","vegetablesFruit":"not_observed"}},\
    "provenance":{"provider":"gemini","model":"gemini-3.8-flash","promptVersion":"food-evidence-v1","rulesVersion":"evidence-presence-v1"}}
    """

struct ServerAnalyzerTests {
    private let photos = PhotoStore(folder: URL.temporaryDirectory.appending(path: "wire-\(UUID().uuidString)"))

    private func analyzer(_ wire: Wire, clock: Hands = Hands()) -> ServerAnalyzer {
        let photos = photos
        return ServerAnalyzer(
            base: URL(string: "http://127.0.0.1:8787")!, file: { try? Data(contentsOf: photos.url(of: $0.id)) },
            transport: wire.transport, pause: .init(clock: { clock.now }))
    }
    /// A sent meal and its request. Late in the evening: by then the day in Greenwich may be another one.
    private func meal(_ input: MealInput, at date: Date = moment(5, 23, 59)) -> (Meal, Submission) {
        var camp = CampSave()
        let id = camp.add(input, at: date)
        let meal = camp.meal(id)!
        return (meal, meal.pending!)
    }
    /// The fields of a request as the server reads them.
    private func body(of call: URLRequest?) throws -> [String: Any] {
        let text = try #require(call?.httpBody)
        return try #require(JSONSerialization.jsonObject(with: text) as? [String: Any])
    }
    private func stored(_ count: Int) -> MealInput {
        let input = ownPhotos(count)
        for photo in input.photos { #expect(photos.add(cameraFile(width: 64, height: 48), as: photo.id)) }
        return input
    }

    // MARK: Sending

    @Test(.russian) func sendsPhotosDetailsAndTheDayOfTheFirstPhoto() async throws {
        var input = stored(2)
        input.name = "Суп"
        input.notes = "Со сметаной"
        input.portion = .large
        let (meal, request) = meal(input)
        let wire = Wire(.success((202, job("queued"))))
        #expect(try await analyzer(wire).send(request, for: meal) == "job-1")

        let call = try #require(wire.calls.first)
        #expect(wire.calls.count == 1)
        #expect(call.httpMethod == "POST")
        #expect(call.url?.absoluteString == "http://127.0.0.1:8787/v1/meals/\(meal.id.uuidString)/analyses")
        #expect(call.value(forHTTPHeaderField: "Idempotency-Key") == request.id.uuidString)
        #expect(call.value(forHTTPHeaderField: "Content-Type") == "application/json")
        let body = try body(of: call)
        #expect(Set(body.keys) == ["firstPhotoAddedAt", "localDate", "timeZone", "photos", "userInput", "language"])
        #expect(body["language"] as? String == "ru")
        #expect(body["localDate"] as? String == "2026-12-05")
        #expect(body["localDate"] as? String == meal.day)
        #expect(body["timeZone"] as? String == TimeZone.current.identifier)
        let moment = try #require(ISO8601DateFormatter().date(from: body["firstPhotoAddedAt"] as? String ?? ""))
        #expect(moment == meal.firstPhotoAt)
        #expect(
            body["userInput"] as? [String: String] == ["dishName": "Суп", "notes": "Со сметаной", "portion": "большая"])
        let sent = try #require(body["photos"] as? [[String: String]])
        #expect(sent.map { $0["id"] } == input.photos.map(\.id.uuidString))
        for (photo, file) in zip(input.photos, sent) {
            #expect(file["mimeType"] == "image/jpeg")
            #expect(Data(base64Encoded: file["dataBase64"] ?? "") == (try Data(contentsOf: photos.url(of: photo.id))))
        }
    }
    @Test func theDayStaysTheDayOfThePhotoBetweenSeconds() async throws {
        // The last half second of a day is still that day, in the text of the request too.
        let late = moment(5, 23, 59).addingTimeInterval(59.6)
        let (meal, request) = meal(stored(1), at: late)
        let wire = Wire(.success((202, job("queued"))))
        _ = try await analyzer(wire).send(request, for: meal)
        let body = try body(of: wire.calls.first)
        #expect(body["localDate"] as? String == "2026-12-05")
        let moment = try #require(ISO8601DateFormatter().date(from: body["firstPhotoAddedAt"] as? String ?? ""))
        #expect(CampCalendar.key(moment) == "2026-12-05")
    }
    @Test(.english) func theAnswerIsAskedForInTheLanguageOfTheEntry() async throws {
        var input = stored(1)
        input.portion = .large
        let (meal, request) = meal(input)
        #expect(request.language == "en")
        let wire = Wire(.success((202, job("queued"))), .success((202, job("queued"))))
        _ = try await analyzer(wire).send(request, for: meal)
        // The phone speaks another language by now, and the same request is repeated to the letter.
        try await Language.$locale.withValue(Locale(identifier: "ru_RU")) {
            _ = try await analyzer(wire).send(request, for: meal)
        }
        let bodies = try wire.calls.map { try body(of: $0) as NSDictionary }
        #expect(bodies.count == 2 && bodies[0] == bodies[1])
        #expect(bodies[0]["language"] as? String == "en")
        #expect((bodies[0]["userInput"] as? [String: String])?["portion"] == "large")
    }
    @Test func requestsOfOlderCampsAreRepeatedAsTheyWere() async throws {
        let (meal, request) = meal(stored(1))
        var fields = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any])
        fields["language"] = nil
        let older = try JSONDecoder().decode(Submission.self, from: JSONSerialization.data(withJSONObject: fields))
        #expect(older.language == nil)
        let wire = Wire(.success((202, job("queued"))))
        _ = try await analyzer(wire).send(older, for: meal)
        let body = try body(of: wire.calls.first)
        #expect(body["language"] == nil)
        #expect((body["userInput"] as? [String: String])?["portion"] == "обычная")
    }
    @Test(.russian) func longTextsAndLargeEntriesFitTheRequest() async throws {
        var input = stored(GameConfig.mealPhotos + 2)
        input.name = String(repeating: "ё", count: 500)
        input.notes = String(repeating: "я", count: 5000)
        let (meal, request) = meal(input)
        let wire = Wire(.success((202, job("queued"))))
        _ = try await analyzer(wire).send(request, for: meal)
        let body = try body(of: wire.calls.first)
        let sent = try #require(body["photos"] as? [[String: String]])
        #expect(sent.map { $0["id"] } == input.photos.prefix(GameConfig.mealPhotos).map(\.id.uuidString))
        let texts = try #require(body["userInput"] as? [String: String])
        #expect(texts["dishName"]?.unicodeScalars.count == 160)
        #expect(texts["notes"]?.unicodeScalars.count == 2000)
        #expect(texts["portion"] == "обычная")
    }
    @Test func mealWithoutItsPhotoFileIsNotSent() async {
        let (meal, request) = meal(ownPhotos())
        let wire = Wire()
        await #expect(throws: AnalysisRejected(code: "photo_missing")) {
            try await analyzer(wire).send(request, for: meal)
        }
        #expect(wire.calls.isEmpty)
    }
    @Test func onlyTheServersOwnRefusalIsFinal() async {
        let (meal, request) = meal(stored(1))
        await #expect(throws: AnalysisRejected(code: "photo_too_large")) {
            try await analyzer(Wire(.success((413, refusal("photo_too_large"))))).send(request, for: meal)
        }
        let later: [Wire.Answer] = [
            .success((500, refusal("internal_error"))), .success((429, refusal("slow_down"))),
            .success((404, "<html>Sign in to the hotel network</html>")), .success((200, "<html>Welcome</html>")),
            .failure(URLError(.notConnectedToInternet)),
        ]
        for answer in later {
            await #expect(throws: URLError.self) { try await analyzer(Wire(answer)).send(request, for: meal) }
        }
    }

    /// The server takes no more today and says how long the day still lasts.
    @Test func theLimitOfADayPostponesTheRequest() async throws {
        let (meal, request) = meal(stored(1))
        func wait(_ headers: [String: String]) async -> TimeInterval? {
            let wire = Wire(.success((429, refusal("daily_limit_reached"))), headers: headers)
            do { _ = try await analyzer(wire).send(request, for: meal) } catch let later as AnalysisPostponed {
                return later.until.timeIntervalSinceNow.rounded()
            } catch { Issue.record(error) }
            return nil
        }
        #expect(await wait(["Retry-After": "7200"]) == 7200)
        #expect(await wait([:]) == 3600, "a proxy may drop the header")
        #expect(await wait(["Retry-After": "0"]) == 60)
        #expect(await wait(["Retry-After": "99999999"]) == 36 * 3600)
        #expect(await wait(["Retry-After": "Wed, 21 Oct 2026 07:28:00 GMT"]) == 3600)
    }

    // MARK: Consent and the name of the phone

    @Test func onlyACallWithPhotosNamesThePartner() async throws {
        let (meal, request) = meal(stored(1))
        let wire = Wire(
            .success((202, job("queued"))), .success((200, job("running"))), .success((200, job("cancelled"))),
            .success((200, #"{"deleted":true,"mealId":"m"}"#)), .success((200, #"{"deleted":true}"#)))
        var analyzer = analyzer(wire)
        analyzer.installation = { "3F2504E0-4F89-41D3-9A0C-0305E82C3301" }
        analyzer.partner = .gemini
        _ = try await analyzer.send(request, for: meal)
        _ = try await analyzer.reply(to: request, job: "job-1")
        try await analyzer.cancel(job: "job-1")
        try await analyzer.forget(meal: meal.id)
        try await analyzer.forgetEverything(from: [])
        #expect(wire.calls.map { $0.value(forHTTPHeaderField: "X-Chewy-Consent") } == ["gemini", nil, nil, nil, nil])
        for call in wire.calls {
            #expect(call.value(forHTTPHeaderField: "X-Chewy-Installation") == (try analyzer.sender()))
        }
        #expect(wire.calls.last?.httpMethod == "DELETE")
        #expect(wire.calls.last?.url?.path == "/v1/installation")

        // A server with a model of its own needs no such word.
        let own = Wire(.success((202, job("queued"))))
        _ = try await self.analyzer(own).send(request, for: meal)
        #expect(own.calls.first?.value(forHTTPHeaderField: "X-Chewy-Consent") == nil)
        #expect(own.calls.first?.value(forHTTPHeaderField: "X-Chewy-Installation") == nil)
    }
    @Test func everythingIsForgottenOnlyWhenTheServerSaysSo() async {
        await #expect(throws: AnalysisRejected(code: "consent_required")) {
            let (meal, request) = meal(stored(1))
            _ = try await analyzer(Wire(.success((403, refusal("consent_required"))))).send(request, for: meal)
        }
        await #expect(throws: AnalysisRejected(code: "invalid_installation")) {
            try await analyzer(Wire(.success((400, refusal("invalid_installation"))))).forgetEverything(from: ["one"])
        }
        await #expect(throws: URLError.self) {
            try await analyzer(Wire(.failure(URLError(.timedOut)))).forgetEverything(from: ["one"])
        }
    }
    @Test func everyPhoneIsForgottenUnderItsOwnName() async throws {
        let done = Wire.Answer.success((200, #"{"deleted":true}"#))
        let wire = Wire(done, done)
        var analyzer = analyzer(wire)
        analyzer.installation = { "this" }
        try await analyzer.forgetEverything(from: ["old", "this"])
        #expect(wire.calls.map { $0.value(forHTTPHeaderField: "X-Chewy-Installation") } == ["old", "this"])

        // One that was not reached leaves the whole note for the next time.
        var half = self.analyzer(Wire(done, .failure(URLError(.timedOut))))
        half.installation = { "this" }
        await #expect(throws: URLError.self) { try await half.forgetEverything(from: ["old"]) }
    }
    @Test func aPhoneThatHidesItsNameSendsNothing() async {
        let (meal, request) = meal(stored(1))
        let wire = Wire(.success((202, job("queued"))))
        var analyzer = analyzer(wire)
        analyzer.installation = { throw KeychainWord.Closed() }
        await #expect(throws: KeychainWord.Closed.self) { try await analyzer.send(request, for: meal) }
        await #expect(throws: KeychainWord.Closed.self) { try await analyzer.forgetEverything(from: ["old"]) }
        #expect(wire.calls.isEmpty)
    }
    /// The person takes the word back while the photos are still being packed.
    @Test func whatIsTakenBackWhilePackingDoesNotLeave() async {
        let (meal, request) = meal(stored(1))
        let wire = Wire(.success((202, job("queued"))))
        let packing = DispatchSemaphore(value: 0), goOn = DispatchSemaphore(value: 0)
        let photos = photos
        let analyzer = ServerAnalyzer(
            base: URL(string: "http://127.0.0.1:8787")!,
            file: { photo in
                packing.signal()
                goOn.wait()
                return try? Data(contentsOf: photos.url(of: photo.id))
            }, transport: wire.transport)
        let upload = Task { try await analyzer.send(request, for: meal) }
        await withCheckedContinuation { done in
            DispatchQueue.global().async {
                packing.wait()
                done.resume()
            }
        }
        upload.cancel()
        goOn.signal()
        await #expect(throws: CancellationError.self) { try await upload.value }
        #expect(wire.calls.isEmpty)
    }
    @Test func thePhoneKeepsOneName() throws {
        let name = try #require(try Installation.name())
        #expect(UUID(uuidString: name) != nil)
        #expect(try Installation.name() == name)
        #expect(Installation.word.kept == name)
        let word = KeychainWord(service: "chewy.test", account: UUID().uuidString)
        #expect(word.kept == nil)
        #expect(word.keep("one") && word.keep("two"))
        #expect(word.kept == "two")
        #expect(word.keep(nil))
        #expect(word.kept == nil)
    }

    // MARK: Answers

    @Test func answersFollowTheJob() async throws {
        let request = Submission(id: UUID(), input: ownPhotos(), createdAt: .now)
        func reply(_ status: Int, _ body: String, job: String = "job-1") async throws -> AnalysisReply {
            try await analyzer(Wire(.success((status, body)))).reply(to: request, job: job)
        }
        #expect(try await reply(200, job("queued")) == .working)
        #expect(try await reply(200, job("running")) == .working)
        #expect(try await reply(200, job("failed", error: #""provider_timeout""#)) == .failed(.timeout))
        #expect(try await reply(200, job("failed", error: #""attempts_exhausted""#)) == .failed(.error))
        #expect(try await reply(200, job("cancelled")) == .failed(.error))
        #expect(try await reply(200, job("succeeded")) == .failed(.error), "an answer without a result")
        #expect(try await reply(200, job("succeeded", result: #"{"schemaVersion":2}"#)) == .failed(.error))
        #expect(try await reply(404, refusal("job_not_found")) == .failed(.error))
        #expect(try await reply(410, refusal("meal_deleted")) == .failed(.error))
        await #expect(throws: URLError.self) { try await reply(503, "") }
        await #expect(throws: URLError.self) { try await reply(200, "not an answer") }

        guard case .finished(let nothing) = try await reply(200, job("succeeded", result: mockResult)) else {
            Issue.record("the mock answer is an answer")
            return
        }
        #expect(nothing.outcome == .insufficient)
        #expect(nothing.unknowns == ["Локальный mock не распознаёт содержимое фотографий."])
        #expect(nothing.provenance.provider == "mock")
        #expect(MealRules.summary(of: nothing).headline == .needsDetails)

        guard case .finished(let food) = try await reply(200, job("succeeded", result: foodResult)) else {
            Issue.record("a food answer is an answer")
            return
        }
        #expect(food.dishName == "Курица с картофелем")
        #expect(food.components.map(\.label) == ["курица", "сметана"])
        #expect(food.components[0].photoIds == ["P1"])
        #expect(food.components[1].source == .user)
        #expect(food.assessment.directions[.protein] == .present)
        #expect(food.assessment.directions[.fiberRichCarbs] == .notObserved)
        let shares = MealRules.contribution(of: food, portion: .regular).shares
        #expect(shares[.protein]?.sources == ["курица"])
        #expect(shares[.unsaturatedFats] == nil, "an uncertain product adds nothing")
    }
    @Test func jobOfAnotherAnalysisNeverAsksTheServer() async throws {
        let request = Submission(id: UUID(), input: ownPhotos(), createdAt: .now)
        let wire = Wire()
        // The demo names its jobs like this. A meal sent to it cannot be answered by the server.
        #expect(try await analyzer(wire).reply(to: request, job: "success/787654321.5") == .failed(.error))
        try await analyzer(wire).cancel(job: "../meals/x")
        #expect(wire.calls.isEmpty)
    }

    // MARK: Taking back

    @Test func takingBackIsDoneWhenNothingIsLeft() async throws {
        let meal = UUID()
        let stop = Wire(.success((200, job("cancelled"))))
        try await analyzer(stop).cancel(job: "job-1")
        #expect(stop.calls.first?.httpMethod == "POST")
        #expect(stop.calls.first?.url?.path == "/v1/jobs/job-1/cancel")
        for code in ["job_already_completed", "job_not_found", "meal_deleted"] {
            try await analyzer(Wire(.success((409, refusal(code))))).cancel(job: "job-1")
        }
        let remove = Wire(.success((200, #"{"deleted":true,"mealId":"m"}"#)))
        try await analyzer(remove).forget(meal: meal)
        #expect(remove.calls.first?.httpMethod == "DELETE")
        #expect(remove.calls.first?.url?.path == "/v1/meals/\(meal.uuidString)")
        for code in ["meal_not_found", "meal_deleted"] {
            try await analyzer(Wire(.success((404, refusal(code))))).forget(meal: meal)
        }
    }
    @Test func takingBackWaitsUntilTheServerReallyDidIt() async {
        let meal = UUID()
        await #expect(throws: AnalysisRejected(code: "invalid_host")) {
            try await analyzer(Wire(.success((403, refusal("invalid_host"))))).forget(meal: meal)
        }
        await #expect(throws: AnalysisRejected(code: "route_not_found")) {
            try await analyzer(Wire(.success((404, refusal("route_not_found"))))).cancel(job: "job-1")
        }
        await #expect(throws: URLError.self) {
            try await analyzer(Wire(.failure(URLError(.timedOut)))).forget(meal: meal)
        }
        await #expect(throws: URLError.self) {
            try await analyzer(Wire(.success((500, "")))).cancel(job: "job-1")
        }
    }

    // MARK: Pause

    @Test func serverOutOfReachIsLeftInPeaceForAWhile() async throws {
        let request = Submission(id: UUID(), input: ownPhotos(), createdAt: .now)
        let clock = Hands()
        let down = Wire.Answer.failure(URLError(.cannotConnectToHost))
        let wire = Wire(down, down, .success((200, job("running"))), down)
        let analyzer = analyzer(wire, clock: clock)
        func ask() async throws -> AnalysisReply { try await analyzer.reply(to: request, job: "job-1") }

        await #expect(throws: URLError.self) { try await ask() }
        await #expect(throws: URLError.self) { try await ask() }
        #expect(wire.calls.count == 1, "the second call did not leave the phone")
        clock.pass(2)
        await #expect(throws: URLError.self) { try await ask() }
        #expect(wire.calls.count == 2)
        clock.pass(3.9)
        await #expect(throws: URLError.self) { try await ask() }
        #expect(wire.calls.count == 2, "every miss doubles the wait")
        clock.pass(0.1)
        #expect(try await ask() == .working)
        // An answer ends the wait: the next miss starts from the shortest one again.
        await #expect(throws: URLError.self) { try await ask() }
        #expect(wire.calls.count == 4)
        clock.pass(2)
        await #expect(throws: URLError.self) { try await ask() }
        #expect(wire.calls.count == 5)
    }
    @Test func theWaitHasALimitAndARefusalIsAnAnswer() async throws {
        let request = Submission(id: UUID(), input: ownPhotos(), createdAt: .now)
        let clock = Hands()
        let wire = Wire()
        let analyzer = analyzer(wire, clock: clock)
        for _ in 0..<12 {
            await #expect(throws: URLError.self) { try await analyzer.reply(to: request, job: "job-1") }
            clock.pass(ServerAnalyzer.Pause.longest)
        }
        #expect(wire.calls.count == 12, "after the longest wait every call leaves again")

        // The server answered, even though with a refusal: it is within reach.
        let (meal, sending) = meal(stored(1))
        let refusing = Wire(.success((400, refusal("invalid_date"))), .success((202, job("queued"))))
        let other = self.analyzer(refusing, clock: clock)
        await #expect(throws: AnalysisRejected(code: "invalid_date")) { try await other.send(sending, for: meal) }
        #expect(try await other.send(sending, for: meal) == "job-1")
    }

    // MARK: Token and greeting

    @Test func everyCallCarriesTheTokenOfItsLink() async throws {
        let (meal, request) = meal(stored(1))
        let wire = Wire(
            .success((202, job("queued"))), .success((200, job("running"))), .success((200, job("cancelled"))),
            .success((200, #"{"deleted":true,"mealId":"m"}"#)))
        var analyzer = analyzer(wire)
        analyzer.token = "word-of-the-server-0123"
        _ = try await analyzer.send(request, for: meal)
        _ = try await analyzer.reply(to: request, job: "job-1")
        try await analyzer.cancel(job: "job-1")
        try await analyzer.forget(meal: meal.id)
        #expect(wire.calls.count == 4)
        for call in wire.calls {
            #expect(call.value(forHTTPHeaderField: "Authorization") == "Bearer word-of-the-server-0123")
        }

        // A server on the same computer asks for no token, and none is sent.
        let open = Wire(.success((200, job("running"))))
        _ = try await self.analyzer(open).reply(to: request, job: "job-1")
        #expect(open.calls.first?.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test func aGreetingTellsWhoAnswersWithoutSendingAMeal() async throws {
        let health = #"{"status":"ok","service":"chewy-local","provider":"ollama"}"#
        let wire = Wire(.success((200, health)))
        var analyzer = analyzer(wire)
        analyzer.token = "word-of-the-server-0123"
        #expect(await analyzer.greet() == .answers(provider: "ollama"))
        let call = try #require(wire.calls.first)
        #expect(call.httpMethod == "GET")
        #expect(call.url?.absoluteString == "http://127.0.0.1:8787/health")
        #expect(call.httpBody == nil)
        #expect(call.value(forHTTPHeaderField: "Authorization") == "Bearer word-of-the-server-0123")

        #expect(await self.analyzer(Wire(.success((401, refusal("unauthorized"))))).greet() == .refused)
        #expect(await self.analyzer(Wire(.success((403, refusal("invalid_host"))))).greet() == .refused)
        // Another service at that address, a page of a hotel network, or nothing at all.
        #expect(await self.analyzer(Wire(.success((200, #"{"status":"ok","service":"other","provider":"x"}"#)))).greet() == .silent)
        #expect(await self.analyzer(Wire(.success((200, "<html></html>")))).greet() == .silent)
        #expect(await self.analyzer(Wire(.failure(URLError(.timedOut)))).greet() == .silent)
    }
}
