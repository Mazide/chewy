import ImageIO
import RiveRuntime
import SwiftUI

private struct CampObject: View {
    let file, poster: String
    let stage: Int
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var animation: Rive?
    @State private var instance: ViewModelInstance?
    private static let worker = Task { @MainActor in try await Worker() }

    init(_ component: StoryDesign.Component, stage: Int) {
        file = component.asset
        poster = component.image(stage)
        self.stage = stage
    }
    init(file: String, poster: String, stage: Int) {
        self.file = file
        self.poster = poster
        self.stage = stage
    }
    var body: some View {
        Group {
            if let animation, !reduced {
                RiveUIViewRepresentable(rive: animation)
                    .onAppear { updateStage() }
                    .onChange(of: stage) { updateStage() }
            } else {
                Art(poster)
            }
        }
        .task(id: reduced) {
            guard !reduced, animation == nil else { return }
            do {
                let file = try await RiveRuntime.File(
                    source: .local(self.file, .main), worker: Self.worker.value)
                let artboard = try await file.createArtboard()
                let machine = try await artboard.createStateMachine()
                let binding = try await file.createViewModelInstance(
                    .viewModelDefault(from: .artboardDefault(artboard)))
                try await machine.bindViewModelInstances(main: binding)
                let player = try await Rive(file: file, artboard: artboard, stateMachine: machine)
                try Task.checkCancellation()
                instance = binding
                animation = player
            } catch {
                // A bundled still shows the same stage when the renderer is unavailable.
                animation = nil
            }
        }
        .allowsHitTesting(false)
    }
    private func updateStage() {
        instance?.setValue(of: NumberProperty(path: "stage"), to: Float(stage))
    }
}
private struct CampPet: UIViewRepresentable {
    var name = "camp-pet"
    var fill = false
    private static let cache = NSCache<NSString, UIImage>()
    private static func motion(_ name: String) -> UIImage? {
        if let cached = cache.object(forKey: name as NSString) { return cached }

        guard
            let url = Bundle.main.url(
                forResource: name == "camp-pet" ? "camp-pet-motion" : name, withExtension: "apng"),
            let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        else { return nil }
        var duration: Double = 0
        let frames = (0..<CGImageSourceGetCount(source)).compactMap { index -> UIImage? in
            guard let image = CGImageSourceCreateImageAtIndex(source, index, nil) else { return nil }
            let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
            let png = properties?[kCGImagePropertyPNGDictionary] as? [CFString: Any]
            duration += png?[kCGImagePropertyAPNGUnclampedDelayTime] as? Double ?? 0.08
            return UIImage(cgImage: image)
        }
        guard let result = UIImage.animatedImage(with: frames, duration: duration) else { return nil }
        cache.totalCostLimit = 40_000_000
        cache.setObject(
            result, forKey: name as NSString,
            cost: frames.reduce(0) { $0 + ($1.cgImage?.bytesPerRow ?? 0) * ($1.cgImage?.height ?? 0) })
        return result
    }
    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView(image: Self.motion(name) ?? UIImage(named: name))
        view.contentMode = fill ? .scaleAspectFill : .scaleAspectFit
        view.clipsToBounds = true
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        return view
    }
    func updateUIView(_ view: UIImageView, context: Context) {}
}

/// The glow of a burning fire at night.
private struct FireLight: ViewModifier {
    let lit: Bool
    func body(content: Content) -> some View {
        // A shadow without colour would hide the Rive view, so by day there is none at all.
        if lit {
            content.shadow(color: Color(red: 1, green: 0.686, blue: 0.243).opacity(0.4), radius: 5)
        } else {
            content
        }
    }
}

