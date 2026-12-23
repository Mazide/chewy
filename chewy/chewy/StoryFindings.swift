import SwiftUI

/// What the walks brought: a page of the journal with the thing itself. Trying it on shows Chewy in it.
struct StoryFindings: View {
    @Environment(CampNavigation.self) private var nav
    @Environment(CampSession.self) private var session
    @State private var selection: String?
    @State private var preview = false
    var body: some View {
        let e = session.exploration
        let route = selection ?? e.found.last
        JournalPage {
            BackChip(label: "Back") { if preview { preview = false } else { nav.back() } }
            Spacer()
        } sheet: {
            VStack(spacing: 10) {
                if let route {
                    let item = CampExploration.item(route)
                    Group {
                        if preview { StoryHero(session.save, tryingHat: route) } else { Art("hat-" + item.asset) }
                    }
                    .frame(maxWidth: .infinity).frame(height: preview ? 230 : 132).accessibilityHidden(true)
                    Text(item.name).campHeading(22)
                    if !preview {
                        Text(
                            route == CampExploration.routes[0]
                                ? "A bucket hat from the quiet shore. A little reminder of the water and the adventure."
                                : "A hat from the trail among the pines. Just right for heading to new places."
                        )
                        .font(.subheadline).multilineTextAlignment(.center).foregroundStyle(Color.campInk.opacity(0.8))
                        if e.found.count > 1 {
                            HStack(spacing: 8) {
                                ForEach(e.found, id: \.self) { found in
                                    tile(found, chosen: found == route, worn: e.equipped == found)
                                }
                            }.padding(.top, 4)
                        }
                    }
                } else {
                    // An empty print: the place where the first thing will be.
                    Art(StyleV1.icon("backpack")).frame(width: 74, height: 74).padding(16)
                        .background(Color.campCard)
                        .overlay { Rectangle().strokeBorder(Color.campRim.opacity(0.35), lineWidth: 1) }
                        .rotationEffect(.degrees(-3)).padding(.vertical, 8).accessibilityHidden(true)
                    Text("Finds will show up here").campHeading(20)
                    Text("There are things nearby worth taking along.")
                        .font(.subheadline).multilineTextAlignment(.center).foregroundStyle(Color.campInk.opacity(0.8))
                }
            }.frame(maxWidth: .infinity)
        } actions: {
            VStack(spacing: 8) {
                if let route {
                    if preview {
                        HStack(spacing: 10) {
                            CampButton(title: "Not this time") { preview = false }
                            CampButton(title: "Wear it", primary: true) { if wear(route) { preview = false } }
                        }
                    } else if e.equipped == route {
                        CampButton(title: "Take the hat off") { _ = wear(nil) }
                    } else {
                        CampButton(title: "Try it on", primary: true) { preview = true }
                    }
                }
                if !preview, session.followsActivity {
                    CampButton(
                        title: route == nil ? "Explore the area" : "Back to the area", primary: route == nil,
                        icon: StyleV1.icon("map")
                    ) {
                        if nav.path.dropLast().last == .vicinity { nav.back() } else { nav.open(.vicinity) }
                    }
                }
            }
        }
        .clearing(!preview)
        .foregroundStyle(Color.campInk).buttonStyle(.plain)
        .onAppear { session.markFindingsSeen() }
    }

    /// Puts the hat on, or takes it off with `nil`. The icon on the Home Screen follows.
    private func wear(_ route: String?) -> Bool {
        guard session.equip(route) else { return false }
        HomeIcon.show(session.save.homeIcon)
        return true
    }

    /// A found thing among the others. The check marks the one Chewy wears; under the name, where it was found.
    private func tile(_ found: String, chosen: Bool, worn: Bool) -> some View {
        let hat = CampExploration.item(found)
        return Button {
            selection = found
        } label: {
            VStack(spacing: 3) {
                Art("hat-" + hat.asset).frame(height: 44)
                Text(hat.name).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.8)
                Text(CampExploration.name(of: found)).font(.caption2).foregroundStyle(Color.campInk.opacity(0.7))
            }
            .padding(8).frame(maxWidth: .infinity)
            .background(chosen ? Color.campSage : Color.campCard, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.campRim.opacity(chosen ? 0.7 : 0.25), lineWidth: chosen ? 1.5 : 1)
            }
            .overlay(alignment: .topTrailing) { if worn { CheckBadge().offset(x: 4, y: -4) } }
        }
        .accessibilityLabel(hat.name).accessibilityValue(
            worn ? .localized("On Chewy") : CampExploration.name(of: found)
        )
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
