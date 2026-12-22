import Foundation
import Testing

@testable import chewy

/// The address of a running `server/` with the mock provider. Without it these tests are skipped:
/// `TEST_RUNNER_CHEWY_ANALYSIS_SERVER=http://127.0.0.1:8787 xcodebuild test …`
private let address = ProcessInfo.processInfo.environment["CHEWY_ANALYSIS_SERVER"].flatMap { URL(string: $0) }

/// The whole way of a meal through the real server: the app's own session, files and network.
@MainActor @Suite(.enabled(if: address != nil)) struct ServerRoundTripTests {
    private let store = CampStore(url: URL.temporaryDirectory.appending(path: "camp-\(UUID().uuidString).json"))
    private let base = address ?? URL(string: "http://127.0.0.1:8787")!
    private let session: CampSession

    init() {
        let photos = store.photos
        // A phone of its own for every test.
        let phone = UUID().uuidString
        let analyzer = ServerAnalyzer(
            base: base, file: { try? Data(contentsOf: photos.url(of: $0.id)) }, installation: { phone })
        session = CampSession(store: store, analyzer: analyzer, examples: false)
        #expect(session.giveConsent())
    }
    /// The open app repeats `sync` every second. Here it is repeated until the meal is as expected.
    private func wait(_ done: () -> Bool) async -> Bool {
        for _ in 0..<80 {
            await session.sync()
            if done() { return true }
            try? await Task.sleep(for: .milliseconds(250))
        }
        return false
    }
    /// What the server itself says about a meal.
    private func status(of meal: UUID) async throws -> Int {
        let (_, answer) = try await URLSession.shared.data(from: base.appending(path: "v1/meals/\(meal.uuidString)"))
        return (answer as? HTTPURLResponse)?.statusCode ?? 0
    }

    @Test func ownPhotoIsAnalysedCorrectedAndDeleted() async throws {
        let photo = try #require(await session.addPhoto(cameraFile(width: 800, height: 600, noise: true)))
        var input = MealInput(photos: [photo])
        #expect(session.startDraft(input) != nil)
        #expect(session.submitDraft(input))
        session.closeCamera()
        let id = try #require(session.save.meals.first?.id)
        #expect(await wait { session.save.meal(id)?.isReady == true }, "the server answered")
        let answer = try #require(session.save.meal(id)?.accepted)
        #expect(answer.evidence.outcome == .insufficient)
        #expect(answer.evidence.provenance.provider == "mock")
        #expect(answer.evidence.unknowns.count == 1)
        #expect(session.save.coins == 11)
        #expect(try await status(of: id) == 200)

        // A correction is a new request for the same meal. Its answer replaces the first one.
        input.name = "Суп"
        input.notes = "Со сметаной"
        #expect(session.revise(id, with: input))
        #expect(await wait { session.save.meal(id)?.isReady == true })
        #expect(session.save.meal(id)?.accepted?.input.name == "Суп")
        #expect(session.save.meal(id)?.accepted?.submission != answer.submission)

        // A cancelled correction leaves the accepted answer, and the server is told.
        input.notes = "Без сметаны"
        #expect(session.revise(id, with: input))
        await session.sync()
        session.cancelPending(id)
        #expect(await wait { session.save.withdrawals == nil })
        #expect(session.save.meal(id)?.accepted?.input.notes == "Со сметаной")

        // Deleting takes the meal, its photos and answers from the server too.
        #expect(session.delete(id))
        #expect(await wait { session.save.withdrawals == nil })
        #expect(try await status(of: id) == 410)
        #expect(!FileManager.default.fileExists(atPath: session.photos.url(of: photo.id).path))
        #expect(session.save.coins == 11, "coins stay")
    }

    /// Whoever takes the word back leaves nothing on the server, and may say yes again.
    @Test func theServerForgetsWhoeverTakesTheirWordBack() async throws {
        let photo = try #require(await session.addPhoto(cameraFile(width: 800, height: 600, noise: true)))
        let input = MealInput(photos: [photo])
        #expect(session.startDraft(input) != nil)
        #expect(session.submitDraft(input))
        session.closeCamera()
        let id = try #require(session.save.meals.first?.id)
        #expect(await wait { session.save.meal(id)?.isReady == true })
        #expect(session.revise(id, with: input))
        await session.sync()
        #expect(try await status(of: id) == 200)

        #expect(session.withdrawConsent())
        #expect(await wait { session.save.withdrawals == nil })
        #expect(try await status(of: id) == 404, "no trace, not even of a deleted meal")
        #expect(session.save.meal(id)?.accepted != nil, "the journal stays on the phone")
        #expect(session.save.meal(id)?.pending?.state == .needsConsent)

        #expect(session.giveConsent())
        #expect(await wait { session.save.meal(id)?.isReady == true })
        #expect(try await status(of: id) == 200)
    }
}
