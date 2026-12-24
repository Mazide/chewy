import SwiftUI

// The first meeting with the hero, before the person's own camp: the Storybook story
// «Онбординг / Первый запуск» (`prototype/src/core/OnboardingDraft.jsx`).

/// The words of the introduction. Storybook says the same in Russian (`prototype/src/core/onboarding-words.js`);
/// `chewyTests/IntroCases.json` holds both to it. A draft until the owner approves it.
nonisolated enum IntroText {
    /// A product of the example photo and the camp object it helps.
    nonisolated struct Product: Identifiable, Sendable {
        let metric: CampMetric
        let food, title, words: LocalizedStringResource
        /// Where the product lies on the photo.
        let place: UnitPoint
        var id: CampMetric { metric }
    }

    static let scene: LocalizedStringResource = "Chewy greets you in the clearing by the tent"
    static let welcomeTitle: LocalizedStringResource = "Hi, I’m Chewy!"
    static let welcomeText: LocalizedStringResource =
        "Come on in! I’m just putting up my tent. Even chickpeas come in handy here."
    static let tryExample: LocalizedStringResource = "Try an example"
    static let skip: LocalizedStringResource = "Go straight to camp"

    /// Only in a build that counts anything.
    static let counts: LocalizedStringResource =
        "To get better, Nom Diaries counts visits, meals sent and purchases. Photos, foods and names aren’t part of it. To turn it off, tap the name of the place at camp, then Privacy."

    static let exampleTitle: LocalizedStringResource = "Tap the chickpeas"
    static let exampleText: LocalizedStringResource = "Pick a food and see what changes at camp."
    static let photo: LocalizedStringResource = "A plate of chickpeas, grains and roasted vegetables"
    static let mark: LocalizedStringResource = "Example"
    static let choice: LocalizedStringResource = "Pick a food in the sample photo"
    static let before: LocalizedStringResource = "Before"
    static let after: LocalizedStringResource = "After"
    static let finish: LocalizedStringResource = "Go to my camp"

    static let products = [
        Product(
            metric: .protein, food: "Chickpeas", title: "Chickpeas and the tent",
            words: "Chickpeas have protein. It helps me put up the tent.", place: UnitPoint(x: 0.66, y: 0.77)),
        Product(
            metric: .carbs, food: "Grains", title: "Grains and the campfire",
            words: "The grains kept my campfire going. See the first flames?", place: UnitPoint(x: 0.81, y: 0.30)),
        Product(
            metric: .plants, food: "Veggies", title: "Veggies and the daisies",
            words: "Fruits and veggies make the daisies at camp grow. There are buds today!",
            place: UnitPoint(x: 0.24, y: 0.43)),
    ]
}

struct StoryIntro: View {
    @Environment(CampSession.self) private var session
    @Environment(\.accessibilityReduceMotion) private var reduced
    @AccessibilityFocusState private var heading: Bool
    /// The piece has taken the step the chosen product gives it.
    @State private var landed = true

    var body: some View {
        let intro = session.save.introduction ?? Introduction()
        Group {
            if intro.step == .example {
                example(IntroText.products.first { $0.metric.direction == intro.product })
            } else {
                welcome
            }
        }
        .foregroundStyle(Color.campInk).buttonStyle(.plain)
        // A new screen starts with its heading for a screen reader too.
        .onChange(of: intro.step, initial: true) { heading = true }
    }

    /// Chewy greets the person in the camp that is about to be theirs. The words are his, so they hang
    /// over his head, and the actions stand where the camp keeps its menu.
    private var welcome: some View {
        ZStack {
            CampLandscape().ignoresSafeArea()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(IntroText.scene).accessibilityAddTraits(.isImage)
            VStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(IntroText.welcomeTitle).campHeading(27)
                        .accessibilityAddTraits(.isHeader).accessibilityFocused($heading)
                    Text(IntroText.welcomeText).font(.callout).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 16 + SpeechBubble.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    SpeechBubble().fill(Color.campRim).offset(y: 3)
                    SpeechBubble().fill(Color.campPaper)
                    SpeechBubble().stroke(Color.campRim, lineWidth: 1.5)
                }
                Spacer(minLength: 0)
                CampButton(title: IntroText.tryExample, primary: true, action: session.showExample)
                CampButton(title: IntroText.skip, action: session.finishIntroduction)
                if session.canCount {
                    Text(IntroText.counts).font(.caption).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Color.campPaper.opacity(0.92), in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(.horizontal, 14).padding(.top, 8).padding(.bottom, 8)
        }
    }

