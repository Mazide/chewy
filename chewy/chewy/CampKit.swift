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
    /// The sheet is one scroll view at any height, so a field on it keeps the keyboard while the sheet shrinks.
    @State private var height: CGFloat?
    var body: some View {
        ScrollView {
            content.padding(padding)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize).scrollDismissesKeyboard(.interactively)
        .frame(maxWidth: .infinity).frame(maxHeight: height)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .campSticker(.campPaper, radius: 24, edge: 4)
    }
}

/// A small sheet that rises over a page only as far as its words need, scrolling when they need more
/// than the screen.
struct FittedSheet<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var height: CGFloat = 320

    var body: some View {
        ScrollView {
            content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize).background(Color.campPaper.ignoresSafeArea())
        .presentationDetents([.height(height)]).presentationDragIndicator(.visible)
    }
}

/// A page of the journal, open at the stop: round chips over the camp, one sheet of paper, Chewy in the
/// room the sheet leaves, and the actions under it.
struct JournalPage<Chips: View, Sheet: View, Actions: View>: View {
    private let chips: Chips?
    private let sheet: Sheet
    private let actions: Actions
    private var cast = true
    init(
        @ViewBuilder chips: () -> Chips, @ViewBuilder sheet: () -> Sheet, @ViewBuilder actions: () -> Actions
    ) {
        self.chips = chips()
        self.sheet = sheet()
        self.actions = actions()
    }
    var body: some View {
        ZStack {
            CampLandscape(cast: false).ignoresSafeArea()
            Color.black.opacity(0.34).ignoresSafeArea()
            VStack(spacing: 12) {
                if let chips { HStack(spacing: 8) { chips } }
                // The sheet takes the room it needs first; the clearing gets what is left.
                JournalSheet { sheet }.layoutPriority(1)
                if cast { JournalClearing() } else { Spacer(minLength: 0) }
                actions
            }.padding(.horizontal, 12).padding(.top, 6).padding(.bottom, 8)
        }
    }
    /// A sheet that shows Chewy itself leaves the clearing empty: he is not in two places.
    func clearing(_ shown: Bool) -> Self {
        var page = self
        page.cast = shown
        return page
    }
}

/// "This one is in use": the check of the style on a small cream disc, for the corner of a tile.
struct CheckBadge: View {
    var body: some View {
        CampIcon("check").frame(width: 15, height: 15).padding(4)
            .background(Color.campDock, in: Circle())
            .overlay { Circle().strokeBorder(Color.campRim, lineWidth: 1.2) }
            .accessibilityHidden(true)
    }
}
extension JournalPage where Chips == EmptyView {
    /// A page whose sheet carries its own way back.
    init(@ViewBuilder sheet: () -> Sheet, @ViewBuilder actions: () -> Actions) {
        chips = nil
        self.sheet = sheet()
        self.actions = actions()
    }
}

/// Chewy and the pet in the room a short sheet leaves over the camp. A long sheet hides them rather
/// than cut across a face.
struct JournalClearing: View {
    /// A look to stand in instead of the camp's own: the backpack shows what is being chosen.
    var look: CampSave? = nil
    @Environment(CampSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var scenePhase
    /// Lower than this, the room is no place to stand in.
    private static let room: CGFloat = 190
    var body: some View {
        GeometryReader { g in
            if g.size.height >= Self.room {
                let moving = !reduced && scenePhase == .active
                let tall = min(g.size.width * 0.27 / StoryHero.aspect, g.size.height * 0.82)
                let save = look ?? session.save
                let pet = save.equipment?["pet"] ?? "camp-pet"
                let side = g.size.width * 0.17
                StoryHero(save, animated: moving, living: true)
                    .frame(width: tall * StoryHero.aspect, height: tall)
                    .background(alignment: .bottom) {
                        Ellipse().fill(Color(red: 0.2, green: 0.153, blue: 0.063).opacity(0.4))
                            .frame(height: tall * 0.07).blur(radius: 4)
                    }
                    .position(x: g.size.width * 0.19, y: g.size.height * 0.51)
                StylePet(name: StyleV1.pet(pet), moving: moving).id(pet)
                    .scaleEffect(x: -1).frame(width: side, height: side, alignment: .bottom)
                    .position(x: g.size.width * 0.835, y: g.size.height * 0.57 + side / 2)
            }
        }
        // The light of the time of day, as the camp has it.
        .environment(
            \.campTint, StoryDesign.current.backdrop.tint("pieces", at: CampPhase(hour: session.campHour)))
        .accessibilityHidden(true).allowsHitTesting(false)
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
    let label: LocalizedStringResource
    var size: CGFloat = 44
    let action: () -> Void
    var body: some View {
        Button(action: action) { ChipFace(icon: icon, size: size) }.buttonStyle(CampPress()).accessibilityLabel(label)
    }
}
/// What a chip looks like, for a control that is not a plain button.
struct ChipFace: View {
    let icon: String
    var size: CGFloat = 44
    var body: some View {
        CampIcon(icon).frame(width: size * 0.5, height: size * 0.5).frame(width: size, height: size)
            .background {
                Circle().fill(Color.campRim).offset(y: 2)
                Circle().fill(Color.campDock)
            }
            .overlay { Circle().strokeBorder(Color.campRim, lineWidth: 1.5) }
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

/// What the analysis could not tell, beside the tag with a question mark.
struct OpenQuestions: View {
    let texts: [String]
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            CampIcon("question").frame(width: 30, height: 30)
            FlowLayout(centred: false) {
                ForEach(texts, id: \.self) { ProductTag(text: $0, kind: .unclear) }
            }.padding(.top, 2)
        }
        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText)
        .accessibilityLabel("Not clear yet: \(texts.joined(separator: ", "))")
    }
}

extension Meal {
    /// The drawn mark of the state of the entry: the same one in the camp, the journal and the result.
    var mark: String {
        switch pending?.state {
        case .waitingToSend(offline: true): "offline"
        case .waitingToSend(offline: false), .postponed: "antenna"
        case .analyzing: "lens"
        case .failed: "retry"
        case .needsConsent, .notFood: "question"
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
