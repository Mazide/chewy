import SwiftUI

// The first meeting with the hero, before the person's own camp: the Storybook story
// «Онбординг / Первый запуск» (`prototype/src/core/OnboardingDraft.jsx`).

/// The words of the introduction. Storybook says the same (`prototype/src/core/onboarding-words.js`);
/// `chewyTests/IntroCases.json` holds both to it. A draft until the owner approves it.
nonisolated enum IntroText {
    /// A product of the example photo and the camp object it helps.
    nonisolated struct Product: Identifiable, Sendable {
        let metric: CampMetric
        let food, title, words: String
        /// Where the product lies on the photo.
        let place: UnitPoint
        var id: CampMetric { metric }
    }

    static let scene = "Чуви встречает тебя на поляне возле палатки"
    static let welcomeTitle = "Привет, я Чуви!"
    static let welcomeText = "Заходи! Я как раз ставлю палатку. Тут даже нут пригодится."
    static let tryExample = "Попробовать на примере"
    static let skip = "Сразу в лагерь"

    static let exampleTitle = "Коснись нута"
    static let exampleText = "Выбери продукт и посмотри, что изменится в лагере."
    static let photo = "Тарелка с нутом, зерновым гарниром и запечёнными овощами"
    static let mark = "Пример"
    static let choice = "Выбери продукт на учебном фото"
    static let before = "Было"
    static let after = "Стало"
    static let finish = "В свой лагерь"

    static let products = [
        Product(
            metric: .protein, food: "Нут", title: "Нут и палатка",
            words: "В нуте есть белок. Он помогает мне ставить палатку.", place: UnitPoint(x: 0.66, y: 0.77)),
        Product(
            metric: .carbs, food: "Гарнир", title: "Гарнир и костёр",
            words: "Зёрна в гарнире поддержали мой костёр. Видишь первое пламя?", place: UnitPoint(x: 0.81, y: 0.30)),
        Product(
            metric: .plants, food: "Овощи", title: "Овощи и ромашки",
            words: "От овощей и фруктов в лагере растут ромашки. Сегодня появились бутоны.",
            place: UnitPoint(x: 0.24, y: 0.43)),
    ]
}

struct StoryIntro: View {
    @Environment(CampSession.self) private var session
    @AccessibilityFocusState private var heading: Bool
    private let edge: CGFloat = 23

    var body: some View {
        let intro = session.save.introduction ?? Introduction()
        let chosen = IntroText.products.first { $0.metric.direction == intro.product }
        VStack(spacing: 0) {
            ScrollView {
                if intro.step == .example { example(chosen) } else { welcome }
            }
            .scrollBounceBehavior(.basedOnSize)
            // The meadow of the first screen reaches the top of the phone.
            .ignoresSafeArea(edges: intro.step == .example ? [] : .top)
            VStack(spacing: 5) {
                if intro.step == .example {
                    IntroAction(title: IntroText.finish) { session.finishIntroduction() }
                } else {
                    IntroAction(title: IntroText.tryExample) { session.showExample() }
                    Button {
                        session.finishIntroduction()
                    } label: {
                        Text(IntroText.skip).font(.subheadline).foregroundStyle(Color.campPine)
                            .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, edge).padding(.top, 9).padding(.bottom, 12)
        }
        .background(Color.campPaper.ignoresSafeArea())
        // The clock would lie on the dark trees of the meadow.
        .statusBarHidden(intro.step != .example)
        // A new screen starts with its heading for a screen reader too.
        .onChange(of: intro.step, initial: true) { heading = true }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { box in
                let w = box.size.width
                let h = box.size.height
                // The whole meadow is taller than the scene. The part with the edge of the forest is shown.
                let meadow = w * 1700 / 786
                Color.clear
                    .overlay(alignment: .top) {
                        // Clipping hides the rest of the meadow but does not stop it from taking touches.
                        Image(decorative: "world-forest").resizable().frame(width: w, height: meadow)
                            .offset(y: (h - meadow) * 0.47).allowsHitTesting(false)
                    }
                    .clipped()
                    .overlay(alignment: .bottomLeading) {
                        Art(StyleV1.piece("tent", 1)).frame(width: w * 0.48, height: h * 0.37, alignment: .bottom)
                            .offset(x: w * 0.03, y: -h * 0.19)
                    }
                    .overlay(alignment: .bottomLeading) {
                        StoryHero(session.save).frame(width: w * 0.37, height: h * 0.61, alignment: .bottom)
                            .offset(x: w * 0.47, y: -h * 0.09)
                    }
            }
            .aspectRatio(1 / 1.01, contentMode: .fit)
            .clipShape(MeadowEdge())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(IntroText.scene)
            .accessibilityAddTraits(.isImage)
            VStack(alignment: .leading, spacing: 13) {
                Text(IntroText.welcomeTitle).campHeading(32).foregroundStyle(Color.campPine)
                    .accessibilityAddTraits(.isHeader).accessibilityFocused($heading)
                Text(IntroText.welcomeText).font(.callout).lineSpacing(5)
            }
            .padding(.horizontal, edge).padding(.top, 27).padding(.bottom, 15)
        }
    }

    private func example(_ chosen: IntroText.Product?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            BackChip(action: session.showWelcome).padding(.top, 12)
            Text(chosen?.title ?? IntroText.exampleTitle).campHeading(32).foregroundStyle(Color.campPine)
                .accessibilityAddTraits(.isHeader).accessibilityFocused($heading)
                .padding(.top, 12).padding(.bottom, 16)
            photo(chosen)
            Group {
                if let chosen {
                    comparison(chosen)
                } else {
                    Text(IntroText.exampleText).font(.callout).lineSpacing(5)
                }
            }
            .padding(.top, 17)
        }
        .padding(.horizontal, edge).padding(.bottom, 9)
    }

