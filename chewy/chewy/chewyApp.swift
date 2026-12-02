import SwiftUI

enum CampPage: Hashable {
    case journal(String?)
    case capture
    case record(UUID)
    case backpack, mirror, path, vicinity, findings
}

struct CampMoment {
    let id = UUID()
    let metric: String
    let title: String
    let image: String
    let message: String
}

@Observable final class CampNavigation {
    var path: [CampPage] = []
    var locatedMetric: String?
    var returnPath: [CampPage] = []
    var moment: CampMoment?
    func open(_ page: CampPage) {
        locatedMetric = nil
        moment = nil
        path.append(page)
    }
    func back() { if !path.isEmpty { path.removeLast() } }
    func camp() {
        path = []
        locatedMetric = nil
        moment = nil
    }
    func camp(after record: CampRecord, session: CampSession, announce: Bool) {
        camp()
        guard announce, record.ready, record.day == session.today, let meal = record.accepted else { return }
        let stages = CampSession.stages(session.entries(record.day))
        let components = session.campComponents
        let change = components.filter {
            record.before[$0.metric] != record.after[$0.metric] && record.after[$0.metric] == stages[$0.metric]
        }
        let supplies = record.assessment?.supplies ?? [:]
        let candidates = change.isEmpty ? components.filter { supplies[$0.metric] != nil } : change
        guard let c = candidates.max(by: { (supplies[$0.metric]?.amount ?? 0) < (supplies[$1.metric]?.amount ?? 0) })
        else { return }
        let before = record.before[c.metric] ?? 0
        let after = record.after[c.metric] ?? 0
        let message =
            after != stages[c.metric]
            ? "Вклад блюда"
            : before == after ? "Та же стадия · " + c.states[after] : c.states[before] + " → " + c.states[after]
        moment = CampMoment(
            metric: c.metric, title: c.name + " · " + meal.title, image: c.image(stages[c.metric] ?? 0),
            message: message)
    }
    func locate(_ metric: String) {
        moment = nil
        returnPath = path
        path = []
        locatedMetric = metric
    }
}

@main
struct chewyApp: App {
    @Namespace private var mirrorTransition
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @State private var session = CampSession()
    @State private var navigation = CampNavigation()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            NavigationStack(path: $navigation.path) {
                StoryCampView(mirrorTransition: mirrorTransition)
                    .navigationDestination(for: CampPage.self) { page in
                        Group {
                            switch page {
                            case .journal(let day): CampJournal(archivedDay: day)
                            case .capture: StoryCamera(onExit: navigation.back)
                            case .record(let id): MealRecordView(id: id)
                            case .backpack: StoryBackpack()
                            case .mirror:
                                if reducedMotion { StoryMirror(save: session.save) }
                                else { StoryMirror(save: session.save).navigationTransition(.zoom(sourceID: "camp-hero", in: mirrorTransition)) }
                            case .path: StoryPath()
                            case .vicinity: StoryVicinity()
                            case .findings: StoryFindings()
                            }
                        }.toolbar(.hidden, for: .navigationBar)
                    }
                    .toolbar(.hidden, for: .navigationBar)
            }
            .environment(session).environment(navigation)
            .environment(\.locale, CampCalendar.russian)
            .tint(Color.campPine).foregroundStyle(Color.campInk).preferredColorScheme(.light)
            .alert(
                "Лагерь", isPresented: Binding(get: { session.error != nil }, set: { if !$0 { session.error = nil } })
            ) {
                Button("Закрыть") {}
            } message: {
                Text(session.error ?? "")
            }
            .task(id: phase) {
                guard phase == .active else { return }
                while !Task.isCancelled {
                    session.refresh()
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }
    }
}
