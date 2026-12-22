import SwiftUI

/// Chewy inside his tent or hammock, as `journey-inside` shows him in the story «Путешествие · Живой
/// лагерь»: a window of the shelter, turned with it; he peeks out and ducks, or dozes.
struct ShelterInside: View {
    let save: CampSave
    let action: String
    /// The shelter's room: the window is in its parts.
    let room: CGSize
    let moving: Bool
    @State private var since = Date()

    var body: some View {
        let inside = StoryDesign.current.hero.actions.inside
        let window = inside.window(of: action, in: CGRect(origin: .zero, size: room)) ?? .zero
        let width = window.width
        let height = window.height
        // He fills the window's width and hangs from its top.
        let tall = width / StoryHero.aspect
        let hero = StoryHero(save, animated: moving, living: true, action: action).frame(width: width, height: tall)
        let loop = action == "peek" ? inside.peek : inside.doze
        // He shows up and looks out quickly; dozing, he hardly moves.
        let frames = CampFrames(paused: !moving) { [since, emerge = inside.emerge.seconds, peeks = action == "peek"] date in
            let time = date.timeIntervalSince(since)
            return time < emerge || peeks && HeroLoop.moves(loop, at: time) ? .quick : .calm
        }
        TimelineView(frames) { timeline in
            let time = moving ? timeline.date.timeIntervalSince(since) : 0
            let shift = moving ? HeroLoop.value(of: loop, at: time).first ?? 0 : 0
            let shown = moving ? CSSCurve.easeOut(time / inside.emerge.seconds) : 1
            hero
                .offset(y: shift * tall)
                .frame(width: width, height: height, alignment: .top)
                .clipped()
                .clipShape(InsideWindow(clip: inside.clip))
                .rotationEffect(.degrees(inside.turn(of: action)))
                .opacity(shown)
                .offset(y: inside.emerge.rise * (1 - shown))
                .position(x: window.midX, y: window.midY)
        }
        .frame(width: room.width, height: room.height)
        .allowsHitTesting(false)
    }
}

/// `ellipse(50% 65% at 50% 60%)`: radii and centre in parts of the window.
private struct InsideWindow: Shape {
    let clip: [Double]
    func path(in rect: CGRect) -> Path {
        let radii = CGSize(width: rect.width * clip[0], height: rect.height * clip[1])
        let centre = CGPoint(x: rect.minX + rect.width * clip[2], y: rect.minY + rect.height * clip[3])
        return Path(
            ellipseIn: CGRect(
                x: centre.x - radii.width, y: centre.y - radii.height, width: radii.width * 2, height: radii.height * 2))
    }
}

/// Chewy on his way between two places, or hidden in the shelter.
struct CampWalk: ViewModifier {
    let travel: CampTravel?
    let hidden: Bool

    func body(content: Content) -> some View {
        if let travel {
            TimelineView(.animation(minimumInterval: 1.0 / 60)) { timeline in
                let look = travel.look(at: timeline.date)
                content.scaleEffect(look.scale).offset(look.offset).opacity(look.opacity)
            }
        } else {
            content.opacity(hidden ? 0 : 1)
        }
    }
}

/// What the camp's day at a stop turns on.
struct CampPlacement: Equatable {
    var target: String
    var stop: Int?
}
struct CampRoutineTick: Equatable {
    var autonomous: Bool
    var clock: CampRoutine.Clock
    var key: String
}
struct CampGladTick: Equatable {
    var glad: Bool
    var shown: Bool
}
