import Foundation
import Testing

@testable import chewy

struct MealRuleTests {
    struct MealCase: Decodable, CustomTestStringConvertible {
        let name: String
        let dish: String?
        let outcome: Evidence.Outcome
        let portion: Portion
        let components: [StoryDesign.Product]
        let contribution: [Direction: Contribution.Share]
        let headline: String
        var testDescription: String { name }
        var counted: Contribution {
            MealRules.contribution(of: evidence(outcome, components), portion: portion)
        }
    }
    struct DayCase: Decodable, CustomTestStringConvertible {
        let name: String
        let meals: [String]
        let stages: Stages
        var testDescription: String { name }
    }
    struct Cases: Decodable {
        let meals: [MealCase]
        let days: [DayCase]
    }
    static let cases = try! JSONDecoder().decode(Cases.self, from: fixture("MealRuleCases"))

    @Test(arguments: cases.meals) func contributionOfMeal(_ item: MealCase) {
        #expect(item.counted.shares == item.contribution)
        #expect(MealRules.headline(of: evidence(item.outcome, item.components)).rawValue == item.headline)
    }

    @Test(arguments: cases.days) func stagesOfDay(_ item: DayCase) {
        let meals = item.meals.map { name in Self.cases.meals.first { $0.name == name }!.counted }
        #expect(MealRules.stages(meals) == item.stages)
    }

    /// Storybook keeps its own copy of the example dishes. Both copies must match the shared cases.
    @Test func exampleDishesMatchSharedCases() {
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
        #expect(MealRules.headline(of: evidence) == .partial)
    }
}
