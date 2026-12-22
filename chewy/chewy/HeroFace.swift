import SwiftUI

/// A pose of Chewy's face with the numbers of `ChewyFace.jsx`: the head's tilt and nod, the eyes'
/// shift, size and lids, the brows, the blush and the mouth, in the 506 × 1060 drawing of the hero.
nonisolated struct FacePose: Equatable, Sendable {
    let values: [String: Double]
    subscript(_ key: String) -> Double { values[key] ?? 0 }

    /// The named pose of the story; an unknown name keeps the calm face.
    static func named(_ name: String, in face: StoryDesign.Hero.Face) -> FacePose {
        FacePose(values: face.base.merging(face.expressions[name] ?? [:]) { $1 })
    }

    /// The pose `time` (0…1) of the way between two: the eyes go first, the mouth follows and the
    /// head settles last, each eased in and out.
    static func between(_ from: FacePose, _ to: FacePose, at time: Double, delays: [String: Double]) -> FacePose {
        var values = to.values
        for (key, target) in to.values {
            let delay = delays[key] ?? 0
            let t = max(0, (time - delay) / (1 - delay))
            values[key] = from[key] + (target - from[key]) * t * t * (3 - 2 * t)
        }
        return FacePose(values: values)
    }
}

/// A loop of the story's CSS keyframes, eased in and out between its keys as `ease-in-out` does.
nonisolated enum HeroLoop {
    static func value(of loop: StoryDesign.Hero.Loop, at seconds: Double) -> [Double] {
        guard let (from, to, part) = keys(of: loop, at: seconds) else { return [] }
        let u = BackdropPainter.easeInOut(part)
        return zip(from, to).map { $0 + ($1 - $0) * u }
    }

    /// Whether the loop is on its way from one place to another and does not rest between two equal keys.
    static func moves(_ loop: StoryDesign.Hero.Loop, at seconds: Double) -> Bool {
        keys(of: loop, at: seconds).map { $0.from != $0.to } ?? false
    }

    /// The keys around a moment, without their times, and how far it is from one to the other.
    private static func keys(
        of loop: StoryDesign.Hero.Loop, at seconds: Double
    ) -> (from: ArraySlice<Double>, to: ArraySlice<Double>, part: Double)? {
        guard var previous = loop.keys.first else { return nil }
        guard loop.seconds > 0 else { return (previous.dropFirst(), previous.dropFirst(), 1) }
        let t = (max(seconds, 0) / loop.seconds).truncatingRemainder(dividingBy: 1)
        for key in loop.keys.dropFirst() {
            if t <= key[0] {
                let span = key[0] - previous[0]
                return (previous.dropFirst(), key.dropFirst(), span > 0 ? (t - previous[0]) / span : 1)
            }
            previous = key
        }
        return (previous.dropFirst(), previous.dropFirst(), 1)
    }

    /// The blink of the hero's eyes: `chewy-dressed-blink`, 5.3 s.
    static func blink(at seconds: Double) -> Double {
        let t = (max(seconds, 0) / 5.3).truncatingRemainder(dividingBy: 1)
        if t <= 0.86 || t >= 0.91 { return 1 }
        return t < 0.885 ? 1 - (t - 0.86) / 0.025 * 0.91 : 0.09 + (t - 0.885) / 0.025 * 0.91
    }

    /// How full the chest is: `chewy-dressed-breath`, in and out in 4 s.
    static func breath(at seconds: Double) -> Double {
        let t = (max(seconds, 0) / 4).truncatingRemainder(dividingBy: 1)
        return BackdropPainter.easeInOut(t < 0.5 ? t * 2 : 2 - t * 2)
    }
}

/// The features of the face from a pose, drawn as `ExpressiveHead` draws them, on the page of a
/// layer of the hero: the upper body's translation (-1, -6.5) included.
struct HeroFeatures: View, Equatable {
    enum Part { case face, eyes }
    let pose: FacePose
    let part: Part
    let moustache: Bool
    let deep: Bool
    @Environment(\.campTint) private var tint

    static func == (a: Self, b: Self) -> Bool {
        a.pose == b.pose && a.part == b.part && a.moustache == b.moustache && a.deep == b.deep
    }

