import SwiftUI

/// A drawing in the part of SVG that Chewy Art Style v1 uses, with the SMIL motion Storybook adds
/// to it: `prototype/src/core/StyleMotion.jsx` for the loops of a stage, `stage-transition.js` for
/// the arrival of the next one. `prototype/scripts/export-style-art.mjs` writes the files, and the
/// app draws them as the browser does. Times are seconds since the drawing appeared: in the browser
/// every image starts its own clock.
nonisolated final class VectorArt: @unchecked Sendable {
    /// The size the drawing asks for. The scene fits it by this proportion.
    let size: CGSize
    let viewBox: CGRect
    /// `preserveAspectRatio="none"`: the drawing fills whatever it is given, as a backdrop does.
    let stretches: Bool
    /// Something in the drawing moves.
    let moves: Bool
    /// Flames, their smoke and an arrival turn in less than three seconds. What only sways in the wind takes
    /// longer and moves by less than a point in a calm frame.
    let pace: CampFrames.Pace
    /// What the file asks for and the renderer leaves out. Empty for every drawing of the style.
    let unsupported: [String]
    /// The top elements in runs that keep still or move, in drawing order. A moving backdrop draws
    /// its still runs once and redraws only the moving ones, stacked in the same order.
    let runs: [Run]
    struct Run: Equatable {
        let elements: Range<Int>
        let moves: Bool
    }
    fileprivate let root: VectorNode
    fileprivate let clips: [String: VectorNode]
    fileprivate let gradients: [String: VectorGradient]

    init?(data: Data) {
        let reader = VectorTreeReader()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        guard parser.parse(), let element = reader.root, element.name == "svg" else { return nil }
        var builder = VectorBuilder()
        guard let root = builder.node(element) else { return nil }
        let box = VectorBuilder.numbers(element.attributes["viewBox"] ?? "")
        let width = VectorBuilder.number(element.attributes["width"])
        let height = VectorBuilder.number(element.attributes["height"])
        if box.count == 4, box[2] > 0, box[3] > 0 {
            viewBox = CGRect(x: box[0], y: box[1], width: box[2], height: box[3])
        } else if let width, let height, width > 0, height > 0 {
            viewBox = CGRect(x: 0, y: 0, width: width, height: height)
        } else {
            return nil
        }
        size = CGSize(width: width ?? viewBox.width, height: height ?? viewBox.height)
        let fit = element.attributes["preserveAspectRatio"]
        stretches = fit == "none"
        if let fit, !["xMidYMid meet", "xMidYMid", "none"].contains(fit) {
            builder.note("preserveAspectRatio \(fit)")
        }
        self.root = root
        var runs: [Run] = []
        // A run of the top elements may stand alone only when the drawing as a whole adds nothing to it.
        if root.animations.isEmpty, root.opacity == 1, root.clip == nil {
            for (index, child) in root.children.enumerated() {
                if let last = runs.last, last.moves == child.moves {
                    runs[runs.count - 1] = Run(elements: last.elements.lowerBound..<index + 1, moves: last.moves)
                } else {
                    runs.append(Run(elements: index..<index + 1, moves: child.moves))
                }
            }
        }
        self.runs = runs
        clips = builder.clips
        gradients = builder.gradients
        moves = builder.moves
        pace = root.shortestTurn < 3 ? .quick : .calm
        unsupported = builder.unsupported
    }

    /// Draws the drawing into `size`, centred and as large as it fits, or stretched over all of it
    /// when the file asks to. Without a time it keeps still. `elements` limits it to some top elements.
    func draw(in context: GraphicsContext, size: CGSize, at time: Double?, only elements: Range<Int>? = nil) {
        let scale = min(size.width / viewBox.width, size.height / viewBox.height)
        guard scale > 0, scale.isFinite else { return }
        var context = context
        if stretches {
            context.scaleBy(x: size.width / viewBox.width, y: size.height / viewBox.height)
        } else {
            context.translateBy(
                x: (size.width - viewBox.width * scale) / 2, y: (size.height - viewBox.height * scale) / 2)
            context.scaleBy(x: scale, y: scale)
        }
        context.translateBy(x: -viewBox.minX, y: -viewBox.minY)
        if let elements {
            var part = root
            part.children = Array(root.children[elements])
            draw(part, in: context, inherited: VectorStyle(), at: time)
        } else {
            draw(root, in: context, inherited: VectorStyle(), at: time)
        }
    }

    private func draw(_ node: VectorNode, in parent: GraphicsContext, inherited: VectorStyle, at time: Double?) {
        let state = node.state(at: time)
        guard state.opacity > 0 else { return }
        var style = node.style.inheriting(inherited)
        if let fill = state.fill { style.fill = fill }
        if let stroke = state.stroke { style.stroke = stroke }
        var context = parent
        context.concatenate(state.transform)
        if let id = node.clip, let clip = clips[id] {
            context.clip(to: clipShape(clip, at: time))
        }
        let content: (inout GraphicsContext) -> Void = { context in
            if node.kind == .group {
                for child in node.children { self.draw(child, in: context, inherited: style, at: time) }
            } else {
                self.paint(state.shape(of: node), style: style, in: &context)
            }
        }
        guard state.opacity < 1 else { return content(&context) }
        // Opacity belongs to the element as a whole, as in the browser: a group, or a shape with
        // both fill and stroke, is drawn first and then faded.
        let whole = node.kind == .group || (!style.fill.isNone && !style.stroke.isNone && style.strokeWidth > 0)
        context.opacity *= state.opacity
        if whole {
            context.drawLayer { layer in
                layer.opacity = 1
                content(&layer)
            }
        } else {
            content(&context)
        }
    }

    private func paint(_ path: Path, style: VectorStyle, in context: inout GraphicsContext) {
        fill(path, with: style.fill, opacity: style.fillOpacity, evenOdd: style.evenOdd, in: &context)
        guard style.strokeWidth > 0 else { return }
        let line = StrokeStyle(
            lineWidth: style.strokeWidth, lineCap: style.lineCap, lineJoin: style.lineJoin,
            miterLimit: style.miterLimit, dash: style.dash.map { CGFloat($0) })
        switch style.stroke {
        case .none: return
        case .color(let color):
            context.stroke(path, with: .color(color.swiftUI(style.strokeOpacity)), style: line)
        case .gradient:
            // A stroke is filled as an outline, so a gradient on it paints the same way as a fill.
            fill(path.strokedPath(line), with: style.stroke, opacity: style.strokeOpacity, evenOdd: false, in: &context)
        }
    }

    private func fill(
        _ path: Path, with paint: VectorPaint, opacity: Double, evenOdd: Bool, in context: inout GraphicsContext
    ) {
        let rule = FillStyle(eoFill: evenOdd)
        switch paint {
        case .none: return
        case .color(let color):
            context.fill(path, with: .color(color.swiftUI(opacity)), style: rule)
        case .gradient(let id):
            guard let gradient = gradients[id], !gradient.stops.isEmpty else { return }
            let box = path.boundingRect
            guard gradient.userSpace || (box.width > 0 && box.height > 0) else { return }
            var inside = context
            inside.clip(to: path, style: rule)
            var cover = box.insetBy(dx: -1, dy: -1)
            if !gradient.userSpace {
                inside.concatenate(
                    CGAffineTransform(a: box.width, b: 0, c: 0, d: box.height, tx: box.minX, ty: box.minY))
                cover = CGRect(x: -1, y: -1, width: 3, height: 3)
            }
            inside.concatenate(gradient.transform)
            cover = cover.applying(gradient.transform.inverted())
            let stops = Gradient(
                stops: gradient.stops.map { Gradient.Stop(color: $0.color.swiftUI(opacity), location: $0.offset) })
            let v = gradient.values
            let shading: GraphicsContext.Shading =
                gradient.radial
                ? .radialGradient(stops, center: CGPoint(x: v[0], y: v[1]), startRadius: 0, endRadius: v[2])
                : .linearGradient(stops, startPoint: CGPoint(x: v[0], y: v[1]), endPoint: CGPoint(x: v[2], y: v[3]))
            inside.fill(Path(cover), with: shading)
        }
    }

    private func clipShape(_ clip: VectorNode, at time: Double?) -> Path {
        var outline = Path()
        for child in clip.children where child.kind != .group {
            let state = child.state(at: time)
            outline.addPath(state.shape(of: child), transform: state.transform)
        }
        return outline
    }
}