struct CampLandscape: View {
    @Environment(CampSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var scenePhase
    var located: Direction? = nil
    var previewSave: CampSave?
    var mirrorTransition: Namespace.ID?
    /// Back to front, as the scene stacks them.
    private static let zones = ["workshop", "provisions", "garden", "hero", "pet", "fuel"]
    private var stages: Stages {
        #if DEBUG
            // The Storybook scene shows every piece on one stage for review; so does this one.
            if let stage = ProcessInfo.processInfo.environment["CHEWY_STORY_STAGE"].flatMap({ Int($0) }),
                (0...2).contains(stage)
            {
                return Dictionary(uniqueKeysWithValues: Direction.allCases.map { ($0, stage) })
            }
        #endif
        return session.save.stages(on: session.today)
    }
    private func skyMask(for backdrop: String) -> String {
        if backdrop.hasPrefix("scenery-") {
            return "sky-" + backdrop.dropFirst("scenery-".count)
        }
        if backdrop == "world-forest" { return "camp-sky-mask" }
        if backdrop == "variant-quiet-lake" { return "camp-sky-quiet-lake" }
        return "camp-sky-" + backdrop.dropFirst("world-".count)
    }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let design = StoryDesign.current
            let appearance = previewSave ?? session.save
            let components = appearance.campComponents
            let stages = self.stages
            let hour = session.campHour
            let pet = appearance.equipment?["pet"] ?? "camp-pet"
            let backdrop = appearance.equipment?["background"] ?? "world-" + session.stop.biome
            let sky = CampSky.current
            let night = HeroRules.isNight(hour: hour)
            let evening = (17..<21).contains(hour)
            ZStack(alignment: .topLeading) {
                if backdrop.hasPrefix("scenery-") {
                    let slug = String(backdrop.dropFirst("scenery-".count))
                    let lake = slug == "01-lake"
                    let file = lake ? "laketerrain" : String(slug.dropFirst(3)) + "details"
                    ZStack {
                        if lake {
                            Color(red: 0.65, green: 0.81, blue: 0.88)
                        } else {
                            Image(decorative: "terrain-" + slug).resizable()
                        }
                        CampObject(
                            file: file, poster: lake ? backdrop : "detail-" + slug,
                            stage: sky == .rain && slug != "02-grove" && !lake ? 1 : 0
                        ).id(file)
                    }
                    .aspectRatio(600 / 1297.0, contentMode: .fill).frame(width: w, height: h).clipped()
                } else if backdrop == "variant-quiet-lake", !reduced, scenePhase == .active {
                    CampPet(name: backdrop, fill: true).id(backdrop).frame(width: w, height: h)
                } else {
                    Image(decorative: backdrop).resizable().scaledToFill().frame(
                        width: w, height: h
                    )
                    .clipped()
                }
                if night {
                    Color(red: 0.06, green: 0.14, blue: 0.28).opacity(0.61)
                } else if evening || hour < 10 {
                    LinearGradient(
                        colors: [.orange.opacity(evening ? 0.34 : 0.19), .clear], startPoint: .top,
                        endPoint: .bottom)
                }
                ZStack(alignment: .topLeading) {
                    Color.clear
                    if night {
                        Image(decorative: "camp-night-sky").resizable().frame(width: w, height: h * 0.45)
                    } else if (evening || hour < 10) && sky == .clear {
                        Circle().fill(Color.campGold).frame(width: w * 0.1, height: w * 0.1)
                            .shadow(color: .orange.opacity(0.35), radius: 14)
                            .position(x: w * (evening ? 0.74 : 0.325), y: h * (evening ? 0.265 : 0.185))
                    }
                    if backdrop == "world-forest" {
                        TimelineView(
                            .animation(minimumInterval: 1 / 12, paused: reduced || scenePhase != .active)
                        ) {
                            tick in
                            let t =
                                tick.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 55) / 55
                            Art("camp-cloud").opacity(0.53).frame(width: w * 0.28, height: h * 0.07)
                                .position(x: w * (reduced ? 0.38 : (1.4 * t - 0.16)), y: h * 0.175)
                        }
                    }
                }
                .frame(width: w, height: h)
                .mask {
                    Image(decorative: skyMask(for: backdrop)).resizable()
                        .scaledToFill().frame(width: w, height: h).clipped()
                }
                ForEach(Self.zones, id: \.self) { zone in
                    let piece = components.first { $0.zone == zone }
                    let decor = zone == "garden" && appearance.garden != "garden-base"
                    if let room = design.room(decor ? "gardenDecor" : zone, of: decor ? nil : piece, in: g.size) {
                        let stage = piece.flatMap { stages[$0.direction] } ?? 0
                        let fire = zone == "fuel"
                        ZStack(alignment: .bottom) {
                            CampFootprint(
                                piece: decor ? "decor" : piece?.asset ?? zone, stage: stage, night: night)
                            if decor {
                                GardenArt(id: appearance.garden).aspectRatio(
                                    GardenArt.aspectRatio(appearance.garden), contentMode: .fit
                                ).saturation(
                                    MealRules.amount(
                                        of: .vegetablesFruit, in: session.save.contributions(on: session.today)) > 0
                                        ? 1 : 0)
                            } else if let piece {
                                CampObject(piece, stage: stage).id(piece.id).aspectRatio(piece.ratio, contentMode: .fit)
                                    .modifier(FireLight(lit: night && fire && stage > 0))
                            } else if zone == "pet" {
                                // The poster and motion are bottom-aligned in the original scene.
                                if reduced || scenePhase != .active {
                                    Art(pet).aspectRatio(1, contentMode: .fit)
                                } else {
                                    CampPet(name: pet).id(pet).aspectRatio(1, contentMode: .fit)
                                }
                            } else if zone == "hero" {
                                let hero = StoryHero(
                                    appearance, animated: previewSave == nil && !reduced && scenePhase == .active)
                                if let mirrorTransition {
                                    hero.matchedTransitionSource(id: "camp-hero", in: mirrorTransition)
                                } else {
                                    hero
                                }
                            }
                            if night, fire, stage > 0 { CampFireGlow() }
                        }
                        .frame(width: room.width, height: room.height, alignment: .bottom)
                        .scaleEffect(x: design.scene[zone]?.mirrored == true ? -1 : 1)
                        // The fire keeps its own light at night.
                        .colorMultiply(Color(white: night ? (fire ? 1 : 0.62) : evening ? 0.88 : 1))
                        .saturation(night && !fire ? 0.75 : 1)
                        .overlay {
                            if let piece, piece.direction == located {
                                Ellipse().stroke(Color.campGold, lineWidth: 2)
                                    .frame(width: min(75, room.width * 0.78), height: 10)
                                    .frame(maxHeight: .infinity, alignment: .bottom)
                                    .padding(.bottom, room.height * 0.045)
                            }
                        }.position(x: room.midX, y: room.midY)
                    }
                }
                LinearGradient(colors: [.clear, .black.opacity(0.31)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 115).frame(maxHeight: .infinity, alignment: .bottom)
            }.frame(width: w, height: h).clipped()
        }.accessibilityHidden(true)
    }
}

