import SwiftUI

struct StoryPath: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    @State private var selection: Int?
    @State private var selectedDay: String?
    @State private var scroll = ScrollPosition()
    private let stops = StoryDesign.current.stops
    /// The green of the map, for what fades into it.
    private static let meadow = Color(red: 0.59, green: 0.69, blue: 0.32)
    var body: some View {
        GeometryReader { g in
            let w = g.size.width * 1.6
            let h = w * 9
            let chosen = selection ?? session.progress
            let days = Set(session.save.days + session.save.meals.map(\.day)).filter { day in
                min(stops.count - 1, session.save.days.filter { $0 <= day }.count) == chosen
            }.sorted(by: >)
            ZStack {
                ScrollView {
                    ZStack(alignment: .topLeading) {
                        VStack(spacing: 0) {
                            ForEach(["journey-highlands-v1", "journey-lowlands-v1", "journey-atlas-v1"], id: \.self) {
                                image in
                                Image(decorative: image).resizable().frame(width: w, height: h / 3)
                            }
                        }
                        Canvas { context, size in
                            let points =
                                [CGPoint(x: w * 0.5, y: h)]
                                + stops.map { CGPoint(x: w * $0.x / 100, y: h * $0.y / 100) } + [
                                    CGPoint(x: w * 0.5, y: 0)
                                ]
                            var road = Path()
                            road.move(to: points[0])
                            for i in 1..<points.count {
                                let a = points[i - 1]
                                let b = points[i]
                                let mid = (a.y + b.y) / 2
                                road.addCurve(
                                    to: b, control1: CGPoint(x: a.x, y: mid), control2: CGPoint(x: b.x, y: mid))
                            }
                            context.stroke(road, with: .color(.brown.opacity(0.75)), lineWidth: w * 0.059)
                            context.stroke(
                                road, with: .color(Color(red: 0.86, green: 0.76, blue: 0.55)), lineWidth: w * 0.054)
                            context.stroke(
                                road, with: .color(.brown.opacity(0.3)),
                                style: StrokeStyle(lineWidth: w * 0.004, dash: [1, 15]))
                        }
                        ForEach(stops.indices, id: \.self) { i in
                            let stop = stops[i]
                            let current = i == session.progress
                            Button {
                                selection = i
                                selectedDay = nil
                            } label: {
                                VStack(spacing: 1) {
                                    if current {
                                        HStack(alignment: .bottom, spacing: -5) {
                                            Art(StyleV1.piece("tent", 2)).frame(width: 68)
                                            StoryHero(session.save).frame(height: 72)
                                        }
                                    } else {
                                        // A camp they left behind, or a place nobody has been to.
                                        CampIcon(i < session.progress ? "campfire-out" : "signpost")
                                            .frame(width: 38, height: 38)
                                    }
                                    VStack(spacing: 0) {
                                        Text(current ? .localized("Your camp") : stop.name).font(.caption.bold())
                                        if current { Text(stop.name).font(.caption2) }
                                    }.padding(4).foregroundStyle(current ? Color.campPaper : Color.campInk).campPanel(
                                        current ? Color.campPine : Color.campCard, radius: CampRadius.small)
                                }.frame(minHeight: 44)
                            }.accessibilityLabel(current ? .localized("\(stop.name) · your camp") : stop.name)
                                .position(x: w * stop.x / 100, y: h * stop.y / 100)
                        }
                    }.frame(width: w, height: h).frame(width: g.size.width).clipped()
                }.scrollPosition($scroll).scrollIndicators(.hidden)
                // The names of the stops pass under the clock: the map fades there.
                LinearGradient(
                    stops: [
                        .init(color: Self.meadow, location: 0), .init(color: Self.meadow.opacity(0.9), location: 0.55),
                        .init(color: Self.meadow.opacity(0), location: 1),
                    ], startPoint: .top, endPoint: .bottom
                )
                .frame(height: g.safeAreaInsets.top + 14).frame(maxHeight: .infinity, alignment: .top)
                .ignoresSafeArea().allowsHitTesting(false)
                VStack {
                    HStack(alignment: .top) {
                        BackChip(label: "Back to camp", action: nav.back)
                        Text("Your journey").campHeading(18).padding(.horizontal, 12).frame(minHeight: 44)
                            .foregroundStyle(Color.campDockInk).campSticker(.campDock, radius: 14, edge: 2)
                        Spacer()
                        CampChip(icon: "compass", label: "Show my camp") {
                            selection = session.progress
                            selectedDay = nil
                            center(session.progress, w, g.size.height)
                        }
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: 7) {
                        Text(chosen == session.progress ? .localized("You are here") : stops[chosen].name).campHeading(
                            18)
                        Text(
                            chosen > session.progress
                                ? "Farther down the road. Your camp is still at the current stop."
                                : chosen < session.progress
                                    ? "You two have already been here."
                                    : session.save.days.isEmpty
                                        ? "Your first photo starts the story." : "\(session.stop.place) · Your camp"
                        ).font(.footnote)
                        if let day = selectedDay ?? days.first {
                            dayTag(day, of: days)
                            CampButton(title: "Open the day", primary: true) { nav.open(.journal(day)) }
                        } else {
                            let first = chosen == session.progress && session.save.days.isEmpty
                            CampButton(title: first ? "Add a meal" : "Back to my camp", primary: true) {
                                if first { nav.open(.capture) } else { nav.camp() }
                            }
                        }
                        if chosen == session.progress, session.followsActivity {
                            CampButton(title: "Explore nearby", icon: StyleV1.icon("map")) { nav.open(.vicinity) }
                        }
                    }.padding(14).campSticker(.campPaper, radius: 22, edge: 4)
                }.padding(.horizontal, 14).padding(.vertical, 7)
            }.onAppear { center(chosen, w, g.size.height) }
        }.buttonStyle(.plain).background(Color.campPaper.ignoresSafeArea())
    }
    /// The day whose page opens, as a leaf of the journal; a stop with several days lets one choose.
    @ViewBuilder private func dayTag(_ day: String, of days: [String]) -> some View {
        let leaf = HStack(spacing: 8) {
            CampIcon("notes").frame(width: 24, height: 24)
            Text(CampCalendar.label(day)).font(.subheadline.bold())
            if days.count > 1 {
                Image(systemName: "chevron.up.chevron.down").font(.caption.bold()).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 12).frame(minHeight: 44).foregroundStyle(Color.campDockInk)
        .background(Color.campCard, in: RoundedRectangle(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.campRim.opacity(0.35), lineWidth: 1.2) }
        if days.count > 1 {
            Menu {
                Picker("A day at camp", selection: Binding(get: { day }, set: { selectedDay = $0 })) {
                    ForEach(days, id: \.self) { Text(CampCalendar.label($0)).tag($0) }
                }
            } label: {
                leaf
            }
            .accessibilityLabel("A day at camp").accessibilityValue(CampCalendar.label(day))
        } else {
            leaf.accessibilityElement(children: .combine)
        }
    }

    private func center(_ i: Int, _ width: CGFloat, _ height: CGFloat) {
        scroll.scrollTo(y: max(0, width * 9 * stops[i].y / 100 - height * 0.46))
    }
}