    var body: some View {
        Canvas { context, size in
            var context = context
            context.tint(tint)
            context.scaleBy(x: size.width / 506, y: size.height / 1060)
            context.translateBy(x: -1, y: -6.5)
            if part == .eyes { eyes(in: context) } else { face(in: context) }
        }.accessibilityHidden(true)
    }

    private var ink: Color { Color(css: deep ? "#16110c" : "#24241b") }

    private func eyes(in context: GraphicsContext) {
        let p = pose
        var eyes = context
        eyes.translateBy(x: p["x"], y: p["y"])
        // Flatten first, then widen into the curved lid. No overlapping eye layers.
        let close = min(1, p["lid"] / 0.68)
        let sweep = max(0, (p["lid"] - 0.32) / 0.68)
        let radius = p["width"] - 2.75
        let half = radius + (17 - radius) * sweep
        let handle = radius + (17.0 / 3 - radius) * sweep
        let height = (p["height"] - 2.75) * (1 - close)
        let bend = p["bend"] * sweep
        let top = -4 * (bend + height) / 3, bottom = 4 * (height - bend) / 3
        let y = 218 + p["lid"]
        for x in [196.0, 310.0] {
            var eye = Path()
            eye.move(to: CGPoint(x: x - half, y: y))
            eye.addCurve(to: CGPoint(x: x + half, y: y),
                         control1: CGPoint(x: x - handle, y: y + top),
                         control2: CGPoint(x: x + handle, y: y + top))
            eye.addCurve(to: CGPoint(x: x - half, y: y),
                         control1: CGPoint(x: x + handle, y: y + bottom),
                         control2: CGPoint(x: x - handle, y: y + bottom))
            eye.closeSubpath()
            eyes.fill(eye, with: .color(ink))
            eyes.stroke(eye, with: .color(ink), style: Self.line(5.5))
        }
    }

    private func face(in context: GraphicsContext) {
        let p = pose
        for x in [171.0, 334.0] {
            let blush = CGRect(x: x - 18, y: 246 - 8, width: 36, height: 16)
            context.fill(Path(ellipseIn: blush), with: .color(Color(css: "#dd785a").opacity(p["blush"])))
        }
        var eyes = context
        eyes.translateBy(x: p["x"], y: p["y"])
        for x in [196.0, 310.0] {
            let brow = 192 - p["raise"] * (x > 200 ? 1 : 0.6)
            var arch = eyes
            arch.translateBy(x: x, y: brow)
            guard p["brow"] > 0 else { continue }
            arch.scaleBy(x: p["brow"], y: 1)
            var line = Path()
            line.move(to: CGPoint(x: -14, y: 0))
            line.addQuadCurve(to: CGPoint(x: 13, y: -1), control: CGPoint(x: -1, y: -8))
            arch.stroke(line, with: .color(ink), style: Self.line(4 * p["brow"]))
        }
        let cx = 253 + p["x"] * 0.32
        let cy = p["mouthY"] + p["y"] * 0.36 + (moustache ? 10 : 0)
        var mouth = context
        mouth.translateBy(x: cx, y: cy)
        let span = p["span"], slant = p["slant"], smile = p["smile"], open = p["open"]
        let handle = span * (0.33 + p["round"] * 0.94)
        let top = 4 * smile / 3, bottom = 4 * (smile + open) / 3
        var lips = Path()
        lips.move(to: CGPoint(x: -span, y: -slant))
        lips.addCurve(to: CGPoint(x: span, y: slant), control1: CGPoint(x: -handle, y: top), control2: CGPoint(x: handle, y: top))
        lips.addCurve(
            to: CGPoint(x: -span, y: -slant), control1: CGPoint(x: handle, y: bottom), control2: CGPoint(x: -handle, y: bottom))
        lips.closeSubpath()
        if open > 0.1 { mouth.fill(lips, with: .color(Color(css: "#743e31"))) }
        mouth.stroke(lips, with: .color(ink), style: Self.line(3.6))
        let reveal = min(1, max(0, (open - 4) / 10), max(0, smile / 5))
        if reveal > 0 {
            mouth.translateBy(x: 0, y: (1 - reveal) * (smile + open - 2))
            mouth.scaleBy(x: reveal, y: reveal)
            let side = span * 0.54, edge = 0.71 * (smile + open)
            var tongue = Path()
            tongue.move(to: CGPoint(x: -side, y: edge))
            tongue.addQuadCurve(to: CGPoint(x: side, y: edge), control: CGPoint(x: 0, y: smile + open * 0.03))
            tongue.addQuadCurve(to: CGPoint(x: -side, y: edge), control: CGPoint(x: 0, y: 1.2 * (smile + open)))
            tongue.closeSubpath()
            mouth.fill(tongue, with: .color(Color(css: "#f39b7b")))
        }
    }

