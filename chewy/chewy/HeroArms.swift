import SwiftUI

/// Chewy's arms while he does something at a stop, as `JourneyLife.jsx` draws them: `CampArms` with a
/// watering can or a nut, `HappyArms` when a meal makes him glad. The paths are the story's, in the
/// 506 × 1060 page of the hero; `prototype/src/core/hero-life.test.mjs` keeps them the same.
nonisolated enum HeroArmsArt {
    struct Arm: Sendable {
        let sleeve: String
        /// Where the hand is: x, y and its turn in degrees.
        let hand: [Double]
    }
    static let hand = "M-18 -12C-22 4 -20 32 -3 33Q22 35 20 11Q33 5 27 -2Q23 -7 16 -2L15 -14Z"
    static let fingers = "M-9 32L-10 23M1 33L1 25"
    /// The watering can: its parts, painted `#83a89b` unless a part has its own paint.
    static let can: [(d: String, fill: String?)] = [
        ("M-35 515C-38 424 85 421 95 511L80 517C65 448 -18 448 -21 515Z", "#83a89b"),
        ("M-44 506L98 504L101 599Q49 615 -37 602L-42 569L-111 520L-98 504L-40 536Z", "#83a89b"),
        ("M-98 515L-111 524L-134 485Q-115 480 -98 502Z", "#e7ba65"),
        ("M-21 525L80 523M-17 581Q28 589 87 580", nil),
    ]
    /// The water from the can: dashes of `#bfedf4`, 7 wide, `11 20`.
    static let water = "M-128 512Q-163 540 -150 801M-141 505Q-187 570 -173 745M-113 529Q-128 575 -119 773"
    static let nut: [(d: String, fill: String)] = [
        ("M494 553Q485 541 493 525Q513 499 535 529Q550 560 520 574Q502 575 494 553Z", "#b47443"),
        ("M488 530Q491 510 510 509L517 498L521 511Q541 518 540 534L525 530L517 536L504 529Z", "#e4b46e"),
    ]
    /// The left arm, then the right one.
    static let arms: [String: [Arm]] = [
        "water": [Arm(sleeve: "M194 381Q131 384 32 427L53 467Q139 449 183 428", hand: [38, 454, 16]), Arm(sleeve: "M332 382Q448 423 473 486Q483 528 391 567L372 531Q438 504 411 481Q372 450 336 432", hand: [373, 550, 64])],
        "pet": [Arm(sleeve: "M183 382Q67 422 43 486Q33 529 127 568L146 531Q81 504 107 481Q144 449 179 433", hand: [145, 552, -63]), Arm(sleeve: "M330 381Q438 413 480 627L434 637Q406 489 333 435", hand: [458, 642, -20])],
        "stock": [Arm(sleeve: "M183 382Q67 422 43 486Q33 529 127 568L146 531Q81 504 107 481Q144 449 179 433", hand: [145, 552, -63]), Arm(sleeve: "M332 381Q390 395 415 512L488 530L478 573Q383 570 374 545L333 434", hand: [487, 553, -85])],
        "warm": [Arm(sleeve: "M183 382Q67 422 43 486Q33 529 127 568L146 531Q81 504 107 481Q144 449 179 433", hand: [145, 552, -63]), Arm(sleeve: "M332 381Q411 414 426 497L508 478L518 522Q409 567 391 545L332 434", hand: [520, 498, -85])],
    ]
    /// A glad arm; the right one is the left turned over: `translate(517 0) scale(-1 1)`.
    static let happy = Arm(sleeve: "M191 381Q133 388 92 444L50 366L8 384Q52 532 106 506L188 429", hand: [26, 359, 166])
    static let mirror = CGAffineTransform(translationX: 517, y: 0).scaledBy(x: -1, y: 1)
    /// A fitted upper body is narrower, its arms too: `translate(19.5 0) scale(.925 1)`.
    static let fitted = CGAffineTransform(translationX: 19.5, y: 0).scaledBy(x: 0.925, y: 1)
    static let ink = "#24241b"
    static let linen = "#efeacf"

    /// The parsed paths, once.
    static let paths: [String: Path] = {
        let all = [hand, fingers, water, happy.sleeve] + can.map(\.d) + nut.map(\.d) + arms.values.flatMap { $0.map(\.sleeve) }
        return Dictionary(all.compactMap { d in VectorArt.path(d).map { (d, $0) } }, uniquingKeysWith: { a, _ in a })
    }()

    /// Where a hand stands: `translate(x y) rotate(r)`.
    static func place(_ hand: [Double]) -> CGAffineTransform {
        CGAffineTransform(translationX: hand[0], y: hand[1]).rotated(by: hand[2] * .pi / 180)
    }
    /// The turn of a glad arm `seconds` after the joy began: up and back `count` times, then down.
    static func cheer(_ cheer: StoryDesign.Hero.Actions.Cheer, at seconds: Double) -> Double {
        guard seconds >= 0, seconds < cheer.seconds * Double(cheer.count) else { return 0 }
        let round = Int(seconds / cheer.seconds)
        let part = BackdropPainter.easeInOut(seconds.truncatingRemainder(dividingBy: cheer.seconds) / cheer.seconds)
        return cheer.angle * (round.isMultiple(of: 2) ? part : 1 - part)
    }
}