// MARK: - Drawing in SwiftUI

extension VectorArt {
    private static var cache: [String: VectorArt] = [:]
    /// A drawing of the bundle by the name of its file.
    static func named(_ name: String) -> VectorArt? {
        if let art = cache[name] { return art }
        guard let url = Bundle.main.url(forResource: name, withExtension: "svg"),
            let data = try? Data(contentsOf: url), let art = VectorArt(data: data)
        else { return nil }
        cache[name] = art
        return art
    }
}

/// Names of the drawings of Chewy Art Style v1 in the bundle (`StoryArt/StyleV1`).
nonisolated enum StyleV1 {
    /// A piece of the camp on a stage, still. `-motion` adds its loops, `-arrive` the arrival of the stage.
    static func piece(_ asset: String, _ stage: Int) -> String { "v1-\(asset)-\(stage)" }
    /// The pet by its look in the backpack: the hedgehog, or one of the others.
    static func pet(_ look: String) -> String {
        look.hasPrefix("variant-") ? "v1-pet-" + look.dropFirst("variant-".count) : "v1-pet-pet"
    }
    static func icon(_ id: String) -> String { "v1-icon-\(id)" }
    static func map(_ id: String) -> String { "v1-map-\(id)" }
}

/// A drawing in its own proportion, or over all it is given when it stretches, moving from `since`
/// when it is given.
struct VectorCanvas: View {
    let art: VectorArt
    var since: Date?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.campTint) private var tint

    var body: some View {
        if art.stretches {
            canvas.accessibilityHidden(true)
        } else {
            canvas.aspectRatio(art.size.width / art.size.height, contentMode: .fit).accessibilityHidden(true)
        }
    }

    private var canvas: some View {
        Group {
            if let since, art.moves {
                if art.stretches, art.runs.count > 1 {
                    // A backdrop draws what keeps still once and redraws only what moves.
                    ZStack {
                        ForEach(art.runs.indices, id: \.self) { index in
                            let run = art.runs[index]
                            if run.moves { moving(since, only: run.elements) } else { still(only: run.elements) }
                        }
                    }
                } else {
                    moving(since, only: nil)
                }
            } else {
                still(only: nil)
            }
        }
    }

    private func moving(_ since: Date, only elements: Range<Int>?) -> some View {
        TimelineView(CampFrames(art.pace, paused: scenePhase != .active)) { timeline in
            let time = max(timeline.date.timeIntervalSince(since), 0)
            Canvas { context, size in
                var context = context
                context.tint(tint)
                art.draw(in: context, size: size, at: time, only: elements)
            }
        }
    }

    private func still(only elements: Range<Int>?) -> some View {
        Canvas { context, size in
            var context = context
            context.tint(tint)
            art.draw(in: context, size: size, at: nil, only: elements)
        }
    }
}

/// A drawing of the style that keeps still.
struct StyleArt: View {
    let name: String
    init(_ name: String) { self.name = name }
    var body: some View {
        if let art = VectorArt.named(name) { VectorCanvas(art: art) } else { Color.clear }
    }
}

