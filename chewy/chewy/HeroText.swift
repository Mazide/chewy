import SwiftUI

// Words of the hero's mood. Storybook has the Russian ones in `prototype/src/core/hero-words.js`;
// `chewyTests/HeroCases.json` checks both. A picture of the moods does not exist yet.

extension HeroState {
    /// What a screen reader says in place of the picture.
    var label: String {
        switch self {
        case .idle: .localized("Chewy is resting")
        case .happy: .localized("Chewy is happy")
        case .sleeping: .localized("Chewy is asleep")
        case .returning: .localized("Chewy says hi")
        }
    }
    var text: String {
        switch self {
        case .idle: .localized("Cozy by the fire.")
        case .happy: .localized("Yay, you’re here!")
        case .sleeping: .localized("Till morning…")
        case .returning: .localized("Hi! Good to see you.")
        }
    }
    fileprivate var symbol: String {
        switch self {
        case .idle: "music.note"
        case .happy: "heart.fill"
        case .sleeping: "moon"
        case .returning: "sparkle"
        }
    }
    fileprivate var ink: Color {
        switch self {
        case .idle: Color(red: 0.333, green: 0.294, blue: 0.231)
        case .happy: Color(red: 0.6, green: 0.294, blue: 0.263)
        case .sleeping: Color(red: 0.337, green: 0.341, blue: 0.475)
        case .returning: Color(red: 0.294, green: 0.42, blue: 0.31)
        }
    }
    fileprivate var paper: Color {
        switch self {
        case .idle: Color(red: 1, green: 0.973, blue: 0.91)
        case .happy: Color(red: 1, green: 0.949, blue: 0.914)
        case .sleeping: Color(red: 0.933, green: 0.929, blue: 0.976)
        case .returning: Color(red: 0.945, green: 0.965, blue: 0.91)
        }
    }
}

/// The hero's mood in a few words, next to what the person has just done.
struct HeroMood: View {
    let state: HeroState
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: state.symbol).font(.footnote.weight(.semibold))
            Text(state.text).font(.caption2.weight(.semibold)).lineLimit(1)
        }
        .foregroundStyle(state.ink).padding(.horizontal, 9).padding(.vertical, 6)
        .background(state.paper.opacity(0.95), in: Capsule())
        .overlay { Capsule().strokeBorder(Color(red: 0.757, green: 0.682, blue: 0.545).opacity(0.5)) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.label + ". " + state.text)
        .accessibilityAddTraits(.isStaticText)
    }
}
