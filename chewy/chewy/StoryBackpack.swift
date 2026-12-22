import SwiftUI

struct CampShopItem: Identifiable {
    let id, name, description, zone: String
    let cost: Int
    var component: StoryDesign.Component?
    var image: String?
    var finding: String?

    static let items: [Self] = {
        let design = StoryDesign.current
        let gardens = design.gardens.map {
            Self(id: $0.id, name: $0.name, description: $0.description, zone: "garden", cost: $0.cost)
        }
        // The camp starts with its own pieces; every other look costs coins.
        let base = Set(design.components.map(\.id))
        let gear = (design.components.filter { $0.zone != "garden" } + design.alternatives).map { c in
            Self(
                id: c.id, name: c.name, description: c.states.joined(separator: " · "), zone: c.zone,
                cost: base.contains(c.id) ? 0 : 5, component: c)
        }
        var extras = [Self]()
        func add(
            _ id: String, _ name: String, _ zone: String, _ image: String, cost: Int = 5, finding: String? = nil,
            description: String = ""
        ) {
            extras.append(
                Self(
                    id: id, name: name, description: description, zone: zone, cost: cost, image: image,
                    finding: finding))
        }
        add("light-none", .localized("No light"), "light", StyleV1.piece("lantern", 0), cost: 0)
        for light in design.lights {
            add(light.id, light.name, "light", StyleV1.piece(light.id, StoryDesign.Light.stage), description: light.pose)
        }
        add("pet-base", .localized("Hedgehog"), "pet", "camp-pet", cost: 0)
        let pets: [(String, LocalizedStringResource)] = [
            ("rabbit", "Bunny"), ("duckling", "Duckling"), ("frog", "Frog"), ("capybara", "Capybara"),
            ("piglet", "Piglet"),
        ]
        for (slug, name) in pets {
            add("variant-" + slug, .localized(name), "pet", "variant-" + slug)
        }
        add("world-auto", .localized("Along the route"), "background", "world-forest", cost: 0)
        let sceneries: [(String, LocalizedStringResource)] = [
            ("01-lake", "Quiet Lake"), ("02-grove", "Golden Grove"), ("03-meadow", "Blooming Meadow"),
            ("04-coast", "Seashore"), ("05-alpine", "Mountain Valley"), ("06-desert", "Desert"),
            ("07-beach", "Sandy Beach"), ("08-conifers", "Pine Forest"),
        ]
        for (slug, name) in sceneries {
            add("scenery-" + slug, .localized(name), "background", "scenery-" + slug)
        }
        add("variant-quiet-lake", .localized("Living Lake"), "background", "variant-quiet-lake")
        var biomes = Set<String>()
        for stop in design.stops where biomes.insert(stop.biome).inserted {
            add("world-" + stop.biome, .localized("\(stop.place) · trail"), "background", "world-" + stop.biome)
        }
        add("hat-none", .localized("No hat"), "hat", "camp-hero", cost: 0)
        for route in CampExploration.routes {
            let hat = CampExploration.item(route)
            add("hat-" + hat.asset, hat.name, "hat", "hat-" + hat.asset, finding: route)
        }
        add("outfit-base", .localized("Everyday outfit"), "outfit", "camp-hero", cost: 0)
        add("outfit-trail", .localized("Trail outfit"), "outfit", "gear-trail-none")
        add("prop-none", .localized("Empty hands"), "prop", "camp-hero", cost: 0)
        add("prop-stick", .localized("Marshmallow stick"), "prop", "gear-camp-stick")
        return gardens + gear + extras
    }()
    /// The shelf of the backpack where the things of a zone lie.
    nonisolated static func shelf(_ zone: String) -> String {
        switch zone {
        case "workshop": .localized("Shelter")
        case "provisions": .localized("Supplies")
        case "light": .localized("Lights")
        case "fuel": .localized("Campfire")
        case "pet": .localized("Pets")
        case "background": .localized("Scenery")
        case "hat": .localized("Hats")
        case "outfit": .localized("Outfits")
        case "prop": .localized("Props")
        default: .localized("Garden")
        }
    }
    func active(_ save: CampSave) -> Bool {
        if zone == "hat" { return save.wornHat == (finding.map(CampSave.findingHat) ?? "none") }
        if let equipped = save.equipment?[zone] { return equipped == id }
        return zone == "garden" ? save.garden == id : cost == 0
    }
    /// The hats of the walks nearby are found, never bought: a bought one could not be worn.
    var isForSale: Bool { cost > 0 && finding == nil }
    func owned(_ save: CampSave) -> Bool {
        cost == 0 || save.owned.contains(id) || finding.map { save.exploration?.found.contains($0) == true } == true
    }
    func apply(to save: inout CampSave) {
        var gear = save.equipment ?? [:]
        if zone == "hat" {
            save.wearHat(finding.map(CampSave.findingHat) ?? "none")
            return
        }
        if zone == "outfit" {
            let normal = MirrorCatalog.shared.defaults
            for field in ["topStyle", "bottomStyle", "shoes"] {
                save.mirror[field] = id == "outfit-trail" ? "trail" : normal[field]
            }
        }
        if cost > 0 && (image != nil || component != nil) {
            gear[zone] = id
        } else {
            gear.removeValue(forKey: zone)
        }
        save.equipment = gear
        if zone == "garden" { save.garden = component == nil ? id : "garden-base" }
    }
    func previewAppearance(in save: CampSave) -> CampSave {
        var preview = save
        apply(to: &preview)
        return preview
    }

