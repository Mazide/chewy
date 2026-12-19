import SwiftUI

struct CampJournal: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    let archivedDay: String?
    private var day: String { archivedDay ?? session.today }
    @State private var expanded: Direction?
    private var history: Bool { archivedDay != nil }
    var body: some View {
        let entries = session.save.meals(on: day)
        let past = Set(session.save.days + session.save.meals.map(\.day)).filter { $0 < day }.sorted(by: >)
        ZStack {
            CampLandscape().ignoresSafeArea()
            Color.black.opacity(0.34).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(history ? "День на стоянке" : "Сегодня").campHeading(29)
                        Text(CampCalendar.label(day)).font(.footnote)
                    }
                    Spacer()
                    BackChip(label: "Свернуть дневник", close: true, action: nav.back)
                }
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        if entries.isEmpty {
                            VStack(spacing: 9) {
                                Art(StyleV1.icon("camera")).padding(12).frame(width: 75, height: 72).campPanel().rotationEffect(
                                    .degrees(-4))
                                Text(past.isEmpty ? "Пока нет записей" : "Сегодня пока без записей").campHeading(22)
                                if past.isEmpty {
                                    Text("Здесь появятся фото и разбор твоего первого блюда.").font(.subheadline)
                                        .multilineTextAlignment(.center)
                                }
                                if past.isEmpty && !history { addButton.frame(maxWidth: 208) }
                            }.padding(18).frame(maxWidth: .infinity)
                                .containerRelativeFrame(.vertical) { length, _ in
                                    past.isEmpty && !history ? max(230, length - 20) : 220
                                }
                        }
                        recordRows(entries)
                        if entries.contains(where: { $0.accepted != nil }) { supplies(entries) }
                        if !history && !past.isEmpty {
                            let earlier = session.save.meals.reversed().filter {
                                $0.day < day && (!$0.isReady || $0.isNew)
                            }
                            if !earlier.isEmpty {
                                Text("За прошлые дни").campHeading(17)
                                recordRows(earlier)
                            }
                            Text("История еды").campHeading(17)
                            ForEach(past, id: \.self) { key in
                                CampButton(title: CampCalendar.label(key) + "  ›") { nav.open(.journal(key)) }
                            }
                        }
                    }.padding(.vertical, 6)
                }
                if !(entries.isEmpty && past.isEmpty) && !history {
                    Divider()
                    addButton
                }
            }.padding(15).frame(maxWidth: .infinity, maxHeight: .infinity).campPanel(Color.campPaper, radius: CampRadius.large)
                .padding(10)
        }.buttonStyle(.plain)
    }
    private func recordRows(_ meals: [Meal]) -> some View {
        ForEach(meals) { meal in
            Button {
                nav.open(.record(meal.id))
            } label: {
                HStack(spacing: 11) {
                    PhotoStack(photos: meal.input.photos, size: 45)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(meal.meta).font(.caption)
                        Text(meal.title).campHeading(16)
                        RecordStatus(meal: meal).foregroundStyle(Color.campPine)
                        if meal.isReady, let result = meal.accepted,
                            let c = session.campComponents.first(where: {
                                result.before[$0.direction] != result.after[$0.direction]
                            })
                        {
                            Text(c.name + " → " + c.states[result.after[c.direction] ?? 0].lowercased())
                                .font(.caption2).foregroundStyle(Color.campPine)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.bold())
                }.padding(10).campPanel()
            }
            if meal.canRetry {
                CampButton(title: meal.accepted == nil ? "Повторить разбор" : "Повторить уточнение") {
                    session.retry(meal.id)
                }
            }
        }
    }
    private var addButton: some View {
        CampButton(title: "Добавить еду", primary: true, icon: StyleV1.icon("camera")) { nav.open(.capture) }
    }
    private func supplies(_ entries: [Meal]) -> some View {
        let design = StoryDesign.current
        let stages = session.save.stages(on: day)
        let sequence = Direction.allCases.compactMap { direction in
            design.components.first { $0.direction == direction }
        }
        return VStack(alignment: .leading, spacing: 11) {
            Divider()
            Text(history ? "Запасы за этот день" : "Запасы за сегодня").campHeading(18)
            LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 7) {
                ForEach(sequence) { c in
                    let sources = entries.flatMap { $0.accepted?.contribution.shares[c.direction]?.sources ?? [] }
                    Button {
                        expanded = expanded == c.direction ? nil : c.direction
                    } label: {
                        HStack(spacing: 6) {
                            Art(c.drawing(stages[c.direction] ?? 0)).frame(width: 44, height: 44).saturation(
                                sources.isEmpty ? 0.2 : 1)
                            VStack(alignment: .leading) {
                                Text(c.mapping).font(.caption.bold())
                                Text(sources.isEmpty ? "Пока без вклада" : Set(sources).sorted().shortList)
                                    .font(.caption2).multilineTextAlignment(.leading)
                            }
                            Spacer(minLength: 0)
                        }.padding(8).frame(maxWidth: .infinity, minHeight: 60, maxHeight: .infinity).campPanel(
                            expanded == c.direction ? Color.campSage : Color.campCard)
                    }
                }
            }
            if let c = sequence.first(where: { $0.direction == expanded }) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("\(c.name) · \(c.states[stages[c.direction] ?? 0])").bold()
                    let meals = entries.filter { $0.accepted?.contribution.shares[c.direction] != nil }
                    if meals.isEmpty { Text("Пока без подтверждённого вклада.").font(.caption) }
                    ForEach(meals) { meal in
                        Button {
                            nav.open(.record(meal.id))
                        } label: {
                            HStack {
                                PhotoPrint(photo: (meal.accepted?.input ?? meal.input).photos.first, size: 31)
                                Text(meal.accepted?.title ?? meal.title)
                                Spacer()
                                Text("›")
                            }.padding(4)
                        }
                    }
                }.padding(12).campPanel()
            }
            let verdict = MealRules.verdict(of: entries.compactMap(\.accepted))
            VStack(alignment: .leading, spacing: 4) {
                Text(verdict.title).font(.subheadline.bold())
                Text(verdict.text).font(.subheadline)
            }
        }.padding(.vertical, 8)
    }
}

