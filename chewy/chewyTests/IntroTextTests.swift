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

    @Test func wordsAreTheSameAsInStorybook() throws {
        let cases = try JSONDecoder().decode(Cases.self, from: fixture("IntroCases"))
        let welcome = Cases.Welcome(
            scene: IntroText.scene, title: IntroText.welcomeTitle, text: IntroText.welcomeText,
            example: IntroText.tryExample, skip: IntroText.skip)
        #expect(cases.welcome == welcome)
        let example = Cases.Example(
            title: IntroText.exampleTitle, text: IntroText.exampleText, photo: IntroText.photo, mark: IntroText.mark,
            choice: IntroText.choice, before: IntroText.before, after: IntroText.after, finish: IntroText.finish)
        #expect(cases.example == example)
        let products = IntroText.products.map {
            Cases.Product(metric: $0.metric.rawValue, food: $0.food, title: $0.title, words: $0.words)
        }
        #expect(cases.products == products)
    }

    /// Each product shows the first step of an object the camp really has.
    @Test func everyProductHasACampObjectWithTwoStages() {
        for product in IntroText.products {
            let object = StoryDesign.current.components.first { $0.metric == product.metric }
            #expect((object?.states.count ?? 0) >= 2, "\(product.food)")
        }
        #expect(Set(IntroText.products.map(\.metric)).count == IntroText.products.count)
    }
}
