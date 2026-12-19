import SwiftUI

struct StoryFindings: View {
    @Environment(CampNavigation.self) private var nav
    @Environment(CampSession.self) private var session
    @State private var selection: String?
    @State private var preview = false
    var body: some View {
        let e = session.exploration
        let route = selection ?? e.found.last
        VStack(spacing: 12) {
            PageHeader(title: preview ? "Примерка" : "Находки", backLabel: "Назад") {
                if preview { preview = false } else { nav.back() }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let route {
                        let item = CampExploration.item(route)
                        Group {
                            if preview { StoryHero(session.save, tryingHat: route) }
                            else { Art("hat-" + item.asset) }
                        }
                            .frame(maxWidth: .infinity).frame(height: 200).padding().campPanel()
                        Text(item.name).campHeading()
                        Text(
                            preview
                                ? "Как тебе? Можно оставить этот образ или вернуться к прежнему."
                                : route == CampExploration.routes[0]
                                    ? "Панама с тихого берега. Маленькое напоминание о воде и приключении."
                                    : "Шляпа с тропы среди сосен. В ней можно отправляться к новым местам."
                        ).font(.subheadline)
                        if !preview {
                            HStack {
                                ForEach(e.found, id: \.self) { found in
                                    let hat = CampExploration.item(found)
                                    Button {
                                        selection = found
                                    } label: {
                                        VStack {
                                            Art("hat-" + hat.asset).frame(height: 45)
                                            Text(hat.name).font(.caption.bold())
                                            Text(e.equipped == found ? "На Чуви" : found).font(.caption2)
                                        }.padding(8).campPanel(found == route ? Color.campGold : Color.campCard)
                                    }
                                }
                            }
                        }
                    } else {
                        Art(StyleV1.icon("backpack")).frame(height: 105).frame(maxWidth: .infinity).padding(.vertical, 35)
                        Text("Здесь будут находки").campHeading()
                        Text("В окрестностях встречаются вещи, которые можно взять с собой. Посмотрим, что найдётся?")
                            .font(.subheadline)
                    }
                }.padding(2)
            }
            if let route {
                if preview {
                    CampButton(title: "Надеть", primary: true) { if session.equip(route) { preview = false } }
                    CampButton(title: "Отменить примерку") { preview = false }
                } else if e.equipped == route {
                    CampButton(title: "Снять головной убор", primary: true) { _ = session.equip(nil) }
                } else {
                    CampButton(title: "Примерить", primary: true) { preview = true }
                }
            }
            if !preview {
                CampButton(title: route == nil ? "Исследовать окрестности" : "К окрестностям", primary: route == nil) {
                    if nav.path.dropLast().last == .vicinity { nav.back() } else { nav.open(.vicinity) }
                }
            }
        }.padding(.horizontal, 14).padding(.bottom, 5).background(Color.campPaper.ignoresSafeArea())
            .buttonStyle(.plain).onAppear { session.markFindingsSeen() }
    }
}
