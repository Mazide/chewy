import Foundation
import Testing

@testable import chewy

/// The language the app speaks inside a test. The words shared with Storybook are Russian.
struct Speaking: TestTrait, SuiteTrait, TestScoping {
    let locale: Locale
    var isRecursive: Bool { true }
    func provideScope(
        for test: Test, testCase: Test.Case?, performing function: @Sendable () async throws -> Void
    ) async throws {
        try await Language.$locale.withValue(locale, operation: function)
    }
}
extension Trait where Self == Speaking {
    static var english: Self { Speaking(locale: Locale(identifier: "en_US")) }
    static var russian: Self { Speaking(locale: Locale(identifier: "ru_RU")) }
}

private final class BundleToken {}

func fixture(_ name: String) throws -> Data {
    let url = Bundle(for: BundleToken.self).url(forResource: name, withExtension: "json")
    return try Data(contentsOf: #require(url))
}

/// A local moment, so that days do not depend on the zone of the machine.
func moment(_ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
    Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

func evidence(_ outcome: Evidence.Outcome = .food, _ products: [StoryDesign.Product]) -> Evidence {
    Evidence(
        schemaVersion: 1, outcome: outcome, dishName: "Блюдо",
        components: products.map {
            .init(label: $0.label, directions: $0.directions, photoIds: [], source: .image, certainty: $0.certainty)
        },
        unknowns: [], assessment: .init(directions: [:]),
        provenance: .init(provider: "test", model: "test", promptVersion: "1", rulesVersion: "1"))
}
func evidence(_ labels: [String], _ direction: Direction) -> Evidence {
    evidence(.food, labels.map { .init(label: $0, directions: [direction], certainty: .clear) })
}

func photos(_ keys: String...) -> MealInput {
    MealInput(photos: keys.map { MealPhoto(id: UUID(), demoKey: $0) })
}
/// A meal with the person's own photos instead of the bundled examples.
func ownPhotos(_ count: Int = 1) -> MealInput {
    MealInput(photos: (0..<count).map { _ in MealPhoto(id: UUID()) })
}

extension CampSave {
    /// Sends one meal and returns its ID.
    mutating func add(_ input: MealInput = photos("meal"), at date: Date) -> UUID {
        _ = startDraft(input, at: date)
        submitDraft(input, at: date)
        return meals.last!.id
    }
    func request(of meal: UUID) -> UUID { meals.first { $0.id == meal }!.pending!.id }
    func meal(_ id: UUID) -> Meal? { meals.first { $0.id == id } }
}
