import Foundation
import Testing

@testable import chewy

struct CampStoreTests {
    private let store: CampStore
    private let legacy: URL
    init() throws {
        let folder = URL.temporaryDirectory.appending(path: "camp-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        legacy = folder.appending(path: "old.json")
        store = CampStore(url: folder.appending(path: "new/camp.json"), legacyURL: legacy)
    }

    @Test func emptyWithoutFiles() throws {
        #expect(try store.load() == CampSave())
        #expect(!FileManager.default.fileExists(atPath: store.url.path))
    }
    @Test func everyStateSurvivesARelaunch() throws {
        var camp = CampSave()
        let ids = (0..<7).map { camp.add(photos("meal", "chicken"), at: moment(5, 9 + $0)) }
        camp.accept(evidence(["нут"], .protein), for: camp.request(of: ids[0]))
        camp.markSent(camp.request(of: ids[1]), job: "job/1")
        camp.markUndelivered(camp.request(of: ids[2]))
        camp.markFailed(camp.request(of: ids[3]), .timeout)
        camp.accept(evidence(.nonFood, []), for: camp.request(of: ids[4]))
        camp.markPostponed(camp.request(of: ids[5]), until: moment(6, 0))
        camp.allow(Consent(partner: .gemini, date: moment(5)))
        camp.sharesUsage = false
        camp.dressesIcon = false
        _ = camp.startDraft(photos("breakfast"), at: moment(6))
        camp.firstDays = FirstDays(invited: true)
        camp.reminder = Reminder(choice: .on, minute: 1170)
        try store.write(camp)
        #expect(try store.load() == camp)

        camp.disallow()
        #expect(camp.consent == nil && camp.withdrawals == [.everything])
        for id in [ids[1], ids[2], ids[5], ids[6]] { #expect(camp.meal(id)?.pending?.state == .needsConsent) }
        #expect(camp.meal(ids[3])?.pending?.state == .failed(reason: .timeout), "nobody waits for this one")
        try store.write(camp)
        #expect(try store.load() == camp)
    }
    @Test(arguments: ["", "{", "{\"version\": 2}", "{\"version\": \(CampSave.currentVersion + 1), \"meals\": []}"])
    func unreadableFileIsAnErrorAndStays(_ content: String) throws {
        try store.write(CampSave())
        try Data(content.utf8).write(to: store.url)
        try fixture("LegacyCamp").write(to: legacy)
        #expect(throws: (any Error).self) { try store.load() }
        #expect(try Data(contentsOf: store.url) == Data(content.utf8))
    }

    @Test func campOfVersionTwoIsReadAndWrittenInTheCurrentFormat() throws {
        var camp = CampSave()
        _ = camp.add(photos("meal", "chicken"), at: moment(5))
        try store.write(camp)
        let current = try String(decoding: Data(contentsOf: store.url), as: UTF8.self)
        let old = current.replacingOccurrences(of: "\"version\":\(CampSave.currentVersion)", with: "\"version\":2")
        #expect(old != current)
        try Data(old.utf8).write(to: store.url)

        let loaded = try store.load()
        #expect(loaded == camp)
        #expect(loaded.meals[0].input.photos.map(\.demoKey) == ["meal", "chicken"])
        try store.write(loaded)
        let written = try String(decoding: Data(contentsOf: store.url), as: UTF8.self)
        #expect(written.contains("\"version\":\(CampSave.currentVersion)"))
        #expect(!written.contains("\"version\":2"))
    }
    @Test func campIsNewUntilAnyFileOfItExists() throws {
        #expect(store.isNew)
        try fixture("LegacyCamp").write(to: legacy)
        #expect(!store.isNew, "the first version of the save is a camp too")
        try FileManager.default.removeItem(at: legacy)
        #expect(store.isNew)
        try store.write(CampSave())
        #expect(!store.isNew)
        #expect(CampStore(url: store.url).isNew == false)
    }
    @Test func campOfVersionThreeGainsNothingToTakeBack() throws {
        var camp = CampSave()
        _ = camp.add(photos("meal"), at: moment(5))
        try store.write(camp)
        let current = try String(decoding: Data(contentsOf: store.url), as: UTF8.self)
        #expect(!current.contains("withdrawals"), "an empty list is not written")
        try Data(current.replacingOccurrences(of: "\"version\":\(CampSave.currentVersion)", with: "\"version\":3").utf8)
            .write(to: store.url)
        #expect(try store.load() == camp)
    }
    /// Up to version 4 the walks and the first looks were named by Russian words.
    @Test func campOfVersionFourIsNamedByIDs() throws {
        var camp = CampSave()
        _ = camp.add(photos("meal"), at: moment(5))
        camp.route = "Сосновая тропа"
        camp.mirror = [
            "Пол": "Девочка", "Оттенок кожи": "Тёмный", "Причёска": "Каре", "Рубашка": "Вереск", "Брюки": "Мох",
            "hair": "curls", "name": "Бублик",
        ]
        var walks = CampExploration()
        walks.progress = ["Тихий берег": 2000, "Сосновая тропа": 400]
        walks.origins = ["Тихий берег": 1, "Сосновая тропа": 3]
        walks.found = ["Тихий берег"]
        walks.seen = ["Тихий берег"]
        walks.equipped = "Тихий берег"
        camp.exploration = walks
        try store.write(camp)
        let current = try String(decoding: Data(contentsOf: store.url), as: UTF8.self)
        try Data(current.replacingOccurrences(of: "\"version\":\(CampSave.currentVersion)", with: "\"version\":4").utf8)
            .write(to: store.url)

        let loaded = try store.load()
        #expect(loaded.version == CampSave.currentVersion)
        #expect(loaded.route == "pine-trail")
        #expect(
            loaded.mirror == [
                "base": "girl", "skin": "deep", "hair": "curls", "shirt": "rose", "trousers": "moss", "name": "Бублик",
            ], "the look chosen later wins, and the name is the person's own")
        #expect(loaded.exploration?.progress == ["quiet-shore": 2000, "pine-trail": 400])
        #expect(loaded.exploration?.origins == ["quiet-shore": 1, "pine-trail": 3])
        #expect(loaded.exploration?.found == ["quiet-shore"])
        #expect(loaded.exploration?.seen == ["quiet-shore"])
        #expect(loaded.exploration?.equipped == "quiet-shore")
        #expect(loaded.meals == camp.meals, "the journal keeps the words it was written in")
        try store.write(loaded)
        #expect(try store.load() == loaded)
    }
    /// The shop sold the hats of the walks, and a bought one could not be worn.
    @Test @MainActor func boughtHatsOfOlderCampsAreFinds() throws {
        var camp = CampSave()
        camp.owned = ["garden-base", "hat-pines"]
        camp.exploration = CampExploration(progress: ["Тихий берег": 2000], found: ["Тихий берег"], seen: [])
        try store.write(camp)
        let current = try String(decoding: Data(contentsOf: store.url), as: UTF8.self)
        try Data(current.replacingOccurrences(of: "\"version\":\(CampSave.currentVersion)", with: "\"version\":4").utf8)
            .write(to: store.url)
        var loaded = try store.load()
        #expect(loaded.exploration?.found == ["quiet-shore", "pine-trail"])
        #expect(loaded.exploration?.seen == ["pine-trail"], "nothing new to tell about a hat that was bought")
        loaded.wearHat("hat-trail")
        #expect(loaded.wornHat == "hat-trail")
        // A hat found later in this version is worn as before, and nobody can buy one any more.
        #expect(CampShopItem.items.filter { $0.finding != nil }.allSatisfy { !$0.isForSale && !$0.owned(CampSave()) })
    }

    // MARK: A camp that does not open

    @Test func campSetAsideKeepsItsFileAndItsPhotos() throws {
        let broken = Data("{broken".utf8), photo = UUID()
        try store.write(CampSave())
        try broken.write(to: store.url)
        try fixture("LegacyCamp").write(to: legacy)
        #expect(store.photos.add(try cameraFile(width: 60, height: 40), as: photo))

        let aside = try store.setAside(at: moment(5))
        #expect(store.isNew)
        #expect(try store.load() == CampSave())
        #expect(try Data(contentsOf: aside.url) == broken)
        #expect(try Data(contentsOf: #require(aside.legacyURL)) == fixture("LegacyCamp"))
        #expect(aside.photos.image(of: photo, side: 60) != nil)
        #expect(aside.url != store.url && aside.photos.folder != store.photos.folder)

        // Another camp that breaks later does not touch the first one.
        try Data("{".utf8).write(to: store.url)
        let later = try store.setAside(at: moment(6))
        #expect(later.url != aside.url)
        #expect(try Data(contentsOf: aside.url) == broken)
    }

    /// Every name the older files could hold leads to something the app still has.
    @Test func everyOlderNameHasAnOption() {
        let catalog = MirrorCatalog.shared
        let older = [
            "Пол": ["Мальчик", "Девочка"],
            "Оттенок кожи": ["Светлый", "Персиковый", "Бронзовый", "Коричневый", "Тёмный"],
            "Причёска": ["Короткие", "Каре", "Кудри"],
            "Рубашка": ["Молочный", "Шалфей", "Глина", "Туман", "Вереск"],
            "Брюки": ["Синий", "Каштан", "Мох", "Графит", "Песок"],
        ]
        for (field, words) in older {
            var seen = Set<String>()
            for word in words {
                var camp = CampSave()
                camp.mirror = [field: word]
                camp.nameByID()
                #expect(camp.mirror.count == 1)
                for (key, option) in camp.mirror {
                    #expect(catalog.options[key]?.contains { $0[0] == option } == true, "\(field): \(word)")
                    seen.insert(option)
                }
            }
            #expect(seen.count == words.count, "\(field)")
        }
    }
    /// The light of the camp could be chosen once. A camp saved with a choice opens as any other.
    @Test func lightChosenEarlierMeansNothing() throws {
        var camp = CampSave()
        camp.coins = 22
        try store.write(camp)
        let current = try String(decoding: Data(contentsOf: store.url), as: UTF8.self)
        let chosen = current.replacingOccurrences(of: "\"coins\":22", with: "\"coins\":22,\"lighting\":\"night\"")
        #expect(chosen != current)
        try Data(chosen.utf8).write(to: store.url)
        #expect(try store.load() == camp)
    }
    @Test func whatWasTakenBackSurvivesARelaunch() throws {
        var camp = CampSave()
        let accepted = camp.add(photos("meal"), at: moment(5)), deleted = camp.add(photos("chicken"), at: moment(5))
        camp.accept(evidence(["нут"], .protein), for: camp.request(of: accepted))
        camp.revise(accepted, with: photos("breakfast"), at: moment(5, 13))
        camp.markSent(camp.request(of: accepted), job: "job-7")
        camp.cancelPending(accepted)
        camp.removeMeal(deleted)
        camp.removeMeal(deleted)
        #expect(camp.withdrawals == [.cancel(job: "job-7"), .forget(meal: deleted)])
        try store.write(camp)
        var loaded = try store.load()
        #expect(loaded == camp)
        loaded.markTold(.cancel(job: "job-7"))
        loaded.markTold(.forget(meal: deleted))
        #expect(loaded.withdrawals == nil)
    }
    @Test func ownPhotosAreNamedByEveryPartOfAMeal() {
        var camp = CampSave()
        let accepted = ownPhotos(2), corrected = ownPhotos(), waiting = ownPhotos(), started = ownPhotos()
        let first = camp.add(accepted, at: moment(5))
        camp.accept(evidence(["нут"], .protein), for: camp.request(of: first))
        camp.revise(first, with: corrected, at: moment(5, 13))
        _ = camp.add(waiting, at: moment(5, 14))
        _ = camp.add(photos("meal"), at: moment(5, 15))
        _ = camp.startDraft(started, at: moment(5, 16))
        let all = [accepted, corrected, waiting, started].flatMap(\.photos).map(\.id)
        #expect(camp.ownPhotos == Set(all))
        #expect(all.count == 5)

        camp.removeMeal(first)
        camp.draft = nil
        #expect(camp.ownPhotos == Set(waiting.photos.map(\.id)))
    }
    @Test func storeKeepsPhotosNextToTheCamp() {
        #expect(store.photos.folder == store.url.deletingLastPathComponent().appending(path: "camp-photos"))
    }

    // MARK: Version 1

    @Test func oldCampMovesOnceAndStaysAsABackup() throws {
        let original = try fixture("LegacyCamp")
        try original.write(to: legacy)
        var camp = try store.load()
        #expect(try Data(contentsOf: legacy) == original)
        camp.coins += 1
        try store.write(camp)
        #expect(try store.load() == camp, "the old file is not read again")
    }
    @Test func oldBrokenCampIsNotReplaced() throws {
        try Data("{}".utf8).write(to: legacy)
        #expect(throws: (any Error).self) { try store.load() }
        #expect(!FileManager.default.fileExists(atPath: store.url.path))
    }
    @Test func oldCampKeepsProgressAndThings() throws {
        try fixture("LegacyCamp").write(to: legacy)
        let camp = try store.load()
        #expect(camp.version == CampSave.currentVersion)
        #expect(camp.coins == 37)
        #expect(camp.multiplierTenths == 12)
        #expect(camp.days == ["2026-12-14", "2026-12-15", "2026-12-17"])
        #expect(camp.owned == ["garden-base", "flowers", "scenery-01-lake"])
        #expect(camp.garden == "flowers")
        #expect(camp.equipment == ["background": "scenery-01-lake", "starterHat": "hat-beanie"])
        #expect(camp.mirror == ["base": "boy", "skin": "peach", "hair": "short", "shirt": "cream", "trousers": "blue"])
        #expect(camp.route == "quiet-shore")
        #expect(camp.exploration?.found == ["quiet-shore"])
        #expect(camp.exploration?.progress == ["quiet-shore": 2000])
        #expect(camp.exploration?.origins == ["quiet-shore": 1])
        #expect(camp.exploration?.equipped == "quiet-shore")
    }
    @Test func oldDaysLookTheSame() throws {
        try fixture("LegacyCamp").write(to: legacy)
        let camp = try store.load()
        #expect(camp.meals.count == 11)
        // The old build counted 28, 18 + 36 and 36 + 16 for these two meals. The new rules would open
        // the last stage of the plants.
        #expect(
            camp.stages(on: "2026-12-17")
                == [.protein: 1, .fiberRichCarbs: 1, .unsaturatedFats: 0, .vegetablesFruit: 1])
        let lunch = try #require(camp.meals[3].accepted)
        #expect(lunch.contribution.shares[.protein] == .init(amount: 28, sources: ["нут"]))
        #expect(lunch.contribution.rulesVersion == 0)
        #expect(lunch.after == [.protein: 1, .fiberRichCarbs: 0, .unsaturatedFats: 0, .vegetablesFruit: 1])
        #expect(lunch.seen)
        let large = try #require(camp.meals[0].accepted)
        #expect(large.contribution.shares[.protein]?.amount == 35)
        #expect(large.contribution.shares[.unsaturatedFats] == .init(amount: 37.5, sources: ["оливковое масло"]))
        #expect(large.evidence.components.last?.source == .user)
    }
    @Test(.russian) @MainActor func oldAnswersAreDescribedByTheRules() throws {
        try fixture("LegacyCamp").write(to: legacy)
        let meals = try store.load().meals
        #expect(
            meals.prefix(5).map { $0.accepted?.summary.headline } == [
                .varied, .needsDetails, .partial, .varied, .contributes,
            ])
        #expect(meals[0].accepted?.summary.named == ["оливковое масло"])
        #expect(meals[1].accepted?.summary.unclear == ["состав блюда"])
        #expect(meals[2].accepted?.summary.unclear == ["заправка"])
        #expect(meals[2].status == "Частичный разбор просмотрен")
        #expect(
            meals.prefix(5).map(\.title) == [
                "Овощи с гарниром", "Каша с сиропом", "Овсянка с ягодами", "Овощи с гарниром", "Овсянка с ягодами",
            ])
    }
    @Test func oldUnfinishedRequestsContinue() throws {
        try fixture("LegacyCamp").write(to: legacy)
        let meals = try store.load().meals
        #expect(
            meals.map { $0.pending?.state } == [
                nil, nil, nil, nil, nil, .waitingToSend(offline: false), .waitingToSend(offline: false),
                .waitingToSend(offline: true), .failed(reason: .error), .failed(reason: .timeout), .notFood,
            ])
        #expect(meals[5].accepted != nil)
        #expect(meals[5].input.notes == "Соус отдельно")
        #expect(meals.dropFirst(6).allSatisfy { $0.accepted == nil })
    }
}
