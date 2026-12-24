import XCTest

/// The words of the screens in the language of the run: English, or Russian with
/// `TEST_RUNNER_CHEWY_LANGUAGE=ru xcodebuild test …`. A test names a phrase in English; what the app shows
/// is read from its catalogues in the source tree.
private enum Words {
    static let language = ProcessInfo.processInfo.environment["CHEWY_LANGUAGE"] ?? "en"
    static let phrases = strings("Localizable"), story = strings("Story")

    private static func strings(_ name: String) -> [String: [String: Any]] {
        let file = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "chewy/\(name).xcstrings")
        let catalogue = try! JSONSerialization.jsonObject(with: Data(contentsOf: file)) as! [String: Any]
        return catalogue["strings"] as! [String: [String: Any]]
    }
    static func side(_ entry: [String: Any], _ language: String) -> [String: Any]? {
        (entry["localizations"] as? [String: Any])?[language] as? [String: Any]
    }
    static func text(_ side: [String: Any]?) -> String? {
        (side?["stringUnit"] as? [String: Any])?["value"] as? String
    }
    /// The plural form of a number.
    static func form(_ number: Int) -> String {
        guard language == "ru" else { return number == 1 ? "one" : "other" }
        switch (number % 10, number % 100) {
        case (1, let rest) where rest != 11: return "one"
        case (2...4, let rest) where !(12...14).contains(rest): return "few"
        default: return "many"
        }
    }
}

/// A phrase of the app by its key in `Localizable.xcstrings`, with the values in their places.
func say(_ phrase: String, _ values: any CVarArg...) -> String {
    guard let entry = Words.phrases[phrase] else {
        XCTFail("The app has no phrase “\(phrase)”")
        return phrase
    }
    let side = Words.side(entry, Words.language)
    let forms = (side?["variations"] as? [String: Any])?["plural"] as? [String: [String: Any]]
    let number = values.first { $0 is Int } as? Int
    let text = forms.flatMap { forms in Words.text(forms[number.map(Words.form) ?? "other"] ?? forms["other"]) }
    return String(format: text ?? Words.text(side) ?? phrase, arguments: values)
}
/// A word of the data shared with Storybook by its English translation in `Story.xcstrings`.
func word(_ english: String) -> String {
    guard let russian = Words.story.first(where: { Words.text(Words.side($0.value, "en")) == english })?.key else {
        XCTFail("The shared data has no “\(english)”")
        return english
    }
    return Words.language == "ru" ? russian : english
}

extension XCUIApplication {
    /// The app in the language of the run, whatever the simulator speaks.
    static func speaking() -> XCUIApplication {
        let app = XCUIApplication()
        let russian = Words.language == "ru"
        app.launchArguments += ["-AppleLanguages", russian ? "(ru)" : "(en)"]
        app.launchArguments += ["-AppleLocale", russian ? "ru_RU" : "en_US"]
        return app
    }
    /// Everything the screen shows or tells VoiceOver is in the language of the run.
    @MainActor func assertOneLanguage(_ screen: String, file: StaticString = #filePath, line: UInt = #line) {
        var texts = Set<String>()
        func collect(_ element: any XCUIElementSnapshot) {
            texts.formUnion([element.label, element.value as? String ?? "", element.placeholderValue ?? ""])
            for child in element.children { collect(child) }
        }
        // The keyboard belongs to the system. Its window also names the next keyboard, in the language of that one.
        func holdsKeyboard(_ element: any XCUIElementSnapshot) -> Bool {
            element.elementType == .keyboard || element.children.contains(where: holdsKeyboard)
        }
        guard let screenshot = try? snapshot() else {
            return XCTFail("\(screen) has no snapshot", file: file, line: line)
        }
        for window in screenshot.children where !holdsKeyboard(window) { collect(window) }
        XCTAssertFalse(texts.isEmpty, "\(screen) shows nothing", file: file, line: line)
        let other = Words.language == "ru" ? "[A-Za-z]{3,}" : "[А-Яа-яЁё]"
        // Names are spelled the same in both.
        let foreign = texts.filter {
            $0.replacing(#/(?i:nom diaries)|iPhone|Google Gemini/#, with: "").range(of: other, options: .regularExpression) != nil
        }
        XCTAssertTrue(foreign.isEmpty, "\(screen): \(foreign.sorted())", file: file, line: line)
    }
}
