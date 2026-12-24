import ImageIO
import SwiftUI

private struct CampPet: UIViewRepresentable {
    let name: String
    var fill = false
    private static let cache = NSCache<NSString, UIImage>()
    private static func motion(_ name: String) -> UIImage? {
        if let cached = cache.object(forKey: name as NSString) { return cached }

        guard
            let url = Bundle.main.url(
                forResource: name, withExtension: "apng"),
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

/// The glow of a burning fire at night: a drop shadow of 9 px in #ffa742 at a third, as `.art-v1` has it.
private struct FireLight: ViewModifier {
    let lit: Bool
    func body(content: Content) -> some View {
        if lit {
            content.shadow(color: Color(red: 1, green: 0.655, blue: 0.259).opacity(0.333), radius: 4.5)
        } else {
            content
        }
    }
}

/// The fire lights a piece at a stop: the warm `drop-shadow(2px 3px 3px #ffb65266)` of `journey-camp.css`.
private struct Firelit: ViewModifier {
    let lit: StoryDesign.Journey.Lit?
    let light: StoryDesign.Journey.Firelight
    func body(content: Content) -> some View {
        if let lit, lit.shadow.count == 3 {
            content.shadow(
                color: Color(css: light.color).opacity(light.opacity), radius: lit.shadow[2] / 2, x: lit.shadow[0],
                y: lit.shadow[1])
        } else {
            content
        }
    }
}

/// A light of the camp glows at night: `drop-shadow(0 0 10px #ffc65575)`.
private struct DecorLight: ViewModifier {
    let lit: Bool
    func body(content: Content) -> some View {
        if lit {
            content.shadow(color: Color(red: 1, green: 0.776, blue: 0.333).opacity(0.459), radius: 5)
        } else {
            content
        }
    }
}

/// A ring of light on the ground around a piece of the camp, wider than the earth it stands on.
private struct FoundRing: View {
    /// The width of the piece.
    let width: CGFloat
    /// Only the part nearest to the person, which lies over the foot of the piece.
    var front = false
    var body: some View {
        let height = max(28, width * 0.36)
        Ellipse().stroke(Color.campAmber, lineWidth: 4)
            .overlay { Ellipse().inset(by: -2.5).stroke(Color.campDock, lineWidth: 1.5) }
            .background { if !front { Ellipse().fill(Color.campAmber.opacity(0.35)) } }
            .frame(width: width * 1.3, height: height)
            .mask(alignment: .bottom) {
                Rectangle().frame(width: width * 1.3 + 12, height: front ? height * 0.3 + 6 : height + 12).offset(y: 6)
            }
            .offset(y: height * 0.16)
    }
}

struct CampLandscape: View {
    @Environment(CampSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var scenePhase
    var located: Direction? = nil
    var previewSave: CampSave?
    var mirrorTransition: Namespace.ID?
    /// Nothing covers the camp: only then Chewy goes about his day at a stop.
    var lively = false
    /// Chewy and the pet are in the picture. Under a page of the journal they stand in the room it leaves.
    var cast = true
    /// The routine of the story «Путешествие · Живой лагерь»: `useCampRoutine.js` and `useCampTravel.js`.
    @State private var clock = CampRoutine.Clock()
    @State private var glad = false
    /// Where Chewy is and what he does; the walk to it, while he goes.
    @State private var pose = "idle"
    @State private var travel: CampTravel?
    /// What a tap on a piece asked Chewy to do, while it lasts: `choose` in `useCampRoutine.js`.
    @State private var asked: String?
    /// Back to front, as the scene stacks them.
    private static let zones = ["workshop", "provisions", "garden", "hero", "pet", "fuel"]
    /// A piece that takes a tap, and the part of its room that does: left, top, width and height, as
    /// `.journey-hit` in `journey-camp.css`. Back to front; Chewy himself takes it last, over the rest.
    private struct Tap {
        let zone, piece: String
        var area = [0.0, 0, 1, 1]
    }
    private static let taps = [
        Tap(zone: "workshop", piece: "shelter", area: [0.1, 0.14, 0.8, 0.86]), Tap(zone: "provisions", piece: "supplies"),
        Tap(zone: "garden", piece: "garden"), Tap(zone: "pet", piece: "pet"), Tap(zone: "fuel", piece: "fire"),
    ]
    private static let heroArea = [0.23, 0.12, 0.54, 0.68]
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
    /// The story picks an activity in its controls; so may a review of the app. `CHEWY_STORY_WALK` starts
    /// idle and sends Chewy to its activity two seconds later, to watch him walk.
    @State private var reviewWalked = false
    private var reviewAction: String? {
        #if DEBUG
            let environment = ProcessInfo.processInfo.environment
            if let walk = environment["CHEWY_STORY_WALK"] { return reviewWalked ? walk : "idle" }
            return environment["CHEWY_STORY_ACTION"]
        #else
            return nil
        #endif
    }
    /// The stencil of the open sky over a picture that has no scene in style v1.
    private func skyMask(for backdrop: String) -> String {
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
            let chosen = appearance.equipment?["background"]
            let backdrop = chosen ?? "world-" + session.stop.biome
            // A stop of the journey draws its own ground and moves some pieces, as «Путешествие · Живой лагерь».
            let stop = design.journeyStop(for: chosen, current: session.progress)
            let variant = stop.map(design.journey.variant(ofStop:))
            let sky = CampSky.current
            let phase = CampPhase(hour: hour)
            let night = phase == .night
            let moving = !reduced && scenePhase == .active
            let fireStage = components.first { $0.zone == "fuel" }.flatMap { stages[$0.direction] } ?? 0
            let level = { (zone: String) in components.first { $0.zone == zone }.flatMap { stages[$0.direction] } ?? 0 }
            let fireLook = components.first { $0.zone == "fuel" }?.id
            let shelter = components.first { $0.zone == "workshop" }?.id ?? "tent"
            let routine = CampRoutine.Stages(
                shelter: level("workshop"), fire: fireStage, supplies: level("provisions"), garden: level("garden"))
            // At a stop of the journey and while nothing covers the camp, Chewy goes about his day by himself.
            let living = stop != nil && previewSave == nil
            let shown = living && lively && scenePhase == .active
            let autonomous = shown && moving && !glad && asked == nil
            let target =
                reviewAction ?? (glad && shown ? "joy" : asked ?? (autonomous ? clock.activity : nil) ?? "idle")
            let key = "\(stop ?? -1)/\(phase.rawValue)/\(routine)/\(shelter)"
            let heroRoom = { (action: String) in
                design.room("hero", in: g.size, stop: variant, action: action, fire: fireLook) ?? .zero
            }
            let roomOf = { (zone: String) -> CGRect? in
                let decor = zone == "garden" && appearance.garden != "garden-base"
                return design.room(
                    decor ? "gardenDecor" : zone, of: decor ? nil : components.first { $0.zone == zone }, in: g.size,
                    stop: variant, action: zone == "hero" || zone == "pet" ? pose : nil, fire: fireLook)
            }
            // At a stop and while nothing covers the camp, a tap on a built piece sends Chewy to its activity,
            // as the buttons of «Путешествие · Живой лагерь»; a tap on him, busy, brings him back.
            let tappable = living && lively && reviewAction == nil
            let taps = tappable ? tapItems(roomOf, phase: phase.rawValue, stages: routine, shelter: shelter, target: target) : []
            let resting = travel != nil || CampRoutine.inShelter(pose) || ["idle", "joy"].contains(pose)
            let heroTap = tappable && !resting ? heroTapItem(heroRoom(pose)) : nil
            let chooser: (String) -> Void = { choose($0, current: target) }
            let releaser: () -> Void = { release() }
            // The fire lights Chewy and the supplies at a stop in the evening and at night while it burns.
            let firelit = variant != nil && (night || phase == .evening) && fireStage > 0
            ZStack(alignment: .topLeading) {
                if let stop {
                    JourneyBackdrop(stop: stop, phase: phase, weather: sky, moving: moving).frame(width: w, height: h)
                } else if let scene = design.backdrop.scene(of: backdrop) {
                    StyleBackdrop(scene: scene, phase: phase, weather: sky, moving: moving).frame(width: w, height: h)
                } else {
                    // A picture without a scene in style v1 keeps its earlier light.
                    if backdrop == "variant-quiet-lake", moving {
                        CampPet(name: backdrop, fill: true).id(backdrop).frame(width: w, height: h)
                    } else {
                        Image(decorative: backdrop).resizable().scaledToFill().frame(width: w, height: h).clipped()
                    }
                    if night {
                        Color(red: 0.06, green: 0.14, blue: 0.28).opacity(0.61)
                    } else if phase == .evening || phase == .morning {
                        LinearGradient(
                            colors: [.orange.opacity(phase == .evening ? 0.34 : 0.19), .clear], startPoint: .top,
                            endPoint: .bottom)
                    }
                    ZStack(alignment: .topLeading) {
                        Color.clear
                        if night {
                            Image(decorative: "camp-night-sky").resizable().frame(width: w, height: h * 0.45)
                        } else if phase != .day && sky == .clear {
                            Circle().fill(Color.campGold).frame(width: w * 0.1, height: w * 0.1)
                                .shadow(color: .orange.opacity(0.35), radius: 14)
                                .position(
                                    x: w * (phase == .evening ? 0.74 : 0.325), y: h * (phase == .evening ? 0.265 : 0.185))
                        }
                    }
                    .frame(width: w, height: h)
                    .mask {
                        Image(decorative: skyMask(for: backdrop)).resizable()
                            .scaledToFill().frame(width: w, height: h).clipped()
                    }
                }
                if let light = design.lights.first(where: { $0.id == appearance.light }) {
                    // A light only decorates: it stands behind the pieces, and no hour of the day dims it.
                    let room = design.room(of: light, in: g.size)
                    ZStack(alignment: .bottom) {
                        CampFootprint(piece: "light", stage: StoryDesign.Light.stage)
                        StylePiece(asset: light.id, stage: StoryDesign.Light.stage, moving: moving).id(light.id)
                    }
                    .frame(width: room.width, height: room.height, alignment: .bottom)
                    .modifier(DecorLight(lit: night))
                    .position(x: room.midX, y: room.midY)
                }
                ForEach(Self.zones, id: \.self) { zone in
                    let piece = components.first { $0.zone == zone }
                    let decor = zone == "garden" && appearance.garden != "garden-base"
                    let lit = firelit ? design.journey.firelight.pieces[zone] : nil
                    let moves = zone == "hero" || zone == "pet"
                    if cast || !moves,
                        let room = design.room(
                            decor ? "gardenDecor" : zone, of: decor ? nil : piece, in: g.size, stop: variant,
                            action: moves ? pose : nil, fire: fireLook)
                    {
                        let stage = piece.flatMap { stages[$0.direction] } ?? 0
                        let fire = zone == "fuel"
                        ZStack(alignment: .bottom) {
                            CampFootprint(
                                piece: decor ? "decor" : piece?.asset ?? zone, stage: stage, night: night)
                            if decor {
                                // A picture from the shop: the closest view filters to the story's light.
                                GardenArt(id: appearance.garden).aspectRatio(
                                    GardenArt.aspectRatio(appearance.garden), contentMode: .fit
                                ).saturation(
                                    MealRules.amount(
                                        of: .vegetablesFruit, in: session.save.contributions(on: session.today)) > 0
                                        ? 1 : 0)
                                .colorMultiply(Color(white: phase == .night ? 0.62 : phase == .evening ? 0.88 : 1))
                                .saturation(phase == .night ? 0.75 : 1)
                            } else if let piece {
                                StylePiece(asset: piece.asset, stage: stage, moving: moving).id(piece.id)
                                    .modifier(FireLight(lit: night && fire && stage > 0))
                                if zone == "workshop", living, travel == nil, CampRoutine.inShelter(pose) {
                                    ShelterInside(save: appearance, action: pose, room: room.size, moving: moving)
                                        .id(pose)
                                }
                            } else if zone == "pet" {
                                StylePet(name: StyleV1.pet(pet), moving: moving).id(pet)
                            } else if zone == "hero", travel != nil || !CampRoutine.inShelter(pose) {
                                let hero = StoryHero(
                                    appearance, animated: previewSave == nil && !reduced && scenePhase == .active,
                                    living: stop != nil, action: pose, travel: travel)
                                if let mirrorTransition {
                                    hero.matchedTransitionSource(id: "camp-hero", in: mirrorTransition)
                                } else {
                                    hero
                                }
                            }
                            if night, fire, stage > 0 { CampFireGlow() }
                        }
                        .frame(width: room.width, height: room.height, alignment: .bottom)
                        .modifier(
                            CampWalk(
                                travel: zone == "hero" ? travel : nil,
                                hidden: zone == "hero" && travel == nil && CampRoutine.inShelter(pose)))
                        .modifier(Firelit(lit: lit, light: design.journey.firelight))
                        .scaleEffect(x: design.scene[zone]?.mirrored == true ? -1 : 1)
                        // The light of the time of day, as the story's CSS filters it; the fire keeps its own at night.
                        .environment(
                            \.campTint,
                            night && fire
                                ? nil : lit.flatMap { CampTint($0.filter) } ?? design.backdrop.tint("pieces", at: phase))
                        // The piece a result pointed at stands in a ring of light: behind it, and in front of its foot.
                        .background(alignment: .bottom) {
                            if let piece, piece.direction == located { FoundRing(width: room.width) }
                        }
                        .overlay(alignment: .bottom) {
                            if let piece, piece.direction == located { FoundRing(width: room.width, front: true) }
                        }.position(x: room.midX, y: room.midY)
                        // The pet comes to him in `actions.pet` seconds.
                        .animation(
                            moving && zone == "pet" ? .timingCurve(0.42, 0, 0.58, 1, duration: design.hero.actions.pet) : nil,
                            value: zone == "pet" && pose == "pet")
                        // Busy or on his way, Chewy stands in front of the pieces; the pet he pets comes next.
                        .zIndex(
                            zone == "hero"
                                ? travel != nil ? 3 : ["water", "warm", "stock", "pet"].contains(pose) ? 2 : 0
                                : zone == "pet" && pose == "pet" ? 1 : 0)
                    }
                }
                LinearGradient(colors: [.clear, .black.opacity(0.31)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 115).frame(maxHeight: .infinity, alignment: .bottom)
            }.frame(width: w, height: h).clipped()
            .modifier(
                CampTapLayer(items: taps, hero: heroTap, asked: $asked, key: key, choose: chooser, release: releaser))
            .onChange(of: CampPlacement(target: target, stop: stop), initial: true) { old, next in
                // As `useCampTravel.js`: he walks from where he is drawn, unless the stop changed, he only
                // turns glad on his spot, or he moves within the shelter.
                let now = Date.now
                defer { pose = next.target }
                guard old != next, old.stop == next.stop, moving else { return travel = nil }
                let fromDoor = CampRoutine.inShelter(pose) && travel == nil
                let sameSpot = travel == nil && ["idle", "joy"].contains(next.target) && ["idle", "joy"].contains(pose)
                guard !sameSpot, !(fromDoor && CampRoutine.inShelter(next.target)) else { return travel = nil }
                travel = CampTravel(
                    from: travel?.room(at: now) ?? heroRoom(pose), to: heroRoom(next.target), start: now,
                    entering: CampRoutine.inShelter(next.target), fromDoor: fromDoor)
            }
            .onChange(of: key) { clock = CampRoutine.Clock() }
            #if DEBUG
                .task {
                    guard ProcessInfo.processInfo.environment["CHEWY_STORY_WALK"] != nil else { return }
                    try? await Task.sleep(for: .seconds(2))
                    reviewWalked = true
                }
            #endif
            .onChange(of: moving) { if !moving { travel = nil } }
            .task(id: travel?.start) {
                guard let walk = travel else { return }
                try? await Task.sleep(for: .seconds(walk.duration))
                if !Task.isCancelled, travel == walk { travel = nil }
            }
            .task(id: CampRoutineTick(autonomous: autonomous, clock: clock, key: key)) {
                guard autonomous else {
                    if clock.activity != nil { clock.activity = nil }
                    return
                }
                try? await Task.sleep(for: .seconds(clock.wait))
                guard !Task.isCancelled else { return }
                clock = clock.advanced(phase: phase.rawValue, stages: routine, shelter: shelter)
            }
            .task(id: CampGladTick(glad: glad, shown: shown)) {
                guard glad else { return }
                guard shown else { return glad = false }
                try? await Task.sleep(for: .seconds(CampRoutine.celebration))
                if !Task.isCancelled { glad = false }
            }
            .onChange(of: session.gladMeal && lively && scenePhase == .active && previewSave == nil, initial: true) {
                _, cue in
                // A clearly finished meal makes him glad when the camp shows next; away from a stop it passes.
                guard cue else { return }
                session.gladMeal = false
                if living { glad = true }
            }
        }
    }

    /// The built pieces that take a tap, back to front.
    private func tapItems(
        _ roomOf: (String) -> CGRect?, phase: String, stages: CampRoutine.Stages, shelter: String, target: String
    ) -> [CampTaps.Item] {
        let actions = StoryDesign.current.hero.actions
        return Self.taps.compactMap { tap in
            guard let activity = CampRoutine.chosen(tap.piece, phase: phase, stages: stages, shelter: shelter),
                let room = roomOf(tap.zone)
            else { return nil }
            return CampTaps.Item(
                id: tap.zone, frame: CampTaps.part(tap.area, of: room), label: actions.label(of: activity),
                activity: activity, on: target == activity)
        }
    }
    private func heroTapItem(_ room: CGRect) -> CampTaps.Item {
        CampTaps.Item(
            id: "hero", frame: CampTaps.part(Self.heroArea, of: room),
            label: StoryDesign.current.hero.actions.label(of: "idle"), activity: "idle", on: false)
    }

    /// A tap on a piece: Chewy goes to its activity, or back to the clearing if he is at it already. The
    /// routine's own activity and the joy end either way, as `choose` in `useCampRoutine.js`.
    private func choose(_ activity: String, current: String) {
        if current == activity { return release() }
        glad = false
        clock.activity = nil
        asked = activity
    }
    private func release() {
        glad = false
        clock.activity = nil
        asked = nil
    }
}

/// The scene is a picture to VoiceOver; the parts of its pieces that take a tap lie over it. A chosen activity
/// lasts as one of the routine's, then the routine goes on; a new stop, time of day or stage ends it.
private struct CampTapLayer: ViewModifier {
    let items: [CampTaps.Item]
    let hero: CampTaps.Item?
    @Binding var asked: String?
    let key: String
    let choose: (String) -> Void
    let release: () -> Void

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(true)
            .overlay(alignment: .topLeading) { CampTaps(items: items, hero: hero, choose: choose, release: release) }
            .onChange(of: key) { asked = nil }
            .task(id: asked) {
                guard let activity = asked else { return }
                try? await Task.sleep(for: .seconds(CampRoutine.length(of: activity)))
                if !Task.isCancelled, asked == activity { asked = nil }
            }
    }
}

/// The parts of the pieces that take a tap, unseen: buttons for VoiceOver, a piece's selected while Chewy is
/// at its activity.
private struct CampTaps: View {
    struct Item: Identifiable {
        let id: String
        let frame: CGRect
        let label, activity: String
        let on: Bool
    }
    let items: [Item]
    let hero: Item?
    let choose: (String) -> Void
    let release: () -> Void

    /// Left, top, width and height in parts of a room.
    static func part(_ area: [Double], of room: CGRect) -> CGRect {
        CGRect(
            x: room.minX + room.width * area[0], y: room.minY + room.height * area[1],
            width: room.width * area[2], height: room.height * area[3])
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(items) { item in
                area(item) { choose(item.activity) }
            }
            if let hero { area(hero, action: release) }
        }
    }

    private func area(_ item: Item, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Color.clear.contentShape(RoundedRectangle(cornerRadius: min(item.frame.width, item.frame.height) * 0.25))
        }
        .buttonStyle(.plain)
        .frame(width: item.frame.width, height: item.frame.height)
        .position(x: item.frame.midX, y: item.frame.midY)
        .accessibilityLabel(item.label)
        .accessibilityAddTraits(item.on ? .isSelected : [])
    }
}