/// The arms of an activity, drawn over the torso without sleeves and under the head.
struct HeroArms: View {
    let action: String
    let skin: Color
    let fabric: Color
    let fitted: Bool
    let moving: Bool
    @State private var since = Date()
    /// A lift or a cheer has ended: the arms stay still. The water keeps running.
    @State private var settled = false

    private var design: StoryDesign.Hero.Actions { StoryDesign.current.hero.actions }
    /// The can and the water reach out to the left of the page, the hands a little to the right.
    private static let left: CGFloat = 200
    private static let width: CGFloat = 820

    var body: some View {
        let ends = action == "joy" ? design.cheer.seconds * Double(design.cheer.count) : design.lift.seconds
        let still = !moving || (settled && action != "water")
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still)) { timeline in
            let time = still ? .infinity : timeline.date.timeIntervalSince(since)
            GeometryReader { geometry in
                let scale = geometry.size.width / 506
                Canvas { context, _ in
                    context.scaleBy(x: scale, y: geometry.size.height / 1060)
                    context.translateBy(x: Self.left - 1, y: -6.5)
                    if fitted { context.concatenate(HeroArmsArt.fitted) }
                    draw(in: context, time: time)
                }
                .frame(width: Self.width * scale, height: geometry.size.height)
                .offset(x: -Self.left * scale)
            }
        }
        .task(id: since) {
            settled = false
            try? await Task.sleep(for: .seconds(ends))
            settled = !Task.isCancelled
        }
        .onChange(of: action) { since = .now }
        .allowsHitTesting(false)
    }

    private func shape(_ d: String, in context: GraphicsContext, _ transform: CGAffineTransform, fill: Color?, width: CGFloat = 3.8) {
        guard let path = HeroArmsArt.paths[d] else { return }
        var layer = context
        layer.concatenate(transform)
        if let fill { layer.fill(path, with: .color(fill)) }
        layer.stroke(
            path, with: .color(Color(css: HeroArmsArt.ink)),
            style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func hand(_ place: [Double], in context: GraphicsContext, _ transform: CGAffineTransform) {
        let at = HeroArmsArt.place(place).concatenating(transform)
        shape(HeroArmsArt.hand, in: context, at, fill: skin)
        shape(HeroArmsArt.fingers, in: context, at, fill: nil, width: 2.6)
    }

    /// A thing that comes up from below as it shows: `journey-lift`.
    private func lifted(_ time: Double, _ draw: (GraphicsContext) -> Void, in context: GraphicsContext) {
        let lift = design.lift
        let part = min(max(time / lift.seconds, 0), 1)
        let eased = CSSCurve.easeOut(part)
        var layer = context
        layer.opacity = eased
        layer.translateBy(x: 0, y: lift.rise * (1 - eased))
        draw(layer)
    }

    private func draw(in context: GraphicsContext, time: Double) {
        if action == "joy" {
            let pivot = design.cheer.pivot
            let turn = HeroArmsArt.cheer(design.cheer, at: time) * .pi / 180
            let cheer = CGAffineTransform(translationX: pivot[0], y: pivot[1]).rotated(by: turn)
                .translatedBy(x: -pivot[0], y: -pivot[1])
            for side in [CGAffineTransform.identity, HeroArmsArt.mirror] {
                let arm = cheer.concatenating(side)
                shape(HeroArmsArt.happy.sleeve, in: context, arm, fill: fabric)
                hand(HeroArmsArt.happy.hand, in: context, arm)
            }
            return
        }
        guard let arms = HeroArmsArt.arms[action] else { return }
        if action == "water" {
            lifted(time, { layer in
                for part in HeroArmsArt.can {
                    shape(part.d, in: layer, .identity, fill: part.fill.map(Color.init(css:)))
                }
                if let water = HeroArmsArt.paths[HeroArmsArt.water] {
                    let run = design.water
                    let shift = time.isFinite ? (time / run.seconds).truncatingRemainder(dividingBy: 1) * run.offset : 0
                    layer.stroke(
                        water, with: .color(Color(css: "#bfedf4")),
                        style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round, dash: [11, 20], dashPhase: shift))
                }
            }, in: context)
        }
        for arm in arms {
            shape(arm.sleeve, in: context, .identity, fill: fabric)
            hand(arm.hand, in: context, .identity)
        }
        if action == "stock" {
            lifted(time, { layer in
                for part in HeroArmsArt.nut { shape(part.d, in: layer, .identity, fill: Color(css: part.fill)) }
            }, in: context)
        }
    }
}

/// CSS timing curves.
nonisolated enum CSSCurve {
    /// `cubic-bezier(x1, y1, x2, y2)` at a share of the time.
    static func bezier(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, at time: Double) -> Double {
        let t = min(max(time, 0), 1)
        func along(_ a: Double, _ b: Double, _ s: Double) -> Double {
            3 * a * s * (1 - s) * (1 - s) + 3 * b * s * s * (1 - s) + s * s * s
        }
        var low = 0.0
        var high = 1.0
        for _ in 0..<32 {
            let middle = (low + high) / 2
            if along(x1, x2, middle) < t { low = middle } else { high = middle }
        }
        return along(y1, y2, (low + high) / 2)
    }
    static func easeOut(_ time: Double) -> Double { bezier(0, 0, 0.58, 1, at: time) }
    static func easeInOut(_ time: Double) -> Double { bezier(0.42, 0, 0.58, 1, at: time) }
}
