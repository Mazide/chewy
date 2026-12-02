import SwiftUI

struct StoryPath: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    @State private var selection: Int?
    @State private var selectedDay: String?
    @State private var scroll = ScrollPosition()
    private let stops = StoryDesign.current.stops
    var body: some View {
        GeometryReader { g in
            let w = g.size.width * 1.6
            let h = w * 9
            let chosen = selection ?? session.progress
            let days = Set(session.save.days + session.save.records.map(\.day)).filter { day in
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
                                            Art("tent-2").frame(width: 68)
                                            StoryHero(session.save).frame(height: 72)
                                        }
                                    } else {
                                        Image(systemName: i < session.progress ? "flame.fill" : "mountain.2.fill")
                                            .foregroundStyle(.brown.opacity(0.63)).font(.title2)
                                    }
                                    VStack(spacing: 0) {
                                        Text(current ? "Твой лагерь" : stop.name).font(.caption.bold())
                                        if current { Text(stop.name).font(.caption2) }
                                    }.padding(4).foregroundStyle(current ? Color.campPaper : Color.campInk).campPanel(
                                        current ? Color.campPine : Color.campCard, radius: 5)
                                }.frame(minHeight: 44)
                            }.accessibilityLabel(stop.name + (current ? " · твой лагерь" : ""))
                                .position(x: w * stop.x / 100, y: h * stop.y / 100)
                        }
                    }.frame(width: w, height: h).frame(width: g.size.width).clipped()
                }.scrollPosition($scroll).scrollIndicators(.hidden)
                VStack {
                    HStack(alignment: .top) {
                        BackChip(label: "В лагерь", action: nav.back)
                        VStack(alignment: .leading) {
                            Text("Твой путь").font(.title3.bold())
                            Text("Листай дорогу вверх и вниз").font(.caption2)
                        }
                        .padding(8).campPanel(radius: 8)
                        Spacer()
                        Button {
                            selection = session.progress
                            selectedDay = nil
                            center(session.progress, w, g.size.height)
                        } label: {
                            Image(systemName: "scope").frame(width: 44, height: 44).background(
                                Color.campCard, in: Circle())
                        }.accessibilityLabel("Показать мою стоянку")
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: 7) {
                        Text(chosen == session.progress ? "Ты здесь" : stops[chosen].name).campHeading(18)
                        Text(
                            chosen > session.progress
                                ? "Дальше по дороге. Твой лагерь пока на текущей стоянке."
                                : chosen < session.progress
                                    ? "Здесь вы уже были вместе."
                                    : session.save.days.isEmpty
                                        ? "Первый снимок начнёт вашу историю." : session.stop.place + " · Твой лагерь"
                        ).font(.footnote)
                        if let day = selectedDay ?? days.first {
                            Picker("День на стоянке", selection: Binding(get: { day }, set: { selectedDay = $0 })) {
                                ForEach(days, id: \.self) { Text(CampCalendar.label($0)).tag($0) }
                            }
                            CampButton(title: "Открыть день", primary: true) { nav.open(.journal(day)) }
                        } else {
                            let first = chosen == session.progress && session.save.days.isEmpty
                            CampButton(title: first ? "Добавить еду" : "К моему лагерю", primary: true) {
                                if first { nav.open(.capture) } else { nav.camp() }
                            }
                        }
                        if chosen == session.progress { CampButton(title: "Исследовать рядом") { nav.open(.vicinity) } }
                    }.padding(10).campPanel(Color.campPaper, radius: 9)
                }.padding(.horizontal, 14).padding(.vertical, 7)
            }.onAppear { center(chosen, w, g.size.height) }
        }.buttonStyle(.plain).background(Color.campPaper.ignoresSafeArea())
    }
    private func center(_ i: Int, _ width: CGFloat, _ height: CGFloat) {
        scroll.scrollTo(y: max(0, width * 9 * stops[i].y / 100 - height * 0.46))
    }
}

struct StoryVicinity: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    var body: some View {
        VStack {
            PageHeader(title: "Окрестности", backLabel: "К карте", action: nav.back)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ZStack {
                        Art("vicinity").background(Color(red: 0.84, green: 0.88, blue: 0.72))
                        StoryHero(session.save).frame(height: 62).offset(y: 62)
                        HStack {
                            Text("Тихий берег")
                            Spacer()
                            Text("Сосновая тропа")
                        }.font(.caption.bold()).padding(.horizontal, 24)
                    }.clipShape(RoundedRectangle(cornerRadius: 14))
                    HStack {
                        ForEach(CampExploration.routes, id: \.self) { name in
                            Button {
                                session.chooseRoute(name)
                            } label: {
                                VStack {
                                    Text(name).campHeading(15)
                                    Text(
                                        session.exploration.found.contains(name)
                                            ? "Исследовано"
                                            : session.save.route == name ? "Идём сюда" : "Пока незнакомое место"
                                    ).font(.caption2)
                                }
                                .padding(8).frame(maxWidth: .infinity, minHeight: 58).campPanel(
                                    session.save.route == name ? Color.campGold : Color.campCard)
                            }
                        }
                    }
                    let route = session.save.route ?? ""
                    let found = session.exploration.found.contains(route)
                    let progress = session.exploration.progress[route] ?? 0
                    Text(
                        found
                            ? "Смотри, что нашлось!"
                            : route.isEmpty
                                ? "Выберем, куда заглянуть"
                                : progress >= 1000
                                    ? "Уже виднеется за поворотом"
                                    : progress > 0 ? "Тропинка становится знакомой" : "Начало маленького приключения"
                    ).campHeading()
                    Text(
                        found
                            ? CampExploration.item(route).name + ". Она уже в рюкзаке — можно примерить."
                            : "Прогулки, велосипед, плавание и другие занятия помогают Чуви исследовать окрестности."
                    ).font(.subheadline)
                    if let origin = session.exploration.origins[route], origin != session.progress {
                        Text("Начали у стоянки «" + StoryDesign.current.stops[origin].name + "».").font(.footnote)
                    }
                    if session.save.route != nil && !found {
                        Text("Спешить некуда. Продолжим, когда захочется.").font(.footnote)
                    }
                }.padding()
            }
            if session.exploration.found.contains(session.save.route ?? "") {
                CampButton(title: "Рассмотреть находку", primary: true) { nav.open(.findings) }
            } else {
                CampButton(title: "Вернуться к карте", primary: true, action: nav.back)
            }
            CampButton(title: "Мои находки") { nav.open(.findings) }
        }.padding(.horizontal, 12).padding(.bottom, 5).background(Color.campPaper.ignoresSafeArea()).buttonStyle(.plain)
    }
}
