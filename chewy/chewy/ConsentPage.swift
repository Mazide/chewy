import SwiftUI

/// Where the photos of the meals go, how long they stay there, and the person's word about it. It opens before
/// the first photo leaves the phone, and later from the menu of the camp to take the word back.
/// Its words are promises. The server keeps them (`server/app.py`); when their meaning changes,
/// `Consent.currentVersion` grows and everybody is asked again.
struct ConsentPage: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    @State private var stopping = false

    var body: some View {
        let given = session.needsConsent ? nil : session.save.consent
        JournalPage {
            BackChip(label: "Back", action: nav.back)
            Spacer()
        } sheet: {
            VStack(alignment: .leading, spacing: 16) {
                Text(
                    !session.sendsMeals
                        ? "Privacy"
                        : given == nil ? "May Nom Diaries send your meal photos for analysis?" : "Your photos and privacy"
                )
                .campHeading(22).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                if session.sendsMeals { facts }
                if session.canCount { counts }
                if let policy = BuildSetup.current.policy {
                    Link(destination: policy) {
                        Text("Privacy policy").font(.footnote.bold()).underline().frame(minHeight: 44)
                    }
                }
                if let given {
                    Text("You said yes on \(given.date.formatted(Self.day)).").font(.footnote).opacity(0.75)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        } actions: {
            if session.needsConsent {
                VStack(spacing: 10) {
                    CampButton(title: "I agree", primary: true, icon: StyleV1.icon("check")) {
                        if session.giveConsent() { nav.back() }
                    }
                    CampButton(title: "Not now", action: nav.back)
                }
            } else if given != nil {
                CampButton(title: "Stop sending photos") { stopping = true }
            }
        }
        .foregroundStyle(Color.campInk).buttonStyle(.plain)
        .alert("Stop sending photos?", isPresented: $stopping) {
            Button("Cancel", role: .cancel) {}
            Button("Stop and delete", role: .destructive) {
                guard session.withdrawConsent() else { return }
                // At once: the person may be about to leave.
                Task { await session.sync() }
                nav.back()
            }
        } message: {
            Text(
                "Everything you’ve sent will be deleted from the server, and new meals won’t be analyzed until you allow it again. Your journal and your camp stay as they are."
            )
        }
    }

    @ViewBuilder private var facts: some View {
        fact(
            "photos", "What’s sent",
            "Your meal photos, the name, notes and portion you add, the time and time zone, the app’s language, and a random ID for this iPhone. Location data is removed from the photos first."
        )
        fact("lens", "Who sees them", audience)
        fact(
            "trash", "How long they’re kept",
            "The server deletes everything after \(Consent.keepDays) days. Your journal stays on this iPhone.")
        fact(
            "back", "If you change your mind",
            "Tap the name of the place at camp, then Privacy. Everything you’ve sent will be deleted from the server.")
        Text("Please keep people and documents out of the picture.")
            .font(.footnote.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
    }
    private var counts: some View {
        Toggle(isOn: Binding(get: { session.sharesUsage }, set: { session.shareUsage($0) })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Help make Nom Diaries better").font(.subheadline.bold())
                // SwiftUI measures Russian with hyphens, then draws it in a column too narrow for them, and the last
                // words are cut off. English typesetting has no hyphens; a localized key ignores it, a string does not.
                Text(
                    String.localized(
                        "Nom Diaries counts visits, meals sent (how many photos and what portion) and purchases under a random ID, along with the app version, language and region. The photos themselves, foods and names are never part of it."
                    )
                )
                .typesettingLanguage(.init(languageCode: .english))
                .font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
        }.tint(.campPine)
    }
    private var audience: LocalizedStringResource {
        guard let partner = session.partner else {
            return "An AI on the Nom Diaries server. Nobody else gets them."
        }
        return
            "The Nom Diaries server and \(partner.name), an AI that recognizes the food. It may keep a copy for a limited time to check for misuse."
    }
    private static let day = Date.FormatStyle(date: .long, time: .omitted, locale: Language.locale)

    private func fact(_ icon: String, _ title: LocalizedStringResource, _ text: LocalizedStringResource) -> some View {
        HStack(alignment: .top, spacing: 12) {
            CampIcon(icon).frame(width: 30, height: 30).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold())
                Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
        }.accessibilityElement(children: .combine)
    }
}
