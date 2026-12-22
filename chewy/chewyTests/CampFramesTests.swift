import Foundation
import Testing

@testable import chewy

/// What moves in the camp draws on the same moments, whenever it appeared, and no oftener than it has to.
struct CampFramesTests {
    /// A second of the year 2026; the frames are counted from the beginning of 2001.
    private let now = 819_000_000.0

    private func frames(_ schedule: CampFrames, from start: Double, count: Int) -> [Double] {
        schedule.entries(from: Date(timeIntervalSinceReferenceDate: start), mode: .normal).prefix(count)
            .map(\.timeIntervalSinceReferenceDate)
    }

    @Test func viewsThatAppearApartDrawTogether() {
        let first = frames(CampFrames(), from: now + 0.004, count: 90)
        #expect(frames(CampFrames(), from: now + 0.021, count: 90) == first)
        #expect(Set(first).isSuperset(of: frames(CampFrames(), from: now + 1.013, count: 30)))
        #expect(abs(first[89] - first[0] - 89.0 / 30) < 1e-6)
    }

    @Test func calmFramesAreEverySecondQuickOne() {
        for start in [0, 0.034, 0.049, 0.99] {
            let quick = Set(frames(CampFrames(.quick), from: now + start - 1, count: 200))
            let calm = frames(CampFrames(.calm), from: now + start, count: 60)
            #expect(quick.isSuperset(of: calm))
            #expect(abs(calm[59] - calm[0] - 59.0 / 15) < 1e-6)
        }
    }

    @Test func theFirstFrameIsTheOneOnTheScreenNow() {
        for start in [0, 0.0332, 0.0334, 0.0668, 123_456.789] {
            let quick = frames(CampFrames(), from: now + start, count: 1)[0]
            #expect(quick <= now + start + 1e-6 && now + start - quick < 1.0 / 30 + 1e-6)
            let calm = frames(CampFrames(.calm), from: now + start, count: 1)[0]
            #expect(calm <= now + start + 1e-6 && now + start - calm < 1.0 / 15 + 1e-6)
        }
    }

    @Test func aViewIsQuickOnlyWhileItHasTo() {
        // Quick in the second of three seconds.
        let blink = Date(timeIntervalSinceReferenceDate: now + 1)
        let schedule = CampFrames { date in (0..<1).contains(date.timeIntervalSince(blink)) ? .quick : .calm }
        let shown = frames(schedule, from: now, count: 60)
        #expect(shown.filter { $0 < now + 1 }.count == 15)
        #expect(shown.filter { $0 >= now + 1 && $0 < now + 2 }.count == 30)
        #expect(shown.filter { $0 >= now + 2 && $0 < now + 3 }.count == 15)
        #expect(zip(shown, shown.dropFirst()).allSatisfy { $0 < $1 })
    }

    @Test func aPauseLeavesOneFrame() {
        for pace in [CampFrames.Pace.quick, .calm] {
            #expect(frames(CampFrames(pace, paused: true), from: now + 0.5, count: 10).count == 1)
            // The dimmed screen of a phone at rest keeps still too.
            let dimmed = CampFrames(pace).entries(from: Date(timeIntervalSinceReferenceDate: now), mode: .lowFrequency)
            #expect(dimmed.prefix(10).map { $0 }.count == 1)
        }
    }

    @Test func onlyFiresAndArrivalsNeedQuickFrames() {
        func pace(_ name: String) -> CampFrames.Pace? { VectorArt.named(name)?.pace }
        for name in ["v1-campfire-2", "v1-kettle-fire-1", "v1-tripod-pot-2", "v1-flatbread-hearth-1", "v1-vegetable-spit-2"] {
            #expect(pace(name + "-motion") == .quick, "\(name)")
        }
        for name in ["v1-tent-2", "v1-tomato-bed-1", "v1-provisions-shelf-2", "v1-pet-pet", "v1-paper-lantern-1"] {
            #expect(pace(name + "-motion") == .calm, "\(name)")
        }
        #expect(pace("v1-tent-2-arrive") == .quick)
        for stop in StoryDesign.current.stops.indices {
            #expect(pace(JourneyAir.drawing(ofStop: stop)) == .calm, "\(stop)")
        }
    }
}
