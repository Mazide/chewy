import SwiftUI

// What the screens outside the camp are made of: the travel journal Chewy keeps with the person.
// A sheet of paper over the stop, photos as prints, the pieces of the camp instead of words,
// and controls cut from the same card as the camp menu.

extension View {
    /// A piece of the camp menu: its fill, the brown rim and the hard edge under it.
    func campSticker(_ fill: Color = .campDock, radius: CGFloat = 16, edge: CGFloat = 3) -> some View {
        background {
            RoundedRectangle(cornerRadius: radius).fill(Color.campRim).offset(y: edge)
            RoundedRectangle(cornerRadius: radius).fill(fill)
        }
        .overlay {
            RoundedRectangle(cornerRadius: radius).strokeBorder(Color.campRim, lineWidth: 1.5).allowsHitTesting(false)
        }
    }
}

/// A sheet of the journal: as tall as what is on it, scrolling when the screen is shorter.
struct JournalSheet<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder let content: Content
    var body: some View {
        ViewThatFits(in: .vertical) {
            content.padding(padding)
            ScrollView { content.padding(padding) }.scrollIndicators(.hidden)
        }
        .frame(maxWidth: .infinity)
        .campSticker(.campPaper, radius: 24, edge: 4)
    }
}

/// A small drawing of the style by its id. A system symbol stands in where the style has none yet.
struct CampIcon: View {
    let id: String
    init(_ id: String) { self.id = id }
    private static let symbols = [
        "lens": "magnifyingglass", "photos": "photo.on.rectangle", "gallery": "photo", "pencil": "pencil",
        "offline": "wifi.slash", "retry": "arrow.clockwise", "question": "questionmark", "star": "star.fill",
        "check": "checkmark", "arrow": "arrow.right", "trash": "trash", "info": "info", "coin": "circle.fill",
        "plus": "plus", "back": "arrow.left", "close": "xmark", "bowl-small": "circle.bottomhalf.filled",
        "bowl-regular": "circle.bottomhalf.filled", "bowl-large": "circle.fill",
    ]
    var body: some View {
        if VectorArt.named(StyleV1.icon(id)) != nil {
            StyleArt(StyleV1.icon(id))
        } else {
            Image(systemName: Self.symbols[id] ?? "circle").resizable().scaledToFit().fontWeight(.semibold)
                .padding(2).foregroundStyle(Color.campDockInk).accessibilityHidden(true)
        }
    }
}

/// A round control with a drawing and no words on it.
struct CampChip: View {
    let icon: String
    let label: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            CampIcon(icon).frame(width: 22, height: 22).frame(width: 44, height: 44)
                .background {
                    Circle().fill(Color.campRim).offset(y: 2)
                    Circle().fill(Color.campDock)
                }
                .overlay { Circle().strokeBorder(Color.campRim, lineWidth: 1.5) }
        }.buttonStyle(.plain).accessibilityLabel(label)
    }
}

/// Lays its views out in rows, like words in a line, each row centred.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    var centred = true

    private func rows(_ subviews: Subviews, width: CGFloat) -> [[(index: Int, size: CGSize)]] {
        var rows: [[(index: Int, size: CGSize)]] = [[]]
        var used: CGFloat = 0
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            if !rows[rows.count - 1].isEmpty, used + spacing + size.width > width {
                rows.append([])
                used = 0
            }
            used += (rows[rows.count - 1].isEmpty ? 0 : spacing) + size.width
            rows[rows.count - 1].append((index, size))
        }
        return rows
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = rows(subviews, width: width)
        let widest = rows.map { row in row.reduce(0) { $0 + $1.size.width } + spacing * CGFloat(max(row.count - 1, 0)) }
        let height = rows.reduce(0) { $0 + ($1.map(\.size.height).max() ?? 0) } + spacing * CGFloat(rows.count - 1)
        return CGSize(width: min(width, widest.max() ?? 0), height: max(height, 0))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            let length = row.reduce(0) { $0 + $1.size.width } + spacing * CGFloat(max(row.count - 1, 0))
            let height = row.map(\.size.height).max() ?? 0
            var x = bounds.minX + (centred ? (bounds.width - length) / 2 : 0)
            for item in row {
                subviews[item.index].place(
                    at: CGPoint(x: x, y: y + (height - item.size.height) / 2),
                    proposal: ProposedViewSize(width: min(item.size.width, bounds.width), height: item.size.height))
                x += item.size.width + spacing
            }
            y += height + spacing
        }
    }
}

/// A product the analysis named, as a paper tag.
struct ProductTag: View {
    enum Kind { case seen, named, unclear }
    let text: String
    var kind = Kind.seen
    var body: some View {
        HStack(spacing: 3) {
            if kind == .named { CampIcon("pencil").frame(width: 14, height: 14) }
            Text(text).font(.footnote.weight(.semibold)).lineLimit(2).multilineTextAlignment(.center)
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .foregroundStyle(Color.campDockInk)
        .background(kind == .unclear ? Color.campPaper : Color.campCard, in: Capsule())
        .overlay {
            Capsule().strokeBorder(
                Color.campRim.opacity(0.6), style: StrokeStyle(lineWidth: 1.2, dash: kind == .unclear ? [4, 3] : []))
        }
    }
}

extension Meal {
    /// The drawn mark of the state of the entry: the same one in the camp, the journal and the result.
    var mark: String {
        switch pending?.state {
        case .waitingToSend(offline: true): "offline"
        case .waitingToSend(offline: false), .analyzing: "lens"
        case .failed: "retry"
        case .notFood: "question"
        case nil: accepted?.summary.headline == .needsDetails ? "question" : isNew ? "star" : "check"
        }
    }
}

/// The mark of an entry that is being analysed: the lens wanders while the analysis goes on.
struct StatusMark: View {
    let meal: Meal
    var size: CGFloat = 26
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var drifting = false
    var body: some View {
        let working = meal.mark == "lens" && !reduced
        CampIcon(meal.mark).frame(width: size, height: size)
            .offset(x: working ? (drifting ? size * 0.12 : -size * 0.12) : 0, y: working ? (drifting ? -size * 0.08 : size * 0.08) : 0)
            .animation(working ? .easeInOut(duration: 1.1).repeatForever(autoreverses: true) : nil, value: drifting)
            .onAppear { drifting = true }
            .accessibilityHidden(true)
    }
}
