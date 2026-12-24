import Foundation
import Testing

@testable import chewy

struct MealFlowTests {
    private let fruit = evidence(["яблоко"], .vegetablesFruit)

    // MARK: Entry

    @Test func firstPhotoBringsDayAndCoinsOnce() {
        var camp = CampSave()
        let reward = camp.startDraft(photos("meal"), at: moment(5))
        #expect(reward?.coins == 11)
        #expect(reward?.meal == camp.draft?.id)
        #expect(camp.days == ["2026-12-05"])
        #expect(camp.startDraft(photos("chicken"), at: moment(5)) == nil)
        camp.submitDraft(photos("meal", "meal"), at: moment(5, 12, 5))
        #expect(camp.coins == 11)
        #expect(camp.rewards.count == 1)
        #expect(camp.draft == nil)
        #expect(camp.meals.map(\.id) == [reward?.meal])
        #expect(camp.meals[0].input.photos.count == 2)
    }
    @Test func sentAfterMidnightStaysOnTheDayOfTheFirstPhoto() {
        var camp = CampSave()
        _ = camp.startDraft(photos("meal"), at: moment(5, 23, 58))
        camp.submitDraft(photos("meal"), at: moment(6, 0, 4))
        camp.accept(fruit, for: camp.request(of: camp.meals[0].id))
        #expect(camp.meals[0].day == "2026-12-05")
        #expect(camp.days == ["2026-12-05"])
        #expect(camp.stages(on: "2026-12-05")[.vegetablesFruit] == 1)
        #expect(camp.stages(on: "2026-12-06")[.vegetablesFruit] == 0)
    }
    @Test func entryWithoutPhotosIsNotSent() {
        var camp = CampSave()
        _ = camp.startDraft(photos("meal"), at: moment(5))
        camp.submitDraft(MealInput(), at: moment(5))
        #expect(camp.meals.isEmpty)
        #expect(camp.draft != nil)
    }

    // MARK: Answers

    @Test func answerCountsInTheDayOfTheMeal() throws {
        var camp = CampSave()
        let first = camp.add(at: moment(5, 9)), second = camp.add(at: moment(5, 13))
        #expect(camp.stages(on: "2026-12-05")[.vegetablesFruit] == 0)
        // The later meal may be answered first.
        camp.accept(evidence(["огурец", "помидор", "перец"], .vegetablesFruit), for: camp.request(of: second))
        camp.accept(fruit, for: camp.request(of: first))
        let late = try #require(camp.meal(second)?.accepted), early = try #require(camp.meal(first)?.accepted)
        #expect([late.before, late.after].map { $0[.vegetablesFruit] } == [0, 1])
        #expect([early.before, early.after].map { $0[.vegetablesFruit] } == [1, 2])
        #expect(camp.meals(on: "2026-12-05").map(\.id) == [second, first])
        #expect(camp.meal(first)?.isNew == true)
        camp.markSeen(first)
        #expect(camp.meal(first)?.isNew == false)
    }
    @Test func correctionReplacesTheContributionInsteadOfAdding() throws {
        var camp = CampSave()
        let id = camp.add(at: moment(5))
        camp.accept(fruit, for: camp.request(of: id))
        camp.markSeen(id)
        camp.revise(id, with: photos("chicken"), at: moment(5, 13))
        #expect(camp.stages(on: "2026-12-05")[.vegetablesFruit] == 1, "the previous answer is still shown")
        #expect(camp.meal(id)?.isReady == false)
        camp.accept(evidence(["курица"], .protein), for: camp.request(of: id))
        let result = try #require(camp.meal(id)?.accepted)
        #expect(result.before[.vegetablesFruit] == 1)
        #expect(result.after == [.protein: 1, .fiberRichCarbs: 0, .unsaturatedFats: 0, .vegetablesFruit: 0])
        #expect(camp.stages(on: "2026-12-05") == result.after)
        #expect(camp.meal(id)?.isNew == true)
        #expect(camp.coins == 11, "a correction brings no coins")
    }
    @Test func lateAnswersChangeNothing() {
        var camp = CampSave()
        let corrected = camp.add(at: moment(5)), cancelled = camp.add(at: moment(5)), deleted = camp.add(at: moment(5))
        let late = [corrected, cancelled, deleted].map { camp.request(of: $0) }
        camp.revise(corrected, with: photos("breakfast"), at: moment(5))
        camp.cancelPending(cancelled)
        camp.removeMeal(deleted)
        let before = camp
        for request in late {
            camp.markSent(request, job: "late")
            camp.markUndelivered(request)
            camp.markFailed(request, .timeout)
            camp.accept(fruit, for: request)
        }
        #expect(camp == before)
        #expect(camp.meals.map(\.id) == [corrected])
        #expect(camp.coins == 33, "coins stay after cancelling and deleting")
    }
    @Test func photosWithoutFoodKeepThePreviousAnswer() {
        var camp = CampSave()
        let id = camp.add(at: moment(5))
        camp.accept(evidence(.nonFood, []), for: camp.request(of: id))
        #expect(camp.meal(id)?.accepted == nil)
        #expect(camp.meal(id)?.pending?.state == .notFood)
        camp.retry(id, at: moment(5))
        #expect(camp.meal(id)?.pending?.state == .notFood, "only a correction helps")
        camp.revise(id, with: photos("meal"), at: moment(5))
        camp.accept(fruit, for: camp.request(of: id))
        camp.revise(id, with: photos("chicken"), at: moment(5))
        camp.accept(evidence(.nonFood, []), for: camp.request(of: id))
        #expect(camp.stages(on: "2026-12-05")[.vegetablesFruit] == 1)
    }

