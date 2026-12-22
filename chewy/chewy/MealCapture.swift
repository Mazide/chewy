import SwiftUI

/// What the camera button opens. An entry of an earlier day that was never sent is settled first:
/// a photo of today would join it and stay on that day.
struct MealCapture: View {
    @Environment(CampSession.self) private var session
    @Environment(\.scenePhase) private var phase
    let onExit: () -> Void
    @State private var leftover: MealDraft?

    init(leftover: MealDraft?, onExit: @escaping () -> Void) {
        _leftover = State(initialValue: leftover)
        self.onExit = onExit
    }
    var body: some View {
        Group {
            if let leftover {
                LeftoverMeal(draft: leftover, onExit: onExit) { self.leftover = nil }
            } else {
                StoryCamera(continuing: session.save.draft, onExit: onExit)
            }
        }
        // The camera may have stayed open since yesterday. An entry somebody is busy with at midnight goes on.
        .onChange(of: phase) { if phase == .active { leftover = session.leftover } }
    }
}

/// A page about photos that were taken on an earlier day and not sent: send them to the page of that day
/// or remove them. After either the camera opens for a new meal.
private struct LeftoverMeal: View {
    @Environment(CampSession.self) private var session
    let draft: MealDraft
    let onExit: () -> Void
    let onSettled: () -> Void
    @State private var removing = false

    var body: some View {
        JournalPage {
            BackChip(label: "Back", action: onExit)
            Spacer()
        } sheet: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 16) {
                    PhotoStack(photos: draft.input.photos, size: 92)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("This meal hasn’t been sent yet").campHeading(21)
                            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        Text(CampCalendar.label(draft.day)).font(.footnote.weight(.semibold)).opacity(0.75)
                    }
                    Spacer(minLength: 0)
                }
                Text("Send it, and it will go to the page of that day. New photos will be a meal of today.")
                    .font(.subheadline).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
        } actions: {
            VStack(spacing: 10) {
                CampButton(title: "Save and analyze", primary: true, icon: StyleV1.icon("lens")) {
                    if session.submitDraft(draft.input) { settle() }
                }
                CampButton(title: "Remove the photos", icon: StyleV1.icon("trash")) { removing = true }
            }
        }
        .foregroundStyle(Color.campInk).buttonStyle(.plain)
        .alert("Remove these photos?", isPresented: $removing) {
            Button("Keep them", role: .cancel) {}
            Button("Remove", role: .destructive) {
                session.discardDraft()
                if session.save.draft == nil { settle() }
            }
        } message: {
            Text("They haven’t been sent anywhere, so the meal won’t be in the journal. You keep the coins.")
        }
    }
    private func settle() {
        session.closeCamera()
        onSettled()
    }
}