struct MealRecordView: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    let id: UUID
    @State private var editing = false
    @State private var album = false
    @State private var previous = false
    @State private var announceChange = false
    @State private var deleting = false
    @State private var cancelling = false
    @State private var detail = false
    @State private var about = false
    private var record: Meal? { session.save.meals.first { $0.id == id } }
    var body: some View {
        Group {
            if let r = record {
                let waiting = !r.isReady && !previous
                let meal = waiting ? r.input : r.accepted?.input ?? r.input
                let title = waiting ? r.title : r.accepted?.title ?? r.title
                VStack(spacing: 8) {
                    PageHeader(title: previous ? "Прежний разбор" : "Разбор еды", backLabel: "Назад") {
                        if previous { previous = false } else { nav.back() }
                    }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 17) {
                            HStack(spacing: 13) {
                                Button {
                                    album = true
                                } label: {
                                    PhotoPrint(photo: meal.photos.first, size: 77).padding(3)
                                }.accessibilityLabel("Открыть снимок блюда")
                                VStack(alignment: .leading, spacing: 5) {
                                    if waiting { Text(r.meta).font(.caption) }
                                    Text(title).campHeading(21)
                                    if !waiting { Text("Запись в " + r.time).font(.caption) }
                                    if meal.photos.count > 1 {
                                        Button("Снимки · \(meal.photos.count)  ›") { album = true }.font(
                                            .subheadline.bold())
                                    } else if waiting {
                                        Text("✓  Фото сохранено").font(.caption)
                                    }
                                }
                                Spacer()
                            }
                            Divider()
                            if waiting {
                                VStack(alignment: .leading, spacing: 8) {
                                    if let issue = r.issue {
                                        Text(issue.title).campHeading(20)
                                        Text(issue.message).font(.subheadline)
                                    } else {
                                        HStack {
                                            ProgressView()
                                            Text(r.status).campHeading(20)
                                        }
                                        Text("Готовый разбор появится в лагере и в дневнике «Сегодня».").font(
                                            .subheadline)
                                    }
                                }.padding(13).frame(maxWidth: .infinity, alignment: .leading).campPanel()
                                if r.accepted != nil { CampButton(title: "Открыть прежний разбор") { previous = true } }
                                DisclosureGroup("Детали записи", isExpanded: $detail) {
                                    VStack(alignment: .leading, spacing: 12) {
                                        Text("Порция · " + meal.portion.name)
                                        if !meal.notes.isEmpty { Text(meal.notes) }
                                        CampButton(title: r.accepted == nil ? "Отменить разбор" : "Отменить уточнение") {
                                            cancelling = true
                                        }
                                    }.font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.vertical, 8)
                                }
                            } else if let result = r.accepted {
                                if previous && !r.isReady {
                                    Text("Прежний разбор · готовится уточнение").font(.caption.bold())
                                }
                                MealSummaryPanel(summary: result.summary)
                                Text("Вклад этого блюда").campHeading(20)
                                VStack(spacing: 0) {
                                    let rows = session.campComponents.filter {
                                        result.contribution.shares[$0.direction] != nil
                                            || result.before[$0.direction] != result.after[$0.direction]
                                    }
                                    ForEach(rows) { c in
                                        let share = result.contribution.shares[c.direction]
                                        let before = result.before[c.direction] ?? 0
                                        let after = result.after[c.direction] ?? 0
                                        HStack(spacing: 11) {
                                            Art(c.drawing(after)).frame(width: 50, height: 50)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(c.name).campHeading(16)
                                                HStack(spacing: 5) {
                                                    if before != after {
                                                        Text(c.states[before]).foregroundStyle(Color.campInk.opacity(0.6))
                                                        Image(systemName: "arrow.right").font(.caption2)
                                                    }
                                                    Text(c.states[after]).bold()
                                                }.font(.caption)
                                                Text(
                                                    share.map { $0.sourceList + " · " + c.mapping.lowercased() }
                                                        ?? "Прежний вклад снят"
                                                ).font(.caption2).foregroundStyle(Color.campInk.opacity(0.7))
                                            }
                                            Spacer(minLength: 0)
                                            if r.day == session.today {
                                                Button {
                                                    nav.locate(c.direction)
                                                } label: {
                                                    Image(systemName: "scope").font(.body.weight(.medium))
                                                        .frame(width: 44, height: 44)
                                                }.accessibilityLabel("Показать в лагере · \(c.name)")
                                            }
                                        }.padding(.horizontal, 12).padding(.vertical, 9)
                                        if c.id != rows.last?.id { Divider().padding(.leading, 73) }
                                    }
                                    if rows.isEmpty {
                                        Text("Пока без подтверждённого вклада.").font(.subheadline).padding(12)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }.campPanel()
                                DisclosureGroup(isExpanded: $about) {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text("Порция: \(meal.portion.name.lowercased()).")
                                        if !meal.notes.isEmpty { Text("Твои детали: " + meal.notes) }
                                        Text("Количество соли и свободных сахаров по снимку не установлено.")
                                        Text("Вклад складывается из продуктов, которые удалось узнать в этом блюде.")
                                    }.font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.vertical, 8)
                                } label: {
                                    Text("Подробнее о разборе").font(.subheadline.bold())
                                        .foregroundStyle(Color.campPine).frame(minHeight: 44)
                                }.tint(Color.campPine)
                                Button("Удалить запись", role: .destructive) { deleting = true }.font(.subheadline)
                                    .foregroundStyle(Color(red: 0.62, green: 0.2, blue: 0.16))
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                        }.padding(.horizontal, 16).padding(.vertical, 8)
                    }
                    HStack {
                        if r.isReady {
                            CampButton(
                                title: r.accepted?.summary.headline.needsCorrection == true
                                    ? "Уточнить состав" : "Уточнить",
                                icon: StyleV1.icon("notes")
                            ) { editing = true }
                        }
                        if previous && !r.isReady { CampButton(title: "К уточнению") { previous = false } }
                        let fromHistory = nav.path.dropLast().contains { page in
                            if case .journal(.some) = page { return true }
                            return false
                        }
                        CampButton(title: fromHistory ? "К дню" : "В лагерь", primary: r.issue == nil) {
                            if fromHistory {
                                nav.back()
                            } else {
                                nav.camp(after: r, session: session, announce: announceChange)
                            }
                        }
                        if waiting && r.issue != nil {
                            if !r.canRetry {
                                CampButton(title: "Уточнить запись", primary: true) { editing = true }
                            } else {
                                CampButton(
                                    title: r.accepted == nil ? "Повторить разбор" : "Повторить уточнение", primary: true
                                ) { session.retry(id) }
                            }
                        }
                    }.padding(.horizontal, 14).padding(.bottom, 5)
                }
                .sheet(isPresented: $album) {
                    MealAlbum(title: title, photos: meal.photos).presentationDragIndicator(.visible)
                }
                .fullScreenCover(isPresented: $editing) {
                    StoryCamera(original: r) {
                        editing = false
                        previous = false
                    }
                }
                .onAppear {
                    announceChange = r.isNew
                    session.markSeen(id)
                }
                .onChange(of: r.accepted?.submission) {
                    previous = false
                    announceChange = true
                    session.markSeen(id)
                }
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.campPaper.ignoresSafeArea()).buttonStyle(
            .plain
        )
        .alert("Удалить запись?", isPresented: $deleting) {
            Button("Оставить", role: .cancel) {}
            Button("Удалить", role: .destructive) { if session.delete(id) { nav.back() } }
        } message: {
            Text("Еда и её вклад будут убраны из дневника. Монеты останутся.")
        }
        .alert(record?.accepted == nil ? "Отменить разбор?" : "Отменить уточнение?", isPresented: $cancelling) {
            Button("Продолжить разбор", role: .cancel) {}
            Button("Отменить", role: .destructive) {
                session.cancelPending(id)
                if record == nil { nav.back() }
            }
        }
    }
}

