import SwiftUI

extension Color {
    fileprivate init(mirror rgb: Int) {
        self.init(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }
    /// The outline of the drawings of the style.
    fileprivate static let mirrorInk = Color(mirror: 0x24241b)
}

private struct MirrorFrame: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: 0, y: h * 0.30))
        p.addCurve(
            to: CGPoint(x: w * 0.46, y: 0), control1: CGPoint(x: 0, y: h * 0.135), control2: CGPoint(x: w * 0.206, y: 0)
        )
        p.addLine(to: CGPoint(x: w * 0.54, y: 0))
        p.addCurve(
            to: CGPoint(x: w, y: h * 0.30), control1: CGPoint(x: w * 0.794, y: 0), control2: CGPoint(x: w, y: h * 0.135)
        )
        p.addLine(to: CGPoint(x: w, y: h - 13))
        p.addQuadCurve(to: CGPoint(x: w - 14, y: h), control: CGPoint(x: w, y: h))
        p.addLine(to: CGPoint(x: 14, y: h))
        p.addQuadCurve(to: CGPoint(x: 0, y: h - 13), control: CGPoint(x: 0, y: h))
        p.closeSubpath()
        return p
    }
}

struct StoryMirror: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    @State private var tab = "body"
    @State private var look: [String: String]
    @State private var hat: String
    @State private var name: String
    @State private var stick: Bool
    @State private var onIcon: Bool
    @State private var showHat = true
    @FocusState private var editingName: Bool
    private let catalog = MirrorCatalog.shared

    init(save: CampSave) {
        _look = State(initialValue: save.mirrorChoices)
        _hat = State(initialValue: save.wornHat)
        _name = State(initialValue: save.mirror["name"] ?? "")
        _stick = State(initialValue: save.equipment?["prop"] == "prop-stick")
        _onIcon = State(initialValue: save.dressesIcon != false)
    }
    private var portrait: Bool { ["face", "hair", "eyewear", "hats"].contains(tab) }
    private var ownedHats: [String] { (session.save.exploration?.found ?? []).map(CampSave.findingHat) }

    /// What is chosen here, put on.
    private func dress(_ save: inout CampSave) {
        save.mirror = look
        save.mirror["name"] = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var gear = save.equipment ?? [:]
        gear["prop"] = stick && save.owned.contains("prop-stick") ? "prop-stick" : nil
        gear["outfit"] =
            ["topStyle", "bottomStyle", "shoes"].allSatisfy { look[$0] == "trail" } ? "outfit-trail" : nil
        save.equipment = gear
        save.wearHat(hat)
        save.dressesIcon = onIcon ? nil : false
    }
    private func apply() {
        guard session.change(dress) else { return }
        nav.back()
        // Even when nothing is new here: on another phone, or after an update, the icon may still be the main one.
        HomeIcon.show(session.save.homeIcon)
    }

    /// What the page is and, where the system can change it, the icon. Beside large letters only its picture fits.
    private func title(namingIcon: Bool) -> some View {
        HStack(spacing: 8) {
            Text("Mirror").campHeading(18).lineLimit(1).minimumScaleFactor(0.5)
                .padding(.horizontal, 12).frame(minHeight: 44)
                .foregroundStyle(Color.campDockInk).campSticker(.campDock, radius: 14, edge: 2)
            Spacer(minLength: 0)
            if UIApplication.shared.supportsAlternateIcons { iconChip(named: namingIcon) }
        }
    }
    /// The icon of the app as “Done” will leave it on the Home Screen. A tap keeps the main one, whatever Chewy wears.
    private func iconChip(named: Bool) -> some View {
        var save = session.save
        dress(&save)
        return Button {
            onIcon.toggle()
        } label: {
            HStack(spacing: 8) {
                if named { Text("App icon").font(.subheadline.bold()).lineLimit(1) }
                Image(uiImage: UIImage(named: save.portrait) ?? UIImage()).resizable().frame(width: 36, height: 36)
                    .clipShape(RoundedRectangle(cornerRadius: 8.5, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        if onIcon { CheckBadge().scaleEffect(0.7).offset(x: 9, y: -9) }
                    }
            }
            .padding(.leading, named ? 12 : 6).padding(.trailing, 6).frame(minHeight: 44)
            .foregroundStyle(Color.campDockInk).campSticker(.campDock, radius: 14, edge: 2)
        }
        .accessibilityLabel("Same look on the app icon").accessibilityAddTraits(onIcon ? .isSelected : [])
        // Voice Control listens for the words on the button.
        .accessibilityInputLabels(["App icon"])
    }

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.width < 360 || geo.size.height < 650
            // What the chips, the actions and the gaps leave to the mirror and the sheet.
            let room = max(0, geo.size.height - 150)
            ZStack {
                // The mirror hangs over the camp as it stands: nothing moves behind the reflection.
                CampLandscape(cast: false).environment(\.scenePhase, .inactive).ignoresSafeArea()
                Color.black.opacity(0.34).ignoresSafeArea()
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        BackChip(label: "Back to camp", action: nav.back)
                        ViewThatFits(in: .horizontal) {
                            title(namingIcon: true)
                            title(namingIcon: false)
                        }
                    }
                    reflection.frame(height: max(94, room * (compact ? 0.44 : 0.5)))
                    sheet(compact: compact)
                    HStack(spacing: 10) {
                        CampButton(title: "Cancel", action: nav.back)
                        CampButton(title: "Done", primary: true, action: apply)
                    }
                }.padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 8)
            }
        }
        .foregroundStyle(Color.campInk).buttonStyle(.plain)
    }

    private func sheet(compact: Bool) -> some View {
        VStack(spacing: 0) {
            tabs(compact: compact)
            ScrollView {
                VStack(alignment: .leading, spacing: compact ? 9 : 12) {
                    switch tab {
                    case "body":
                        choices("base", "Body type", compact)
                        palette("skin", "Skin tone")
                        HStack(spacing: 10) {
                            Text("Friend’s name").font(.footnote.bold())
                            TextField("Chewy", text: $name).focused($editingName)
                                .accessibilityLabel("Friend’s name").textInputAutocapitalization(.words)
                                .onChange(of: name) { if name.count > 24 { name = String(name.prefix(24)) } }
                                .submitLabel(.done).onSubmit { editingName = false }
                                .padding(.horizontal, 12).frame(minHeight: 44)
                                .background(Color.campCard, in: RoundedRectangle(cornerRadius: 12))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 12)
                                        .strokeBorder(Color.campRim.opacity(0.4), lineWidth: 1.2)
                                }
                        }
                    case "face": choices("face", "Face details", compact)
                    case "hair":
                        if hat != "none" { Toggle("Show the hat", isOn: $showHat).font(.subheadline.bold()) }
                        choices("hair", "Hairstyle", compact)
                    case "eyewear": choices("eyewear", "Glasses and monocles", compact)
                    case "hats": choices("headwear", "Headwear", compact)
                    case "top":
                        choices("topStyle", "Tops", compact)
                        palette("shirt", "Top color")
                        if session.save.owned.contains("prop-stick") {
                            Toggle("Marshmallow stick", isOn: $stick).font(.subheadline.bold())
                        }
                    case "bottom":
                        choices("bottomStyle", "Pants style", compact)
                        palette("trousers", "Pants color")
                    default: choices("shoes", "Pair of shoes", compact)
                    }
                }.padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 12)
            }
            .id(tab).scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .campSticker(.campPaper, radius: 24, edge: 4)
    }

    private var reflection: some View {
        GeometryReader { g in
            let w = min(
                g.size.width * (portrait ? 0.87 : 0.76), g.size.height * (portrait ? 1.32 : 0.80), portrait ? 294 : 244)
            let h = min(g.size.height - 17, portrait ? min(258, g.size.width * 0.76) : 362)
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    LinearGradient(
                        stops: [
                            .init(color: Color(mirror: 0xe3eadc), location: 0.23),
                            .init(color: Color(mirror: 0xf6f7e7), location: 0.234),
                            .init(color: Color(mirror: 0xf6f7e7), location: 0.28),
                            .init(color: Color(mirror: 0xeaf0e1), location: 0.284),
                            .init(color: Color(mirror: 0xdce7d9), location: 0.66),
                            .init(color: Color(mirror: 0xe6eddd), location: 0.665),
                            .init(color: Color(mirror: 0xe6eddd), location: 0.69),
                            .init(color: Color(mirror: 0xdce7d9), location: 0.695),
                        ], startPoint: .topLeading, endPoint: .bottomTrailing)
                    StoryHero(
                        look: look, hat: tab == "hair" && !showHat ? "none" : hat, stick: stick, portrait: portrait
                    )
                    .accessibilityIdentifier("mirror-reflection")
                    .padding(.horizontal, portrait ? 12 : 15).padding(.top, portrait ? 7 : 15).padding(.bottom, 7)
                }
                .clipShape(MirrorFrame())
                // A wooden frame between two lines of ink, as the style draws its things.
                .overlay { MirrorFrame().stroke(Color.mirrorInk, lineWidth: 13) }
                .overlay { MirrorFrame().stroke(Color(mirror: 0xb9793f), lineWidth: 10) }
                .overlay { MirrorFrame().stroke(Color(mirror: 0xd59a5b), lineWidth: 2).padding(-2) }
                .frame(width: w - 10, height: h - 15)
                RoundedRectangle(cornerRadius: 4).fill(Color(mirror: 0xb9793f))
                    .overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(Color.mirrorInk, lineWidth: 1.5) }
                    .frame(width: w * 1.12, height: 11)
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func tabs(compact: Bool) -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: compact ? 4 : 8), spacing: 2
        ) {
            ForEach(catalog.categories, id: \.first) { row in
                let on = tab == row[0]
                Button {
                    tab = row[0]
                    showHat = true
                    editingName = false
                } label: {
                    let layout = compact ? AnyLayout(HStackLayout(spacing: 4)) : AnyLayout(VStackLayout(spacing: 2))
                    layout {
                        CampIcon("look-" + row[0]).frame(width: compact ? 22 : 28, height: compact ? 22 : 28)
                        Text(verbatim: .story(row[1])).font(.system(size: 10.5, weight: .bold)).lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity, minHeight: compact ? 44 : 52)
                    .background(on ? Color.campSage : .clear, in: RoundedRectangle(cornerRadius: 11))
                    .overlay {
                        RoundedRectangle(cornerRadius: 11).strokeBorder(Color.campRim.opacity(on ? 0.55 : 0), lineWidth: 1.2)
                    }
                    .contentShape(Rectangle())
                }.accessibilityLabel(String.story(row[1])).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3).background(Color.campCard, in: RoundedRectangle(cornerRadius: 14))
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.campRim.opacity(0.35), lineWidth: 1) }
        .padding(8)
    }

    private func items(_ field: String) -> [(key: String, name: String)] {
        let options = (catalog.options[field] ?? []).map { (key: $0[0], name: String.story($0[1])) }
        if field == "headwear" {
            return options.filter { !["hat-trail", "hat-bucket"].contains($0.key) || ownedHats.contains($0.key) }
        }
        let trail: [String: LocalizedStringResource] = [
            "topStyle": "Trail jacket", "bottomStyle": "Trail pants", "shoes": "Trail boots",
        ]
        if session.save.owned.contains("outfit-trail"), let name = trail[field] {
            return options + [(key: "trail", name: .localized(name))]
        }
        return options
    }

    private func tile(_ field: String, _ key: String) -> String {
        if key == "trail", let part = ["topStyle": "top", "bottomStyle": "bottom", "shoes": "shoes"][field] {
            return "tile/trail/" + part
        }
        var parts = ["tile", field, key]
        switch field {
        case "base": parts.append(look["skin"]!)
        case "face": parts.append(String(["brown", "deep"].contains(look["skin"]!)))
        case "topStyle": parts += [look["base"]!, look["shirt"]!]
        case "bottomStyle": parts += [look["trousers"]!, String(["sneakers", "slippers"].contains(look["shoes"]!))]
        default: break
        }
        return parts.joined(separator: "/")
    }

    /// The things of a shelf. Its tab has named it already: the title is for VoiceOver.
    private func choices(_ field: String, _ title: LocalizedStringResource, _ compact: Bool) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
            ForEach(items(field), id: \.key) { key, name in
                let selected =
                    field == "face" ? look[key] == "true" : (field == "headwear" ? hat : look[field]) == key
                Button {
                    if field == "headwear" {
                        hat = key
                    } else if field == "face" {
                        look[key] = String(!selected)
                    } else {
                        look[field] = key
                    }
                } label: {
                    VStack(spacing: 4) {
                        MirrorVector(keys: [tile(field, key)]).frame(maxWidth: 84).frame(height: compact ? 41 : 60)
                        Text(name).font(.footnote.bold()).multilineTextAlignment(.center)
                            .lineLimit(2).minimumScaleFactor(0.8)
                    }
                    .padding(.horizontal, 4).padding(.vertical, 7).frame(maxWidth: .infinity)
                    .frame(minHeight: compact ? 76 : 96)
                    .background(selected ? Color.campSage : Color.campCard, in: RoundedRectangle(cornerRadius: 14))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14).strokeBorder(
                            Color.campRim.opacity(selected ? 0.7 : 0.25), lineWidth: selected ? 1.5 : 1)
                    }
                    .overlay(alignment: .topTrailing) { if selected { CheckBadge().padding(3) } }
                }.accessibilityLabel(name).accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain).accessibilityLabel(title)
    }

    /// Paints by their colour alone; their names are for VoiceOver.
    private func palette(_ field: String, _ title: LocalizedStringResource) -> some View {
        HStack(spacing: 4) {
            ForEach(catalog.options[field]!, id: \.first) { row in
                let active = row[0] == look[field]
                Button {
                    look[field] = row[0]
                } label: {
                    Circle().fill(Color(mirror: Int(row[2].dropFirst(), radix: 16)!))
                        .overlay { Circle().strokeBorder(Color.mirrorInk.opacity(0.75), lineWidth: 1.5) }
                        .frame(width: 33, height: 33)
                        .frame(maxWidth: 50, minHeight: 46).contentShape(Rectangle())
                        .overlay { if active { Circle().strokeBorder(Color.campRim, lineWidth: 2).frame(width: 43, height: 43) } }
                        .overlay(alignment: .bottomTrailing) { if active { CheckBadge().scaleEffect(0.85) } }
                }.accessibilityLabel(String.localized(title) + ": " + .story(row[1])).accessibilityAddTraits(
                    active ? .isSelected : [])
            }
        }
    }
}
