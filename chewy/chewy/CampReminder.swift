import SwiftUI
import UserNotifications

/// Keeps the reminders of the phone as the plan says.
final class ReminderCenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderCenter()
    private let phone = UNUserNotificationCenter.current()
    /// A tap on a reminder brought the person here.
    private var tapped = false
    /// Tells about the tap once.
    func takeTap() -> Bool {
        defer { tapped = false }
        return tapped
    }

    /// Whether the phone lets reminders through. `nil`: the person has not been asked yet.
    func isAllowed() async -> Bool? {
        switch await phone.notificationSettings().authorizationStatus {
        case .notDetermined: nil
        case .denied: false
        default: true
        }
    }
    /// The question of the system. It is asked once; after that only Settings change the answer.
    func ask() async -> Bool { (try? await phone.requestAuthorization(options: [.alert, .sound])) ?? false }

    /// Replaces the reminders on the phone with those of the plan. What has already come is taken away:
    /// the person is here.
    func follow(_ plan: ReminderPlan) async {
        phone.removeAllPendingNotificationRequests()
        phone.removeAllDeliveredNotifications()
        for day in plan.days {
            guard let moment = plan.moment(on: day), !Task.isCancelled else { return }
            let note = UNMutableNotificationContent()
            note.body = plan.text
            note.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: moment, repeats: false)
            try? await phone.add(UNNotificationRequest(identifier: "reminder-" + day, content: note, trigger: trigger))
        }
    }

    // The system waits for both answers on the main thread. The `async` forms of these methods answer from
    // another one, and a tap on a reminder ended the app.

    /// Someone who is already in the camp needs no call.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler answer: @escaping (UNNotificationPresentationOptions) -> Void
    ) { DispatchQueue.main.async { answer([]) } }
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler answer: @escaping () -> Void
    ) {
        DispatchQueue.main.async {
            self.tapped = true
            answer()
        }
    }
}

/// The reminder on the page of today: a question after the first result, then a line with its time.
struct ReminderRow: View {
    @Environment(CampSession.self) private var session
    @Environment(\.scenePhase) private var phase
    @State private var editing = false
    /// The phone does not let reminders through: they are off in Settings.
    @State private var blocked = false

    var body: some View {
        Group {
            if let reminder = session.save.reminder {
                Button {
                    editing = true
                } label: {
                    HStack(spacing: 8) {
                        CampIcon("camera").frame(width: 26, height: 26)
                        Text("Photo reminder").font(.subheadline.bold())
                        Spacer(minLength: 0)
                        Text(state(reminder)).font(.footnote.weight(.semibold)).opacity(0.75)
                        CampIcon("pencil").frame(width: 20, height: 20)
                    }
                    .frame(minHeight: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Photo reminder").accessibilityValue(state(reminder))
            } else {
                question
            }
        }
        .sheet(isPresented: $editing) { FittedSheet { ReminderSheet(blocked: $blocked) } }
        // Settings may have changed while the app was away.
        .task(id: phase) { blocked = await ReminderCenter.shared.isAllowed() == false }
    }

    private func state(_ reminder: Reminder) -> String {
        switch reminder.choice {
        case .on: blocked ? .localized("Off in Settings") : CampCalendar.time(minute: reminder.minute)
        case .later, .off: .localized("Off")
        }
    }

    private var question: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                CampIcon("camera").frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Want a photo reminder?").campHeading(17)
                    Text("Pick a good time for the next get-together.").font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 10) {
                CampButton(title: "Later") { _ = session.setReminder(.later) }
                CampButton(title: "Set it up", primary: true) { editing = true }
            }
        }
        .padding(12)
        .background(Color.campCard, in: RoundedRectangle(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.campRim.opacity(0.35), lineWidth: 1) }
    }
}

/// The time of the reminder. The first time the system asks for the permission after it.
private struct ReminderSheet: View {
    @Environment(CampSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Binding var blocked: Bool
    @State private var time = Date.now
    @State private var asking = false

    private var isOn: Bool { session.save.reminder?.choice == .on }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Text("When would you like a reminder?").campHeading(20).fixedSize(horizontal: false, vertical: true)
                Spacer()
                BackChip(label: "Close", close: true) { dismiss() }
            }
            if blocked {
                Text("Notifications from Nom Diaries are off in Settings. Turn them on there, and the reminder will work.")
                    .fixedSize(horizontal: false, vertical: true)
                CampButton(title: "Open Settings", primary: true) {
                    if let settings = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(settings) }
                }
            } else {
                DatePicker("Reminder time", selection: $time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel).labelsHidden().frame(maxWidth: .infinity)
                Text("It comes once a day and skips the days that already have a photo.")
                    .fixedSize(horizontal: false, vertical: true)
                CampButton(title: "Save", primary: true) { save() }.disabled(asking)
            }
            if isOn {
                CampButton(title: "Turn off") { if session.setReminder(.off) { dismiss() } }
            }
        }
        .font(.subheadline).foregroundStyle(Color.campInk).buttonStyle(.plain)
        .padding(20).padding(.top, 8).frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            let minute = session.save.reminder?.minute ?? GameConfig.reminderTime
            time = Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: .now) ?? .now
        }
    }

    private func save() {
        let minute = CampCalendar.minute(time)
        asking = true
        Task {
            var allowed = await ReminderCenter.shared.isAllowed()
            if allowed == nil { allowed = await ReminderCenter.shared.ask() }
            asking = false
            blocked = allowed == false
            // Kept either way: once Settings let it through, the reminder comes without another word.
            if session.setReminder(.on, at: minute), !blocked { dismiss() }
        }
    }
}
