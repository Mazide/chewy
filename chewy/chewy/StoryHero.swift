import SwiftUI

struct MirrorCatalog: Decodable {
    let options: [String: [[String]]]
    let categories: [[String]]
    let defaults: [String: String]
    let pages: [String: Int]

    static let shared: Self = {
        guard let url = Bundle.main.url(forResource: "MirrorCatalog", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let catalog = try? JSONDecoder().decode(Self.self, from: data)
        else { preconditionFailure("Missing mirror catalogue") }
        return catalog
    }()
}

@MainActor extension CampSave {
    // Older native sessions stored translated labels. Resolve them once when reading the profile.
    var mirrorChoices: [String: String] {
        let catalog = MirrorCatalog.shared
        var result = catalog.defaults
        let legacy = ["skin": "Оттенок кожи", "hair": "Причёска", "shirt": "Рубашка", "trousers": "Брюки"]
        if mirror["Пол"] == "Девочка" { result["base"] = "girl" }
        for (field, old) in legacy {
            if let choice = catalog.options[field]?.first(where: { $0[1] == mirror[old] }) { result[field] = choice[0] }
        }
        if equipment?["outfit"] == "outfit-trail" {
            for field in ["topStyle", "bottomStyle", "shoes"] { result[field] = "trail" }
        }
        for field in result.keys {
            guard let value = mirror[field] else { continue }
            if catalog.options[field]?.contains(where: { $0[0] == value }) == true
                || (["freckles", "moustache"].contains(field) && ["true", "false"].contains(value))
                || (value == "trail" && owned.contains("outfit-trail")
                    && ["topStyle", "bottomStyle", "shoes"].contains(field))
            {
                result[field] = value
            }
        }
        return result
    }

    static func findingHat(_ route: String) -> String {
        route == CampExploration.routes[0] ? "hat-bucket" : "hat-trail"
    }
    var wornHat: String {
        exploration?.equipped.map(Self.findingHat) ?? equipment?["starterHat"] ?? "none"
    }
    mutating func wearHat(_ id: String) {
        var findings = exploration ?? CampExploration()
        findings.equipped = findings.found.first { Self.findingHat($0) == id }
        exploration = findings
        var gear = equipment ?? [:]
        gear["starterHat"] = ["hat-cap", "hat-beanie"].contains(id) ? id : nil
        equipment = gear
    }
}

// Each PDF page contains an original vector component. All figure layers use
// the same 506 × 1060 artboard, while tile pages keep their authored crop.
struct MirrorVector: View, Equatable {
    let keys: [String]
    var viewport: CGRect?
    @Environment(\.campTint) private var tint
    // Equal layers keep their drawing while a living head moves them.
    static func == (a: Self, b: Self) -> Bool { a.keys == b.keys && a.viewport == b.viewport }
    private static let document: CGPDFDocument = {
        guard let url = Bundle.main.url(forResource: "MirrorLayers", withExtension: "pdf"),
            let doc = CGPDFDocument(url as CFURL)
        else { preconditionFailure("Missing mirror vectors") }
        return doc
    }()

    var body: some View {
        let pages = keys.map { key -> CGPDFPage in
            guard let id = MirrorCatalog.shared.pages[key], let page = Self.document.page(at: id)
            else { preconditionFailure("Missing mirror layer: " + key) }
            return page
        }
        let box = viewport ?? pages[0].getBoxRect(.mediaBox)
        Canvas { context, size in
            var context = context
            context.tint(tint)
            context.withCGContext { cg in
                cg.scaleBy(x: size.width / box.width, y: size.height / box.height)
                cg.translateBy(x: -box.minX, y: -box.minY)
                for page in pages {
                    cg.saveGState()
                    cg.translateBy(x: 0, y: page.getBoxRect(.mediaBox).height)
                    cg.scaleBy(x: 1, y: -1)
                    cg.drawPDFPage(page)
                    cg.restoreGState()
                }
            }
        }.aspectRatio(box.width / box.height, contentMode: .fit).clipped()
    }
}

struct StoryHero: View {
    static let aspect: CGFloat = 506 / 1060
    let look: [String: String]
    let hat: String
    let stick: Bool
    var portrait = false
    private var animated = false
    /// At a stop of the journey the head lives: it glances, the gaze wanders and the face takes the
    /// expression, as in the story «Путешествие · Живой лагерь».
    private var living = false
    /// What Chewy does at the stop: the face, the head and the arms follow it. While he walks, they rest.
    private var action = "idle"
    private var walking = false
    /// On his way, his legs step with the walk.
    private var travel: CampTravel?