/// The headline of a result and the products the analysis named. Amounts never appear here.
private struct MealSummaryPanel: View {
    let summary: MealRules.Summary
    private static let unclear = Color(red: 0.48, green: 0.37, blue: 0.16)
    var body: some View {
        let accent = summary.headline.needsCorrection ? Self.unclear : Color.campPine
        VStack(alignment: .leading, spacing: 5) {
            Text(summary.headline.title).campHeading(17).foregroundStyle(accent)
            ForEach(summary.lists, id: \.caption) { list in
                let caption = Text(list.caption).bold().foregroundStyle(
                    list.products == summary.unclear ? Self.unclear : Color.campPine)
                // The dot stays with the product before it when the line wraps.
                Text("\(caption)  \(list.products.joined(separator: "\u{00a0}· "))")
            }
            if let hint = summary.headline.hint { Text(hint) }
        }
        .font(.subheadline).padding(12).padding(.leading, 3).frame(maxWidth: .infinity, alignment: .leading)
        .campPanel()
        .overlay(alignment: .leading) { accent.frame(width: 3) }
        .clipShape(RoundedRectangle(cornerRadius: CampRadius.medium))
    }
}

private struct MealAlbum: View {
    let title: String
    let photos: [MealPhoto]
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0
    var body: some View {
        VStack {
            HStack {
                Text("Фото \(index+1) из \(photos.count)").font(.headline)
                Spacer()
                BackChip(label: "К записи", close: true) { dismiss() }
            }.padding()
            TabView(selection: $index) {
                ForEach(photos.indices, id: \.self) { i in
                    GeometryReader { g in
                        MealPicture(photo: photos[i], side: max(g.size.width, g.size.height)) {
                            $0.resizable().scaledToFit()
                        }.frame(width: g.size.width, height: g.size.height)
                    }.padding(12).tag(i)
                }
            }.tabViewStyle(.page(indexDisplayMode: .never))
            Text(title).campHeading()
            ScrollView(.horizontal) {
                HStack {
                    ForEach(photos.indices, id: \.self) { i in
                        Button {
                            index = i
                        } label: {
                            PhotoPrint(photo: photos[i], size: 44).padding(4).border(
                                i == index ? Color.campPine : .clear)
                        }.accessibilityLabel("Фото \(i+1)")
                    }
                }
            }.fixedSize(horizontal: false, vertical: true).padding()
        }.background(Color.campPaper.ignoresSafeArea())
    }
}
