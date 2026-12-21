import Foundation

/// Local dates as `yyyy-MM-dd`. They are always Gregorian, like the server's `localDate`.
nonisolated enum CampCalendar {
    static let russian = Locale(identifier: "ru_RU")
    private static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }
    static func key(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
    private static func parts(_ key: String) -> DateComponents? {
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
        date(key)?.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(russian)) ?? key
    }
    /// «20 дек.» for a small chip.
    static func short(_ key: String) -> String {
        date(key)?.formatted(.dateTime.day().month(.abbreviated).locale(russian)) ?? key
    }
    static func coins(_ n: Int) -> String {
        let suffix =
            (11...14).contains(n % 100)
            ? "монет" : n % 10 == 1 ? "монета" : (2...4).contains(n % 10) ? "монеты" : "монет"
        return "\(n) \(suffix)"
    }
}
