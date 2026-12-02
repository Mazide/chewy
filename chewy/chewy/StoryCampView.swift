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

struct CampLandscape: View {
    @Environment(CampSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var scenePhase
    var locatedMetric: String? = nil
    var previewSave: CampSave?
    var mirrorTransition: Namespace.ID?
    private func placedFrames(_ frames: [String: [Double]], components: [StoryDesign.Component], size: CGSize)
        -> [String: [Double]]
    {
        var placed = frames
        for c in components {
            guard let targetWidth = c.sceneWidth, let f = frames[c.zone] else { continue }
            let width = targetWidth / 390
            let height = width * size.width / (c.ratio * size.height)
            let center = min(1 - width / 2 - 0.01, max(width / 2 + 0.01, f[0] + f[2] / 2))
            placed[c.zone] = [center - width / 2, f[1] + f[3] - height, width, height]
        }
        return placed
    }
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = g.size.height
            let design = StoryDesign.current
            let frames = design.frames[w < 360 || h < 720 ? "compact" : "standard"] ?? [:]
            let appearance = previewSave ?? session.save
            let components = appearance.campComponents
            let placed = placedFrames(frames, components: components, size: g.size)
            let stages = CampSession.stages(session.entries(session.today))
            let hour = session.campHour
            let pet = appearance.equipment?["pet"] ?? "camp-pet"
            let backdrop = appearance.equipment?["background"] ?? "world-" + session.stop.biome
            let sky = CampSky.current
            let night = hour < 6 || hour >= 21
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
                }.frame(width: w, height: h)
                    .mask {
                        if backdrop.hasPrefix("scenery-") {
                            Image(decorative: "sky-" + String(backdrop.dropFirst("scenery-".count))).resizable()
                                .scaledToFill().frame(width: w, height: h).clipped()
                        } else {
                            Rectangle()
                        }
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
                            .mask {
                                Image(decorative: "camp-sky-mask").resizable().scaledToFill().frame(
                                    width: w, height: h
                                )
                                .clipped()
                            }
                    }
                }
                ForEach(components) { component in
                    let garden =
                        component.zone == "garden" && appearance.garden != "garden-base"
                        ? appearance.garden : nil
                    if let f = placed[garden == nil ? component.zone : "gardenDecor"] {
                        CampGroundShadow(
                            piece: component.asset, stage: stages[component.metric] ?? 0,
                            hour: hour, sky: sky, decoratedGarden: garden != nil
                        )
                        .aspectRatio(
                            garden == nil ? component.ratio : GardenArt.aspectRatio(appearance.garden),
                            contentMode: .fit
                        )
                        .frame(width: w * f[2], height: h * f[3], alignment: .bottom)
                        .position(x: w * (f[0] + f[2] / 2), y: h * (f[1] + f[3] / 2))
                    }
                }
                if let f = frames["hero"] {
                    CampGroundShadow(
                        piece: "hero", stage: 0, hour: hour, sky: sky
                    )
                    .aspectRatio(StoryHero.aspect, contentMode: .fit)
                    .frame(width: w * f[2], height: h * f[3], alignment: .bottom)
                    .position(x: w * (f[0] + f[2] / 2), y: h * (f[1] + f[3] / 2))
                }
                ForEach(["workshop", "provisions", "garden", "hero", "pet", "fuel"], id: \.self) {
                    id in
                    if let f = placed[
                        id == "garden" && appearance.garden != "garden-base" ? "gardenDecor" : id]
                    {
                        let c = components.first { $0.zone == id }
                        ZStack(alignment: .bottom) {
                            if id == "garden", appearance.garden != "garden-base" {
                                GardenArt(id: appearance.garden).aspectRatio(
                                    GardenArt.aspectRatio(appearance.garden), contentMode: .fit
                                ).saturation(
                                    CampSession.amount(session.entries(session.today), "plants") > 0 ? 1 : 0)
                            } else if let c {
                                CampObject(c, stage: stages[c.metric] ?? 0).id(c.id).aspectRatio(
                                    c.ratio, contentMode: .fit)
                            } else if id == "pet" {
                                // The poster and motion are bottom-aligned in the original scene.
                                if reduced || scenePhase != .active {
                                    Art(pet).aspectRatio(1, contentMode: .fit)
                                } else {
                                    CampPet(name: pet).id(pet).aspectRatio(1, contentMode: .fit)
                                }
                            } else if id == "hero" {
                                let hero = StoryHero(appearance, animated: previewSave == nil && !reduced && scenePhase == .active)
                                if let mirrorTransition {
                                    hero.matchedTransitionSource(id: "camp-hero", in: mirrorTransition)
                                } else {
                                    hero
                                }
                            } else {
                                Art("camp-" + id)
                            }
                        }
                        .frame(width: w * f[2], height: h * f[3], alignment: .bottom)
                        .colorMultiply(Color(white: night ? (id == "fuel" ? 0.90 : 0.62) : evening ? 0.88 : 1))
                        .saturation(night && id != "fuel" ? 0.75 : 1)
                        .shadow(color: night && id == "fuel" ? .orange.opacity(0.34) : .clear, radius: 9)
                        .overlay {
                            if let c, c.metric == locatedMetric {
                                Ellipse().stroke(Color.campGold, lineWidth: 2)
                                    .frame(width: min(75, w * f[2] * 0.78), height: 10)
                                    .frame(maxHeight: .infinity, alignment: .bottom)
                                    .padding(.bottom, h * f[3] * 0.045)
                            }
                        }.position(x: w * (f[0] + f[2] / 2), y: h * (f[1] + f[3] / 2))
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
        let located = session.campComponents.first { $0.metric == nav.locatedMetric }
        let attention =
            session.save.records.last(where: { $0.ready && !$0.seen })
            ?? session.save.records.last(where: { !$0.ready })
        ZStack {
            CampLandscape(locatedMetric: nav.locatedMetric ?? nav.moment?.metric, mirrorTransition: mirrorTransition)
                .ignoresSafeArea()
            VStack(spacing: 7) {
                HStack(alignment: .top) {
                    if let located {
                        VStack(alignment: .leading) {
                            Button {
                                nav.locatedMetric = nil
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(located.name).campHeading(15)
                                        Text(
                                            located.states[
                                                CampSession.stages(session.entries(session.today))[located.metric] ?? 0]
                                        ).font(.caption2)
                                    }
                                    Image(systemName: "xmark")
                                }.padding(7).campPanel()
                            }
                            Button("К разбору") {
                                nav.locatedMetric = nil
                                nav.path = nav.returnPath
                            }.padding(8).campPanel()
                        }
                    } else {
                        Menu {
                            Picker(
                                "Время суток",
                                selection: Binding(
                                    get: { session.save.lighting ?? "Авто" },
                                    set: { value in _ = session.change { $0.lighting = value == "Авто" ? nil : value } }
                                )
                            ) {
                                ForEach(["Авто", "Утро", "День", "Вечер", "Ночь"], id: \.self) { Text($0).tag($0) }
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("chewy").font(.system(size: 24, weight: .black, design: .rounded))
                                HStack(spacing: 3) {
                                    Text("\(backgroundName) · \(phaseName)")
                                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                                }.font(.caption2.bold())
                            }.padding(.vertical, 4).padding(.horizontal, 7)
                                .foregroundStyle(phaseName == "Ночь" ? Color.campCard : Color.campInk)
                                .background(
                                    phaseName == "Ночь"
                                        ? Color(red: 0.14, green: 0.24, blue: 0.29).opacity(0.93)
                                        : Color.campCard.opacity(0.93), in: RoundedRectangle(cornerRadius: 7))
                        }.accessibilityLabel("Время суток").accessibilityValue(phaseName)
                    }
                    Spacer()
                    WalletChip()
                }
                HStack(alignment: .top) {
                    if session.exploration.found != session.exploration.seen {
                        Button {
                            nav.open(.findings)
                        } label: {
                            VStack(alignment: .leading) {
                                Text("Чуви нашёл новую шляпу").font(.subheadline.bold())
                                Text("Посмотреть находки").font(.caption)
                            }.padding(8).campPanel()
                        }
                    }
                    Spacer()
                    VStack(spacing: 7) {
                        navButton("Путь", "camp-map", .path)
                        navButton("Рюкзак", "camp-backpack", .backpack)
                        navButton("Зеркало", "camp-mirror", .mirror)
                    }
                }
                Spacer()
                if let record = attention, located == nil {
                    Button {
                        nav.open(.record(record.id))
                    } label: {
                        HStack {
                            PhotoStack(photos: record.submitted.photos, size: 35)
                            VStack(alignment: .leading) {
                                Text(record.ready ? "✓ Разбор готов" : record.status).font(.caption.bold())
                                Text(record.submitted.title).campHeading(15).lineLimit(1)
                                Text(record.meta).font(.caption2)
                            }
                            Spacer()
                            Text(record.ready ? "Открыть ›" : "К записи ›").font(.caption.bold()).padding(8)
                                .foregroundStyle(Color.campInk).campPanel(Color.campGold, radius: 8)
                        }.padding(8).foregroundStyle(record.ready ? Color.campCard : Color.campInk)
                            .campPanel(record.ready ? Color.campPine : Color.campCard)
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
                    }.padding(8).campPanel()
                }
                HStack(spacing: 8) {
                    Button {
                        nav.open(.journal(nil))
                    } label: {
                        HStack {
                            Art("icon-notes").frame(width: 29, height: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Сегодня").font(.subheadline.bold())
                                Text(attention?.status ?? "Дневник еды").font(.caption2).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }.padding(.horizontal, 9).frame(maxWidth: .infinity, minHeight: 54).campPanel(
                            radius: 10)
                    }.accessibilityLabel("Открыть дневник еды за сегодня")
                    CampButton(title: "Добавить еду", primary: true, icon: "icon-camera", height: 54) {
                        nav.open(.capture)
                    }

                }
            }.padding(.horizontal, 14).padding(.vertical, 6)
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
        return hour < 6 || hour >= 21 ? "Ночь" : hour < 10 ? "Утро" : hour < 17 ? "День" : "Вечер"
    }
    private func navButton(_ text: String, _ icon: String, _ page: CampPage) -> some View {
        Button {
            nav.open(page)
        } label: {
            VStack(spacing: 1) {
                Art(icon).frame(width: 31, height: 27)
                Text(text).font(.caption.bold())
            }.frame(width: 55, height: 49).campPanel(Color.campCard.opacity(0.95), radius: 12)
        }
    }
}

extension CampRecord {
    var time: String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: created)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
    var meta: String { time + " · \(submitted.photos.count) фото" }
}
