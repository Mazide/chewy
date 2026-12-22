import Foundation
import Testing

@testable import chewy

struct ReminderTests {
    private func camp(_ choice: Reminder.Choice = .on, at minute: Int = 18 * 60, photos days: [String] = []) -> CampSave
    {
        var camp = CampSave()
        camp.reminder = Reminder(choice: choice, minute: minute)
        camp.days = days
        return camp
    }

    @Test func nobodyIsRemindedWithoutAsking() {
        #expect(ReminderPlan(for: CampSave(), at: moment(5)).days.isEmpty)
        #expect(ReminderPlan(for: camp(.later), at: moment(5)).days.isEmpty)
        #expect(ReminderPlan(for: camp(.off), at: moment(5)).days.isEmpty)
    }
    @Test func oneReminderADayForAWeekAhead() {
        let plan = ReminderPlan(for: camp(), at: moment(28, 12))
        #expect(
            plan.days == [
                "2026-12-28", "2026-12-29", "2026-12-30", "2026-12-31", "2027-01-01", "2027-01-02", "2027-01-03",
            ])
        #expect(plan.days.count == GameConfig.reminderDays, "whoever stays away longer is left in peace")
        // Its time has passed: the next one comes tomorrow.
        #expect(ReminderPlan(for: camp(), at: moment(28, 18)).days.first == "2026-12-29")
        #expect(ReminderPlan(for: camp(), at: moment(28, 17, 59)).days.first == "2026-12-28")
        #expect(ReminderPlan(for: camp(at: 0), at: moment(28, 0, 1)).days.first == "2026-12-29")
    }
    @Test func aDayWithAPhotoIsLeftAlone() {
        let plan = ReminderPlan(for: camp(photos: ["2026-12-04", "2026-12-05"]), at: moment(5, 9))
        #expect(plan.days.first == "2026-12-06")
        #expect(plan.days.count == GameConfig.reminderDays - 1)
    }
    @Test func theReminderComesByTheClockOfThePhone() throws {
        let plan = ReminderPlan(for: camp(at: 19 * 60 + 5), at: moment(5))
        let time = try #require(plan.moment(on: "2026-12-06"))
        #expect([time.year, time.month, time.day, time.hour, time.minute] == [2026, 12, 6, 19, 5])
        #expect(time.timeZone == nil, "the evening of the place the person is in")
    }
    @Test(.english) func theFriendCallsByName() {
        var camp = camp()
        #expect(ReminderPlan(for: camp, at: moment(5)).text == "Chewy is waiting by the campfire. Stop by?")
        camp.mirror["name"] = "Bagel"
        #expect(ReminderPlan(for: camp, at: moment(5)).text == "Bagel is waiting by the campfire. Stop by?")
    }
    @Test func theClockIsReadInMinutes() {
        #expect(CampCalendar.minute(moment(5, 0, 0)) == 0)
        #expect(CampCalendar.minute(moment(5, 18, 45)) == 18 * 60 + 45)
        #expect(CampCalendar.day("2026-12-31", plus: 1) == "2027-01-01")
        #expect(CampCalendar.day("2026-12-31", plus: 0) == "2026-12-31")
    }
    @Test(.english) func timeIsWrittenAsPeopleReadIt() {
        // The space before PM is a narrow one.
        #expect(CampCalendar.time(minute: 18 * 60).filter { !$0.isWhitespace } == "6:00PM")
        #expect(CampCalendar.time(minute: 9 * 60 + 5).filter { !$0.isWhitespace } == "9:05AM")
    }
}