    init(
        _ save: CampSave, tryingHat: String? = nil, animated: Bool = false, living: Bool = false, action: String = "idle",
        walking: Bool = false, travel: CampTravel? = nil
    ) {
        self.animated = animated
        self.living = living
        self.action = action
        self.walking = walking || travel != nil
        self.travel = travel
        look = save.mirrorChoices
        hat = tryingHat.map(CampSave.findingHat) ?? save.wornHat
        stick = save.equipment?["prop"] == "prop-stick"
    }
    init(look: [String: String], hat: String, stick: Bool, portrait: Bool) {
        self.look = look
        self.hat = hat
        self.stick = stick
        self.portrait = portrait
    }

    // The exported pages include the upper group's SVG translation (-1, -6.5).
    // Breathing pivots at 50%, 59% of the artboard; blinking pivots at the eyes' center.
    nonisolated fileprivate static let breathOrigin = UnitPoint(x: 252 / 506, y: 618.9 / 1060)
    nonisolated private static let eyeCenter = UnitPoint(x: 252 / 506, y: 211.5 / 1060)

    var body: some View {
        let base = look["base"]!
        let skin = look["skin"]!
        let shirt = look["shirt"]!
        let trousers = look["trousers"]!
        let top = look["topStyle"]!
        let bottom = look["bottomStyle"]!
        let shoes = look["shoes"]!
        let low = ["sneakers", "slippers"].contains(shoes)
        let head = [look["hair"]!, skin, hat == "none" ? "bare" : "hat"].joined(separator: "/")
        let dark = ["brown", "deep"].contains(skin)
        let lower = [
            bottom == "trail"
                ? "trail/bottom" : "lower/\(bottom)/\(trousers)/\(low)/\(bottom == "shorts" ? skin : "peach")",
            shoes == "trail" ? "trail/shoes" : "shoes/" + shoes,
        ]
        let upper = [
            top == "trail" ? "trail/top" : "upper/\(top)/\(base)/\(shirt)",
            stick ? "stick" : nil, "hands/\(base)/\(skin)", "neck/" + head,
            top == "sweater" ? "collar/" + shirt : nil, "fringe/" + head,
        ].compactMap { $0 }
        let eyes = ["eyes/" + skin]
        let features = [
            "smile/" + skin,
            look["freckles"] == "true" ? "detail/freckles/\(dark)" : nil,
            look["moustache"] == "true" ? "detail/moustache/\(dark)" : nil,
            look["eyewear"] == "none" ? nil : "glasses/" + look["eyewear"]!,
            hat == "none" ? nil : "hat/" + hat,
        ].compactMap { $0 }

        Group {
            if living {
                let actions = StoryDesign.current.hero.actions
                let asleep = !walking && actions.asleep.contains(action)
                // While he holds a can or a nut, or cheers, the torso has no sleeves: the arms are drawn apart.
                let arms = !walking && actions.arms.contains(action) && top != "trail"
                // The trail outfit has no legs of its own to step with: it glides.
                let stepping = travel != nil && bottom != "trail" && shoes != "trail"
                TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !stepping)) { timeline in
                let frame = travel.flatMap { walk -> CampStride.Frame? in
                    guard stepping else { return nil }
                    let t = walk.time(at: timeline.date)
                    return CampStride.frame(
                        at: t * t * (3 - 2 * t), steps: walk.steps, dx: -walk.shift.width, dy: -walk.shift.height,
                        width: walk.to.width)
                }
                // The upper body leans to the way and bobs with each step: `translate(facing*9-1 -6.5-rise*turn*12)`.
                let sway = frame.map { CGSize(width: $0.facing * 9, height: -$0.rise * $0.turn * 12) } ?? .zero
                ZStack {
                    if let frame {
                        HeroStep(
                            frame: frame, base: lower[0], shoes: lower[1], cut: bottom,
                            fill: bottom == "shorts" ? Self.paint("skin", skin) : Self.paint("trousers", trousers))
                    } else {
                        MirrorVector(keys: lower)
                    }
                    ZStack {
                        if arms {
                            MirrorVector(keys: ["torso/\(top)/\(base)/\(shirt)"])
                            HeroArms(
                                action: action, skin: Self.paint("skin", skin),
                                fabric: top == "vest" ? Color(css: HeroArmsArt.linen) : Self.paint("shirt", shirt),
                                fitted: base == "girl", moving: animated)
                        } else {
                            MirrorVector(keys: Array(upper.prefix { !$0.hasPrefix("neck/") }))
                        }
                        HeroHead(
                            neck: ["neck/" + head] + (top == "sweater" ? ["collar/" + shirt] : []), fringe: ["fringe/" + head],
                            marks: Array(features.dropFirst().filter { !$0.hasPrefix("hat/") }),
                            hat: features.filter { $0.hasPrefix("hat/") },
                            expression: walking ? "idle" : actions.expression(of: action),
                            moustache: look["moustache"] == "true", deep: skin == "deep", moving: animated && !walking,
                            action: walking ? nil : action, asleep: asleep)
                    }.modifier(Breathing(active: animated && !asleep && !walking))
                    .visualEffect { content, proxy in
                        content.offset(
                            x: sway.width * proxy.size.width / 506, y: sway.height * proxy.size.width / 506)
                    }
                }
                .aspectRatio(Self.aspect, contentMode: .fit)
                .modifier(Hop(active: animated && !walking && action == "joy", hop: actions.hop))
                }
            } else if animated {
                ZStack {
                    MirrorVector(keys: lower)
                    ZStack {
                        MirrorVector(keys: upper)
                        MirrorVector(keys: eyes)
                            .keyframeAnimator(initialValue: CGFloat(1)) { content, scale in
                                content.scaleEffect(x: 1, y: scale, anchor: Self.eyeCenter)
                            } keyframes: { _ in
                                KeyframeTrack {
                                    LinearKeyframe(1, duration: 5.3 * 0.86)
                                    LinearKeyframe(0.09, duration: 5.3 * 0.025)
                                    LinearKeyframe(1, duration: 5.3 * 0.025)
                                    LinearKeyframe(1, duration: 5.3 * 0.09)
                                }
                            }
                        MirrorVector(keys: features)
                    }.modifier(Breathing(active: true))
                }.aspectRatio(Self.aspect, contentMode: .fit)
            } else {
                MirrorVector(
                    keys: lower + upper + eyes + features,
                    viewport: portrait ? CGRect(x: -12, y: -29, width: 528, height: 398) : nil)
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Чуви").accessibilityAddTraits(.isImage)
    }
}

extension StoryHero {
    /// A colour of the catalogue: skin or shirt.
    static func paint(_ field: String, _ id: String) -> Color {
        Color(css: MirrorCatalog.shared.options[field]?.first { $0[0] == id }?[2] ?? HeroArmsArt.ink)
    }
}

/// The glad hop of the whole hero, once as the joy begins: `chewy-hop`, in parts of his height.
private struct Hop: ViewModifier {
    let active: Bool
    let hop: StoryDesign.Hero.Loop
    @State private var start: Date?

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: start == nil)) { timeline in
            let time = start.map { timeline.date.timeIntervalSince($0) } ?? hop.seconds
            let shift = time < hop.seconds ? HeroLoop.value(of: hop, at: time).first ?? 0 : 0
            content.visualEffect { effect, proxy in effect.offset(y: shift * proxy.size.height) }
        }
        .onChange(of: active, initial: true) { _, glad in start = glad ? .now : nil }
        .task(id: start) {
            guard start != nil else { return }
            try? await Task.sleep(for: .seconds(hop.seconds))
            if !Task.isCancelled { start = nil }
        }
    }
}

/// The breath of the upper body and the head: `chewy-dressed-breath`, 4 s.
private struct Breathing: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        if active {
            content.keyframeAnimator(initialValue: CGFloat(0)) { content, breath in
                content.scaleEffect(x: 1 + 0.008 * breath, y: 1 + 0.01 * breath, anchor: StoryHero.breathOrigin)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(1, duration: 2, timingCurve: .easeInOut)
                    LinearKeyframe(0, duration: 2, timingCurve: .easeInOut)
                }
            }
        } else {
            content
        }
    }
}
