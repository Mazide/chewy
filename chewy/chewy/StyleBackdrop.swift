import SwiftUI

/// The time of day of the camp, by the names Storybook gives it (`DAY_PHASES`).
nonisolated enum CampPhase: String, CaseIterable, Sendable {
    case morning, day, evening, night

    init(hour: Int) {
        self = HeroRules.isNight(hour: hour) ? .night : hour < 10 ? .morning : hour < 17 ? .day : .evening
    }
    /// An hour in the middle of the phase, for a camp whose light the person has chosen.
    var hour: Int {
        switch self {
        case .morning: 8
        case .day: 12
        case .evening: 19
        case .night: 23
        }
    }
    var name: String {
        switch self {
        case .morning: .localized("Morning")
        case .day: .localized("Day")
        case .evening: .localized("Evening")
        case .night: .localized("Night")
        }
    }
}

/// A CSS filter of the time of day as a rule writes it, `brightness(.87) sepia(.14)`:
/// its functions become one colour matrix with the matrices the Filter Effects spec gives.
nonisolated struct CampTint: Equatable, Sendable {
    enum Kind: Sendable {
        case brightness, sepia, saturate
    }
    struct Step: Equatable, Sendable {
        let kind: Kind
        let amount: Float
    }
    let steps: [Step]

    init?(_ css: String) {
        var steps: [Step] = []
        for part in css.split(separator: ")") where !part.trimmingCharacters(in: .whitespaces).isEmpty {
            let pair = part.split(separator: "(")
            let name = pair.first?.trimmingCharacters(in: .whitespaces) ?? ""
            let number = pair.count == 2 ? pair[1].trimmingCharacters(in: .whitespaces) : ""
            let kind: Kind? =
                switch name {
                case "brightness": .brightness
                case "sepia": .sepia
                case "saturate": .saturate
                default: nil
                }
            guard let kind, let amount = Float(number.hasPrefix(".") ? "0" + number : number) else { return nil }
            steps.append(Step(kind: kind, amount: amount))
        }
        guard (1...2).contains(steps.count) else { return nil }
        self.steps = steps
    }
}

nonisolated extension CampTint.Step {
    /// Rows by output channel: red, green, blue.
    var rows: [[Float]] {
        let a = amount
        switch kind {
        case .brightness:
            return [[a, 0, 0], [0, a, 0], [0, 0, a]]
        case .sepia:
            let b = 1 - a
            return [
                [0.393 + 0.607 * b, 0.769 - 0.769 * b, 0.189 - 0.189 * b],
                [0.349 - 0.349 * b, 0.686 + 0.314 * b, 0.168 - 0.168 * b],
                [0.272 - 0.272 * b, 0.534 - 0.534 * b, 0.131 + 0.869 * b],
            ]
        case .saturate:
            return [
                [0.213 + 0.787 * a, 0.715 - 0.715 * a, 0.072 - 0.072 * a],
                [0.213 - 0.213 * a, 0.715 + 0.285 * a, 0.072 - 0.072 * a],
                [0.213 - 0.213 * a, 0.715 - 0.715 * a, 0.072 + 0.928 * a],
            ]
        }
    }
}

nonisolated extension CampTint {
    /// All the functions as one matrix, each applied to what the one before it gave.
    var rows: [[Float]] {
        var m: [[Float]] = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]
        for step in steps {
            let s = step.rows
            m = (0..<3).map { i in (0..<3).map { j in (0..<3).reduce(0) { $0 + s[i][$1] * m[$1][j] } } }
        }
        return m
    }
    var matrix: ColorMatrix {
        let m = rows
        var matrix = ColorMatrix()
        (matrix.r1, matrix.r2, matrix.r3) = (m[0][0], m[0][1], m[0][2])
        (matrix.g1, matrix.g2, matrix.g3) = (m[1][0], m[1][1], m[1][2])
        (matrix.b1, matrix.b2, matrix.b3) = (m[2][0], m[2][1], m[2][2])
        return matrix
    }
}

extension EnvironmentValues {
    /// The light of the time of day over the drawings of the camp; nil in daylight.
    @Entry var campTint: CampTint? = nil
}

extension GraphicsContext {
    /// Filters what is drawn next as the story's CSS filters it at this time of day.
    mutating func tint(_ tint: CampTint?) {
        if let tint { addFilter(.colorMatrix(tint.matrix)) }
    }
}

nonisolated extension StoryDesign.Backdrop {
    /// The scene of style v1 that a scenery from the backpack shows. Nil for anything else: a stop
    /// of the journey draws its own ground (`JourneyBackdrop`), a picture keeps its own.
    func scene(of background: String) -> String? {
        guard background.hasPrefix("scenery-") else { return nil }
        let id = String(background.dropFirst("scenery-".count))
        return horizons[id] == nil ? nil : id
    }
    /// The filter of a time of day on the backdrop (`backdrop`) or on the pieces of the camp (`pieces`).
    func tint(_ layer: String, at phase: CampPhase) -> CampTint? {
        tints[layer]?[phase.rawValue].flatMap(CampTint.init)
    }
}

