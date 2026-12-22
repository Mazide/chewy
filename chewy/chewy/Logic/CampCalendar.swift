import Foundation

/// Local dates as `yyyy-MM-dd`. They are always Gregorian, like the server's `localDate`.
nonisolated enum CampCalendar {
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }
    static func key(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
    /// Minutes since midnight.
    static func minute(_ date: Date) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return parts.hour! * 60 + parts.minute!
    }
    static func day(_ key: String, plus days: Int) -> String {
        guard let date = date(key), let next = calendar.date(byAdding: .day, value: days, to: date) else { return key }
        return Self.key(next)
    }
    static func parts(_ key: String) -> DateComponents? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return DateComponents(year: parts[0], month: parts[1], day: parts[2])
    }
    static func date(_ key: String) -> Date? { parts(key).flatMap(calendar.date) }
    /// Whole calendar days between two keys. Daylight saving does not shorten them.
    static func days(from first: String, to last: String) -> Int {
        guard let first = parts(first), let last = parts(last) else { return 0 }
        return calendar.dateComponents([.day], from: first, to: last).day ?? 0
    }
    static func label(_ key: String) -> String {
        date(key)?.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Language.locale)) ?? key
    }
    /// “Dec 20” for a small chip.
    static func short(_ key: String) -> String {
        date(key)?.formatted(.dateTime.day().month(.abbreviated).locale(Language.locale)) ?? key
    }
    /// “6:00 PM” of the reminder.
    static func time(minute: Int) -> String {
        let day = calendar.startOfDay(for: .now)
        let date = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day) ?? day
        return date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: Language.locale))
    }
    static func coins(_ n: Int) -> String { .localized("\(n) coins") }
}