    // MARK: Repeating and cancelling

    /// Nobody looks at the photos while they are on their way, and the entry says so.
    @Test(.english) func photosAreSentBeforeTheyAreLookedAt() {
        var camp = CampSave()
        let id = camp.add(at: moment(5))
        #expect(camp.meal(id)?.status == "Sending your photos")
        #expect(camp.meal(id)?.mark == "antenna")
        camp.markUndelivered(camp.request(of: id))
        #expect(camp.meal(id)?.status == "Waiting for a connection")
        camp.markSent(camp.request(of: id), job: "job")
        #expect(camp.meal(id)?.status == "Looking at your meal")
        #expect(camp.meal(id)?.mark == "lens")
        camp.accept(evidence(["нут"], .protein), for: camp.request(of: id))
        camp.revise(id, with: photos("chicken"), at: moment(5, 13))
        #expect(camp.meal(id)?.status == "Sending the update")
        camp.markSent(camp.request(of: id), job: "job")
        #expect(camp.meal(id)?.status == "Updating the meal")
    }
    /// Neither waiting for the person's word nor for the next day is a problem of the connection.
    @Test(.english) func whatWaitsSaysForWhat() {
        var camp = CampSave()
        let id = camp.add(at: moment(5)), key = camp.request(of: id)
        camp.hold()
        #expect(camp.meal(id)?.status == "Waiting for your OK")
        #expect(camp.meal(id)?.issue?.title == "Nom Diaries needs your OK")
        #expect(camp.meal(id)?.remedy == .allow)
        #expect(camp.meal(id)?.mark == "question")
        camp.markUndelivered(key)
        camp.markPostponed(key, until: moment(6, 0))
        camp.markDelivered(key, of: id, job: "job")
        camp.retry(id, at: moment(5))
        #expect(camp.meal(id)?.pending?.state == .needsConsent, "only the person's word moves it")

        camp.allow(Consent(partner: nil, date: moment(5)))
        #expect(camp.meal(id)?.status == "Sending your photos")
        #expect(camp.request(of: id) == key, "the server gets the same request it never saw")
        camp.markPostponed(key, until: moment(6, 0))
        #expect(camp.meal(id)?.status == "Will be sent tomorrow")
        #expect(camp.meal(id)?.issue?.title == "That’s it for today")
        #expect(camp.meal(id)?.remedy == nil, "it leaves by itself")
        camp.retry(id, at: moment(5))
        #expect(camp.meal(id)?.pending?.state == .postponed(until: moment(6, 0)))
        camp.markUndelivered(key)
        #expect(camp.meal(id)?.remedy == .retry)
    }
    @Test func undeliveredRequestKeepsItsKey() {
        var camp = CampSave()
        let id = camp.add(at: moment(5)), key = camp.request(of: id)
        camp.markUndelivered(key)
        #expect(camp.meal(id)?.pending?.hasProblem == true)
        camp.retry(id, at: moment(5))
        #expect(camp.request(of: id) == key)
        #expect(camp.meal(id)?.pending?.state == .waitingToSend(offline: false))
    }
    @Test(arguments: [Submission.Failure.error, .timeout])
    func failedAnalysisIsRepeatedAsANewRequest(_ reason: Submission.Failure) {
        var camp = CampSave()
        let id = camp.add(at: moment(5)), key = camp.request(of: id)
        camp.markSent(key, job: "1")
        camp.retry(id, at: moment(5))
        #expect(camp.request(of: id) == key, "a running analysis is not repeated")
        camp.markFailed(key, reason)
        camp.retry(id, at: moment(5))
        #expect(camp.request(of: id) != key)
        #expect(camp.meal(id)?.pending?.attempt == 2)
        #expect(camp.meal(id)?.pending?.state == .waitingToSend(offline: false))
    }
    /// The name from the analysis is not sent back as the person's own, so a correction may name nothing.
    @Test func aCorrectionWithoutANameKeepsTheTitle() {
        var camp = CampSave()
        let id = camp.add(ownPhotos(), at: moment(5))
        camp.accept(fruit, for: camp.request(of: id))
        #expect(camp.meal(id)?.title == fruit.dishName)
        camp.revise(id, with: ownPhotos(), at: moment(5))
        #expect(camp.meal(id)?.title == fruit.dishName, "until the new answer")
        var named = ownPhotos()
        named.name = "Суп"
        camp.revise(id, with: named, at: moment(5))
        #expect(camp.meal(id)?.title == "Суп")
    }
    @Test func cancellingACorrectionReturnsThePreviousAnswer() {
        var camp = CampSave()
        let id = camp.add(at: moment(5))
        camp.accept(fruit, for: camp.request(of: id))
        let answer = camp.meal(id)?.accepted?.evidence
        camp.revise(id, with: photos("chicken"), at: moment(5))
        camp.cancelPending(id)
        #expect(camp.meal(id)?.accepted?.evidence == answer)
        #expect(camp.meal(id)?.isReady == true)
        #expect(camp.meal(id)?.isNew == false)
        camp.cancelPending(id)
        #expect(camp.meals.count == 1, "an accepted meal is deleted, not cancelled")
    }
}
