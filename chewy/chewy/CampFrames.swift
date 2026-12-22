import SwiftUI

/// The moments at which the living camp draws itself. Everything that moves on its own takes its frames from
/// here, so the screen is put together once for all of it. Views with clocks of their own tick between each
/// other's frames, and the whole camp is put together again for every one of them.
nonisolated struct CampFrames: TimelineSchedule {
    enum Pace {
        /// 30 frames a second: flames, rain, a turn of the head.
        case quick
        /// Every second one of them, for what sways by less than a point in that time.
        case calm
    }
    /// One last frame, and then none until this changes.
    private let paused: Bool
    private let pace: @Sendable (Date) -> Pace

    init(_ pace: Pace = .quick, paused: Bool = false) { self.init(paused: paused) { _ in pace } }

    /// For what is quick only now and then.
    init(paused: Bool = false, pace: @escaping @Sendable (Date) -> Pace) {
        self.paused = paused
        self.pace = pace
    }

    func entries(from start: Date, mode: TimelineScheduleMode) -> Entries {
        // Counted from one moment for all, not from the one at which a view appears.
        var entries = Entries(
            frame: Int((start.timeIntervalSinceReferenceDate * Entries.rate).rounded(.down)),
            single: paused || mode == .lowFrequency, pace: pace)
        if !entries.shows { entries.frame -= 1 }
        return entries
    }

    struct Entries: Sequence, IteratorProtocol {
        fileprivate static let rate = 30.0
        fileprivate var frame: Int
        fileprivate let single: Bool
        fileprivate let pace: @Sendable (Date) -> Pace
        private var ended = false

        fileprivate init(frame: Int, single: Bool, pace: @escaping @Sendable (Date) -> Pace) {
            self.frame = frame
            self.single = single
            self.pace = pace
        }

        private var date: Date { Date(timeIntervalSinceReferenceDate: Double(frame) / Self.rate) }
        fileprivate var shows: Bool { frame.isMultiple(of: 2) || pace(date) == .quick }

        mutating func next() -> Date? {
            guard !ended else { return nil }
            ended = single
            if !shows { frame += 1 }
            defer { frame += 1 }
            return date
        }
    }
}
