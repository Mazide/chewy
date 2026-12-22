import Foundation

/// The reminder about a photo of a meal, one a day. The person turns it on and picks its time.
nonisolated struct Reminder: Codable, Equatable, Sendable {
    nonisolated enum Choice: String, Codable, Sendable {
        /// "Not now": the page of today keeps a small way back to it.
        case later
        case on, off
    }
    var choice: Choice
    /// Minutes after midnight, by the clock of the phone.
    var minute = GameConfig.reminderTime
}

/// The reminders the phone should hold now. They are planned a few days ahead one by one, so a day with a photo
/// has none, and whoever stays away longer is left in peace.
nonisolated struct ReminderPlan: Equatable, Sendable {
    /// Local days as `yyyy-MM-dd`.
    let days: [String]
    let minute: Int
    let text: String

    init(for save: CampSave, at now: Date) {
        let reminder = save.reminder
        minute = reminder?.minute ?? GameConfig.reminderTime
        let name = save.mirror["name"] ?? ""
        text = .localized("\(name.isEmpty ? .localized("Chewy") : name) is waiting by the campfire. Stop by?")
        guard reminder?.choice == .on else {
            days = []
            return
        }
        let today = CampCalendar.key(now)
        let passed = CampCalendar.minute(now) >= minute
        days = (0..<GameConfig.reminderDays).map { CampCalendar.day(today, plus: $0) }.filter { day in
            !save.days.contains(day) && !(day == today && passed)
        }
    }

    /// When the reminder of a day comes, by the clock of the phone wherever it is then.
    func moment(on day: String) -> DateComponents? {
        guard var parts = CampCalendar.parts(day) else { return nil }
        parts.hour = minute / 60
        parts.minute = minute % 60
        return parts
    }
}