    /// The example is a page of the journal, as the pages of the person's own meals will be.
    private func example(_ chosen: IntroText.Product?) -> some View {
        JournalPage {
            BackChip(action: session.showWelcome)
            Spacer()
        } sheet: {
            VStack(alignment: .leading, spacing: 14) {
                photo(chosen)
                Text(chosen?.title ?? IntroText.exampleTitle).campHeading(24)
                    .accessibilityAddTraits(.isHeader).accessibilityFocused($heading)
                if let chosen { comparison(chosen) }
                Text(chosen?.words ?? IntroText.exampleText).font(.subheadline).lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } actions: {
            // Until a product is chosen, the photo is what to touch.
            CampButton(title: IntroText.finish, primary: chosen != nil, action: session.finishIntroduction)
        }
        .task(id: chosen?.id) {
            guard chosen != nil, !reduced else { return landed = true }
            landed = false
            try? await Task.sleep(for: .milliseconds(500))
            landed = true
        }
    }

    /// The plate as a print held by a strip of tape, its products named on paper tags.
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
            .overlay {
                GeometryReader { box in
                    ForEach(IntroText.products) { product in
                        tag(product, on: product.metric == chosen?.metric)
                            .position(x: box.size.width * product.place.x, y: box.size.height * product.place.y)
                    }
                }
            }
            .padding(6).background(Color.campCard)
            .overlay { Rectangle().strokeBorder(Color.campRim.opacity(0.4)) }
            .overlay(alignment: .topLeading) {
                Text(IntroText.mark).font(.caption.bold()).padding(.horizontal, 14).padding(.vertical, 4)
                    .foregroundStyle(Color.campDockInk).background(Color.campAmber.opacity(0.92))
                    .rotationEffect(.degrees(-5)).offset(x: -5, y: -4)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(IntroText.choice)
    }

    private func tag(_ product: IntroText.Product, on: Bool) -> some View {
        Button {
            session.chooseExample(product.metric.direction)
        } label: {
            Text(product.food).font(.subheadline.bold()).padding(.horizontal, 12).frame(minHeight: 32)
                .foregroundStyle(Color.campDockInk)
                .background {
                    Capsule().fill(Color.campRim).offset(y: 2)
                    Capsule().fill(on ? Color.campAmber : Color.campDock)
                }
                .overlay { Capsule().strokeBorder(Color.campRim, lineWidth: 1.5) }
                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(CampPress()).accessibilityAddTraits(on ? .isSelected : [])
    }

    /// The piece the product helps, as it was and as it became: the same row as on the page of a meal.
    @ViewBuilder private func comparison(_ chosen: IntroText.Product) -> some View {
        if let object = StoryDesign.current.components.first(where: { $0.metric == chosen.metric }) {
            HStack(alignment: .center, spacing: 6) {
                stage(object, 0, IntroText.before) {
                    Art(object.drawing(0)).saturation(0.7).opacity(0.75)
                }
                CampIcon("arrow").frame(width: 24, height: 24)
                stage(object, 1, IntroText.after) {
                    StylePiece(asset: object.asset, stage: landed ? 1 : 0, moving: !reduced).id(object.id)
                }
            }
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText)
            .accessibilityLabel("\(object.name). Before: \(object.states[0]). After: \(object.states[1]).")
        }
    }

    private func stage(
        _ object: StoryDesign.Component, _ index: Int, _ caption: LocalizedStringResource,
        @ViewBuilder drawing: () -> some View
    ) -> some View {
        VStack(spacing: 6) {
            drawing().frame(height: index == 0 ? 62 : 82, alignment: .bottom).frame(height: 82, alignment: .bottom)
            VStack(spacing: 1) {
                Text(caption).font(.caption2.weight(.semibold)).opacity(0.7)
                Text(object.states[index]).font(.caption.bold())
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// What Chewy says: a paper cloud whose tail points down at him, where the camp stands him.
private struct SpeechBubble: Shape {
    static let tail: CGFloat = 20
    func path(in rect: CGRect) -> Path {
        let cloud = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height - Self.tail)
        let x = rect.minX + rect.width * 0.3
        var tail = Path()
        tail.move(to: CGPoint(x: x - 15, y: cloud.maxY - 3))
        tail.addQuadCurve(to: CGPoint(x: x - 3, y: rect.maxY), control: CGPoint(x: x - 3, y: cloud.maxY + 6))
        tail.addQuadCurve(to: CGPoint(x: x + 17, y: cloud.maxY - 3), control: CGPoint(x: x + 13, y: cloud.maxY + 8))
        tail.closeSubpath()
        return Path(roundedRect: cloud, cornerRadius: 24).union(tail)
    }
}
