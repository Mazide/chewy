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
        add("light-none", "Без фонаря", "light", StyleV1.piece("lantern", 0), cost: 0)
        for light in design.lights {
            add(light.id, light.name, "light", StyleV1.piece(light.id, StoryDesign.Light.stage), description: light.pose)
        }
        add("pet-base", "Ёжик", "pet", "camp-pet", cost: 0)
        for (slug, name) in [
            ("rabbit", "Кролик"), ("duckling", "Утёнок"), ("frog", "Лягушка"), ("capybara", "Капибара"),
            ("piglet", "Поросёнок"),
        ] {
            add("variant-" + slug, name, "pet", "variant-" + slug)
        }
        add("world-auto", "По маршруту", "background", "world-forest", cost: 0)
        for (slug, name) in [
            ("01-lake", "Тихое озеро"), ("02-grove", "Золотая роща"), ("03-meadow", "Цветущий луг"),
            ("04-coast", "Морское побережье"), ("05-alpine", "Горная долина"), ("06-desert", "Пустыня"),
            ("07-beach", "Песчаный пляж"), ("08-conifers", "Хвойный лес"),
        ] {
            add("scenery-" + slug, name, "background", "scenery-" + slug)
        }
        add("variant-quiet-lake", "Озеро в движении", "background", "variant-quiet-lake")
        var biomes = Set<String>()
        for stop in design.stops where biomes.insert(stop.biome).inserted {
            add("world-" + stop.biome, stop.place + " · тропа", "background", "world-" + stop.biome)
        }
        add("hat-none", "Без шляпы", "hat", "camp-hero", cost: 0)
        for route in CampExploration.routes {
            let hat = CampExploration.item(route)
            add("hat-" + hat.asset, hat.name, "hat", "hat-" + hat.asset, finding: route)
        }
        add("outfit-base", "Обычный наряд", "outfit", "camp-hero", cost: 0)
        add("outfit-trail", "Походный наряд", "outfit", "gear-trail-none")
        add("prop-none", "Свободные руки", "prop", "camp-hero", cost: 0)
        add("prop-stick", "Палочка с зефиром", "prop", "gear-camp-stick")
        return gardens + gear + extras
    }()
    var category: String {
        switch zone {
        case "workshop": "Укрытие"
        case "provisions": "Припасы"
        case "light": "Свет"
        case "fuel": "Очаг"
        case "pet": "Питомцы"
        case "background": "Фоны"
        case "hat": "Шляпы"
        case "outfit": "Наряды"
        case "prop": "Реквизит"
        default: "Сад"
        }
    }
    func active(_ save: CampSave) -> Bool {
        if zone == "hat" { return save.wornHat == (finding.map(CampSave.findingHat) ?? "none") }
        if let equipped = save.equipment?[zone] { return equipped == id }
        return zone == "garden" ? save.garden == id : cost == 0
    }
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
        if zone == "outfit" || zone == "prop" || id == "hat-none" {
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

struct StoryBackpack: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    @State private var category = "Все"
    @State private var shop = false
    @State private var selectedID = "garden-base"
    @State private var preview = false
    @State private var confirm = false
    private var items: [CampShopItem] { CampShopItem.items }
    /// The mirror is where the default look of the hero is restored, so the
    /// three "nothing worn" entries are not listed here.
    private var listed: [CampShopItem] {
        items.filter { (shop || $0.owned(session.save)) && $0.image != "camp-hero" }
    }
    private var visibleItems: [CampShopItem] {
        listed.filter { category == "Все" || $0.category == category }
    }
    private var categories: [String] {
        var seen = [String]()
        for item in listed where !seen.contains(item.category) { seen.append(item.category) }
        return ["Все"] + seen
    }
    private var selected: CampShopItem { items.first { $0.id == selectedID } ?? items[0] }
    private var previewAppearance: CampSave {
        selected.previewAppearance(in: session.save)
    }
    var body: some View {
        let owned = selected.owned(session.save)
        let equipped = selected.active(session.save)
        VStack(alignment: .leading, spacing: 14) {
            PageHeader(title: preview ? "Примерка" : "Рюкзак", wallet: true) {
                if preview { preview = false } else { nav.back() }
            }
            if preview {
                CampLandscape(previewSave: previewAppearance)
                    .aspectRatio(0.65, contentMode: .fit).frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: CampRadius.large))
                Text(selected.name).campHeading()
                if owned {
                    CampButton(title: "Применить", primary: true) {
                        if session.change({ selected.apply(to: &$0) }) { preview = false }
                    }
                } else {
                    CampButton(title: "Купить · " + CampCalendar.coins(selected.cost), primary: true) { confirm = true }
                        .disabled(session.save.coins < selected.cost)
                }
                CampButton(title: "Отменить примерку") { preview = false }
            } else {
                HStack(spacing: 6) {
                    ForEach(["Моё", "Магазин"], id: \.self) { label in
                        Button {
                            category = "Все"
                            shop = label == "Магазин"
                            selectedID =
                                shop
                                ? (items.first { !$0.owned(session.save) }?.id ?? "flowers")
                                : session.save.garden
                        } label: {
                            Text(label).font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 44)
                                .background(
                                    (shop ? "Магазин" : "Моё") == label ? Color.campSage : .clear,
                                    in: RoundedRectangle(cornerRadius: CampRadius.small))
                        }.accessibilityAddTraits((shop ? "Магазин" : "Моё") == label ? .isSelected : [])
                    }
                    Button {
                        nav.open(.findings)
                    } label: {
                        HStack(spacing: 4) {
                            Text("Находки")
                            Image(systemName: "chevron.right").font(.caption.bold())
                        }.font(.subheadline.bold()).padding(.horizontal, 12).frame(minHeight: 44)
                    }.accessibilityLabel("Находки")
                }.padding(3).campPanel()
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(categories, id: \.self) { name in
                            Button {
                                category = name
                            } label: {
                                Text(name).font(.footnote.bold()).padding(.horizontal, 12).frame(minHeight: 36)
                                    .campPanel(
                                        category == name ? Color.campSage : Color.campCard, radius: CampRadius.small)
                            }.accessibilityAddTraits(category == name ? .isSelected : [])
                        }
                    }.padding(1)
                }.scrollIndicators(.hidden)
                .onChange(of: category) {
                    if let item = (shop ? nil : visibleItems.first(where: { $0.active(session.save) })) ?? visibleItems.first { selectedID = item.id }
                }
                ScrollView {
                    LazyVGrid(columns: [.init(.adaptive(minimum: 92))], spacing: 9) {
                        ForEach(visibleItems) { item in
                            Button {
                                selectedID = item.id
                            } label: {
                                VStack {
                                    item.artwork(in: session.save).frame(height: 60)
                                    Text(item.name).campHeading(13)
                                    Text(
                                        item.active(session.save)
                                            ? "В лагере"
                                            : item.owned(session.save)
                                                ? "Куплено" : CampCalendar.coins(item.cost)
                                    ).font(.caption2)
                                }.padding(7).frame(maxWidth: .infinity, minHeight: 110)
                                    .campPanel(selected.id == item.id ? Color.campSage : Color.campCard)
                            }.accessibilityAddTraits(selected.id == item.id ? .isSelected : [])
                        }
                    }.padding(2)
                }
                Divider()
                VStack(alignment: .leading, spacing: 3) {
                    Text(selected.name).campHeading(18)
                    if !selected.description.isEmpty { Text(selected.description).font(.footnote) }
                    Text(
                        equipped
                            ? "Сейчас в твоём лагере."
                            : owned
                                ? "Можно примерить перед применением."
                                : session.save.coins < selected.cost
                                    ? "Пока не хватает монет. Можно вернуться позже."
                                    : "Покупка добавит оформление в «Моё»."
                    ).font(.footnote).foregroundStyle(Color.campInk.opacity(0.7))
                }
                if !owned {
                    HStack(spacing: 8) {
                        CampButton(title: "Посмотреть в лагере") { preview = true }
                        CampButton(title: "Купить · \(CampCalendar.coins(selected.cost))", primary: true) {
                            confirm = true
                        }.disabled(session.save.coins < selected.cost)
                    }
                } else if !equipped {
                    CampButton(title: "Примерить", primary: true) { preview = true }
                }
            }
        }.padding(.horizontal, 14).padding(.bottom, 6).buttonStyle(.plain).background(Color.campPaper.ignoresSafeArea())
            .onAppear { selectedID = session.save.garden }
            .alert("Купить «\(selected.name)»?", isPresented: $confirm) {
                Button("Отмена", role: .cancel) {}
                Button("Купить за \(CampCalendar.coins(selected.cost))") {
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
                    "После покупки останется \(CampCalendar.coins(session.save.coins - selected.cost)). Оформление появится в «Моё»."
                )
            }
    }
}
