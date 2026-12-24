import SwiftUI

/// The page a person sees instead of the camp when the saved camp does not open. It says that nothing is lost
/// and has a way out.
struct StoryTrouble: View {
    @Environment(CampSession.self) private var session
    let trouble: CampSession.Trouble
    @State private var startingOver = false

    var body: some View {
        JournalPage {
            VStack(spacing: 12) {
                CampIcon(trouble == .newer ? "star" : "campfire-out").frame(width: 64, height: 64)
                    .accessibilityHidden(true)
                Text(trouble == .newer ? "Time to update Nom Diaries" : "The camp won’t open").campHeading(23)
                    .accessibilityAddTraits(.isHeader)
                Text(
                    trouble == .newer
                        ? "A newer version of the app saved this camp. Update Nom Diaries, and it will open just as you left it."
                        : "Nom Diaries can’t read the saved file. Nothing has been deleted: the file and your photos are still on this iPhone."
                )
                .font(.subheadline).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.center).frame(maxWidth: .infinity)
        } actions: {
            VStack(spacing: 10) {
                CampButton(
                    title: "Try opening it again", primary: true, icon: StyleV1.icon("retry"), action: session.reopen)
                // A newer camp opens after the update. There is nothing to start over.
                if trouble == .unreadable { CampButton(title: "Start a new camp") { startingOver = true } }
            }
        }
        // The camp behind the page is not the person's: neither is the look of the hero.
        .clearing(false)
        .foregroundStyle(Color.campInk).buttonStyle(.plain)
        .alert("Start a new camp?", isPresented: $startingOver) {
            Button("Cancel", role: .cancel) {}
            Button("Start a new camp") {
                session.startOver()
                // In a new camp Chewy is as he comes.
                if session.trouble == nil { HomeIcon.show(session.save.homeIcon) }
            }
        } message: {
            Text("The old file and its photos will be set aside on this iPhone. Chewy will start from the beginning.")
        }
    }
}