    private static func line(_ width: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
    }
}

/// Chewy's head at a stop of the journey. The layers of the mirror turn as one head, the gaze moves
/// the face drawn from its pose with the marks and glasses, and the fringe sways, as
/// `journey-camp.css` and `ChewyFace.jsx` move them. Still, the gaze is a little narrower, as there.
struct HeroHead: View {
    /// The back hair, the face and neck, and a sweater's collar.
    let neck: [String]
    let fringe: [String]
    /// Freckles, a moustache and glasses: they move with the gaze.
    let marks: [String]
    let hat: [String]
    let expression: String
    let moustache: Bool
    let deep: Bool
    let moving: Bool
    /// What Chewy does: the head turns to it. Nil while he walks: then the head keeps still.
    let action: String?
    /// Asleep, the eyes are a line and do not blink.
    let asleep: Bool
    @State private var since = Date()
    @State private var morph: Morph
    @State private var settle: Settle?

    private struct Morph: Equatable {
        var from: FacePose?
        var to: String
        var start: Date
    }
    /// The head's turn, the gaze's shift and width and the fringe's sway.
    struct Lean: Equatable {
        var turn = 0.0, sight = 0.0, down = 0.0, fringe = 0.0, squeeze = 1.0
        func toward(_ other: Lean, by part: Double) -> Lean {
            func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * part }
            return Lean(
                turn: mix(turn, other.turn), sight: mix(sight, other.sight), down: mix(down, other.down),
                fringe: mix(fringe, other.fringe), squeeze: mix(squeeze, other.squeeze))
        }
    }
    /// A change of activity eases the head from where it was, in `life.settle` seconds.
    private struct Settle: Equatable {
        var from: Lean
        var start: Date
    }

    init(
        neck: [String], fringe: [String], marks: [String], hat: [String], expression: String, moustache: Bool, deep: Bool,
        moving: Bool, action: String? = "idle", asleep: Bool = false
    ) {
        self.neck = neck
        self.fringe = fringe
        self.marks = marks
        self.hat = hat
        self.expression = expression
        self.moustache = moustache
        self.deep = deep
        self.moving = moving
        self.action = action
        self.asleep = asleep
        _morph = State(initialValue: Morph(from: nil, to: expression, start: .distantPast))
    }

    /// Where an activity holds the head, as `journey-camp.css` writes it. Idle, a moving head glances
    /// and its gaze wanders; still, the gaze is a little narrower. While Chewy walks, nothing moves it.
    static func lean(for action: String?, at time: Double?, in design: StoryDesign.Hero) -> Lean {
        guard let action else { return Lean() }
        if action == "idle" {
            guard let time else { return Lean(squeeze: design.life.squeeze) }
            let watch = HeroLoop.value(of: design.life.watch, at: time)
            return Lean(turn: HeroLoop.value(of: design.life.glance, at: time).first ?? 0, sight: watch[0], down: watch[1])
        }
        let pose = design.actions.poses[action]
        return Lean(
            turn: pose?.turn ?? 0, sight: pose?.sight ?? 0, down: pose?.down ?? 0, fringe: pose?.fringe ?? 0,
            squeeze: design.life.squeeze)
    }

    private func lean(at date: Date) -> Lean {
        let target = Self.lean(for: action, at: moving ? date.timeIntervalSince(since) : nil, in: design)
        guard let settle else { return target }
        let part = date.timeIntervalSince(settle.start) / design.life.settle
        return part >= 1 ? target : settle.from.toward(target, by: CSSCurve.easeOut(part))
    }

    private var design: StoryDesign.Hero { StoryDesign.current.hero }

    private func pose(at date: Date) -> FacePose {
        let target = FacePose.named(morph.to, in: design.face)
        guard let from = morph.from else { return target }
        let time = min(max(date.timeIntervalSince(morph.start) / design.face.seconds(of: morph.to), 0), 1)
        return FacePose.between(from, target, at: time, delays: design.face.delays)
    }

    /// Quick while the face or the hold of the head changes, in a glance and in a blink. In between only the
    /// fringe sways.
    private var frames: CampFrames {
        if morph.from != nil || settle != nil { return CampFrames() }
        let since = since, life = design.life, glances = action == "idle", blinks = !asleep
        return CampFrames(paused: !moving) { date in
            let time = date.timeIntervalSince(since)
            if blinks, HeroLoop.blink(at: time) < 1 { return .quick }
            return glances && (HeroLoop.moves(life.glance, at: time) || HeroLoop.moves(life.watch, at: time)) ? .quick : .calm
        }
    }

    var body: some View {
        TimelineView(frames) { timeline in
            head(
                pose: pose(at: timeline.date), lean: lean(at: timeline.date),
                time: moving ? timeline.date.timeIntervalSince(since) : nil)
        }
        .onChange(of: expression) { _, next in
            morph = Morph(from: moving ? pose(at: .now) : nil, to: next, start: .now)
        }
        .task(id: morph.start) {
            guard morph.from != nil else { return }
            try? await Task.sleep(for: .seconds(design.face.seconds(of: morph.to)))
            morph.from = nil
        }
        .onChange(of: action) {
            // The head eases into the new activity only while it lives and Chewy stands.
            let now = Date.now
            settle = moving && action != nil ? Settle(from: lean(at: now), start: now) : nil
        }
        .task(id: settle?.start) {
            guard settle != nil else { return }
            try? await Task.sleep(for: .seconds(design.life.settle))
            if !Task.isCancelled { settle = nil }
        }
    }

    /// A point of the head on the page of a layer, which carries the upper body's translation.
    static func unit(_ point: [Double]?) -> UnitPoint {
        guard let point, point.count == 2 else { return .center }
        return UnitPoint(x: (point[0] - 1) / 506, y: (point[1] - 6.5) / 1060)
    }

    private func head(pose: FacePose, lean: Lean, time: Double?) -> some View {
        let life = design.life
        // The fringe sways whenever Chewy stands still and the head lives, even asleep.
        let tuft = action == nil ? 0 : time.flatMap { HeroLoop.value(of: life.tuft, at: $0).first } ?? 0
        let blink = asleep || action == nil ? 1 : time.map(HeroLoop.blink) ?? 1
        // Only fully open eyes can blink. A closed lid already has its final shape.
        let eyes = pose["lid"] > 0 ? [1, 1] : (asleep ? design.actions.eyes : [1, blink])
        return GeometryReader { geometry in
            let scale = geometry.size.width / 506
            ZStack {
                MirrorVector(keys: neck).equatable()
                MirrorVector(keys: fringe).equatable()
                    .offset(x: lean.fringe * scale)
                    .rotationEffect(.degrees(tuft), anchor: Self.unit(design.pivots["fringe"]))
                ZStack {
                    HeroFeatures(pose: pose, part: .face, moustache: moustache, deep: deep).equatable()
                    HeroFeatures(pose: pose, part: .eyes, moustache: moustache, deep: deep).equatable()
                        .scaleEffect(
                            x: eyes[0], y: eyes[1],
                            anchor: UnitPoint(x: (252 + pose["x"]) / 506, y: (211.5 + pose["y"]) / 1060))
                    if !marks.isEmpty { MirrorVector(keys: marks).equatable() }
                }
                .scaleEffect(x: lean.squeeze, y: 1, anchor: Self.unit(design.pivots["gaze"]))
                .offset(x: lean.sight * scale, y: lean.down * scale)
                if !hat.isEmpty { MirrorVector(keys: hat).equatable() }
            }
            .rotationEffect(.degrees(lean.turn), anchor: Self.unit(design.pivots["head"]))
            .rotationEffect(.degrees(pose["tilt"]), anchor: Self.unit(design.pivots["tilt"]))
            .offset(y: pose["nod"] * scale)
        }
    }
}
