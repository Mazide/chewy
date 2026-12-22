import Foundation

/// The app speaks English, or Russian to the person whose phone prefers it. The words are in
/// `Localizable.xcstrings`, where the English phrase is the key, and in `Story.xcstrings`.
nonisolated enum Language {
    /// Tests read both languages in one run. The app always has its own.
    @TaskLocal static var locale = Locale.autoupdatingCurrent

    /// `en` or `ru`: the language the analysis names products in.
    static var code: String { locale.language.languageCode == .russian ? "ru" : "en" }
}

nonisolated extension String {
    static func localized(_ phrase: LocalizedStringResource) -> String {
        var phrase = phrase
        phrase.locale = Language.locale
        return String(localized: phrase)
    }
    /// A word of the data the app shares with Storybook. The files hold it in Russian, as Storybook does.
    static func story(_ word: String) -> String {
        .localized(LocalizedStringResource(String.LocalizationValue(word), table: "Story"))
    }
}

/// A word of `StoryDesign.json` in the language of the app.
@propertyWrapper nonisolated struct StoryWord: Decodable, Sendable {
    private let word: String
    var wrappedValue: String { .story(word) }
    init(wrappedValue: String) { word = wrappedValue }
    init(from decoder: any Decoder) throws { word = try decoder.singleValueContainer().decode(String.self) }
}

@propertyWrapper nonisolated struct StoryWords: Decodable, Sendable {
    private let words: [String]
    var wrappedValue: [String] { words.map(String.story) }
    init(from decoder: any Decoder) throws { words = try decoder.singleValueContainer().decode([String].self) }
}