/// A piece of the camp in the style. It plays the loops of its stage. After a step up to the next
/// stage it first plays the arrival of that stage, once, then its loops, as the Storybook camp does.
/// A step taken while the camp is covered plays when the camp shows again.
struct StylePiece: View {
    let asset: String
    let stage: Int
    let moving: Bool
    @State private var clock = Date()
    @State private var arrival: Date?
    @State private var waiting = false
    @State private var visible = false

    var body: some View {
        let still = StyleV1.piece(asset, stage)
        Group {
            if moving, let arrival, let art = VectorArt.named(still + "-arrive") {
                VectorCanvas(art: art, since: arrival)
            } else if moving, let art = VectorArt.named(still + "-motion") {
                VectorCanvas(art: art, since: clock)
            } else {
                StyleArt(still)
            }
        }
        .onAppear {
            visible = true
            if waiting {
                waiting = false
                arrival = .now
            }
        }
        .onDisappear { visible = false }
        .onChange(of: stage) { old, new in
            let step = new == old + 1
            arrival = step && visible ? .now : nil
            waiting = step && !visible
        }
    }
}

/// The pet in the style, moving unless motion is off.
struct StylePet: View {
    let name: String
    let moving: Bool
    @State private var clock = Date()
    var body: some View {
        if moving, let art = VectorArt.named(name + "-motion") {
            VectorCanvas(art: art, since: clock)
        } else {
            StyleArt(name)
        }
    }
}

// MARK: - Document

nonisolated private struct VectorNode {
    enum Kind { case group, path, ellipse, circle, rect }
    var kind = Kind.group
    /// Path commands with their numbers; for other shapes the numbers are their geometry.
    var commands: [UInt8] = []
    var numbers: [Double] = []
    var transform = CGAffineTransform.identity
    var opacity = 1.0
    var style = VectorStyle()
    var clip: String?
    var children: [VectorNode] = []
    /// In the order the browser stacks them: later begin, then later in the file, on top.
    var animations: [VectorAnimation] = []
    /// Something in the element moves.
    var moves: Bool { !animations.isEmpty || children.contains { $0.moves } }
    /// The seconds of the shortest animation in the element.
    var shortestTurn: Double { (animations.map(\.duration) + children.map(\.shortestTurn)).min() ?? .infinity }
    /// The outline when nothing changes it.
    var outline: Path?

    /// Where a geometry attribute sits in the numbers of a shape.
    static func slot(_ attribute: String, of kind: Kind) -> Int? {
        switch kind {
        case .ellipse: ["cx", "cy", "rx", "ry"].firstIndex(of: attribute)
        case .circle: ["cx", "cy", "r"].firstIndex(of: attribute)
        case .rect: ["x", "y", "width", "height", "rx", "ry"].firstIndex(of: attribute)
        case .group, .path: nil
        }
    }

    static func geometry(_ kind: Kind, _ commands: [UInt8], _ n: [Double]) -> Path {
        switch kind {
        case .group: return Path()
        case .path: return VectorPathData.path(commands, n)
        case .ellipse:
            guard n[2] > 0, n[3] > 0 else { return Path() }
            return Path(ellipseIn: CGRect(x: n[0] - n[2], y: n[1] - n[3], width: 2 * n[2], height: 2 * n[3]))
        case .circle:
            guard n[2] > 0 else { return Path() }
            return Path(ellipseIn: CGRect(x: n[0] - n[2], y: n[1] - n[2], width: 2 * n[2], height: 2 * n[2]))
        case .rect:
            guard n[2] > 0, n[3] > 0 else { return Path() }
            let rect = CGRect(x: n[0], y: n[1], width: n[2], height: n[3])
            let corner = CGSize(width: min(n[4], n[2] / 2), height: min(n[5], n[3] / 2))
            return corner.width > 0 && corner.height > 0 ? Path(roundedRect: rect, cornerSize: corner) : Path(rect)
        }
    }

    struct State {
        var opacity: Double
        var transform: CGAffineTransform
        var fill, stroke: VectorPaint?
        var commands: [UInt8]
        var numbers: [Double]
        var reshaped = false
        func shape(of node: VectorNode) -> Path {
            if !reshaped, let outline = node.outline { return outline }
            return VectorNode.geometry(node.kind, commands, numbers)
        }
    }

    /// The attributes at a time: the file's own, with the animations running then laid over them.
    func state(at time: Double?) -> State {
        var state = State(opacity: opacity, transform: transform, commands: commands, numbers: numbers)
        guard let time else { return state }
        for animation in animations {
            guard let value = animation.value(at: time) else { continue }
            switch animation.target {
            case .opacity:
                state.opacity = animation.additive ? state.opacity + value[0] : value[0]
            case .fill:
                state.fill = .color(VectorColor(value))
            case .stroke:
                state.stroke = .color(VectorColor(value))
            case .path(let commands):
                state.commands = commands
                state.numbers = value
                state.reshaped = true
            case .geometry(let slot):
                state.numbers[slot] = animation.additive ? state.numbers[slot] + value[0] : value[0]
                state.reshaped = true
            case .transform(let kind):
                let matrix = kind.matrix(value)
                // A sum is applied inside what is already there; anything else replaces it.
                state.transform = animation.additive ? matrix.concatenating(state.transform) : matrix
            }
        }
        state.opacity = min(max(state.opacity, 0), 1)
        return state
    }
}