    @ViewBuilder func artwork(in save: CampSave) -> some View {
        if id == "light-none", let image {
            // Nothing in its place: the lantern is only a trace under a cross.
            Art(image).saturation(0).opacity(0.3).overlay { CampIcon("close").frame(width: 24, height: 24) }
        } else if zone == "outfit" || zone == "prop" || id == "hat-none" {
            StoryHero(previewAppearance(in: save)).accessibilityHidden(true)
        } else if zone == "background", let stop = StoryDesign.current.journeyStop(for: id, current: 0) {
            // The route and a trail show their first stop as the camp draws it, from the skyline down.
            GeometryReader { geometry in
                let width = geometry.size.width
                let height = geometry.size.height
                let scaledHeight = max(height, width * 844 / 390)
                JourneyBackdrop(stop: stop, phase: .day, weather: .clear, moving: false)
                    .frame(width: width, height: scaledHeight)
                    .offset(y: -(scaledHeight - height) * 0.18)
            }.clipShape(RoundedRectangle(cornerRadius: CampRadius.small))
        } else if zone == "background", let image, let size = UIImage(named: image)?.size {
            GeometryReader { geometry in
                let width = geometry.size.width
                let height = geometry.size.height
                let scaledHeight = max(height, width * size.height / size.width)
                Image(decorative: image).resizable().scaledToFill()
                    .frame(width: width, height: scaledHeight)
                    .offset(y: -(scaledHeight - height) * 0.32)
            }.clipShape(RoundedRectangle(cornerRadius: CampRadius.small))
        } else if zone == "pet", let image {
            Art(StyleV1.pet(image))
        } else if let image {
            Art(image)
        } else if let component {
            Art(component.drawing(2))
        } else {
            GardenArt(id: id)
        }
    }
}

