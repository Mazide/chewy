import SwiftUI
import UserNotifications

enum CampPage: Hashable {
    case journal(String?)
    case capture
    case record(UUID)
    case backpack, mirror, path, vicinity, findings, consent
}

struct CampMoment {
    let id = UUID()
    let direction: Direction
    let title: String
    /// The drawing of the piece now, and of the stage the meal found it at, if it took a step.
    let image: String
    var was: String?
    let message: String
}

@Observable final class CampNavigation {
    var path: [CampPage] = []
    var located: Direction?
    var returnPath: [CampPage] = []
    var moment: CampMoment?
    func open(_ page: CampPage) {
        located = nil
        moment = nil
        path.append(page)
    }
    func back() { if !path.isEmpty { path.removeLast() } }
    /// Opens a page in the place of the one on top, in one step: a page that comes while another is still
    /// leaving gets lost.
    func replace(with page: CampPage) {
        located = nil
        moment = nil
        path = path.dropLast() + [page]
    }
    func camp() {
        path = []
        located = nil
        moment = nil
    }
    func camp(after meal: Meal, session: CampSession, announce: Bool) {
        camp()
        guard announce, meal.isReady, meal.day == session.today, let result = meal.accepted else { return }
        let stages = session.save.stages(on: meal.day)
        let components = session.campComponents
        let change = components.filter {
            let after = result.after[$0.direction]
            return result.before[$0.direction] != after && after == stages[$0.direction]
        }
        let shares = result.contribution.shares
        let candidates = change.isEmpty ? components.filter { shares[$0.direction] != nil } : change
        guard
            let c = candidates.max(by: {
                (shares[$0.direction]?.amount ?? 0) < (shares[$1.direction]?.amount ?? 0)
            })
        else { return }
        let before = result.before[c.direction] ?? 0
        let after = result.after[c.direction] ?? 0
        let message: String =
            after != stages[c.direction]
            ? .localized("Added by this meal")
            : before == after
                ? .localized("Same stage · \(c.states[after])") : c.states[before] + " → " + c.states[after]
        moment = CampMoment(
            direction: c.direction, title: c.name + " · " + result.title, image: c.drawing(stages[c.direction] ?? 0),
            was: after == stages[c.direction] && before != after ? c.drawing(before) : nil, message: message)
    }
    func locate(_ direction: Direction) {
        moment = nil
        returnPath = path
        path = []
        located = direction
    }
}

@main
struct chewyApp: App {
    @Namespace private var mirrorTransition
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @State private var session = CampSession.launch()
    @State private var navigation = CampNavigation()
    @Environment(\.scenePhase) private var phase
    init() { UNUserNotificationCenter.current().delegate = ReminderCenter.shared }

    /// The reminders are planned anew at every visit and whenever the camp changes what they depend on.
    private struct ReminderUpdate: Equatable {
        let plan: ReminderPlan
        let visiting: Bool
    }
    var body: some Scene {
        WindowGroup {
            Group {
                if let trouble = session.trouble {
                    StoryTrouble(trouble: trouble)
                } else if session.save.introduction != nil {
                    // Before the person's own camp: the first meeting with the hero.
                    StoryIntro()
                } else {
                    camp
                }
            }
            .environment(session).environment(navigation)
            // The letters of the camp: rounded everywhere.
            .fontDesign(.rounded)
            .tint(Color.campPine).foregroundStyle(Color.campInk).preferredColorScheme(.light)
            .alert(
                "Camp", isPresented: Binding(get: { session.error != nil }, set: { if !$0 { session.error = nil } })
            ) {
                Button("Close") {}
            } message: {
                Text(session.error ?? "")
            }
            .task(id: phase) {
                // Control Centre and the app switcher only cover the app: the visit goes on.
                if phase == .background { session.leave() }
                guard phase == .active else { return }
                session.enter()
                while !Task.isCancelled {
                    session.refresh()
                    try? await Task.sleep(for: .seconds(1))
                    // By now a tap on the reminder has arrived too, if that was what opened the app.
                    let source: UsageEvent.Source = ReminderCenter.shared.takeTap() ? .push : .direct
                    guard !session.counted else { continue }
                    session.countVisit(from: source, notified: await ReminderCenter.shared.isAllowed() == true)
                }
            }
            .task(id: ReminderUpdate(plan: session.reminderPlan, visiting: phase == .active)) {
                // A camp that does not open says nothing about the reminders.
                guard phase == .active, session.trouble == nil else { return }
                await ReminderCenter.shared.follow(session.reminderPlan)
            }
            // The icon on the Home Screen follows every hat and look the person puts on, wherever it happens.
            .onChange(of: session.save.homeIcon) { _, icon in HomeIcon.show(icon) }
            // The person has asked for an analysis nobody may send yet. The page lies over the one they are on.
            .onChange(of: session.asksConsent) {
                guard session.asksConsent else { return }
                session.asksConsent = false
                if navigation.path.last != .consent { navigation.open(.consent) }
            }
            // Apart from the clock: a slow upload must not stop it.
            .task(id: phase) {
                guard phase == .active else { return }
                while !Task.isCancelled {
                    await session.sync()
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }
    }

    /// Back from the camera, or on to the question about the photos that have just been taken.
    private func leaveCamera() {
        guard session.asksConsent else { return navigation.back() }
        session.asksConsent = false
        navigation.replace(with: .consent)
    }

    private var camp: some View {
        NavigationStack(path: $navigation.path) {
            StoryCampView(mirrorTransition: mirrorTransition)
                .navigationDestination(for: CampPage.self) { page in
                    Group {
                        switch page {
                        case .journal(let day): CampJournal(archivedDay: day)
                        case .capture: MealCapture(leftover: session.leftover, onExit: leaveCamera)
                        case .record(let id): MealRecordView(id: id)
                        case .backpack: StoryBackpack()
                        case .mirror:
                            if reducedMotion { StoryMirror(save: session.save) }
                            else { StoryMirror(save: session.save).navigationTransition(.zoom(sourceID: "camp-hero", in: mirrorTransition)) }
                        case .path: StoryPath()
                        case .vicinity: StoryVicinity()
                        case .findings: StoryFindings()
                        case .consent: ConsentPage()
                        }
                    }.toolbar(.hidden, for: .navigationBar)
                }
                .toolbar(.hidden, for: .navigationBar)
        }
    }
}
