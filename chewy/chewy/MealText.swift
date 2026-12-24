import Foundation

// Words the screens show about a meal. Storybook has the Russian ones in `meal-words.js`;
// `chewyTests/MealRuleCases.json` checks both.

extension Portion {
    var name: String {
        switch self {
        case .small: .localized("Small")
        case .regular: .localized("Regular")
        case .large: .localized("Large")
        }
    }
}

extension MealInput {
    /// Example photos know their dish before the analysis names it.
    var exampleName: String? { photos.first?.demoKey.map { StoryDesign.current.dish($0).name } }
    var title: String { name.isEmpty ? exampleName ?? .localized("Meal") : name }
}

extension AcceptedResult {
    var title: String { input.name.isEmpty && !evidence.dishName.isEmpty ? evidence.dishName : input.title }
    var summary: MealRules.Summary { MealRules.summary(of: evidence) }
}

extension [String] {
    /// “broccoli, blueberries and 3 more” for a small card.
    var shortList: String {
        guard count > 3 else { return joined(separator: ", ") }
        return .localized("\(prefix(2).joined(separator: ", ")) and \(count - 2) more")
    }
}

extension MealRules.Headline {
    var title: String {
        switch self {
        case .varied: .localized("Several food groups together")
        case .contributes: .localized("This helps the camp")
        case .noted: .localized("Meal saved")
        case .partial: .localized("Some ingredients are unclear")
        case .needsDetails: .localized("Needs a few details")
        }
    }
    var hint: String? {
        switch self {
        case .partial: .localized("You can fill in the other ingredients.")
        case .needsDetails: .localized("Add the ingredients to get a result.")
        case .varied, .contributes, .noted: nil
        }
    }
}

extension MealRules.Summary {
    /// The lists that have products, with their captions.
    var lists: [(caption: String, products: [String])] {
        [
            (.localized("In the photo"), seen), (.localized("Added by you"), named),
            (.localized("Not clear yet"), unclear),
        ].filter { !$0.1.isEmpty }
    }
}

extension Direction {
    var name: String {
        switch self {
        case .protein: .localized("protein")
        case .fiberRichCarbs: .localized("fiber-rich carbs")
        case .unsaturatedFats: .localized("unsaturated fats")
        case .vegetablesFruit: .localized("fruits and vegetables")
        }
    }
}

extension MealRules.DayVerdict {
    var title: String {
        switch key {
        case .unclear: .localized("Some details are missing")
        case .vegetables: .localized("Room for some veggies")
        case .varied: .localized("A mix of food groups")
        case .building: .localized("The day is taking shape")
        }
    }
    var text: String {
        switch key {
        case .unclear:
            .localized("Some ingredients are still unknown. Adding them fills in the picture of the day.")
        case .vegetables: .localized("A salad or a veggie side would go well with your next meal.")
        case .varied: .localized("Your meals have \(directions.map(\.name).joined(separator: ", ")).")
        case .building:
            .localized("The first foods are in the journal. More meals will show how the groups come together.")
        }
    }
}

extension Contribution.Share {
    /// “Broccoli, carrots, zucchini”
    var sourceList: String {
        let list = sources.joined(separator: ", ")
        return list.prefix(1).uppercased() + list.dropFirst()
    }
}

extension Submission {
    var issue: (title: String, message: String)? {
        switch state {
        case .needsConsent:
            (
                .localized("Nom Diaries needs your OK"),
                .localized("The photos are still on this iPhone. Once you allow it, they’ll be sent for analysis.")
            )
        case .postponed:
            (
                .localized("That’s it for today"),
                .localized("Your photos are saved. Nom Diaries will send this meal tomorrow.")
            )
        case .waitingToSend(offline: true):
            (
                .localized("No connection"),
                .localized("Your photos are saved. Nom Diaries will send them once you’re back online.")
            )
        case .waitingToSend(offline: false), .analyzing: nil
        case .failed(.error):
            (
                .localized("That didn’t work"),
                .localized("Something went wrong along the way. You can try again with the same photos.")
            )
        case .failed(.timeout):
            (.localized("No answer yet"), .localized("The answer took too long. You can try again."))
        case .notFood:
            (
                .localized("Couldn’t spot the food"),
                .localized("We couldn’t recognize any food in these photos yet. Add details or replace a photo.")
            )
        }
    }
}

extension Meal {
    var title: String {
        // A correction that names nothing leaves the meal its name until the answer.
        if let name = pending?.input.name, !name.isEmpty { return name }
        return accepted?.title ?? input.title
    }
    var issue: (title: String, message: String)? { pending?.issue }
    /// What moves an entry that has stopped. `nil`: nothing has to be done about it.
    enum Remedy { case allow, retry, correct }
    var remedy: Remedy? {
        switch pending?.state {
        case .needsConsent: .allow
        case .waitingToSend(offline: true), .failed: .retry
        // Unrecognised photos need a correction. Other problems can be repeated as they are.
        case .notFood: .correct
        case .waitingToSend(offline: false), .postponed, .analyzing, nil: nil
        }
    }
    var status: String {
        switch pending?.state {
        case .needsConsent: .localized("Waiting for your OK")
        case .postponed: .localized("Will be sent tomorrow")
        case .waitingToSend(offline: true): .localized("Waiting for a connection")
        // Nobody looks at the photos until they have arrived.
        case .waitingToSend(offline: false):
            accepted == nil ? .localized("Sending your photos") : .localized("Sending the update")
        case .analyzing: accepted == nil ? .localized("Looking at your meal") : .localized("Updating the meal")
        case .failed: accepted == nil ? .localized("Needs another try") : .localized("The update needs another try")
        case .notFood: .localized("Needs a few details")
        case nil:
            switch accepted?.summary.headline {
            case .partial: isNew ? .localized("Partial result is ready") : .localized("Partial result viewed")
            case .needsDetails: isNew ? .localized("Ready · needs details") : .localized("Viewed · needs details")
            default: isNew ? .localized("Result is ready") : .localized("Result viewed")
            }
        }
    }
    /// The clock of the place where the photo was taken, like the day of the meal.
    var time: String {
        firstPhotoAt.formatted(
            Date.FormatStyle(
                date: .omitted, time: .shortened, locale: Language.locale,
                timeZone: TimeZone(identifier: timeZone) ?? .current))
    }
    var meta: String { time + " · " + .localized("\(input.photos.count) photos") }
}