/// The backpack lies open over the camp, and the camp behind it already wears what is chosen:
/// taking the sheet away shows the look in place.
struct StoryBackpack: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var reduced
    /// The zone whose things are on the shelf; all of them without it.
    @State private var zone: String?
    @State private var shop = false
    @State private var selectedID = "garden-base"
    /// The sheet is put away to look at the camp.
    @State private var preview = false
    @State private var confirm = false
    /// How tall the things of the open shelf are together, so a short shelf leaves room for the camp.
    @State private var shelfHeight: CGFloat?
    private var items: [CampShopItem] { CampShopItem.items }
    /// The mirror is where the default look of the hero is restored, so the
    /// three "nothing worn" entries are not listed here.
    private var listed: [CampShopItem] {
        items.filter { ($0.owned(session.save) || shop && $0.isForSale) && $0.image != "camp-hero" }
    }
    private var visibleItems: [CampShopItem] {
        listed.filter { zone == nil || $0.zone == zone }
    }
    private var zones: [String] {
        var seen = [String]()
        for item in listed where !seen.contains(item.zone) { seen.append(item.zone) }
        return seen
    }
    private var selected: CampShopItem { items.first { $0.id == selectedID } ?? items[0] }
    private var previewAppearance: CampSave {
        selected.previewAppearance(in: session.save)
    }
    var body: some View {
        let owned = selected.owned(session.save)
        let equipped = selected.active(session.save)
        ZStack {
            CampLandscape(previewSave: previewAppearance, cast: preview).ignoresSafeArea()
            Color.black.opacity(preview ? 0 : 0.34).ignoresSafeArea()
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    BackChip(label: preview ? "Back to the backpack" : "Back to camp") {
                        if preview { preview = false } else { nav.back() }
                    }
                    if preview {
                        Text(selected.name).campHeading(15).lineLimit(1)
                            .padding(.horizontal, 12).frame(minHeight: 44)
                            .foregroundStyle(Color.campDockInk).campSticker(.campDock, radius: 14, edge: 2)
                    }
                    Spacer(minLength: 0)
                    WalletChip(coin: true)
                }
                if preview {
                    Spacer(minLength: 0)
                } else {
                    sheet(owned: owned, equipped: equipped).layoutPriority(1)
                    // Under a short shelf Chewy and the pet stand in what is being chosen.
                    JournalClearing(look: previewAppearance)
                }
                if !equipped {
                    HStack(spacing: 10) {
                        if preview {
                            CampButton(title: "Back to the backpack", icon: StyleV1.icon("backpack")) {
                                preview = false
                            }
                        } else {
                            CampButton(title: "See it at camp") { preview = true }
                        }
                        if owned {
                            CampButton(title: "Use it", primary: true) {
                                if session.change({ selected.apply(to: &$0) }) { preview = false }
                            }
                        } else {
                            CampButton(
                                title: "Buy · \(CampCalendar.coins(selected.cost))", primary: true,
                                icon: StyleV1.icon("coin")
                            ) { confirm = true }
                            .disabled(session.save.coins < selected.cost)
                        }
                    }
                }
            }.padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 8)
        }
        .foregroundStyle(Color.campInk).buttonStyle(.plain)
        .animation(reduced ? nil : .easeInOut(duration: 0.26), value: preview)
        .onAppear { selectedID = session.save.garden }
        .alert("Buy “\(selected.name)”?", isPresented: $confirm) {
            Button("Cancel", role: .cancel) {}
            Button("Buy for \(CampCalendar.coins(selected.cost))") {
                guard !selected.owned(session.save), session.save.coins >= selected.cost else { return }
                if session.change({
                    $0.coins -= selected.cost
                    $0.owned.append(selected.id)
                }) {
                    shop = false
                }
            }
        } message: {
            Text(
                "You’ll have \(CampCalendar.coins(session.save.coins - selected.cost)) left. Look for it under “Mine”."
            )
        }
    }

    private func sheet(owned: Bool, equipped: Bool) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 4) {
                tab("Mine", StyleV1.icon("backpack"), on: !shop) { open(shop: false) }
                tab("Shop", StyleV1.icon("coin"), on: shop) { open(shop: true) }
                // Nothing can be found while the walks nearby are closed, but what was found stays.
                if session.followsActivity || !session.exploration.found.isEmpty {
                    tab("Finds", StyleV1.icon("star"), on: false) { nav.open(.findings) }
                }
            }
            .padding(3).background(Color.campCard, in: RoundedRectangle(cornerRadius: 15))
            .overlay { RoundedRectangle(cornerRadius: 15).strokeBorder(Color.campRim.opacity(0.35), lineWidth: 1) }
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    shelf(nil)
                    ForEach(zones, id: \.self) { zone in
                        shelf(zone)
                    }
                }.padding(1)
            }.scrollIndicators(.hidden)
                .onChange(of: zone) {
                    if let item = (shop ? nil : visibleItems.first(where: { $0.active(session.save) }))
                        ?? visibleItems.first
                    {
                        selectedID = item.id
                    }
                }
            ScrollView {
                LazyVGrid(columns: [.init(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                    ForEach(visibleItems) { item in
                        tile(item)
                    }
                }
                .padding(1)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { shelfHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize).frame(maxHeight: shelfHeight)
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(selected.name).campHeading(18)
                    if !selected.description.isEmpty { Text(selected.description).font(.footnote).lineLimit(2) }
                }
                Spacer(minLength: 0)
                // The state of the chosen thing as a mark; its sentence stays for VoiceOver.
                Group {
                    if equipped {
                        HStack(spacing: 4) {
                            CampIcon("check").frame(width: 18, height: 18)
                            Text("At camp").font(.caption.bold())
                        }
                    } else if !owned {
                        price(selected.cost).opacity(session.save.coins < selected.cost ? 0.5 : 1)
                    }
                }
                .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText)
                .accessibilityLabel(
                    equipped
                        ? "In your camp now."
                        : owned
                            ? "You can take a look before using it."
                            : session.save.coins < selected.cost
                                ? "Not enough coins yet. Come back anytime."
                                : "Buying adds it to “Mine”.")
            }
            .padding(.top, 2)
        }
        .padding(14).frame(maxWidth: .infinity)
        .campSticker(.campPaper, radius: 24, edge: 4)
    }

    private func open(shop next: Bool) {
        zone = nil
        shop = next
        selectedID =
            next ? (items.first { !$0.owned(session.save) && $0.isForSale }?.id ?? "flowers") : session.save.garden
    }

    private func tab(_ label: LocalizedStringResource, _ icon: String, on: Bool, action: @escaping () -> Void)
        -> some View
    {
        Button(action: action) {
            HStack(spacing: 5) {
                Art(icon).frame(width: 22, height: 22)
                Text(label).font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(on ? Color.campSage : .clear, in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.campRim.opacity(on ? 0.55 : 0), lineWidth: 1.2) }
            .contentShape(Rectangle())
        }
        .accessibilityLabel(label).accessibilityAddTraits(on ? .isSelected : [])
    }

    /// A kind of things, shown by one of them.
    private func shelf(_ zone: String?) -> some View {
        let on = self.zone == zone
        let name: String = zone.map(CampShopItem.shelf) ?? .localized("All")
        return Button {
            self.zone = zone
        } label: {
            VStack(spacing: 2) {
                Group {
                    if zone == nil {
                        Art(StyleV1.icon("backpack"))
                    } else if let item = items.first(where: { $0.zone == zone && $0.id != "light-none" }) {
                        item.artwork(in: session.save)
                    }
                }.frame(width: 36, height: 28)
                Text(name).font(.caption2.bold()).lineLimit(1)
            }
            .padding(.horizontal, 7).frame(minWidth: 58, minHeight: 56)
            .background(on ? Color.campSage : Color.campCard, in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.campRim.opacity(on ? 0.55 : 0.25), lineWidth: 1.2) }
        }
        .accessibilityLabel(name).accessibilityAddTraits(on ? .isSelected : [])
    }

    private func price(_ cost: Int) -> some View {
        HStack(spacing: 3) {
            CampIcon("coin").frame(width: 15, height: 15)
            Text(cost, format: .number).font(.caption.bold())
        }
    }

    /// A thing of the backpack: its drawing and its name. The corner says how it stands with the person:
    /// a check for what is in the camp, the price for what is still for sale.
    private func tile(_ item: CampShopItem) -> some View {
        let on = selected.id == item.id
        let active = item.active(session.save)
        let owned = item.owned(session.save)
        return Button {
            selectedID = item.id
        } label: {
            VStack(spacing: 4) {
                item.artwork(in: session.save).frame(height: 58)
                Text(item.name).campHeading(13).lineLimit(2).minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center).frame(maxHeight: .infinity)
            }
            .padding(.horizontal, 5).padding(.top, 11).padding(.bottom, 6)
            .frame(maxWidth: .infinity).frame(height: 122)
            .background(on ? Color.campSage : Color.campCard, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14).strokeBorder(Color.campRim.opacity(on ? 0.7 : 0.25), lineWidth: on ? 1.5 : 1)
            }
            .overlay(alignment: .topTrailing) {
                if active {
                    CheckBadge().padding(4)
                } else if !owned {
                    price(item.cost).padding(.leading, 4).padding(.trailing, 7).frame(height: 23)
                        .background(Color.campDock, in: Capsule())
                        .overlay { Capsule().strokeBorder(Color.campRim, lineWidth: 1.2) }
                        .padding(4)
                }
            }
        }
        .accessibilityLabel(item.name)
        .accessibilityValue(
            active ? .localized("At camp") : owned ? .localized("Yours") : CampCalendar.coins(item.cost)
        )
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