/// The two walks around the stop, as a page of the journal. The map tells how far the chosen walk is:
/// Chewy stands on its path, nearer to its end with every day of activity.
struct StoryVicinity: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    @State private var about = false
    /// Where the drawing of the map has its fork and the ends of its two paths, in parts of its size.
    private static let fork = UnitPoint(x: 0.5, y: 0.8)
    private static let ends = [UnitPoint(x: 0.27, y: 0.47), UnitPoint(x: 0.77, y: 0.49)]

    var body: some View {
        let e = session.exploration
        let route = session.save.route ?? ""
        let found = e.found.contains(route)
        let progress = e.progress[route] ?? 0
        let headline: LocalizedStringResource =
            found
            ? "Look what turned up!"
            : route.isEmpty
                ? "Let’s pick a place to explore"
                : progress >= 1000
                    ? "It’s just around the bend"
                    : progress > 0 ? "The trail is getting familiar" : "The start of a little adventure"
        JournalPage {
            BackChip(label: "Back to the map", action: nav.back)
            Spacer()
            CampChip(icon: "info", label: "How exploring works") { about = true }
            CampChip(icon: "star", label: "My finds") { nav.open(.findings) }
        } sheet: {
            VStack(alignment: .leading, spacing: 12) {
                map(route: route, progress: progress, found: e.found)
                HStack(spacing: 8) {
                    ForEach(CampExploration.routes, id: \.self) { walk in
                        signpost(walk, chosen: route == walk, found: e.found.contains(walk))
                    }
                }
                Text(headline).campHeading(20)
                if found {
                    Text("\(CampExploration.item(route).name). It’s in the backpack already — try it on.").font(
                        .subheadline)
                }
            }
        } actions: {
            if found {
                CampButton(title: "Take a closer look", primary: true, icon: StyleV1.icon("star")) {
                    nav.open(.findings)
                }
            }
        }
        .clearing(false)
        .foregroundStyle(Color.campInk).buttonStyle(.plain)
        .alert("Nearby", isPresented: $about) {
            Button("Got it") {}
        } message: {
            Text(
                [
                    .localized("Walks, bike rides, swims and other activities help Chewy explore the area."),
                    e.origins[route].flatMap { $0 == session.progress ? nil : $0 }.map {
                        .localized("It all started at “\(StoryDesign.current.stops[$0].name)”.")
                    },
                    session.save.route != nil && !found
                        ? .localized("There’s no rush. We’ll go on whenever you feel like it.") : nil,
                ].compactMap { $0 as String? }.joined(separator: " "))
        }
    }

    private func map(route: String, progress: Int, found: [String]) -> some View {
        let index = CampExploration.routes.firstIndex(of: route)
        // On a path he has chosen, Chewy is as far along it as the walk is.
        let part = min(1, Double(progress) / Double(GameConfig.discoveryProgress))
        let at = index.map { i -> UnitPoint in
            let end = Self.ends[i]
            // He stops a few steps before what he finds: the star is not on his face.
            let way = 0.58 * (found.contains(route) ? 1 : part)
            return UnitPoint(
                x: Self.fork.x + (end.x - Self.fork.x) * way, y: Self.fork.y + (end.y - Self.fork.y) * way)
        } ?? Self.fork
        // Further along the path is further away.
        let size = 62 * (1 - 0.3 * (Self.fork.y - at.y) / (Self.fork.y - Self.ends[0].y))
        return Art(StyleV1.map("vicinity")).aspectRatio(340 / 240, contentMode: .fit)
            .overlay {
                GeometryReader { g in
                    ForEach(CampExploration.routes.indices, id: \.self) { i in
                        // What a walk brought waits at the end of its path.
                        if found.contains(CampExploration.routes[i]) {
                            CampIcon("star").frame(width: 30, height: 30)
                                .position(x: g.size.width * Self.ends[i].x, y: g.size.height * Self.ends[i].y - 4)
                        }
                    }
                    StoryHero(session.save).frame(height: size)
                        .position(x: g.size.width * at.x, y: g.size.height * at.y - size * 0.42)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.campRim.opacity(0.4), lineWidth: 1.2) }
            .accessibilityHidden(true)
    }

    /// A walk by its name. A signpost stands where nobody has been, footprints where they are going,
    /// and what was found takes their place.
    private func signpost(_ route: String, chosen: Bool, found: Bool) -> some View {
        let name = CampExploration.name(of: route)
        return Button {
            session.chooseRoute(route)
        } label: {
            HStack(spacing: 6) {
                Group {
                    if found {
                        Art("hat-" + CampExploration.item(route).asset)
                    } else {
                        CampIcon(chosen ? "footprints" : "signpost")
                    }
                }.frame(width: 26, height: 26)
                Text(name).campHeading(15).lineLimit(2).minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 52)
            .background(chosen ? Color.campGold : Color.campCard, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.campRim.opacity(chosen ? 0.7 : 0.3), lineWidth: chosen ? 1.5 : 1)
            }
        }
        .accessibilityLabel(name)
        .accessibilityValue(found ? "Explored" : chosen ? "Heading here" : "Not explored yet")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