struct StoryCampView: View {
    var mirrorTransition: Namespace.ID?
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    var body: some View {
        let located = session.campComponents.first { $0.direction == nav.located }
        let attention =
            session.save.meals.last(where: \.isNew) ?? session.save.meals.last(where: { !$0.isReady })
        GeometryReader { g in
            let screen = g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom
            ZStack {
                CampLandscape(located: nav.located ?? nav.moment?.direction, mirrorTransition: mirrorTransition)
                    .ignoresSafeArea()
                VStack(spacing: 7) {
                    Group {
                        HStack {
                            if let located {
                                VStack(alignment: .leading) {
                                    Button {
                                        nav.located = nil
                                    } label: {
                                        HStack {
                                            VStack(alignment: .leading) {
                                                Text(located.name).campHeading(15)
                                                Text(
                                                    located.states[
                                                        session.save.stages(on: session.today)[located.direction] ?? 0]
                                                ).font(.caption2)
                                            }
                                            Image(systemName: "xmark")
                                        }.padding(.horizontal, 10).frame(minHeight: 44).campPanel()
                                    }
                                    Button("К разбору") {
                                        nav.located = nil
                                        nav.path = nav.returnPath
                                    }.font(.subheadline.bold()).padding(.horizontal, 12).frame(minHeight: 44).campPanel()
                                }
                            } else {
                                Menu {
                                    Picker(
                                        "Время суток",
                                        selection: Binding(
                                            get: { session.save.lighting ?? "Авто" },
                                            set: { value in
                                                _ = session.change { $0.lighting = value == "Авто" ? nil : value }
                                            }
                                        )
                                    ) {
                                        ForEach(["Авто", "Утро", "День", "Вечер", "Ночь"], id: \.self) { Text($0).tag($0) }
                                    }
                                } label: {
                                    // Written on the sky itself, so the shade keeps it readable over any backdrop.
                                    VStack(alignment: .leading, spacing: 0) {
                                        Text("chewy").font(.system(size: 29, weight: .heavy))
                                        HStack(spacing: 4) {
                                            Text("\(backgroundName) · \(phaseName)").lineLimit(1).minimumScaleFactor(0.7)
                                            Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                                        }.font(.caption.weight(.semibold))
                                    }
                                    .foregroundStyle(Color.campSkyText)
                                    .shadow(color: Color.campSkyShade, radius: 1.5, y: 2)
                                    .shadow(color: Color.campSkyShade, radius: 3.5)
                                    .frame(minHeight: 44)
                                }.accessibilityLabel("Время суток").accessibilityValue(phaseName)
                            }
                            Spacer()
                            WalletChip(coin: true)
                        }
                        if session.exploration.found != session.exploration.seen {
                            Button {
                                nav.open(.findings)
                            } label: {
                                VStack(alignment: .leading) {
                                    Text("Чуви нашёл новую шляпу").font(.subheadline.bold())
                                    Text("Посмотреть находки").font(.caption)
                                }.padding(10).campPanel()
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Spacer()
                        if let meal = attention, located == nil {
                            Button {
                                nav.open(.record(meal.id))
                            } label: {
                                HStack {
                                    PhotoStack(photos: meal.input.photos, size: 35)
                                    VStack(alignment: .leading, spacing: 2) {
                                        RecordStatus(meal: meal).bold()
                                        Text(meal.title).campHeading(15).lineLimit(1)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.subheadline.bold())
                                }.padding(.horizontal, 10).padding(.vertical, 8)
                                    .foregroundStyle(meal.isReady ? Color.campCard : Color.campInk)
                                    .campPanel(meal.isReady ? Color.campPine : Color.campCard)
                            }.buttonStyle(.plain)
                        }
                        if attention == nil, let moment = nav.moment {
                            HStack {
                                Art(moment.image).frame(width: 38, height: 38)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(moment.title).campHeading(15)
                                    Text(moment.message).font(.caption)
                                }
                                Spacer()
                            }.padding(10).campPanel()
                        }
                    }.padding(.horizontal, g.size.width * 0.05)
                    CampDock(width: g.size.width, active: attention != nil)
                }
                // The story keeps the header a twentieth of the screen from the top
                // and the menu 18 points from the bottom, unless the safe area asks for more.
                .padding(.top, max(screen * 0.05 - g.safeAreaInsets.top, 0))
                .padding(.bottom, max(18 - g.safeAreaInsets.bottom, 0))
            }
        }.buttonStyle(.plain)
            .task(id: nav.moment?.id) {
                guard nav.moment != nil else { return }
                do {
                    try await Task.sleep(for: .milliseconds(4200))
                    nav.moment = nil
                } catch {}
            }
    }
    private var backgroundName: String {
        guard let chosen = session.save.equipment?["background"] else { return session.stop.place }
        return CampShopItem.items.first { $0.id == chosen }?.name ?? session.stop.place
    }
    private var phaseName: String {
        let hour = session.campHour
        return HeroRules.isNight(hour: hour) ? "Ночь" : hour < 10 ? "Утро" : hour < 17 ? "День" : "Вечер"
    }
}

/// The camp menu: four pages around the camera, as the story «Лагерь · Камера в центре» lays it out.
private struct CampDock: View {
    @Environment(CampNavigation.self) private var nav
    /// Of the whole screen: every place in the menu is a part of it.
    let width: CGFloat
    /// A record waits in today's journal.
    let active: Bool
    private static let bar: CGFloat = 72
    /// Room for the camera, which rises above the bar, and for the ring around it.
    static let height: CGFloat = 92

