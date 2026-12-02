import SwiftUI

extension Color {
    fileprivate init(mirror rgb: Int) {
        self.init(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }
    fileprivate static let linen = Color(mirror: 0xfbf6e7)
    fileprivate static let mirrorEdge = Color(mirror: 0xc9bca0)
    fileprivate static let mirrorPine = Color(mirror: 0x325644)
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
    @State private var showHat = true
    @FocusState private var editingName: Bool
    private let catalog = MirrorCatalog.shared

    init(save: CampSave) {
        _look = State(initialValue: save.mirrorChoices)
        _hat = State(initialValue: save.wornHat)
        _name = State(initialValue: save.mirror["name"] ?? "")
        _stick = State(initialValue: save.equipment?["prop"] == "prop-stick")
    }
    private var portrait: Bool { ["face", "hair", "eyewear", "hats"].contains(tab) }
    private var ownedHats: [String] { (session.save.exploration?.found ?? []).map(CampSave.findingHat) }

    private func apply() {
        if session.change({ save in
            save.mirror = look
            save.mirror["name"] = name.trimmingCharacters(in: .whitespacesAndNewlines)
            var gear = save.equipment ?? [:]
            gear["prop"] = stick && save.owned.contains("prop-stick") ? "prop-stick" : nil
            gear["outfit"] =
                ["topStyle", "bottomStyle", "shoes"].allSatisfy { look[$0] == "trail" } ? "outfit-trail" : nil
            save.equipment = gear
            save.wearHat(hat)
        }) {
            nav.back()
        }
    }

    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.width < 360 || geo.size.height < 650
            let gutter: CGFloat = compact ? 16 : 20
            let available = geo.size.height - (compact ? 200 : 169)
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Button(action: nav.back) {
                        Image(systemName: "arrow.left").frame(width: 43, height: 43)
                            .background(Color(mirror: 0xe7c98d), in: Circle()).overlay(
                                Circle().strokeBorder(Color.mirrorEdge))
                    }.accessibilityLabel("В лагерь")
                    Text("Зеркало").campHeading(26)
                    Spacer()
                }.padding(.horizontal, gutter).frame(height: 55)
                reflection.frame(height: max(94, available * (compact ? 0.495 : 0.55)))
                tabs(compact: compact)
                ScrollView {
                    VStack(alignment: .leading, spacing: compact ? 8 : 12) {
                        switch tab {
                        case "body":
                            choices("base", "Туловище", compact)
                            palette("skin", "Оттенок кожи")
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Имя друга").font(.footnote.bold())
                                TextField("Чуви", text: $name).focused($editingName)
                                    .accessibilityLabel("Имя друга").textInputAutocapitalization(.words)
                                    .onChange(of: name) { if name.count > 24 { name = String(name.prefix(24)) } }
                                    .submitLabel(.done).onSubmit { editingName = false }
                                    .padding(.horizontal, 12).frame(height: 44).campPanel(
                                        Color(mirror: 0xfffaf0), radius: 9)
                            }
                        case "face": choices("face", "Детали лица", compact)
                        case "hair": choices("hair", "Причёска", compact)
                        case "eyewear": choices("eyewear", "Очки и монокли", compact)
                        case "hats": choices("headwear", "Головной убор", compact)
                        case "top":
                            choices("topStyle", "Верхняя одежда", compact)
                            palette("shirt", "Цвет верха")
                            if session.save.owned.contains("prop-stick") {
                                Toggle("Палочка с зефиром", isOn: $stick).font(.subheadline)
                            }
                        case "bottom":
                            choices("bottomStyle", "Фасон", compact)
                            palette("trousers", "Цвет низа")
                        default: choices("shoes", "Пара обуви", compact)
                        }
                    }.padding(.horizontal, gutter).padding(.vertical, compact ? 8 : 14)
                }.id(tab).background(Color.linen)
                VStack(spacing: 0) {
                    Divider()
                    HStack(spacing: 10) {
                        Button(action: nav.back) {
                            Text("Отмена").frame(width: (geo.size.width - gutter * 2 - 10) / 2.55, height: 46)
                                .contentShape(Rectangle())
                        }
                        CampButton(title: "Готово", primary: true, height: 46, action: apply)
                    }.font(.subheadline).padding(.horizontal, gutter).padding(.top, compact ? 6 : 9).padding(.bottom, 2)
                }.background(Color.linen)
            }.foregroundStyle(Color(mirror: 0x354736))
                .background(alignment: .top) {
                    ZStack(alignment: .top) {
                        LinearGradient(
                            colors: [Color(mirror: 0xe7e8d4), Color(mirror: 0xf3ead2), .linen],
                            startPoint: .top, endPoint: .bottom)
                        Image(decorative: "world-forest").resizable().scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height * 0.40, alignment: .top)
                            .clipped().opacity(0.15).mask(
                                LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom))
                    }.ignoresSafeArea()
                }
        }.background(Color.linen.ignoresSafeArea()).buttonStyle(.plain)
    }

    private var reflection: some View {
        GeometryReader { g in
            let w = min(
                g.size.width * (portrait ? 0.87 : 0.76), g.size.height * (portrait ? 1.32 : 0.80), portrait ? 294 : 244)
            let h = min(g.size.height - 17, portrait ? min(258, g.size.width * 0.76) : 362)
            VStack(spacing: 2) {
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
                }.clipShape(MirrorFrame()).overlay(MirrorFrame().stroke(Color(mirror: 0xac815a), lineWidth: 7))
                    .overlay(MirrorFrame().stroke(Color(mirror: 0x70563e), lineWidth: 1).padding(-3.5))
                    .frame(width: w - 7, height: h - 15)
                RoundedRectangle(cornerRadius: 3).fill(Color(mirror: 0xb9956b)).overlay(
                    RoundedRectangle(cornerRadius: 3).strokeBorder(Color(mirror: 0x765c42))
                )
                .frame(width: w * 1.10, height: 7)
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func tabs(compact: Bool) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 1), count: compact ? 4 : 8), spacing: 0) {
            ForEach(catalog.categories, id: \.first) { row in
                Button {
                    tab = row[0]
                    showHat = true
                    editingName = false
                } label: {
                    let layout = compact ? AnyLayout(HStackLayout(spacing: 4)) : AnyLayout(VStackLayout(spacing: 3))
                    layout {
                        MirrorVector(keys: ["tab/" + row[0]]).frame(width: compact ? 16 : 20, height: compact ? 16 : 20)
                        Text(row[1]).font(.system(size: 11, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    }.frame(maxWidth: .infinity, minHeight: compact ? 44 : 48)
                        .background(
                            tab == row[0] ? Color(mirror: 0xdbe6d4) : .clear, in: RoundedRectangle(cornerRadius: 10)
                        )
                        .contentShape(Rectangle())
                }.accessibilityLabel(row[1]).accessibilityAddTraits(tab == row[0] ? .isSelected : [])
            }
        }.padding(.horizontal, compact ? 5 : 8).padding(.vertical, compact ? 2 : 5)
            .background(Color.linen).clipShape(UnevenRoundedRectangle(topLeadingRadius: 19, topTrailingRadius: 19))
            .overlay(UnevenRoundedRectangle(topLeadingRadius: 19, topTrailingRadius: 19).strokeBorder(Color.mirrorEdge))
    }

    private func items(_ field: String) -> [[String]] {
        let options = catalog.options[field] ?? []
        if field == "headwear" {
            return options.filter { !["hat-trail", "hat-bucket"].contains($0[0]) || ownedHats.contains($0[0]) }
        }
        if session.save.owned.contains("outfit-trail"),
            let name = ["topStyle": "Походная куртка", "bottomStyle": "Походные брюки", "shoes": "Походные ботинки"][
                field]
        {
            return options + [["trail", name]]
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

    private func choices(_ field: String, _ title: String, _ compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 5 : 9) {
            HStack {
                Text(title).campHeading(compact ? 17 : 20)
                Spacer()
                if field == "hair" && hat != "none" {
                    Toggle("Показать шляпу", isOn: $showHat).font(.caption.bold()).fixedSize()
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(items(field), id: \.first) { row in
                    let key = row[0]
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
                            MirrorVector(keys: [tile(field, key)]).frame(maxWidth: 84).frame(height: compact ? 41 : 62)
                            Text(row[1]).font(.system(size: 12, weight: .semibold)).multilineTextAlignment(.center)
                        }.padding(.horizontal, 4).padding(.vertical, 7).frame(maxWidth: .infinity)
                            .frame(minHeight: compact ? 76 : 96)
                            .background(
                                selected ? Color(mirror: 0xe6eedb) : Color(mirror: 0xf5eedb),
                                in: RoundedRectangle(cornerRadius: 13)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 13).strokeBorder(
                                    selected ? .mirrorPine : Color(mirror: 0xd4c7a9), lineWidth: selected ? 2 : 1)
                            )
                            .overlay(alignment: .topTrailing) { if selected { mark.padding(4) } }
                    }.accessibilityLabel(row[1]).accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    private var mark: some View {
        Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
            .frame(width: 17, height: 17).background(Color.mirrorPine, in: Circle())
    }
    private func palette(_ field: String, _ title: String) -> some View {
        let items = catalog.options[field]!
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title).font(.footnote.bold())
                Spacer()
                Text(items.first { $0[0] == look[field] }?[1] ?? "").font(.caption)
            }
            HStack(spacing: 4) {
                ForEach(items, id: \.first) { row in
                    let active = row[0] == look[field]
                    Button {
                        look[field] = row[0]
                    } label: {
                        Circle().fill(Color(mirror: Int(row[2].dropFirst(), radix: 16)!))
                            .overlay(Circle().strokeBorder(Color.mirrorEdge)).frame(width: 32, height: 32)
                            .frame(width: 44, height: 44).contentShape(Circle())
                            .overlay { if active { Circle().strokeBorder(Color.mirrorPine, lineWidth: 2) } }
                            .overlay(alignment: .bottomTrailing) { if active { mark } }
                    }.accessibilityLabel("\(title): \(row[1])").accessibilityAddTraits(active ? .isSelected : [])
                }
            }
        }
    }
}