nonisolated private struct VectorAnimation {
    enum Target {
        case opacity, fill, stroke
        case path([UInt8])
        case geometry(Int)
        case transform(VectorTransform)
    }
    var target: Target
    var values: [[Double]]
    var keyTimes: [Double]
    var discrete: Bool
    var duration: Double
    var begin: Double
    var repeatCount: Double
    var freeze: Bool
    var additive: Bool
    var order: Int

    func value(at time: Double) -> [Double]? {
        let local = time - begin
        guard local >= 0 else { return nil }
        let active = repeatCount * duration
        if local >= active {
            guard freeze else { return nil }
            let rest = active.truncatingRemainder(dividingBy: duration)
            return sample(rest == 0 ? 1 : rest / duration)
        }
        return sample(local.truncatingRemainder(dividingBy: duration) / duration)
    }

    private func sample(_ progress: Double) -> [Double] {
        if discrete {
            return values[keyTimes.lastIndex { $0 <= progress } ?? 0]
        }
        guard let next = keyTimes.firstIndex(where: { $0 > progress }) else { return values[values.count - 1] }
        guard next > 0 else { return values[0] }
        let span = keyTimes[next] - keyTimes[next - 1]
        let f = span > 0 ? (progress - keyTimes[next - 1]) / span : 1
        return zip(values[next - 1], values[next]).map { $0 + ($1 - $0) * f }
    }
}

nonisolated private enum VectorTransform: String {
    case translate, rotate, scale, skewX, skewY

    /// The numbers of a value, with what SVG leaves out filled in.
    func complete(_ v: [Double]) -> [Double] {
        let first = v.first ?? (self == .scale ? 1 : 0)
        switch self {
        case .translate: return [first, v.count > 1 ? v[1] : 0]
        case .scale: return [first, v.count > 1 ? v[1] : first]
        case .rotate: return [first, v.count > 2 ? v[1] : 0, v.count > 2 ? v[2] : 0]
        case .skewX, .skewY: return [first]
        }
    }

    func matrix(_ v: [Double]) -> CGAffineTransform {
        switch self {
        case .translate: CGAffineTransform(translationX: v[0], y: v[1])
        case .scale: CGAffineTransform(scaleX: v[0], y: v[1])
        case .rotate:
            CGAffineTransform(translationX: v[1], y: v[2]).rotated(by: v[0] * .pi / 180)
                .translatedBy(x: -v[1], y: -v[2])
        case .skewX: CGAffineTransform(a: 1, b: 0, c: tan(v[0] * .pi / 180), d: 1, tx: 0, ty: 0)
        case .skewY: CGAffineTransform(a: 1, b: tan(v[0] * .pi / 180), c: 0, d: 1, tx: 0, ty: 0)
        }
    }

    /// A `transform` attribute: a list of functions, the first one outermost.
    static func parse(_ text: String) -> CGAffineTransform? {
        var result = CGAffineTransform.identity
        var rest = Substring(text)
        while let open = rest.firstIndex(of: "(") {
            let name = rest[..<open].trimmingCharacters(in: CharacterSet(charactersIn: " ,\t\n\r"))
            guard let close = rest[open...].firstIndex(of: ")") else { return nil }
            let v = VectorBuilder.numbers(String(rest[rest.index(after: open)..<close]))
            let matrix: CGAffineTransform
            if name == "matrix" {
                guard v.count == 6 else { return nil }
                matrix = CGAffineTransform(a: v[0], b: v[1], c: v[2], d: v[3], tx: v[4], ty: v[5])
            } else {
                guard let kind = Self(rawValue: name) else { return nil }
                matrix = kind.matrix(kind.complete(v))
            }
            result = matrix.concatenating(result)
            rest = rest[rest.index(after: close)...]
        }
        return rest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? result : nil
    }
}

nonisolated private struct VectorColor {
    var r, g, b, a: Double
    init(r: Double, g: Double, b: Double, a: Double = 1) {
        (self.r, self.g, self.b, self.a) = (r, g, b, a)
    }
    init(_ v: [Double]) { self.init(r: v[0], g: v[1], b: v[2], a: v[3]) }
    var numbers: [Double] { [r, g, b, a] }
    func swiftUI(_ opacity: Double) -> Color {
        Color(.sRGB, red: r, green: g, blue: b, opacity: a * opacity)
    }

    static func parse(_ text: String) -> Self? {
        let text = text.trimmingCharacters(in: .whitespaces).lowercased()
        switch text {
        case "black", "currentcolor": return Self(r: 0, g: 0, b: 0)
        case "white": return Self(r: 1, g: 1, b: 1)
        case "transparent": return Self(r: 0, g: 0, b: 0, a: 0)
        default: break
        }
        guard text.hasPrefix("#") else { return nil }
        var hex = Array(text.dropFirst())
        if hex.count == 3 || hex.count == 4 { hex = hex.flatMap { [$0, $0] } }
        guard hex.count == 6 || hex.count == 8, let value = UInt64(String(hex), radix: 16) else { return nil }
        let bytes = hex.count == 8 ? value : value << 8 | 0xff
        func part(_ shift: UInt64) -> Double { Double((bytes >> shift) & 0xff) / 255 }
        return Self(r: part(24), g: part(16), b: part(8), a: part(0))
    }
}

nonisolated private enum VectorPaint {
    case none
    case color(VectorColor)
    case gradient(String)
    var isNone: Bool {
        if case .none = self { true } else { false }
    }
}

nonisolated private struct VectorGradient {
    struct Stop {
        var offset: Double
        var color: VectorColor
    }
    var radial: Bool
    /// Coordinates in the drawing's units, otherwise in parts of the shape's bounds.
    var userSpace: Bool
    /// Radial: centre and radius. Linear: start and end.
    var values: [Double]
    var transform: CGAffineTransform
    var stops: [Stop]
}

