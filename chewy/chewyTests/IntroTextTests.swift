import Foundation
import Testing

@testable import chewy

/// The first meeting says the same in the app and in Storybook: both test suites read `IntroCases.json`.
struct IntroTextTests {
    private struct Cases: Decodable {
        struct Welcome: Decodable, Equatable { let scene, title, text, example, skip: String }
        struct Example: Decodable, Equatable { let title, text, photo, mark, choice, before, after, finish: String }
        struct Product: Decodable, Equatable { let metric, food, title, words: String }
        let welcome: Welcome
        let example: Example
        let products: [Product]
    }

    @Test(.russian) func wordsAreTheSameAsInStorybook() throws {
        let cases = try JSONDecoder().decode(Cases.self, from: fixture("IntroCases"))
        let welcome = Cases.Welcome(
            scene: .localized(IntroText.scene), title: .localized(IntroText.welcomeTitle),
            text: .localized(IntroText.welcomeText), example: .localized(IntroText.tryExample),
            skip: .localized(IntroText.skip))
        #expect(cases.welcome == welcome)
        let example = Cases.Example(
            title: .localized(IntroText.exampleTitle), text: .localized(IntroText.exampleText),
            photo: .localized(IntroText.photo), mark: .localized(IntroText.mark),
            choice: .localized(IntroText.choice), before: .localized(IntroText.before),
            after: .localized(IntroText.after), finish: .localized(IntroText.finish))
        #expect(cases.example == example)
        let products = IntroText.products.map {
            Cases.Product(
                metric: $0.metric.rawValue, food: .localized($0.food), title: .localized($0.title),
                words: .localized($0.words))
        }
        #expect(cases.products == products)
    }

    /// Each product shows the first step of an object the camp really has.
    @Test func everyProductHasACampObjectWithTwoStages() {
        for product in IntroText.products {
            let object = StoryDesign.current.components.first { $0.metric == product.metric }
            #expect((object?.states.count ?? 0) >= 2, "\(product.metric)")
        }
        #expect(Set(IntroText.products.map(\.metric)).count == IntroText.products.count)
    }
}
