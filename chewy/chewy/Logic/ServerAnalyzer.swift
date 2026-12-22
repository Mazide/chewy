import Foundation

/// The analysis server from `server/`. It keeps every job itself, so an answer survives
/// closing the app and a lost connection.
nonisolated struct ServerAnalyzer: MealAnalyzer {
    typealias Transport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

    /// For example `http://127.0.0.1:8787`.
    let base: URL
    /// The file of a photo as the server takes it: a JPEG within its size limit. `nil` if the file is gone.
    let file: @Sendable (MealPhoto) -> Data?
    let isAway = true
    /// The server's shared secret. A server on this computer asks for none.
    var token: String? = nil
    /// The name of this phone: the server counts the analyses of its day and finds what to delete by it.
    var installation: @Sendable () throws -> String? = { nil }
    /// Who the person has allowed to see the photos besides the server.
    var partner: Consent.Partner? = nil
    var transport: Transport = ServerAnalyzer.network
    var pause = Pause()

    /// After a call without an answer the next calls wait, longer each time,
    /// so a phone without a network is not kept busy. Any answer ends the wait.
    nonisolated final class Pause: @unchecked Sendable {
        static let longest: TimeInterval = 15
        private let lock = NSLock()
        private let clock: @Sendable () -> Date
        private var misses = 0
        private var until = Date.distantPast

        init(clock: @escaping @Sendable () -> Date = { .now }) { self.clock = clock }

        func check() throws {
            try lock.withLock { if clock() < until { throw URLError(.notConnectedToInternet) } }
        }
        func answered() {
            lock.withLock {
                misses = 0
                until = .distantPast
            }
        }
        func missed() {
            lock.withLock {
                misses += 1
                until = clock().addingTimeInterval(min(Self.longest, pow(2, Double(misses))))
            }
        }
    }

    // MARK: Analyzer

    func sender() throws -> String? { try installation() }

    func send(_ request: Submission, for meal: Meal) async throws -> String {
        // Reading and packing photos is the expensive part: not while the server is out of reach,
        // and never on the thread that draws the screen.
        try pause.check()
        let file = file
        let body = try await Task.detached(priority: .userInitiated) {
            try Self.packed(request, for: meal, file: file)
        }.value
        let answer = try await call(
            "POST", "v1/meals/\(meal.id.uuidString)/analyses", body: body, key: request.id.uuidString)
        return try job(from: answer).id
    }

    /// Everything the server needs to analyse the meal, as the text of one request.
    private static func packed(
        _ request: Submission, for meal: Meal, file: @Sendable (MealPhoto) -> Data?
    ) throws -> Data {
        var photos: [Upload.Photo] = []
        // An entry saved before the limit can hold more photos than one request takes.
        for photo in request.input.photos.prefix(GameConfig.mealPhotos) {
            guard let data = file(photo) else { throw AnalysisRejected(code: "photo_missing") }
            photos.append(
                .init(id: photo.id.uuidString, mimeType: "image/jpeg", dataBase64: data.base64EncodedString()))
        }
        // The server checks that the local date is the date of this moment in this zone,
        // and it keeps all three for the life of the meal. Whole seconds: that is what the text can say.
        let zone = TimeZone(identifier: meal.timeZone) ?? .gmt
        let moment = Date(
            timeIntervalSinceReferenceDate: meal.firstPhotoAt.timeIntervalSinceReferenceDate.rounded(.down))
        let upload = Upload(
            firstPhotoAddedAt: moment.ISO8601Format(), localDate: day(of: moment, in: zone),
            timeZone: zone.identifier, photos: photos,
            userInput: .init(
                dishName: cut(request.input.name, to: 160), notes: cut(request.input.notes, to: 2000),
                portion: words(for: request.input.portion, in: request.language)),
            language: request.language)
        return try JSONEncoder().encode(upload)
    }

    func reply(to request: Submission, job: String) async throws -> AnalysisReply {
        // A job of another analysis, for example of the demo: this server never had it.
        guard Self.isName(job) else { return .failed(.error) }
        let answer: Data
        do { answer = try await call("GET", "v1/jobs/\(job)") } catch is AnalysisRejected {
            // The server has no such job any more. Waiting longer brings nothing.
            return .failed(.error)
        }
        let state = try self.job(from: answer)
        switch state.status {
        case "queued", "running": return .working
        case "succeeded":
            guard let evidence = state.result, evidence.schemaVersion == 1 else { return .failed(.error) }
            return .finished(evidence)
        case "failed": return .failed(state.error == "provider_timeout" ? .timeout : .error)
        // Cancelled, or a state this version does not know.
        default: return .failed(.error)
        }
    }

    func cancel(job: String) async throws {
        guard Self.isName(job) else { return }
        do { _ = try await call("POST", "v1/jobs/\(job)/cancel") } catch let refusal as AnalysisRejected {
            // Nothing is left to stop: the job has finished or went with its meal.
            let gone = ["job_already_completed", "job_not_found", "meal_deleted"]
            guard gone.contains(refusal.code) else { throw refusal }
        }
    }

    func forget(meal: UUID) async throws {
        do { _ = try await call("DELETE", "v1/meals/\(meal.uuidString)") } catch let refusal as AnalysisRejected {
            // The server never got this meal, or has deleted it already.
            guard ["meal_not_found", "meal_deleted"].contains(refusal.code) else { throw refusal }
        }
    }

    func forgetEverything(from senders: [String]) async throws {
        let own = try installation().map { [$0] } ?? []
        for name in Set(senders + own).sorted() { _ = try await call("DELETE", "v1/installation", from: name) }
    }

    // MARK: Greeting

    nonisolated enum Greeting: Equatable, Sendable {
        /// The server is there and takes this token. `provider` is who analyses for it.
        case answers(provider: String)
        /// Something answered and did not let this phone in.
        case refused
        case silent
    }

    /// Asks the server who is there, without sending anything of a meal.
    func greet() async -> Greeting {
        var request = URLRequest(url: base.appending(path: "health"))
        request.timeoutInterval = 8
        if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        guard let (data, response) = try? await transport(request) else { return .silent }
        struct Health: Decodable { let service, provider: String }
        if response.statusCode == 200, let health = try? JSONDecoder().decode(Health.self, from: data),
            health.service == "chewy-local"
        {
            return .answers(provider: health.provider)
        }
        return [401, 403].contains(response.statusCode) ? .refused : .silent
    }

    // MARK: Wire

    private struct Upload: Encodable {
        struct Photo: Encodable { let id, mimeType, dataBase64: String }
        struct UserInput: Encodable { let dishName, notes, portion: String }
        let firstPhotoAddedAt, localDate, timeZone: String
        let photos: [Photo]
        let userInput: UserInput
        /// The language of the names in the answer. A request saved before there was a choice has none.
        let language: String?
    }
    private struct Job: Decodable {
        let id, status: String
        let result: Evidence?
        let error: String?
        enum CodingKeys: CodingKey { case id, status, result, error }
        init(from decoder: any Decoder) throws {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            id = try fields.decode(String.self, forKey: .id)
            status = try fields.decode(String.self, forKey: .status)
            // A result this version cannot read is a failed analysis, not a broken connection.
            result = try? fields.decode(Evidence.self, forKey: .result)
            error = try? fields.decode(String.self, forKey: .error)
        }
    }
    private struct Refusal: Decodable {
        struct Reason: Decodable { let code: String }
        let error: Reason
    }

    private func job(from answer: Data) throws -> Job {
        guard let job = try? JSONDecoder().decode(Job.self, from: answer), Self.isName(job.id) else {
            throw URLError(.cannotParseResponse)
        }
        return job
    }

    /// One call. `AnalysisRejected` and `AnalysisPostponed` are the server's own words; any other error means
    /// it was not reached.
    /// `sender`: another name than the one of this phone.
    private func call(
        _ method: String, _ path: String, body: Data? = nil, key: String? = nil, from sender: String? = nil
    ) async throws -> Data {
        try pause.check()
        var request = URLRequest(url: base.appending(path: path))
        request.httpMethod = method
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            // Photos are in here. The server hands them on only to the partner the person agreed to.
            if let partner { request.setValue(partner.rawValue, forHTTPHeaderField: "X-Chewy-Consent") }
        }
        if let name = try sender ?? installation() {
            request.setValue(name, forHTTPHeaderField: "X-Chewy-Installation")
        }
        if let key { request.setValue(key, forHTTPHeaderField: "Idempotency-Key") }
        if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        // The person can take a meal back while its photos are being packed.
        try Task.checkCancellation()
        let data: Data, response: HTTPURLResponse
        do { (data, response) = try await transport(request) } catch {
            // Leaving the app stops a call too, but says nothing about the network.
            if !Task.isCancelled { pause.missed() }
            throw error
        }
        if (200..<300).contains(response.statusCode) {
            pause.answered()
            return data
        }
        // Only the server refuses for good, and it says so in its own words.
        // A page from a proxy or a hotel network is not its answer; neither is "try later".
        let refusal = try? JSONDecoder().decode(Refusal.self, from: data)
        if response.statusCode == 429, refusal?.error.code == "daily_limit_reached" {
            pause.answered()
            // Never at once and never for long, whatever the header says.
            let seconds = response.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init) ?? 3600
            throw AnalysisPostponed(until: .now.addingTimeInterval(min(max(seconds, 60), 36 * 3600)))
        }
        if (400..<500).contains(response.statusCode), ![408, 429].contains(response.statusCode), let refusal {
            pause.answered()
            throw AnalysisRejected(code: refusal.error.code)
        }
        pause.missed()
        throw URLError(.badServerResponse)
    }

    /// IDs of the server: nothing that could change the path of a call.
    private static func isName(_ text: String) -> Bool {
        let allowed = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-"
        return (1...80).contains(text.count) && text.allSatisfy(allowed.contains)
    }
    /// The portion in words for the analysis: a description, never an amount.
    private static func words(for portion: Portion, in language: String?) -> String {
        let words = language == "en" ? ["small", "regular", "large"] : ["небольшая", "обычная", "большая"]
        return words[Portion.allCases.firstIndex(of: portion)!]
    }
    /// The server counts Unicode scalars.
    private static func cut(_ text: String, to length: Int) -> String {
        String(text.unicodeScalars.prefix(length))
    }
    private static func day(of date: Date, in zone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static let network: Transport = { request in
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, response)
    }
    /// Nothing of a meal is kept in caches or cookies.
    private static let session: URLSession = {
        let settings = URLSessionConfiguration.ephemeral
        settings.timeoutIntervalForRequest = 30
        settings.timeoutIntervalForResource = 120
        settings.waitsForConnectivity = false
        return URLSession(configuration: settings)
    }()
}