/// Presentation attributes of an element. Unset ones come from the parent.
nonisolated private struct VectorStyle {
    var fill = VectorPaint.color(VectorColor(r: 0, g: 0, b: 0))
    var stroke = VectorPaint.none
    var strokeWidth = 1.0
    var lineJoin = CGLineJoin.miter
    var lineCap = CGLineCap.butt
    var miterLimit = 4.0
    var evenOdd = false
    var dash: [Double] = []
    var fillOpacity = 1.0
    var strokeOpacity = 1.0
    /// Which of the above the element sets itself.
    var given: Set<String> = []

    func inheriting(_ parent: Self) -> Self {
        var style = parent
        if given.contains("fill") { style.fill = fill }
        if given.contains("stroke") { style.stroke = stroke }
        if given.contains("stroke-width") { style.strokeWidth = strokeWidth }
        if given.contains("stroke-linejoin") { style.lineJoin = lineJoin }
        if given.contains("stroke-linecap") { style.lineCap = lineCap }
        if given.contains("stroke-miterlimit") { style.miterLimit = miterLimit }
        if given.contains("fill-rule") { style.evenOdd = evenOdd }
        if given.contains("stroke-dasharray") { style.dash = dash }
        if given.contains("fill-opacity") { style.fillOpacity = fillOpacity }
        if given.contains("stroke-opacity") { style.strokeOpacity = strokeOpacity }
        style.given = []
        return style
    }
}

// MARK: - Path data

nonisolated extension VectorArt {
    /// The path that an SVG `d` attribute writes.
    static func path(_ d: String) -> Path? {
        VectorPathData(d).map { VectorPathData.path($0.commands, $0.numbers) }
    }
}

nonisolated private struct VectorPathData {
    /// One letter per segment, as written; a repeated command is written out again.
    var commands: [UInt8] = []
    var numbers: [Double] = []

    private static func arguments(_ command: UInt8) -> Int? {
        switch command | 0x20 {
        case UInt8(ascii: "m"), UInt8(ascii: "l"), UInt8(ascii: "t"): 2
        case UInt8(ascii: "h"), UInt8(ascii: "v"): 1
        case UInt8(ascii: "c"): 6
        case UInt8(ascii: "s"), UInt8(ascii: "q"): 4
        case UInt8(ascii: "a"): 7
        case UInt8(ascii: "z"): 0
        default: nil
        }
    }

    init?(_ text: String) {
        var scanner = VectorScanner(text)
        var command: UInt8 = 0
        while true {
            scanner.skipSeparators()
            guard let next = scanner.peek() else { break }
            if Self.arguments(next) != nil, (next | 0x20) >= UInt8(ascii: "a") {
                scanner.index += 1
                if next | 0x20 == UInt8(ascii: "z") {
                    commands.append(next)
                    command = 0
                    continue
                }
                command = next
            } else if command == 0 {
                return nil
            }
            guard let count = Self.arguments(command) else { return nil }
            for k in 0..<count {
                let flag = command | 0x20 == UInt8(ascii: "a") && (k == 3 || k == 4)
                guard let n = flag ? scanner.flag() : scanner.number() else { return nil }
                numbers.append(n)
            }
            commands.append(command)
            // Pairs after a move are lines.
            if command == UInt8(ascii: "M") { command = UInt8(ascii: "L") }
            if command == UInt8(ascii: "m") { command = UInt8(ascii: "l") }
        }
        guard !commands.isEmpty else { return nil }
    }

    static func path(_ commands: [UInt8], _ n: [Double]) -> Path {
        var path = Path()
        var i = 0
        var current = CGPoint.zero
        var start = CGPoint.zero
        var cubic: CGPoint?
        var quad: CGPoint?
        func reflect(_ p: CGPoint?) -> CGPoint {
            guard let p else { return current }
            return CGPoint(x: 2 * current.x - p.x, y: 2 * current.y - p.y)
        }
        for command in commands {
            let relative = command >= UInt8(ascii: "a")
            let origin = relative ? current : .zero
            func point(_ k: Int) -> CGPoint { CGPoint(x: origin.x + n[i + k], y: origin.y + n[i + k + 1]) }
            var nextCubic: CGPoint?
            var nextQuad: CGPoint?
            switch command | 0x20 {
            case UInt8(ascii: "m"):
                current = point(0)
                start = current
                path.move(to: current)
                i += 2
            case UInt8(ascii: "l"):
                current = point(0)
                path.addLine(to: current)
                i += 2
            case UInt8(ascii: "h"):
                current = CGPoint(x: origin.x + n[i], y: current.y)
                path.addLine(to: current)
                i += 1
            case UInt8(ascii: "v"):
                current = CGPoint(x: current.x, y: origin.y + n[i])
                path.addLine(to: current)
                i += 1
            case UInt8(ascii: "c"):
                let first = point(0)
                let second = point(2)
                current = point(4)
                path.addCurve(to: current, control1: first, control2: second)
                nextCubic = second
                i += 6
            case UInt8(ascii: "s"):
                let first = reflect(cubic)
                let second = point(0)
                current = point(2)
                path.addCurve(to: current, control1: first, control2: second)
                nextCubic = second
                i += 4
            case UInt8(ascii: "q"):
                let control = point(0)
                current = point(2)
                path.addQuadCurve(to: current, control: control)
                nextQuad = control
                i += 4
            case UInt8(ascii: "t"):
                let control = reflect(quad)
                current = point(0)
                path.addQuadCurve(to: current, control: control)
                nextQuad = control
                i += 2
            case UInt8(ascii: "a"):
                let end = point(5)
                arc(&path, from: current, radii: (n[i], n[i + 1]), angle: n[i + 2], large: n[i + 3] != 0,
                    sweep: n[i + 4] != 0, to: end)
                current = end
                i += 7
            default:
                path.closeSubpath()
                current = start
            }
            cubic = nextCubic
            quad = nextQuad
        }
        return path
    }

    /// An elliptical arc as SVG writes it, by its end points (SVG 1.1, F.6.5).
    private static func arc(
        _ path: inout Path, from p0: CGPoint, radii: (Double, Double), angle: Double, large: Bool, sweep: Bool,
        to p1: CGPoint
    ) {
        guard p0 != p1 else { return }
        var (rx, ry) = (abs(radii.0), abs(radii.1))
        guard rx > 0, ry > 0 else { return path.addLine(to: p1) }
        let phi = angle * .pi / 180
        let (cosPhi, sinPhi) = (cos(phi), sin(phi))
        let dx = (p0.x - p1.x) / 2
        let dy = (p0.y - p1.y) / 2
        let x1 = cosPhi * dx + sinPhi * dy
        let y1 = -sinPhi * dx + cosPhi * dy
        let lambda = x1 * x1 / (rx * rx) + y1 * y1 / (ry * ry)
        if lambda > 1 {
            rx *= lambda.squareRoot()
            ry *= lambda.squareRoot()
        }
        let denominator = rx * rx * y1 * y1 + ry * ry * x1 * x1
        let numerator = rx * rx * ry * ry - denominator
        var k = denominator > 0 ? max(numerator / denominator, 0).squareRoot() : 0
        if large == sweep { k = -k }
        let cx1 = k * rx * y1 / ry
        let cy1 = -k * ry * x1 / rx
        let cx = cosPhi * cx1 - sinPhi * cy1 + (p0.x + p1.x) / 2
        let cy = sinPhi * cx1 + cosPhi * cy1 + (p0.y + p1.y) / 2
        let start = atan2((y1 - cy1) / ry, (x1 - cx1) / rx)
        var delta = atan2((-y1 - cy1) / ry, (-x1 - cx1) / rx) - start
        if sweep, delta < 0 { delta += 2 * .pi }
        if !sweep, delta > 0 { delta -= 2 * .pi }
        let frame = CGAffineTransform(translationX: cx, y: cy).rotated(by: phi).scaledBy(x: rx, y: ry)
        path.addRelativeArc(
            center: .zero, radius: 1, startAngle: .radians(start), delta: .radians(delta), transform: frame)
    }
}

