import SwiftUI

/// The backdrop of a stop of the journey, as `JourneyBackdrop.jsx` draws it in the story
/// «Путешествие · Живой лагерь»: the sky of `CampBackdrop.jsx` down to the stop's skyline, the
/// stop's own ground (`journey-stop-<n>`, written by `prototype/scripts/export-journey-backdrops.mjs`,
/// with its grass, ripples and mill moving), birds by day and what the biome carries in the air.
/// Like the story's, every layer stretches over the whole scene.
struct JourneyBackdrop: View {
    /// The stop by its place on the journey, from 0.
    let stop: Int
    let phase: CampPhase
    let weather: CampSky
    let moving: Bool
    @State private var since = Date()

    var body: some View {
        let design = StoryDesign.current
        let journey = design.journey
        let biome = design.stops.indices.contains(stop) ? design.stops[stop].biome : ""
        let air = JourneyAir(biome: biome, variant: journey.variant(ofStop: stop), phase: phase)
        let painter = BackdropPainter(
            backdrop: design.backdrop, scene: "journey", phase: phase, weather: weather.rawValue,
            skyline: journey.skyline(of: biome))
        ZStack {
            BackdropLayer(since: since, moving: moving && weather != .clear, pace: .calm) { context, size, time in
                painter.drawSky(in: context, size: size, at: time)
            }
            if air.birds && weather == .clear { JourneyBirds(since: since, moving: moving) }
            if let art = VectorArt.named(JourneyAir.drawing(ofStop: stop)) {
                VectorCanvas(art: art, since: moving ? since : nil).environment(\.campTint, journey.tint(at: phase))
            }
            if air.carries {
                BackdropLayer(since: since, moving: moving) { context, size, time in
                    air.drawAir(in: context, size: size, at: time)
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

/// The birds of a stop. The flock keeps its shape on its way, so it is drawn once and then only carried: a layer
/// as large as the scene, drawn anew for every frame, costs more than everything else in the sky.
private struct JourneyBirds: View {
    let since: Date
    let moving: Bool

    var body: some View {
        GeometryReader { geometry in
            let across = geometry.size.width / JourneyAir.sky.width
            let down = geometry.size.height / JourneyAir.sky.height
            let room = JourneyAir.flockRoom
            let flock = Canvas { context, _ in
                var context = context
                context.scaleBy(x: across, y: down)
                context.translateBy(x: -room.minX, y: -room.minY)
                JourneyAir.drawBirds(in: context)
            }
            .frame(width: room.width * across, height: room.height * down)
            TimelineView(CampFrames(paused: !moving)) { timeline in
                let way = moving ? JourneyAir.flight(at: max(timeline.date.timeIntervalSince(since), 0)) : .zero
                flock.offset(x: (room.minX + way.width) * across, y: (room.minY + way.height) * down)
            }
        }
    }
}

/// The birds and the air of a stop, written as `JourneyBackdrop.jsx` writes them inline, and moving
/// as `journey-camp.css` moves them. Still, they keep the places the story gives them without motion.
nonisolated struct JourneyAir: Sendable {
    let biome: String
    let variant: Int
    let phase: CampPhase

    static func drawing(ofStop stop: Int) -> String { "journey-stop-\(stop + 1)" }

    private var flakes: Bool { biome == "snow" }
    private var leaves: Bool { biome == "grove" }
    private var flies: Bool { phase == .night && ["lake", "meadow", "forest", "mushroom"].contains(biome) }
    /// Birds cross the sky by day, but not over the snow.
    var birds: Bool { phase != .night && !flakes }
    var carries: Bool { flakes || leaves || flies }

    fileprivate static let sky = CGSize(width: 600, height: 1297)
    private static let air = CGSize(width: 390, height: 844)
    private static let flock = VectorArt.path(
        "M59 137Q68 134 75 143Q78 133 90 131M105 118Q113 117 117 123Q121 115 129 116M109 156Q115 154 119 161Q124 152 130 152"
    )
    private static let leaf = VectorArt.path("M0 0Q-9 -2 -8 -11Q3 -9 0 0L3 4Z")

    /// The place of the flock in the sky when nothing moves, with room for its lines.
    static let flockRoom = (flock?.boundingRect ?? .zero).insetBy(dx: -2, dy: -2)

    /// `.journey-birds`: `journey-cross 29s linear infinite`, from `translate(-155px,16px)` to `translate(580px,-55px)`.
    static func flight(at time: Double) -> CGSize {
        let p = (time / 29).truncatingRemainder(dividingBy: 1)
        return CGSize(width: -155 + 735 * p, height: 16 - 71 * p)
    }

    static func drawBirds(in context: GraphicsContext) {
        guard let flock else { return }
        context.stroke(
            flock, with: .color(Color(css: "#34483c")), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
    }

    /// Snow on the pass, leaves in the grove, fireflies on a night by the water, in the meadow or the woods.
    func drawAir(in context: GraphicsContext, size: CGSize, at time: Double?) {
        var c = context
        c.scaleBy(x: size.width / Self.air.width, y: size.height / Self.air.height)
        let count = flakes ? 58 : flies ? 15 : 9
        for i in 0..<count {
            var piece = c
            let x = Double((i * 137 + variant * 57) % 390)
            let y = Double(flies ? 233 + (i * 41) % 348 : (i * 127) % 820 - 80)
            piece.translateBy(x: x, y: y)
            // style={{animationDelay:-i*1.73+'s',animationDuration:(flies?3+i%4:6+i%7)+'s'}}
            if let time {
                let local = time + Double(i) * 1.73
                let duration = Double(flies ? 3 + i % 4 : 6 + i % 7)
                let cycles = local / duration
                var p = cycles - cycles.rounded(.down)
                if flies {
                    if Int(cycles.rounded(.down)) % 2 == 1 { p = 1 - p }
                    let (opacity, dx, dy) = Self.fly(p)
                    piece.opacity = opacity
                    piece.translateBy(x: dx, y: dy)
                } else {
                    let (opacity, dx, dy, turn) = Self.fall(p)
                    piece.opacity = opacity
                    piece.translateBy(x: dx, y: dy)
                    piece.rotate(by: .degrees(turn))
                }
            }
            if leaves {
                guard let leaf = Self.leaf else { return }
                piece.fill(leaf, with: .color(Color(css: i % 2 == 1 ? "#da893f" : "#efbd50")))
                piece.stroke(leaf, with: .color(Color(css: "#755332")), lineWidth: 1)
            } else {
                let r: CGFloat = flies ? 2 : CGFloat(i % 3) * 0.6 + 1
                let dot = Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
                if flies {
                    // `.journey-fly {filter:drop-shadow(0 0 4px #fff474)}`
                    piece.addFilter(.shadow(color: Color(css: "#fff474"), radius: 2))
                    piece.fill(dot, with: .color(Color(css: "#fff596")))
                } else {
                    piece.fill(dot, with: .color(.white))
                }
            }
        }
    }

    /// `journey-fall`, linear: `0%{opacity:0}20%,75%{opacity:.85}50%{transform:translate(-26px,75px) rotate(100deg)}`
    /// `100%{opacity:0;transform:translate(16px,160px) rotate(260deg)}`.
    static func fall(_ p: Double) -> (opacity: Double, x: Double, y: Double, turn: Double) {
        let opacity = p < 0.2 ? 0.85 * p / 0.2 : p < 0.75 ? 0.85 : 0.85 * (1 - p) / 0.25
        if p < 0.5 {
            let t = p / 0.5
            return (opacity, -26 * t, 75 * t, 100 * t)
        }
        let t = (p - 0.5) / 0.5
        return (opacity, -26 + 42 * t, 75 + 85 * t, 100 + 160 * t)
    }

    /// `journey-fly`, ease-in-out, alternate: `0%{opacity:.15}50%{opacity:1;transform:translate(12px,-19px)}`
    /// `100%{opacity:.2;transform:translate(-9px,-27px)}`.
    static func fly(_ p: Double) -> (opacity: Double, x: Double, y: Double) {
        if p < 0.5 {
            let t = BackdropPainter.easeInOut(p / 0.5)
            return (0.15 + 0.85 * t, 12 * t, -19 * t)
        }
        let t = BackdropPainter.easeInOut((p - 0.5) / 0.5)
        return (1 - 0.8 * t, 12 - 21 * t, -19 - 8 * t)
    }
}
