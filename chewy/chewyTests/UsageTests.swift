import Foundation
import Testing

@testable import chewy

private final class Notebook: UsageLog {
    @MainActor private(set) var allowed: [Bool] = []
    @MainActor private(set) var events: [UsageEvent] = []
    nonisolated func allow(_ allowed: Bool) { MainActor.assumeIsolated { self.allowed.append(allowed) } }
    nonisolated func record(_ event: UsageEvent) { MainActor.assumeIsolated { events.append(event) } }
}

@MainActor struct UsageTests {
    private let store = CampStore(url: URL.temporaryDirectory.appending(path: "camp-\(UUID().uuidString).json"))
    private let notebook = Notebook()
    private func session(introduces: Bool = false) -> CampSession {
        CampSession(store: store, analyzer: DemoAnalyzer(), introduces: introduces, usage: notebook)
    }

    /// `docs/VALIDATION.md` says what is counted, before anybody is.
    @Test func theEventsAreThoseOfThePlan() throws {
        let plan = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "docs/VALIDATION.md")
        let rows = try String(contentsOf: plan, encoding: .utf8).split(separator: "\n").filter { $0.hasPrefix("| `") }
        let events: [UsageEvent] = [
            .appOpen(.direct, named: false, reminded: false), .onboardingDone(example: true),
            .feed(portion: .regular, photos: 1), .shopBuy(zone: "pet"), .themeSwitch("scenery-01-lake"),
        ]
        #expect(rows.count == events.count)
        for event in events {
            let row = try #require(rows.first { $0.hasPrefix("| `\(event.name)` |") }, "\(event.name)")
            for name in event.parameters.keys { #expect(row.contains("`\(name)`"), "\(event.name): \(name)") }
        }
    }
    @Test func theThingsOfTheShopAreOfFourKinds() {
        func kind(_ zone: String) -> String? { UsageEvent.shopBuy(zone: zone).parameters["item_kind"] }
        #expect(["outfit", "hat", "prop"].allSatisfy { kind($0) == "outfit" })
        #expect(["workshop", "provisions", "light", "fuel", "garden"].allSatisfy { kind($0) == "decor" })
        #expect(kind("pet") == "pet" && kind("background") == "theme")
        #expect(Set(CampShopItem.items.compactMap { kind($0.zone) }) == ["outfit", "decor", "pet", "theme"])
    }
    @Test func aVisitIsCountedOnceWithWhatOpenedIt() {
        let session = session()
        session.countVisit(from: .direct)
        #expect(notebook.events.isEmpty, "nobody is here yet")
        session.enter()
        session.countVisit(from: .push, notified: false)
        session.countVisit(from: .direct)
        #expect(notebook.events == [.appOpen(.push, named: false, reminded: false)])
        session.leave()
        session.change { $0.mirror["name"] = "Бублик" }
        #expect(session.setReminder(.on, at: 600))
        session.enter()
        session.countVisit(from: .direct)
        #expect(notebook.events.last == .appOpen(.direct, named: true, reminded: true))
        #expect(notebook.events.count == 2)
        // The name itself is nobody's business.
        #expect(notebook.events.allSatisfy { !$0.parameters.values.contains("Бублик") })
    }
    @Test func theIntroductionAndTheMeals() throws {
        let session = session(introduces: true)
        session.showExample()
        session.finishIntroduction()
        #expect(notebook.events == [.onboardingDone(example: true)])

        var input = photos("meal", "chicken")
        input.portion = .large
        #expect(session.startDraft(input) != nil)
        #expect(notebook.events.count == 1, "photos nobody sent are not a meal")
        #expect(session.submitDraft(input))
        #expect(notebook.events.last == .feed(portion: .large, photos: 2))
        #expect(session.revise(try #require(session.save.meals.first?.id), with: input))
        #expect(notebook.events.count == 2, "a correction is not another meal")
    }
    @Test func thingsAreBoughtAndUsed() throws {
        let session = session()
        let pet = try #require(CampShopItem.items.first { $0.id == "variant-rabbit" })
        let lake = try #require(CampShopItem.items.first { $0.id == "scenery-01-lake" })
        #expect(!session.buy(pet), "there are no coins")
        #expect(notebook.events.isEmpty)
        session.change { $0.coins = 100 }
        #expect(session.buy(pet))
        #expect(session.save.coins == 100 - pet.cost && session.save.owned.contains(pet.id))
        #expect(!session.buy(pet), "it is the person's already")
        #expect(session.use(pet))
        #expect(notebook.events == [.shopBuy(zone: "pet")], "only another scenery is a switch of the theme")
        #expect(session.buy(lake) && session.use(lake))
        #expect(notebook.events.suffix(2) == [.shopBuy(zone: "background"), .themeSwitch("scenery-01-lake")])
        #expect(session.save.equipment?["background"] == lake.id)
    }
    @Test func thePersonCanSayNo() throws {
        let first = session()
        #expect(first.canCount && first.sharesUsage)
        #expect(notebook.allowed == [true])
        first.shareUsage(false)
        #expect(!first.sharesUsage)
        #expect(notebook.allowed == [true, false])
        first.enter()
        first.countVisit(from: .direct)
        #expect(first.startDraft(photos("meal")) != nil && first.submitDraft(photos("meal")))
        #expect(notebook.events.isEmpty)

        let second = session()
        #expect(!second.sharesUsage, "the choice stays")
        #expect(notebook.allowed == [true, false, false])
        second.shareUsage(true)
        second.enter()
        second.countVisit(from: .direct)
        #expect(notebook.events.count == 1)
    }
    @Test func withoutAKeyNothingIsCounted() throws {
        let silent = CampSession(store: store, analyzer: DemoAnalyzer())
        #expect(!silent.canCount && !silent.sharesUsage)
        #expect(UsageCounter(nil) == nil)

        // A camp that cannot be read does not tell what the person has chosen.
        try Data("{broken".utf8).write(to: store.url)
        let unreadable = session()
        #expect(notebook.allowed == [false])
        unreadable.enter()
        unreadable.countVisit(from: .direct)
        #expect(notebook.events.isEmpty)
    }
}