struct StoryCampView: View {
    var mirrorTransition: Namespace.ID?
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    #if DEBUG
        @State private var serverSheet = false
    #endif
    var body: some View {
        let located = session.campComponents.first { $0.direction == nav.located }
        let attention =
            session.save.meals.last(where: \.isNew) ?? session.save.meals.last(where: { !$0.isReady })
        GeometryReader { g in
            let screen = g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom
            ZStack {
                CampLandscape(
                    located: nav.located ?? nav.moment?.direction, mirrorTransition: mirrorTransition,
                    lively: nav.path.isEmpty)
                    .ignoresSafeArea()
                VStack(spacing: 7) {
                    Group {
                        HStack {
                            if let located {
                                // The piece a result pointed at, on a tag of the camp menu, and the way back.
                                let stage = session.save.stages(on: session.today)[located.direction] ?? 0
                                VStack(alignment: .leading, spacing: 8) {
                                    Button {
                                        nav.located = nil
                                    } label: {
                                        HStack(spacing: 8) {
                                            Art(located.drawing(stage)).frame(width: 34, height: 34)
                                                .accessibilityHidden(true)
                                            VStack(alignment: .leading) {
                                                Text(located.name).campHeading(15)
                                                Text(located.states[stage]).font(.caption2.weight(.semibold))
                                            }
                                            CampIcon("close").frame(width: 15, height: 15)
                                        }
                                        .padding(.horizontal, 10).frame(minHeight: 46)
                                        .foregroundStyle(Color.campDockInk).campSticker(.campDock, radius: 14, edge: 2)
                                    }
                                    Button {
                                        nav.located = nil
                                        nav.path = nav.returnPath
                                    } label: {
                                        HStack(spacing: 6) {
                                            CampIcon("back").frame(width: 17, height: 17)
                                            Text("Back to the result").font(.subheadline.bold())
                                        }
                                        .padding(.horizontal, 12).frame(minHeight: 44)
                                        .foregroundStyle(Color.campDockInk).campSticker(.campDock, radius: 14, edge: 2)
                                    }
                                }
                            } else {
                                Menu {
                                    Picker(
                                        "Time of day",
                                        selection: Binding(
                                            get: { session.save.lighting },
                                            set: { value in _ = session.change { $0.lighting = value } }
                                        )
                                    ) {
                                        Text("Auto").tag(String?.none)
                                        ForEach(CampPhase.allCases, id: \.self) {
                                            Text($0.name).tag(String?($0.rawValue))
                                        }
                                    }
                                    if hasPrivacy {
                                        Divider()
                                        Button("Privacy", systemImage: "hand.raised") { nav.open(.consent) }
                                    }
                                    #if DEBUG
                                        Divider()
                                        Button {
                                            serverSheet = true
                                        } label: {
                                            Label(
                                                session.link == nil
                                                    ? "Analysis server: demo" : "Analysis server: connected",
                                                systemImage: "antenna.radiowaves.left.and.right")
                                        }
                                    #endif
                                } label: {
                                    // Written on the sky itself, so the shade keeps it readable over any backdrop.
                                    VStack(alignment: .leading, spacing: 0) {
                                        Text(verbatim: "nom diaries").font(.system(size: 29, weight: .heavy))
                                        HStack(spacing: 4) {
                                            Text(verbatim: "\(backgroundName) · \(phaseName)").lineLimit(1)
                                                .minimumScaleFactor(0.7)
                                            Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                                        }.font(.caption.weight(.semibold))
                                    }
                                    .foregroundStyle(Color.campSkyText)
                                    .shadow(color: Color.campSkyShade, radius: 1.5, y: 2)
                                    .shadow(color: Color.campSkyShade, radius: 3.5)
                                    .frame(minHeight: 44)
                                }
                                .accessibilityLabel(hasPrivacy ? "Time of day and privacy" : "Time of day")
                                .accessibilityValue(phaseName)
                                #if DEBUG
                                    .sheet(isPresented: $serverSheet) { ServerSheet() }
                                #endif
                            }
                            Spacer()
                            WalletChip(coin: true)
                        }
                        if session.exploration.found != session.exploration.seen {
                            Button {
                                nav.open(.findings)
                            } label: {
                                HStack(spacing: 8) {
                                    CampIcon("star").frame(width: 26, height: 26)
                                    VStack(alignment: .leading) {
                                        Text("Chewy found a new hat").font(.subheadline.bold())
                                        Text("See the finds").font(.caption.weight(.semibold))
                                    }
                                }
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .foregroundStyle(Color.campDockInk).campSticker(.campDock, radius: 16, edge: 2)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Spacer()
                        if let meal = attention, located == nil {
                            Button {
                                nav.open(.record(meal.id))
                            } label: {
                                // The entry that asks for a look: its print, its name, and the mark of its state.
                                HStack(spacing: 10) {
                                    PhotoStack(photos: meal.input.photos, size: 36)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(meal.title).campHeading(15).lineLimit(2).multilineTextAlignment(.leading)
                                        Text(meal.status).font(.caption.weight(.semibold)).opacity(0.75)
                                    }
                                    Spacer(minLength: 0)
                                    StatusMark(meal: meal, size: 30)
                                }
                                .padding(.horizontal, 10).padding(.vertical, 7)
                                .foregroundStyle(Color.campDockInk).campSticker(.campDock, radius: 18)
                            }.buttonStyle(CampPress())
                        }
                        if attention == nil, nav.moment == nil, located == nil, let note = session.note {
                            CampNoteCard(note: note)
                        }
                        if attention == nil, let moment = nav.moment {
                            // What the meal changed, as the piece before and after.
                            HStack(spacing: 6) {
                                if let was = moment.was {
                                    Art(was).frame(width: 30, height: 30, alignment: .bottom)
                                        .saturation(0.7).opacity(0.7)
                                    CampIcon("arrow").frame(width: 14, height: 14).opacity(0.8)
                                }
                                Art(moment.image).frame(width: 42, height: 40, alignment: .bottom)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(moment.title).campHeading(15).lineLimit(2)
                                    Text(moment.message).font(.caption.weight(.semibold)).opacity(0.75)
                                }.padding(.leading, 4)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .foregroundStyle(Color.campDockInk).campSticker(.campDock, radius: 18)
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
    private var phaseName: String { CampPhase(hour: session.campHour).name }
    /// Something leaves the phone, so there is something to decide about it.
    private var hasPrivacy: Bool { session.sendsMeals || session.canCount }
}

/// A note of the first days over the camp: the invitation to the first meal, or why the pieces start over
/// on a new day. The words are Storybook's (`ScreenStudy.jsx`).
private struct CampNoteCard: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    let note: CampSession.CampNote
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(note == .invitation ? "This is your camp" : "A new day at camp").campHeading(18)
                    .accessibilityAddTraits(.isHeader)
                Text(
                    note == .invitation
                        ? "Take a look around, or add your first meal to the journal."
                        : "The tent is waiting to be put up again today. Your things are still with you, and past days are there to revisit on your journey."
                )
                .font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            if note == .invitation {
                HStack(spacing: 10) {
                    CampButton(title: "Later") { session.closeNote(note) }
                    CampButton(title: "Add a meal", primary: true) {
                        session.closeNote(note)
                        nav.open(.capture)
                    }
                }
            } else {
                CampButton(title: "Got it", primary: true) { session.closeNote(note) }
            }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Color.campDockInk).campSticker(.campPaper, radius: 20)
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
                page("Journey", StyleV1.icon("map"), .path)
                Button {
                    nav.open(.journal(nil))
                } label: {
                    item("Today", StyleV1.icon("notes")).overlay(alignment: .topTrailing) {
                        if active {
                            Circle().fill(Color(red: 0.78, green: 0.341, blue: 0.149))
                                .overlay { Circle().strokeBorder(Color.campDock, lineWidth: 2) }
                                .frame(width: 9, height: 9).padding(.top, 6).padding(.trailing, width * 0.18 * 0.14)
                        }
                    }
                }.accessibilityLabel("Open today’s food journal")
                Color.clear.frame(width: width * 0.22, height: 1)
                page("Backpack", StyleV1.icon("backpack"), .backpack)
                page("Mirror", StyleV1.icon("mirror"), .mirror)
            }.padding(.bottom, 5)
            Button {
                nav.open(.capture)
            } label: {
                Circle().fill(Color.campAmber)
                    .overlay { Circle().strokeBorder(Color.campRim, lineWidth: 2) }
                    .overlay { Art(StyleV1.icon("camera")).frame(width: 34, height: 34) }
                    .frame(width: lens, height: lens)
                    .background { Circle().fill(Color.campRim).offset(y: 3) }
                    .background { Circle().fill(Color.campDock).padding(-5) }
            }.accessibilityLabel("Add a meal").padding(.bottom, 13)
        }
        .frame(height: Self.height, alignment: .bottom)
        // The places are fixed parts of the screen, so the words grow only as far as they fit.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
    private func page(_ title: LocalizedStringResource, _ icon: String, _ page: CampPage) -> some View {
        Button {
            nav.open(page)
        } label: {
            item(title, icon)
        }
    }
    private func item(_ title: LocalizedStringResource, _ icon: String) -> some View {
        VStack(spacing: 3) {
            Art(icon).frame(height: 30)
            Text(title).font(.caption.bold()).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(Color.campDockInk)
        .frame(width: width * 0.18, height: 64).contentShape(Rectangle())
    }
}