/// Reads the numbers of SVG: signs and points may stand between them without a space.
nonisolated private struct VectorScanner {
    let bytes: [UInt8]
    var index = 0
    init(_ text: String) { bytes = Array(text.utf8) }

    func peek() -> UInt8? { index < bytes.count ? bytes[index] : nil }

    mutating func skipSeparators() {
        while let c = peek(), c == 32 || c == 44 || c == 9 || c == 10 || c == 13 { index += 1 }
    }

    /// The flag of an arc: one digit, which may touch the next number.
    mutating func flag() -> Double? {
        skipSeparators()
        guard let c = peek(), c == UInt8(ascii: "0") || c == UInt8(ascii: "1") else { return nil }
        index += 1
        return c == UInt8(ascii: "1") ? 1 : 0
    }

    mutating func number() -> Double? {
        skipSeparators()
        let start = index
        var sign = 1.0
        if let c = peek(), c == UInt8(ascii: "-") || c == UInt8(ascii: "+") {
            if c == UInt8(ascii: "-") { sign = -1 }
            index += 1
        }
        var mantissa = 0.0
        var digits = 0
        var decimals = 0
        var point = false
        while let c = peek() {
            if c >= UInt8(ascii: "0"), c <= UInt8(ascii: "9") {
                mantissa = mantissa * 10 + Double(c - UInt8(ascii: "0"))
                digits += 1
                if point { decimals += 1 }
            } else if c == UInt8(ascii: "."), !point {
                point = true
            } else {
                break
            }
            index += 1
        }
        guard digits > 0 else {
            index = start
            return nil
        }
        var exponent = 0
        if let c = peek(), c == UInt8(ascii: "e") || c == UInt8(ascii: "E") {
            var j = index + 1
            var negative = false
            if j < bytes.count, bytes[j] == UInt8(ascii: "-") || bytes[j] == UInt8(ascii: "+") {
                negative = bytes[j] == UInt8(ascii: "-")
                j += 1
            }
            var value = 0
            var any = false
            while j < bytes.count, bytes[j] >= UInt8(ascii: "0"), bytes[j] <= UInt8(ascii: "9") {
                value = value * 10 + Int(bytes[j] - UInt8(ascii: "0"))
                any = true
                j += 1
            }
            if any {
                exponent = negative ? -value : value
                index = j
            }
        }
        let power = exponent - decimals
        return sign * (power == 0 ? mantissa : mantissa * pow(10, Double(power)))
    }
}

// MARK: - Reading the file

nonisolated private final class VectorElement {
    let name: String
    let attributes: [String: String]
    var children: [VectorElement] = []
    init(name: String, attributes: [String: String]) {
        self.name = name
        self.attributes = attributes
    }
}

nonisolated private final class VectorTreeReader: NSObject, XMLParserDelegate {
    private var stack: [VectorElement] = []
    private(set) var root: VectorElement?

    func parser(
        _ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName: String?,
        attributes: [String: String] = [:]
    ) {
        let element = VectorElement(name: elementName, attributes: attributes)
        if let parent = stack.last { parent.children.append(element) } else { root = element }
        stack.append(element)
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName: String?)
    {
        stack.removeLast()
    }
}