    var body: some View {
        let lens = min(width * 0.2, 74)
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 26).fill(Color.campDock)
                .overlay { RoundedRectangle(cornerRadius: 26).strokeBorder(Color.campRim, lineWidth: 1.5) }
                .background { RoundedRectangle(cornerRadius: 26).fill(Color.campRim).offset(y: 3) }
                .shadow(color: Color(red: 0.125, green: 0.204, blue: 0.11).opacity(0.2), radius: 6, y: 6)
                .frame(height: Self.bar).padding(.horizontal, width * 0.025)
            HStack(spacing: 0) {
                page("Путь", "camp-map", .path)
                Button {
                    nav.open(.journal(nil))
                } label: {
                    item("Сегодня", "icon-notes").overlay(alignment: .topTrailing) {
                        if active {
                            Circle().fill(Color(red: 0.78, green: 0.341, blue: 0.149))
                                .overlay { Circle().strokeBorder(Color.campDock, lineWidth: 2) }
                                .frame(width: 9, height: 9).padding(.top, 6).padding(.trailing, width * 0.18 * 0.14)
                        }
                    }
                }.accessibilityLabel("Открыть дневник еды за сегодня")
                Color.clear.frame(width: width * 0.22, height: 1)
                page("Рюкзак", "camp-backpack", .backpack)
                page("Зеркало", "camp-mirror", .mirror)
            }.padding(.bottom, 5)
            Button {
                nav.open(.capture)
            } label: {
                Circle().fill(Color.campAmber)
                    .overlay { Circle().strokeBorder(Color.campRim, lineWidth: 2) }
                    .overlay { Art("icon-camera").frame(width: 34, height: 34) }
                    .frame(width: lens, height: lens)
                    .background { Circle().fill(Color.campRim).offset(y: 3) }
                    .background { Circle().fill(Color.campDock).padding(-5) }
            }.accessibilityLabel("Добавить еду").padding(.bottom, 13)
        }
        .frame(height: Self.height, alignment: .bottom)
        // The places are fixed parts of the screen, so the words grow only as far as they fit.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
    private func page(_ title: String, _ icon: String, _ page: CampPage) -> some View {
        Button {
            nav.open(page)
        } label: {
            item(title, icon)
        }
    }
    private func item(_ title: String, _ icon: String) -> some View {
        VStack(spacing: 3) {
            Art(icon).frame(height: 30)
            Text(title).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(Color.campDockInk)
        .frame(width: width * 0.18, height: 64).contentShape(Rectangle())
    }
}
