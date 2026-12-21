import Foundation
import Testing

@testable import chewy

/// The routine of the story, piece by piece: `RoutineCases.json` is written from `camp-routine.js`.
struct CampRoutineTests {
    struct Case: Decodable {
        let phase, shelter: String
        let stages: CampRoutine.Stages
        let activities: [String]
        let first: String
        /// The activity a tap on each piece asks for; a piece that is not built for it is left out.
        let chosen: [String: String]
    }

    @Test func theAppKeepsTheRoutineOfTheStory() throws {
        let cases = try JSONDecoder().decode([Case].self, from: fixture("RoutineCases"))
        #expect(cases.count >= 100)
        for item in cases {
            #expect(
                CampRoutine.activities(phase: item.phase, stages: item.stages, shelter: item.shelter) == item.activities,
                "\(item.phase) \(item.shelter) \(item.stages)")
            #expect(CampRoutine.next(phase: item.phase, stages: item.stages, shelter: item.shelter, after: nil) == item.first)
            for piece in ["garden", "fire", "supplies", "shelter", "pet"] {
                #expect(
                    CampRoutine.chosen(piece, phase: item.phase, stages: item.stages, shelter: item.shelter)
                        == item.chosen[piece], "\(piece) \(item.phase) \(item.shelter) \(item.stages)")
            }
        }
    }

    @Test func aRoutineOnlyUsesWhatIsBuilt() {
        let bare = CampRoutine.Stages()
        for phase in CampPhase.allCases.map(\.rawValue) {
            for activity in CampRoutine.activities(phase: phase, stages: bare, shelter: "tent") {
                #expect(["water", "pet"].contains(activity), "\(phase) \(activity)")
            }
        }
        let built = CampRoutine.Stages(shelter: 2, fire: 2, supplies: 2, garden: 2)
        #expect(CampRoutine.next(phase: "night", stages: built, shelter: "tent", after: "warm") == "sleep")
        #expect(CampRoutine.next(phase: "night", stages: built, shelter: "tent", after: "pet") == "warm")
        #expect(CampRoutine.length(of: "sleep") == 15 && CampRoutine.length(of: "rest") == 10.5)
        #expect(CampRoutine.length(of: "water") == 6.2)
    }
}