nonisolated extension Color {
    /// A colour written `#rrggbb`.
    init(css: String) {
        let value = UInt32(css.dropFirst(), radix: 16) ?? 0
        self.init(
            red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255)
    }
}

/// The camp backdrop of style v1, as `CampBackdrop.jsx` draws it in the story «B · В стиле Чуви»:
/// the sky, the terrain of the scene with its sky cut out and the details on it, the morning
/// light and the rain. The plates come from `prototype/scripts/export-style-backdrops.mjs`.
struct StyleBackdrop: View {
    let scene: String
    let phase: CampPhase
    let weather: CampSky
    let moving: Bool
    @State private var since = Date()

    // The story stretches every layer over the whole scene, whatever the screen's proportion
    // (`.art-v1 .sandbox-background .camp-backdrop { height: 100% }`, plates with `object-fit: fill`),
    // so each layer here fills the frame it is given.
    var body: some View {
        let backdrop = StoryDesign.current.backdrop
        let painter = BackdropPainter(backdrop: backdrop, scene: scene, phase: phase, weather: weather.rawValue)
        ZStack {
            BackdropLayer(since: since, moving: moving && weather != .clear, pace: .calm) { context, size, time in
                painter.drawSky(in: context, size: size, at: time)
            }
            Canvas { context, size in
                var context = context
                context.tint(backdrop.tint("backdrop", at: phase))
                let whole = CGRect(origin: .zero, size: size)
                context.draw(Image(decorative: "v1-terrain-" + scene), in: whole)
                if scene != "01-lake" { context.draw(Image(decorative: "v1-details-" + scene), in: whole) }
            }
            if phase == .morning, weather == .clear {
                Canvas { context, size in BackdropPainter.drawGroundLight(in: context, size: size) }
                    .mask { Image(decorative: "v1-ground-" + scene).resizable() }
                if backdrop.waterDepth[scene] != nil {
                    Canvas { context, size in painter.drawWater(in: context, size: size) }
                }
            }
            if weather == .rain {
                BackdropLayer(since: since, moving: moving) { context, size, time in
                    painter.drawRain(in: context, size: size, at: time)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A drawn layer of the backdrop, moving from `since` while it moves.
struct BackdropLayer: View {
    let since: Date
    let moving: Bool
    var pace = CampFrames.Pace.quick
    let draw: (GraphicsContext, CGSize, Double?) -> Void

    var body: some View {
        if moving {
            TimelineView(CampFrames(pace)) { timeline in
                let time = max(timeline.date.timeIntervalSince(since), 0)
                Canvas { context, size in draw(context, size, time) }
            }
        } else {
            Canvas { context, size in draw(context, size, nil) }
        }
    }
}

/// The drawn parts of `CampBackdrop.jsx`, in the 600 × 1297 box its SVG layers stretch over the backdrop.
/// The tables come from `StoryDesign.json`; shapes and positions written inline in the component are here.
nonisolated struct BackdropPainter: Sendable {
    let backdrop: StoryDesign.Backdrop
    let scene: String
    let phase: CampPhase
    /// `clear`, `cloudy` or `rain`.
    let weather: String
    /// The skyline over the drawing of a stop, where the scene has none of its own.
    var skyline: CGFloat? = nil

    static let box = CGSize(width: 600, height: 1297)
    private static let moon = VectorArt.path(
        "M354 90 C340 109 352 133 377 132 C366 148 339 145 329 128 C318 109 333 91 354 90Z")
    private static let cloudShade = VectorArt.path(
        "M13 34 Q39 31 60 33 Q88 34 111 32 Q142 29 175 35 Q138 35 107 36 Q56 38 13 34Z")
    private static let morningHaze = [
        ("M53 5 Q105 0 144 3 T224 3 Q249 1 283 3 Q245 6 210 7 T140 7 Q102 5 53 5Z", 0.56),
        ("M292 -30 Q327 -35 359 -33 Q393 -30 427 -33 Q403 -26 359 -29 Q328 -31 292 -30Z", 0.38),
    ]
    private static let dayHaze = [
        "M72 -12 C111 -14 114 -21 139 -23 Q158 -25 175 -23 Q145 -22 132 -17 Q112 -11 72 -12Z",
        "M130 -8 Q154 -12 165 -14 Q182 -17 201 -15 Q183 -14 170 -11 Q150 -7 130 -8Z",
    ]
    private static let reflection = [
        ("M-9 3 Q1 2 11 3 Q7 5 -8 5Z", 0.65),
        ("M-17 11 Q-11 9 -3 10 L14 9 Q17 12 5 12 Q-7 11 -17 12Z", 0.57),
        ("M-13 20 Q-5 18 5 19 Q18 17 24 19 Q20 21 9 21 Q-5 20 -13 22Z", 0.47),
        ("M-23 32 Q-14 29 -4 30 L5 30 Q-4 33 -21 34Z M12 30 Q21 28 29 29 L24 31Z", 0.38),
        ("M-14 43 Q-6 41 4 42 L18 41 Q14 44 4 44Z", 0.24),
    ]

    private var horizon: CGFloat { skyline ?? backdrop.horizons[scene] ?? Self.box.height * 0.28 }

    private func boxed(_ context: GraphicsContext, _ size: CGSize) -> GraphicsContext {
        var context = context
        context.scaleBy(x: size.width / Self.box.width, y: size.height / Self.box.height)
        return context
    }

    // MARK: Sky

    func drawSky(in context: GraphicsContext, size: CGSize, at time: Double?) {
        let c = boxed(context, size)
        let morning = phase == .morning
        let evening = phase == .evening
        let night = phase == .night
        let clear = weather == "clear"
        let lowSun = morning || evening
        let colors = (backdrop.skyColors[phase.rawValue]?[weather] ?? []).map(Color.init(css:))
        guard colors.count == 3 else { return }
        let sunX: CGFloat = morning ? backdrop.sunriseX : evening ? 414 : 338
        let sunY: CGFloat = lowSun ? horizon - (morning ? 16 : 10) : (horizon * 0.29).rounded()
        let radius: CGFloat = lowSun ? 32 : 23
        let sun = Color(css: morning ? "#fff1cb" : evening ? "#ffd398" : "#fff5d3")

        // The ramp runs down to the skyline and keeps its last colour below it.
        c.fill(
            Path(CGRect(origin: .zero, size: Self.box)),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: colors[0], location: 0), .init(color: colors[1], location: morning ? 0.6 : 0.66),
                    .init(color: colors[2], location: 1),
                ]), startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))
        if lowSun && weather != "rain" {
            // The glow of the low sun fills its ellipse as a gradient in the ellipse's own box.
            let rect = CGRect(x: sunX - 236, y: sunY - horizon * 0.41, width: 472, height: horizon * 0.82)
            var glow = c
            glow.opacity = clear ? 1 : 0.45
            glow.clip(to: Path(ellipseIn: rect))
            glow.translateBy(x: rect.minX, y: rect.minY)
            glow.scaleBy(x: rect.width, y: rect.height)
            glow.fill(
                Path(CGRect(x: 0, y: 0, width: 1, height: 1)),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: sun.opacity(0.88), location: 0), .init(color: sun.opacity(0.46), location: 0.4),
                        .init(color: sun.opacity(0), location: 1),
                    ]), center: CGPoint(x: 0.5, y: 0.5), startRadius: 0, endRadius: 0.5))
        }
        if clear {
            if night {
                let light = Color(css: "#f4e3ae")
                for (i, star) in backdrop.stars.enumerated() where star.count == 2 {
                    let r: CGFloat = i % 3 == 0 ? 2.5 : 1.7
                    c.fill(Path(ellipseIn: CGRect(x: star[0] - r, y: star[1] - r, width: 2 * r, height: 2 * r)), with: .color(light))
                }
                if let moon = Self.moon { c.fill(moon, with: .color(light)) }
            } else {
                c.fill(
                    Path(ellipseIn: CGRect(x: sunX - radius, y: sunY - radius, width: 2 * radius, height: 2 * radius)),
                    with: .color(sun))
            }
        }
        if morning && clear {
            var haze = c
            haze.translateBy(x: 0, y: sunY)
            for (d, opacity) in Self.morningHaze {
                guard let path = VectorArt.path(d) else { continue }
                var layer = haze
                layer.opacity = opacity
                layer.fill(path, with: .color(Color(css: "#ffead2")))
            }
        }
        if phase == .day && clear {
            var haze = c
            haze.translateBy(x: 0, y: horizon * 0.28)
            haze.drawLayer { layer in
                layer.opacity = 0.48
                for d in Self.dayHaze {
                    if let path = VectorArt.path(d) { layer.fill(path, with: .color(Color(css: "#eef5ef"))) }
                }
            }
        }
        if !clear { drawClouds(in: c, at: time) }
    }

    /// The cloud banks drift back and forth: `camp-backdrop-cloud-drift`, ease-in-out, alternate.
    private func drawClouds(in context: GraphicsContext, at time: Double?) {
        guard let outline = VectorArt.path(backdrop.cloud) else { return }
        let key = weather == "rain" ? (phase == .night ? "nightRain" : "rain") : phase.rawValue
        let pair = (backdrop.clouds[key] ?? backdrop.clouds["day"] ?? []).map(Color.init(css:))
        guard pair.count == 2 else { return }
        for (i, bank) in backdrop.cloudBanks.enumerated() where bank.count == 3 {
            var cloud = context
            cloud.translateBy(x: bank[0], y: bank[1])
            cloud.scaleBy(x: bank[2], y: bank[2])
            if let time {
                let duration = 28 + 4 * Double(i)
                let cycles = (time + 8 * Double(i)) / duration
                var progress = cycles - cycles.rounded(.down)
                if Int(cycles.rounded(.down)) % 2 == 1 { progress = 1 - progress }
                cloud.translateBy(x: -30 + 66 * Self.easeInOut(progress), y: 0)
            }
            cloud.fill(outline, with: .color(pair[0]))
            cloud.stroke(outline, with: .color(pair[1]), style: StrokeStyle(lineWidth: 1.3, miterLimit: 4))
            if let shade = Self.cloudShade {
                var layer = cloud
                layer.opacity = 0.25
                layer.fill(shade, with: .color(pair[1]))
            }
        }
    }

    /// CSS `ease-in-out`, `cubic-bezier(.42, 0, .58, 1)`.
    static func easeInOut(_ x: Double) -> Double {
        func curve(_ u: Double, _ a: Double, _ b: Double) -> Double {
            3 * (1 - u) * (1 - u) * u * a + 3 * (1 - u) * u * u * b + u * u * u
        }
        var low = 0.0
        var high = 1.0
        for _ in 0..<32 {
            let u = (low + high) / 2
            if curve(u, 0.42, 0.58) < x { low = u } else { high = u }
        }
        return curve((low + high) / 2, 0, 1)
    }

    // MARK: Morning light

    /// `.camp-ground-light`: `radial-gradient(ellipse 46% 19% at 32.5% 37%, #ffe5a930, transparent)`.
    static func drawGroundLight(in context: GraphicsContext, size: CGSize) {
        var c = context
        c.translateBy(x: size.width * 0.325, y: size.height * 0.37)
        c.scaleBy(x: size.width * 0.46, y: size.height * 0.19)
        let light = Color(css: "#ffe5a9")
        c.fill(
            Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
            with: .radialGradient(
                Gradient(colors: [light.opacity(Double(0x30) / 255), light.opacity(0)]), center: .zero, startRadius: 0,
                endRadius: 1))
    }

    /// The sun's path on the water below the skyline of a lake or the sea.
    func drawWater(in context: GraphicsContext, size: CGSize) {
        guard let depth = backdrop.waterDepth[scene] else { return }
        var c = boxed(context, size)
        c.translateBy(x: backdrop.sunriseX, y: horizon)
        c.scaleBy(x: 1, y: depth / 52)
        for (d, opacity) in Self.reflection {
            guard let path = VectorArt.path(d) else { continue }
            var layer = c
            layer.opacity = opacity
            layer.fill(path, with: .color(Color(css: "#fff0c6")))
        }
    }

    // MARK: Rain

    /// A hundred drops, each falling on its own beat: `camp-drop`, linear. Still drops are fainter.
    func drawRain(in context: GraphicsContext, size: CGSize, at time: Double?) {
        let c = boxed(context, size)
        let color = Color(css: backdrop.rain[phase == .night ? "night" : "day"] ?? "#c5dcdf")
        for i in 0..<100 {
            let x = Double((i % 8) * 80 + (i * 37) % 83 - 18)
            let y = Double((i / 8) * 107 + (i * 29) % 89 - 30)
            let length = Double(10 + (i % 4) * 3)
            var drop = Path()
            drop.move(to: CGPoint(x: x, y: y))
            drop.addLine(to: CGPoint(x: x - length * 0.23, y: y + length))
            var layer = c
            if let time {
                let delay = -Double(i * 43 % 137) / 100
                let duration = 0.68 + Double(i % 5) * 0.1
                let cycles = (time - delay) / duration
                let p = cycles - cycles.rounded(.down)
                layer.translateBy(x: 5 - 23 * p, y: -20 + 97 * p)
                layer.opacity =
                    p < 0.18 ? 0.72 * p / 0.18 : p < 0.83 ? 0.72 - 0.09 * (p - 0.18) / 0.65 : 0.63 * (1 - p) / 0.17
            } else {
                layer.opacity = 0.42
            }
            layer.stroke(drop, with: .color(color), style: StrokeStyle(lineWidth: i % 4 == 0 ? 2.1 : 1.35, lineCap: .round))
        }
    }
}