    private func photo(_ chosen: IntroText.Product?) -> some View {
        Color.clear.aspectRatio(1.62, contentMode: .fit)
            .overlay {
                GeometryReader { box in
                    // The plate is taller than the frame: its middle is shown. The hidden rest takes no touches.
                    let whole = box.size.width * 1200 / 900
                    Image(decorative: "dish-meal").resizable().frame(width: box.size.width, height: whole)
                        .offset(y: (box.size.height - whole) * 0.52).allowsHitTesting(false)
                }
            }
            .clipped()
            .accessibilityElement()
            .accessibilityLabel(IntroText.photo)
            .accessibilityAddTraits(.isImage)
            .overlay(alignment: .topLeading) {
                Text(IntroText.mark).font(.caption.weight(.semibold)).padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Color.campCard, in: RoundedRectangle(cornerRadius: 3)).padding(.top, 5)
                    .padding(.leading, 6)
            }
            .overlay {
                GeometryReader { box in
                    ForEach(IntroText.products) { product in
                        let on = product.metric == chosen?.metric
                        Button {
                            session.chooseExample(product.metric.direction)
                        } label: {
                            Text(product.food).font(.footnote).padding(.horizontal, 9).frame(minHeight: 30)
                                .foregroundStyle(on ? Color.campInk : Color.campCard)
                                .background(on ? Color.campGold : Color.campDark.opacity(0.95), in: Capsule())
                                .overlay { Capsule().strokeBorder(on ? Color.campInk : Color.campCard) }
                                .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                        .position(x: box.size.width * product.place.x, y: box.size.height * product.place.y)
                    }
                }
            }
            .padding(4).background(Color.campCard)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color.campLine) }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(IntroText.choice)
    }

    private func comparison(_ chosen: IntroText.Product) -> some View {
        let object = StoryDesign.current.components.first { $0.metric == chosen.metric }
        return VStack(alignment: .leading, spacing: 10) {
            if let object {
                HStack(spacing: 0) {
                    stage(object, 0, IntroText.before)
                    Image(systemName: "arrow.right").font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.campPine.opacity(0.7)).accessibilityHidden(true)
                    stage(object, 1, IntroText.after)
                }
                .padding(10)
                .background(Color(red: 0.898, green: 0.922, blue: 0.843), in: RoundedRectangle(cornerRadius: 12))
                .accessibilityElement(children: .combine)
                .accessibilityLabel(
                    "\(object.name). \(IntroText.before): \(object.states[0]). "
                        + "\(IntroText.after): \(object.states[1]).")
            }
            Text(chosen.words).font(.callout).lineSpacing(5)
        }
    }

    private func stage(_ object: StoryDesign.Component, _ index: Int, _ caption: String) -> some View {
        VStack(spacing: 5) {
            Art(object.drawing(index)).frame(height: 66)
            VStack(spacing: 1) {
                Text(caption).font(.caption2).foregroundStyle(Color.campPine.opacity(0.85))
                Text(object.states[index]).font(.caption)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The lower edge of the meadow rises to the right, like a line drawn by hand.
private struct MeadowEdge: Shape {
    func path(in rect: CGRect) -> Path {
        // Quarter ellipses, as the corners of the Storybook scene.
        let k: CGFloat = 0.5523
        let left = CGSize(width: rect.width * 0.1, height: rect.height * 0.02)
        let right = CGSize(width: rect.width * 0.5, height: rect.height * 0.07)
        var path = Path()
        path.move(to: rect.origin)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - right.height))
        path.addCurve(
            to: CGPoint(x: rect.maxX - right.width, y: rect.maxY),
            control1: CGPoint(x: rect.maxX, y: rect.maxY - right.height * (1 - k)),
            control2: CGPoint(x: rect.maxX - right.width * (1 - k), y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + left.width, y: rect.maxY))
        path.addCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY - left.height),
            control1: CGPoint(x: rect.minX + left.width * (1 - k), y: rect.maxY),
            control2: CGPoint(x: rect.minX, y: rect.maxY - left.height * (1 - k)))
        path.closeSubpath()
        return path
    }
}

/// The one way forward of a screen: the title on the left, the arrow on the right.
private struct IntroAction: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack {
                Text(title).font(.subheadline.bold())
                Spacer()
                Image(systemName: "arrow.right").font(.body.weight(.semibold))
            }
            .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 49)
            .foregroundStyle(Color.campCard).campPanel(Color.campPine, radius: 13)
        }
        .buttonStyle(.plain)
    }
}