nonisolated private struct VectorBuilder {
    var clips: [String: VectorNode] = [:]
    var gradients: [String: VectorGradient] = [:]
    var unsupported: [String] = []
    var moves = false
    private var order = 0

    private static let known: Set<String> = [
        "id", "class", "d", "cx", "cy", "r", "rx", "ry", "x", "y", "width", "height", "transform", "opacity", "fill",
        "stroke", "stroke-width", "stroke-linejoin", "stroke-linecap", "stroke-miterlimit", "stroke-dasharray",
        "fill-rule", "fill-opacity", "stroke-opacity", "clip-path", "viewBox", "xmlns", "xmlns:xlink", "version",
        "preserveAspectRatio", "xml:space",
    ]

    mutating func note(_ what: String) {
        if !unsupported.contains(what) { unsupported.append(what) }
    }

    static func number(_ text: String?) -> Double? {
        guard let text else { return nil }
        var scanner = VectorScanner(text.replacingOccurrences(of: "px", with: ""))
        guard let value = scanner.number() else { return nil }
        scanner.skipSeparators()
        return scanner.peek() == nil ? value : nil
    }

    static func numbers(_ text: String) -> [Double] {
        var scanner = VectorScanner(text)
        var found: [Double] = []
        while let value = scanner.number() { found.append(value) }
        return found
    }

    /// A length that may be a share: `50%` is a half.
    private static func share(_ text: String?) -> Double? {
        guard let text = text?.trimmingCharacters(in: .whitespaces) else { return nil }
        if text.hasSuffix("%") { return number(String(text.dropLast())).map { $0 / 100 } }
        return number(text)
    }

    private static func seconds(_ text: String?) -> Double? {
        guard var text = text?.trimmingCharacters(in: .whitespaces) else { return nil }
        var scale = 1.0
        if text.hasSuffix("ms") {
            text.removeLast(2)
            scale = 0.001
        } else if text.hasSuffix("s") {
            text.removeLast()
        }
        return number(text).map { $0 * scale }
    }

    private mutating func paint(_ text: String) -> VectorPaint? {
        let text = text.trimmingCharacters(in: .whitespaces)
        if text == "none" { return VectorPaint.none }
        if text.hasPrefix("url(#"), text.hasSuffix(")") {
            return .gradient(String(text.dropFirst(5).dropLast()))
        }
        if let color = VectorColor.parse(text) { return .color(color) }
        note("paint \(text)")
        return nil
    }

    private mutating func style(_ a: [String: String]) -> VectorStyle {
        var style = VectorStyle()
        if let text = a["fill"], let paint = paint(text) {
            style.fill = paint
            style.given.insert("fill")
        }
        if let text = a["stroke"], let paint = paint(text) {
            style.stroke = paint
            style.given.insert("stroke")
        }
        if let width = Self.number(a["stroke-width"]) {
            style.strokeWidth = width
            style.given.insert("stroke-width")
        }
        if let text = a["stroke-linejoin"] {
            style.lineJoin = ["round": .round, "bevel": .bevel][text] ?? .miter
            style.given.insert("stroke-linejoin")
        }
        if let text = a["stroke-linecap"] {
            style.lineCap = ["round": .round, "square": .square][text] ?? .butt
            style.given.insert("stroke-linecap")
        }
        if let limit = Self.number(a["stroke-miterlimit"]) {
            style.miterLimit = limit
            style.given.insert("stroke-miterlimit")
        }
        if let rule = a["fill-rule"] {
            style.evenOdd = rule == "evenodd"
            style.given.insert("fill-rule")
        }
        if let dash = a["stroke-dasharray"] {
            let lengths = dash == "none" ? [] : Self.numbers(dash)
            // An odd list is repeated to make it even, as SVG does.
            style.dash = lengths.count % 2 == 1 ? lengths + lengths : lengths
            style.given.insert("stroke-dasharray")
        }
        if let opacity = Self.number(a["fill-opacity"]) {
            style.fillOpacity = opacity
            style.given.insert("fill-opacity")
        }
        if let opacity = Self.number(a["stroke-opacity"]) {
            style.strokeOpacity = opacity
            style.given.insert("stroke-opacity")
        }
        return style
    }

    /// A drawn element and what is inside it. Definitions are kept aside and give no node.
    mutating func node(_ element: VectorElement) -> VectorNode? {
        let a = element.attributes
        var node = VectorNode()
        switch element.name {
        case "svg", "g":
            node.kind = .group
        case "path":
            guard let d = a["d"], let data = VectorPathData(d) else {
                note("path data \(a["d"]?.prefix(24) ?? "")")
                return nil
            }
            node.kind = .path
            node.commands = data.commands
            node.numbers = data.numbers
        case "ellipse":
            node.kind = .ellipse
            node.numbers = ["cx", "cy", "rx", "ry"].map { Self.number(a[$0]) ?? 0 }
        case "circle":
            node.kind = .circle
            node.numbers = ["cx", "cy", "r"].map { Self.number(a[$0]) ?? 0 }
        case "rect":
            node.kind = .rect
            let rx = Self.number(a["rx"])
            let ry = Self.number(a["ry"])
            node.numbers = ["x", "y", "width", "height"].map { Self.number(a[$0]) ?? 0 } + [
                rx ?? ry ?? 0, ry ?? rx ?? 0,
            ]
        case "defs":
            for child in element.children { define(child) }
            return nil
        case "clipPath", "radialGradient", "linearGradient":
            define(element)
            return nil
        case "title", "desc", "metadata":
            return nil
        default:
            note("<\(element.name)>")
            return nil
        }
        for key in a.keys where !Self.known.contains(key) { note("\(key)=") }
        if let text = a["transform"] {
            if let transform = VectorTransform.parse(text) { node.transform = transform } else { note("transform \(text)") }
        }
        node.opacity = Self.number(a["opacity"]) ?? 1
        node.style = style(a)
        if let clip = a["clip-path"], clip != "none" {
            if clip.hasPrefix("url(#"), clip.hasSuffix(")") {
                node.clip = String(clip.dropFirst(5).dropLast())
            } else {
                note("clip-path \(clip)")
            }
        }
        for child in element.children {
            if child.name == "animate" || child.name == "animateTransform" {
                if let animation = animation(child, of: node) { node.animations.append(animation) }
            } else if let inner = self.node(child), node.kind == .group {
                node.children.append(inner)
            }
        }
        node.animations.sort { ($0.begin, $0.order) < ($1.begin, $1.order) }
        let reshaped = node.animations.contains {
            switch $0.target {
            case .path, .geometry: true
            default: false
            }
        }
        if node.kind != .group, !reshaped {
            node.outline = VectorNode.geometry(node.kind, node.commands, node.numbers)
        }
        return node
    }

    private mutating func define(_ element: VectorElement) {
        let a = element.attributes
        switch element.name {
        case "defs":
            for child in element.children { define(child) }
        case "clipPath":
            guard let id = a["id"] else { return }
            if let units = a["clipPathUnits"], units != "userSpaceOnUse" { note("clipPathUnits \(units)") }
            var group = VectorNode()
            group.children = element.children.compactMap { node($0) }
            clips[id] = group
        case "radialGradient", "linearGradient":
            guard let id = a["id"] else { return }
            let radial = element.name == "radialGradient"
            for key in ["fx", "fy", "href", "xlink:href", "spreadMethod"] where a[key] != nil {
                note("gradient \(key)")
            }
            let values =
                radial
                ? [Self.share(a["cx"]) ?? 0.5, Self.share(a["cy"]) ?? 0.5, Self.share(a["r"]) ?? 0.5]
                : [Self.share(a["x1"]) ?? 0, Self.share(a["y1"]) ?? 0, Self.share(a["x2"]) ?? 1, Self.share(a["y2"]) ?? 0]
            var stops: [VectorGradient.Stop] = []
            for stop in element.children where stop.name == "stop" {
                let offset = min(max(Self.share(stop.attributes["offset"]) ?? 0, stops.last?.offset ?? 0), 1)
                var color = VectorColor.parse(stop.attributes["stop-color"] ?? "black") ?? VectorColor(r: 0, g: 0, b: 0)
                color.a *= Self.number(stop.attributes["stop-opacity"]) ?? 1
                stops.append(.init(offset: offset, color: color))
            }
            gradients[id] = VectorGradient(
                radial: radial, userSpace: a["gradientUnits"] == "userSpaceOnUse", values: values,
                transform: a["gradientTransform"].flatMap(VectorTransform.parse) ?? .identity, stops: stops)
        default:
            // A shape among the definitions is drawn only where it is used, which the style does not do.
            note("definition <\(element.name)>")
        }
    }

    private mutating func animation(_ element: VectorElement, of node: VectorNode) -> VectorAnimation? {
        let a = element.attributes
        guard let attribute = a["attributeName"], let list = a["values"] else {
            note("animation without values")
            return nil
        }
        for key in ["repeatDur", "end", "restart", "keySplines", "href", "xlink:href"] where a[key] != nil {
            note("animation \(key)")
        }
        if a["accumulate"] == "sum" { note("accumulate") }
        let mode = a["calcMode"] ?? "linear"
        guard mode == "linear" || mode == "discrete" else {
            note("calcMode \(mode)")
            return nil
        }
        let texts = list.split(separator: ";").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        var values: [[Double]] = []
        let target: VectorAnimation.Target
        if element.name == "animateTransform" {
            guard attribute == "transform", let kind = VectorTransform(rawValue: a["type"] ?? "translate") else {
                note("animateTransform \(attribute) \(a["type"] ?? "")")
                return nil
            }
            target = .transform(kind)
            values = texts.map { kind.complete(Self.numbers($0)) }
        } else {
            switch attribute {
            case "d":
                let paths = texts.compactMap(VectorPathData.init)
                guard paths.count == texts.count, let first = paths.first,
                    paths.allSatisfy({ $0.commands == first.commands })
                else {
                    note("path values that do not match")
                    return nil
                }
                target = .path(first.commands)
                values = paths.map(\.numbers)
            case "opacity":
                target = .opacity
                values = texts.map { [Self.number($0) ?? 1] }
            case "fill", "stroke":
                let colors = texts.compactMap(VectorColor.parse)
                guard colors.count == texts.count else {
                    note("\(attribute) values")
                    return nil
                }
                target = attribute == "fill" ? .fill : .stroke
                values = colors.map(\.numbers)
            default:
                guard let slot = VectorNode.slot(attribute, of: node.kind) else {
                    note("animation of \(attribute)")
                    return nil
                }
                target = .geometry(slot)
                values = texts.map { [Self.number($0) ?? 0] }
            }
        }
        guard !values.isEmpty, let duration = Self.seconds(a["dur"]), duration > 0 else {
            note("animation without duration")
            return nil
        }
        let discrete = mode == "discrete"
        var keyTimes: [Double]
        if let text = a["keyTimes"] {
            keyTimes = text.split(separator: ";").map { Self.number(String($0)) ?? 0 }
            guard keyTimes.count == values.count else {
                note("keyTimes that do not match the values")
                return nil
            }
        } else {
            let n = values.count
            keyTimes = (0..<n).map { discrete ? Double($0) / Double(n) : n > 1 ? Double($0) / Double(n - 1) : 0 }
        }
        order += 1
        moves = true
        return VectorAnimation(
            target: target, values: values, keyTimes: keyTimes, discrete: discrete, duration: duration,
            begin: Self.seconds(a["begin"]) ?? 0,
            repeatCount: a["repeatCount"] == "indefinite" ? .infinity : Self.number(a["repeatCount"]) ?? 1,
            freeze: a["fill"] == "freeze", additive: a["additive"] == "sum", order: order)
    }
}
