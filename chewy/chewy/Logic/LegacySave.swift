import Foundation

/// Version 1 of the save, `chewy-story-v1.json`. Its meals were bundled examples with authored amounts.
nonisolated struct LegacySave: Decodable {
    nonisolated struct Supply: Decodable {
        let amount: Double
        let source: String
        init(from decoder: Decoder) throws {
            var values = try decoder.unkeyedContainer()
            amount = try values.decode(Double.self)
            source = try values.decode(String.self)
        }
    }
    nonisolated struct Assessment: Decodable {
        let tone: String
        let supplies: [CampMetric: Supply]?
    }
    nonisolated struct Draft: Decodable {
        let photos: [String]
        let name, notes: String
        let portion: Int
        var input: MealInput {
            MealInput(
                photos: photos.map { MealPhoto(id: UUID(), demoKey: $0) }, name: name, notes: notes,
                portion: Portion.allCases.indices.contains(portion) ? Portion.allCases[portion] : .regular)
        }
    }
    nonisolated struct Record: Decodable {
        let id: UUID
        let day: String
        let created: Date
        let submitted: Draft
        let due: Date?
        let accepted: Draft?
        let assessment: Assessment?
        let before, after: [CampMetric: Int]
        let reply: DemoReply?
        let seen: Bool

        private var pending: Submission? {
            let state: Submission.State
            switch (due, reply) {
            case (.some, _): state = .waitingToSend(offline: false)
            case (nil, .offline): state = .waitingToSend(offline: true)
            case (nil, .error): state = .failed(reason: .error)
            case (nil, .timeout): state = .failed(reason: .timeout)
            case (nil, .notFood): state = .notFood
            default: return nil
            }
            return Submission(id: UUID(), input: submitted.input, createdAt: created, state: state)
        }
        /// Past days look as they did: amounts and stages are copied, not counted again.
        private var result: AcceptedResult? {
            guard let input = accepted?.input, let assessment else { return nil }
            let supplies = assessment.supplies ?? [:]
            let shares = supplies.map { metric, supply in
                (
                    metric.direction,
                    Contribution.Share(
                        amount: supply.amount * GameConfig.portionFactor(input.portion), sources: [supply.source])
                )
            }
            func stages(_ values: [CampMetric: Int]) -> Stages {
                Stages(uniqueKeysWithValues: values.map { ($0.key.direction, $0.value) })
            }
            let partial = assessment.tone == "unknown" && !supplies.isEmpty
            return AcceptedResult(
                submission: UUID(), input: input, evidence: DemoAnalyzer.evidence(for: input, partial: partial),
                contribution: Contribution(shares: .init(uniqueKeysWithValues: shares), rulesVersion: 0),
                before: stages(before), after: stages(after), seen: seen || pending != nil)
        }
        var meal: Meal {
            Meal(
                id: id, firstPhotoAt: created, day: day, timeZone: TimeZone.current.identifier,
                accepted: result, pending: pending)
        }
    }

    let records: [Record]
    let coins, multiplierTenths: Int
    let days, owned: [String]
    let garden: String
    let equipment: [String: String]?
    let lighting: String?
    let mirror: [String: String]
    let route: String?
    let exploration: CampExploration?

    func migrated() -> CampSave {
        var save = CampSave()
        save.meals = records.map(\.meal)
        save.coins = coins
        save.multiplierTenths = multiplierTenths
        save.days = days
        save.owned = owned
        save.garden = garden
        save.equipment = equipment
        save.lighting = lighting
        save.mirror = mirror
        save.route = route
        save.exploration = exploration
        save.nameByID()
        save.keepBoughtHats()
        return save
    }
}
