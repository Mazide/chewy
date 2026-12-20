import SwiftUI

/// Chewy's legs on his way, as `CustomChewy.jsx` draws a stride: the contours of `legContour`, the
/// trousers or shorts above the hem, and each boot turned round its heel.
struct HeroStep: View {
    let frame: CampStride.Frame
    /// The pages of the lower body and of the shoes.
    let base: String
    let shoes: String
    let cut: String
    /// Trousers, or the skin under shorts.
    let fill: Color

    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / 506
            ZStack {
                Canvas { context, size in
                    context.scaleBy(x: size.width / 506, y: size.height / 1060)
                    for (index, leg) in frame.legs.enumerated() {
                        let path = Self.path(CampStride.contour(leg, index: index, cut: cut))
                        context.fill(path, with: .color(fill))
                        context.stroke(
                            path, with: .color(Color(css: HeroArmsArt.ink)),
                            style: StrokeStyle(lineWidth: 3.8, lineCap: .round, lineJoin: .round))
                    }
                }
                MirrorVector(keys: [base]).equatable()
                    .clipShape(PagePart(left: 0, right: 506, bottom: CampStride.hem(cut: cut)))
                ForEach(0..<2, id: \.self) { index in
                    let leg = frame.legs[index]
                    let heel = CampStride.heels[index]
                    let left = Double(index) * CampStride.middle
                    MirrorVector(keys: [shoes]).equatable()
                        .clipShape(PagePart(left: left, right: left + CampStride.middle, bottom: 1060))
                        .rotationEffect(.degrees(leg.turn), anchor: UnitPoint(x: heel.x / 506, y: heel.y / 1060))
                        .offset(x: leg.shift * scale, y: leg.footY * scale)
                }
            }
        }
    }

    /// `M L Q L L L Q L Z` through the contour's numbers.
    static func path(_ n: [Double]) -> Path {
        var path = Path()
        guard n.count == 20 else { return path }
        let point = { (i: Int) in CGPoint(x: n[i], y: n[i + 1]) }
        path.move(to: point(0))
        path.addLine(to: point(2))
        path.addQuadCurve(to: point(6), control: point(4))
        path.addLine(to: point(8))
        path.addLine(to: point(10))
        path.addLine(to: point(12))
        path.addQuadCurve(to: point(16), control: point(14))
        path.addLine(to: point(18))
        path.closeSubpath()
        return path
    }
}

/// A part of the hero's page, from its top: `left` to `right` across and down to `bottom`, in page units.
private struct PagePart: Shape {
    let left, right, bottom: Double
    func path(in rect: CGRect) -> Path {
        Path(
            CGRect(
                x: rect.minX + rect.width * left / 506, y: rect.minY, width: rect.width * (right - left) / 506,
                height: rect.height * bottom / 1060))
    }
}
