import Foundation
import Testing

@testable import chewy

/// The app speaks English, and Russian to those whose phone does. The catalogues and the code are read where
/// they are written: the simulator sees the files of the computer.
struct LanguageTests {
    private struct Catalogue: Decodable {
        struct Entry: Decodable {
            struct Side: Decodable {
                struct Unit: Decodable { let state, value: String }
                struct Forms: Decodable { let plural: [String: Side] }
                let stringUnit: Unit?
                let variations: Forms?
                var phrases: [String] {
                    (stringUnit.map { [$0.value] } ?? []) + (variations?.plural.values.flatMap(\.phrases) ?? [])
                }
            }
            let extractionState: String?
            let localizations: [String: Side]?
        }
        let sourceLanguage: String
        let strings: [String: Entry]

        func phrases(_ language: String) -> [String] {
            strings.flatMap { key, entry in
                entry.localizations?[language]?.phrases ?? (language == sourceLanguage ? [key] : [])
            }
        }
    }
    private static let app = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "chewy")
    private static func catalogue(_ name: String) throws -> Catalogue {
        try JSONDecoder().decode(
            Catalogue.self, from: Data(contentsOf: app.appending(path: "\(name).xcstrings")))
    }
    private static let cyrillic = /[А-Яа-яЁё]/

    @Test(arguments: ["Localizable", "Story", "InfoPlist"]) func everyPhraseIsInBothLanguages(_ name: String) throws {
        let catalogue = try Self.catalogue(name)
        #expect(catalogue.sourceLanguage == "en")
        #expect(!catalogue.strings.isEmpty)
        for (key, entry) in catalogue.strings {
            #expect(entry.extractionState != "stale", "nothing says “\(key)” any more")
            let russian = entry.localizations?["ru"]?.phrases ?? []
            #expect(!russian.isEmpty && !russian.contains(""), "“\(key)” has no Russian")
        }
        for phrase in catalogue.phrases("en") {
            #expect(!phrase.contains(Self.cyrillic), "not English: \(phrase)")
        }
        // «×%@» and the like have no words of their own.
        for phrase in catalogue.phrases("ru") where phrase.contains(/[A-Za-z]{3}/) {
            #expect(phrase.contains(Self.cyrillic), "not Russian: \(phrase)")
        }
    }
    @Test func numbersAndNamesKeepTheirPlaces() throws {
        for (key, entry) in try Self.catalogue("Localizable").strings {
            let places = key.matches(of: /%(?:lld|@)/).map { String($0.output) }.sorted()
            for phrase in entry.localizations?.values.flatMap(\.phrases) ?? [] {
                let found = phrase.matches(of: /%(?:\d\$)?(lld|@)/).map { "%" + $0.output.1 }.sorted()
                #expect(found == places, "“\(key)” → “\(phrase)”")
            }
        }
    }
    /// The files shared with Storybook are in Russian. Each of their words is known to the app.
    @Test(arguments: ["StoryDesign", "MirrorCatalog"]) func everySharedWordHasEnglish(_ name: String) throws {
        let file = try Data(contentsOf: Self.app.appending(path: "StoryArt/\(name).json"))
        func words(_ value: Any) -> [String] {
            switch value {
            case let text as String: text.contains(Self.cyrillic) ? [text] : []
            case let list as [Any]: list.flatMap(words)
            case let object as [String: Any]: object.values.flatMap(words)
            default: []
            }
        }
        let shared = Set(words(try JSONSerialization.jsonObject(with: file)))
        #expect(!shared.isEmpty)
        for word in shared {
            Language.$locale.withValue(Locale(identifier: "ru_RU")) { #expect(String.story(word) == word) }
            Language.$locale.withValue(Locale(identifier: "en_US")) {
                #expect(!String.story(word).contains(Self.cyrillic), "\(word)")
            }
        }
    }
    /// Two things of one name could be told apart neither on a page nor by VoiceOver.
    @Test func everySharedWordHasEnglishOfItsOwn() throws {
        let names = try Self.catalogue("Story").strings.keys.map { word in
            Language.$locale.withValue(Locale(identifier: "en_US")) { String.story(word) }
        }
        let shared = Dictionary(grouping: names) { $0 }.filter { $0.value.count > 1 }.keys.sorted()
        #expect(shared.isEmpty, "\(shared)")
    }
    /// A Russian phrase in the code would reach the English screens past the catalogues.
    @Test func codeSpeaksThroughTheCatalogues() throws {
        // The names older saves are read by, and the portion older requests are repeated with.
        let allowed = ["OlderNames.swift": Int.max, "ServerAnalyzer.swift": 1]
        let files = try #require(FileManager.default.enumerator(at: Self.app, includingPropertiesForKeys: nil))
        for case let file as URL in files where file.pathExtension == "swift" {
            let lines = try String(contentsOf: file, encoding: .utf8).split(separator: "\n").filter { line in
                let comment = line.firstRange(of: "//")?.lowerBound ?? line.endIndex
                return line[..<comment].contains(Self.cyrillic)
            }
            #expect(lines.count <= allowed[file.lastPathComponent, default: 0], "\(file.lastPathComponent): \(lines)")
        }
    }
    /// The app does not count nutrition, does not speak of diets and does not shame.
    @Test(arguments: ["Localizable", "Story", "InfoPlist"]) func neitherLanguageSpeaksOfDiets(_ name: String) throws {
        let catalogue = try Self.catalogue(name)
        let english =
            #/(?i)\b(k?cal|calori\w*|grams?|diet\w*|weight|overeat\w*|guilt\w*|shame\w*|cheat\w*|junk|unhealthy|should|must|percent)\b|\d ?g\b|\d%/#
        let russian = #/(?i)калори|ккал|грамм|диет|переед|\bвина\b|стыд|похуде|вредн|должен|должна|процент|\d%/#
        for phrase in catalogue.phrases("en") { #expect(!phrase.contains(english), "\(phrase)") }
        for phrase in catalogue.phrases("ru") { #expect(!phrase.contains(russian), "\(phrase)") }
    }

    @Test(.russian) func russianCountsInItsForms() {
        let counts = [1, 2, 5, 11, 21, 22, 1000].map(CampCalendar.coins)
        #expect(
            counts.map { $0.replacing(/\s/, with: " ") } == [
                "1 монета", "2 монеты", "5 монет", "11 монет", "21 монета", "22 монеты", "1 000 монет",
            ])
    }
    @Test(.english) func englishCountsInItsForms() {
        #expect([1, 2, 1000].map(CampCalendar.coins) == ["1 coin", "2 coins", "1,000 coins"])
    }
    @Test func otherLanguagesReadEnglish() {
        Language.$locale.withValue(Locale(identifier: "de_DE")) {
            #expect(Language.code == "en")
            #expect(Direction.protein.name == "protein")
        }
        Language.$locale.withValue(Locale(identifier: "ru_US")) {
            #expect(Language.code == "ru")
            #expect(Direction.protein.name == "белок")
        }
    }
}
