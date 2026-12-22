import Foundation
import Testing

@testable import chewy

struct MealRuleTests {
    struct Product: Decodable {
        let label: String
        let directions: [Direction]
        let certainty: Evidence.Certainty
        let source: Evidence.Source?
    }
    struct Shown: Decodable, Equatable {
        let seen, named, unclear: [String]
    }
    struct MealCase: Decodable, CustomTestStringConvertible {
        let name: String
        let dish: String?
        let outcome: Evidence.Outcome
        let portion: Portion
        let components: [Product]
        let unknowns: [String]?
        let contribution: [Direction: Contribution.Share]
        let headline: String
        let shown: Shown
        var testDescription: String { name }
        var evidence: Evidence {
            Evidence(
                schemaVersion: 1, outcome: outcome, dishName: "Блюдо",
                components: components.map {
                    .init(
                        label: $0.label, directions: $0.directions, photoIds: [], source: $0.source ?? .image,
                        certainty: $0.certainty)
                },
                unknowns: unknowns ?? [], assessment: .init(directions: [:]),
                provenance: .init(provider: "test", model: "test", promptVersion: "1", rulesVersion: "1"))
        }
        var counted: Contribution { MealRules.contribution(of: evidence, portion: portion) }
        var accepted: AcceptedResult {
            AcceptedResult(
                submission: UUID(), input: MealInput(portion: portion), evidence: evidence, contribution: counted,
                before: [:], after: [:])
        }
    }
    struct DayCase: Decodable, CustomTestStringConvertible {
        struct Verdict: Decodable {
            let key: String
            let directions: [Direction]
        }
        let name: String
        let meals: [String]
        let stages: Stages
        let verdict: Verdict
        var testDescription: String { name }
    }
    struct Words: Decodable {
        struct Day: Decodable {
            let title, text: String
            let of: [Direction]?
        }
        let headline, hint, lists: [String: String]
        let directions: [Direction: String]
        let day: [String: Day]
    }
    struct Cases: Decodable {
        let words: Words
        let meals: [MealCase]
        let days: [DayCase]
    }
    static let cases = try! JSONDecoder().decode(Cases.self, from: fixture("MealRuleCases"))

    @Test(arguments: cases.meals) func contributionOfMeal(_ item: MealCase) {
        #expect(item.counted.shares == item.contribution)
        #expect(MealRules.headline(of: item.evidence).rawValue == item.headline)
    }

    @Test(arguments: cases.meals) func productsShownAboutMeal(_ item: MealCase) {
        let summary = MealRules.summary(of: item.evidence)
        #expect(summary.headline.rawValue == item.headline)
        #expect(Shown(seen: summary.seen, named: summary.named, unclear: summary.unclear) == item.shown)
    }

    @Test(arguments: cases.days) func stagesAndVerdictOfDay(_ item: DayCase) {
        let meals = item.meals.map { name in Self.cases.meals.first { $0.name == name }! }
        #expect(MealRules.stages(meals.map(\.counted)) == item.stages)
        let verdict = MealRules.verdict(of: meals.map(\.accepted))
        #expect(verdict.key.rawValue == item.verdict.key)
        #expect(verdict.directions == item.verdict.directions)
    }

    /// Storybook has the same words in `meal-words.js`.
    @Test(.russian) func wordsMatchSharedCases() {
        let words = Self.cases.words
        let headlines: [MealRules.Headline] = [.varied, .contributes, .noted, .partial, .needsDetails]
        #expect(Dictionary(uniqueKeysWithValues: headlines.map { ($0.rawValue, $0.title) }) == words.headline)
        #expect(
            Dictionary(uniqueKeysWithValues: headlines.compactMap { item in item.hint.map { (item.rawValue, $0) } })
                == words.hint)
        let lists = MealRules.Summary(headline: .partial, seen: ["а"], named: ["б"], unclear: ["в"]).lists
        #expect(lists.map(\.caption) == ["seen", "named", "unclear"].map { words.lists[$0] })
        #expect(Dictionary(uniqueKeysWithValues: Direction.allCases.map { ($0, $0.name) }) == words.directions)
        let keys: [MealRules.DayVerdict.Key] = [.unclear, .vegetables, .varied, .building]
        #expect(Set(keys.map(\.rawValue)) == Set(words.day.keys))
        for key in keys {
            let expected = words.day[key.rawValue]!
            let verdict = MealRules.DayVerdict(key: key, directions: expected.of ?? [])
            #expect(verdict.title == expected.title)
            #expect(verdict.text == expected.text)
        }
    }

    /// Storybook keeps its own copy of the example dishes. Both copies must match the shared cases.
    @Test(.russian) func exampleDishesMatchSharedCases() {
        let shared = Self.cases.meals.filter { $0.dish != nil }
        #expect(shared.count == StoryDesign.current.dishes.count)
        for item in shared {
            let dish = StoryDesign.current.dish(item.dish!)
            #expect(dish.key == item.dish)
            #expect(dish.components.map(\.label) == item.components.map(\.label))
            #expect(dish.components.map(\.directions) == item.components.map(\.directions))
            #expect(dish.components.map(\.certainty) == item.components.map(\.certainty))
        }
    }

    /// An answer in the exact format of `server/analyzer.py`.
    @Test func serverAnswerIsReadable() throws {
        let answer = """
            {"schemaVersion": 1, "outcome": "food", "dishName": "Салат с рыбой",
             "components": [
               {"label": "Лосось", "directions": ["protein", "unsaturatedFats"], "photoIds": ["photo-1"],
                "source": "image", "certainty": "clear"},
               {"label": "Листья салата", "directions": ["vegetablesFruit"], "photoIds": ["photo-1", "photo-2"],
                "source": "image", "certainty": "clear"},
               {"label": "Хлеб", "directions": ["fiberRichCarbs"], "photoIds": [],
                "source": "user", "certainty": "uncertain"}],
             "unknowns": ["Состав заправки"],
             "assessment": {"directions": {"protein": "present", "fiberRichCarbs": "unknown",
                "unsaturatedFats": "present", "vegetablesFruit": "present"}},
             "provenance": {"provider": "gemini", "model": "gemini-3.8-flash", "promptVersion": "meal-evidence-1",
                "rulesVersion": "directions-1"}}
            """
        let evidence = try JSONDecoder().decode(Evidence.self, from: Data(answer.utf8))
        #expect(evidence.assessment.directions[.fiberRichCarbs] == .unknown)
        let shares = MealRules.contribution(of: evidence, portion: .regular).shares
        #expect(shares.mapValues(\.amount) == [.protein: 30, .unsaturatedFats: 30, .vegetablesFruit: 30])
        #expect(
            MealRules.summary(of: evidence)
                == .init(
                    headline: .partial, seen: ["лосось", "листья салата"], named: [],
                    unclear: ["хлеб", "состав заправки"]))
    }
}
