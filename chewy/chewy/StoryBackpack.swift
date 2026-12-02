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
        let gear = (design.components.filter { $0.zone != "garden" } + design.alternatives).map { c in
            Self(
                id: c.id, name: c.name, description: c.states.joined(separator: " · "), zone: c.zone,
                cost: c.file == nil ? 0 : 5, component: c)
        }
        var extras = [Self]()
        func add(_ id: String, _ name: String, _ zone: String, _ image: String, cost: Int = 5, finding: String? = nil) {
            extras.append(
                Self(id: id, name: name, description: "", zone: zone, cost: cost, image: image, finding: finding))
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
        case "provisions": "Свет"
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
        if (image != nil && cost > 0) || component?.file != nil {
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
        } else if zone == "background", let image, let size = UIImage(named: image)?.size {
            GeometryReader { geometry in
                let width = geometry.size.width
                let height = geometry.size.height
                let scaledHeight = max(height, width * size.height / size.width)
                Image(decorative: image).resizable().scaledToFill()
                    .frame(width: width, height: scaledHeight)
                    .offset(y: -(scaledHeight - height) * 0.32)
            }.clipShape(RoundedRectangle(cornerRadius: 6))
        } else if let image {
            Art(image)
        } else if let component {
            Art(component.image(2))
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
    private var visibleItems: [CampShopItem] {
        items.filter { (shop || $0.owned(session.save)) && (category == "Все" || $0.category == category) }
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
                    .clipShape(RoundedRectangle(cornerRadius: 15))
                Text(selected.name).campHeading()
                Text(selected.category)
                Spacer()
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
                HStack {
                    ForEach(["Моё", "Магазин", "Находки"], id: \.self) { label in
                        Button {
                            if label == "Находки" {
                                nav.open(.findings)
                            } else {
                                category = "Все"
                                shop = label == "Магазин"
                                selectedID =
                                    shop
                                    ? (items.first { !$0.owned(session.save) }?.id ?? "flowers")
                                    : session.save.garden
                            }
                        } label: {
                            Text(label).font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 42)
                                .background(
                                    (shop ? "Магазин" : "Моё") == label
                                        ? Color(red: 0.72, green: 0.76, blue: 0.51) : .clear,
                                    in: RoundedRectangle(cornerRadius: 9))
                        }
                    }
                }
                Menu {
                    Picker("Категория", selection: $category) {
                        ForEach(
                            [
                                "Все", "Сад", "Укрытие", "Очаг", "Свет", "Питомцы", "Фоны", "Наряды", "Шляпы",
                                "Реквизит",
                            ], id: \.self
                        ) { Text($0) }
                    }
                } label: {
                    Label(category == "Все" ? "Все категории" : category, systemImage: "line.3.horizontal.decrease")
                        .frame(minHeight: 35)
                }
                .onChange(of: category) {
                    if let item = (shop ? nil : visibleItems.first(where: { $0.active(session.save) })) ?? visibleItems.first { selectedID = item.id }
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 17) {
                        HStack(spacing: 12) {
                            selected.artwork(in: session.save).frame(maxWidth: .infinity).frame(height: 95).padding(6)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(selected.category).font(.caption)
                                Text(selected.name).campHeading(20)
                                if !selected.description.isEmpty { Text(selected.description).font(.subheadline) }
                            }.frame(maxWidth: .infinity)
                        }.padding(12).campPanel()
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
                                        .campPanel(
                                            selected.id == item.id
                                                ? Color(red: 0.87, green: 0.88, blue: 0.69) : Color.campCard)
                                }
                            }
                        }
                    }.padding(2)
                }
                Divider()
                if !owned {
                    Button("Посмотреть в лагере") { preview = true }.frame(minHeight: 36)
                }
                Text(
                    equipped
                        ? "Сейчас в твоём лагере."
                        : owned
                            ? "Можно примерить перед применением."
                            : session.save.coins < selected.cost
                                ? "Пока не хватает монет. Можно вернуться позже."
                                : "Покупка добавит оформление в «Моё»."
                ).font(.footnote)
                CampButton(title: owned ? "Примерить" : "Купить · \(CampCalendar.coins(selected.cost))", primary: true)
                { if owned { preview = true } else { confirm = true } }
                .disabled(equipped || (!owned && session.save.coins < selected.cost))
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
