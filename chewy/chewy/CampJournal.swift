import SwiftUI

struct CampJournal: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    let archivedDay: String?
    private var day: String { archivedDay ?? session.today }
    @State private var expandedMetric: String?
    @State private var explanation = false
    private var history: Bool { archivedDay != nil }
    var body: some View {
        let entries = session.entries(day)
        let past = Set(session.save.days + session.save.records.map(\.day)).filter { $0 < day }.sorted(by: >)
        ZStack {
            CampLandscape().ignoresSafeArea()
            VStack {
                HStack {
                    Text("chewy").font(.title2.bold())
                    Spacer()
                    Text(CampCalendar.coins(session.save.coins)).font(.caption.bold())
                }.padding(.horizontal, 20)
                Spacer()
            }.accessibilityHidden(true)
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
                                Art("icon-camera").padding(12).frame(width: 75, height: 72).campPanel().rotationEffect(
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
                            let earlier = session.save.records.reversed().filter {
                                $0.day < day && (!$0.ready || !$0.seen)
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
            }.padding(15).frame(maxWidth: .infinity, maxHeight: .infinity).campPanel(Color.campPaper, radius: 17)
                .padding(10)
        }.buttonStyle(.plain)
    }
    private func recordRows(_ records: [CampRecord]) -> some View {
        ForEach(records) { record in
            Button {
                nav.open(.record(record.id))
            } label: {
                HStack(spacing: 11) {
                    PhotoStack(photos: record.submitted.photos, size: 45)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(record.meta).font(.caption)
                        Text(record.submitted.title).campHeading(16)
                        Text((record.ready ? record.seen ? "✓ " : "● " : "◌ ") + record.status).font(
                            .caption
                        ).foregroundStyle(Color.campPine)
                        if record.ready,
                            let c = session.campComponents.first(where: {
                                record.before[$0.metric] != record.after[$0.metric]
                            })
                        {
                            Text(c.name + " → " + c.states[record.after[c.metric] ?? 0].lowercased())
                                .font(.caption2).foregroundStyle(Color.campPine)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.bold())
                }.padding(10).campPanel()
            }
            if record.issue != nil && record.reply != .notFood {
                CampButton(title: record.accepted == nil ? "Повторить разбор" : "Повторить уточнение") {
                    session.retry(record.id)
                }
            }
        }
    }
    private var addButton: some View {
        CampButton(title: "Добавить еду", primary: true, icon: "icon-camera") { nav.open(.capture) }
    }
    private func supplies(_ entries: [CampRecord]) -> some View {
        let design = StoryDesign.current
        let stages = CampSession.stages(entries)
        let sequence = ["protein", "carbs", "fats", "plants"].compactMap { metric in
            design.components.first { $0.metric == metric }
        }
        return VStack(alignment: .leading, spacing: 11) {
            Divider()
            Text(history ? "Запасы за этот день" : "Запасы за сегодня").campHeading(18)
            LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 7) {
                ForEach(sequence) { c in
                    let sources = entries.compactMap { $0.assessment?.supplies?[c.metric]?.source }
                    Button {
                        expandedMetric = expandedMetric == c.metric ? nil : c.metric
                    } label: {
                        HStack(spacing: 6) {
                            Art(c.image(stages[c.metric] ?? 0)).frame(width: 35, height: 38).saturation(
                                sources.isEmpty ? 0.2 : 1)
                            VStack(alignment: .leading) {
                                Text(c.mapping).font(.caption.bold())
                                Text(
                                    sources.isEmpty
                                        ? "Пока без вклада" : Array(Set(sources)).sorted().joined(separator: ", ")
                                ).font(.caption2)
                            }
                            Spacer(minLength: 0)
                        }.padding(7).frame(maxWidth: .infinity, minHeight: 52).campPanel(
                            expandedMetric == c.metric ? Color.campGold : Color.campCard, radius: 9)
                    }
                }
            }
            if let c = sequence.first(where: { $0.metric == expandedMetric }) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("\(c.name) · \(c.states[stages[c.metric] ?? 0])").bold()
                    let records = entries.filter { $0.assessment?.supplies?[c.metric] != nil }
                    if records.isEmpty { Text("Пока без подтверждённого вклада.").font(.caption) }
                    ForEach(records) { r in
                        Button {
                            nav.open(.record(r.id))
                        } label: {
                            HStack {
                                PhotoPrint(key: r.accepted?.cover ?? r.submitted.cover, size: 31)
                                Text(r.accepted?.title ?? r.submitted.title)
                                Spacer()
                                Text("›")
                            }.padding(4)
                        }
                    }
                }.padding(12).campPanel()
            }
            let assessments = entries.compactMap(\.assessment)
            let vegMissing =
                entries.contains { $0.accepted?.cover == "chicken" }
                && !assessments.contains { $0.qualities.contains("Разные овощи") }
            let unknown = assessments.contains { $0.tone == "unknown" }
            let varied = ["veg", "protein", "wholegrain"].allSatisfy { key in
                assessments.contains { $0.groups?[key] == "present" }
            }
            DisclosureGroup(isExpanded: $explanation) {
                Text(
                    unknown
                        ? "Часть состава ещё неизвестна. Уточнения помогут собрать картину дня."
                        : vegMissing
                            ? "К следующему обеду можно добавить салат или овощной гарнир."
                            : varied
                                ? "В записях есть овощи, фрукты, белковые продукты и цельные злаки."
                                : "Первые продукты уже в дневнике. Остальные записи помогут увидеть сочетание групп."
                ).font(.subheadline)
            } label: {
                Text(
                    unknown
                        ? "Есть что уточнить"
                        : vegMissing ? "Можно добавить овощи" : varied ? "Разные группы на месте" : "День складывается"
                ).font(.subheadline.bold())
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
    private var record: CampRecord? { session.save.records.first { $0.id == id } }
    var body: some View {
        Group {
            if let r = record {
                let waiting = !r.ready && !previous
                let meal = waiting ? r.submitted : r.accepted ?? r.submitted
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
                                    PhotoPrint(key: meal.cover, size: 77).padding(3)
                                }.accessibilityLabel("Открыть снимок блюда")
                                VStack(alignment: .leading, spacing: 5) {
                                    if waiting { Text(r.meta).font(.caption) }
                                    Text(meal.title).campHeading(21)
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
                                        Text("Порция · " + ["Небольшая", "Обычная", "Большая"][meal.portion])
                                        if !meal.notes.isEmpty { Text(meal.notes) }
                                        Button(r.accepted == nil ? "Отменить разбор" : "Отменить уточнение") {
                                            cancelling = true
                                        }
                                    }.font(.subheadline).padding(8)
                                }
                            } else if let assessment = r.assessment {
                                if previous && !r.ready {
                                    Text("Прежний разбор · готовится уточнение").font(.caption.bold())
                                }
                                Text("Вклад этого блюда").campHeading(20)
                                ForEach(session.campComponents) { c in
                                    let supply = assessment.supplies?[c.metric]
                                    let before = r.before[c.metric] ?? 0
                                    let after = r.after[c.metric] ?? 0
                                    if supply != nil || before != after {
                                        VStack(alignment: .leading, spacing: 8) {
                                            HStack {
                                                VStack(alignment: .leading) {
                                                    Text(supply?.source.capitalized ?? c.mapping).campHeading(17)
                                                    Text(supply == nil ? "Прежний вклад снят" : c.mapping).font(
                                                        .caption)
                                                }
                                                Spacer()
                                                if r.day == session.today {
                                                    Button {
                                                        nav.locate(c.metric)
                                                    } label: {
                                                        destination(c)
                                                    }.accessibilityLabel("Показать в лагере · \(c.name)")
                                                } else {
                                                    destination(c)
                                                }
                                            }
                                            Divider()
                                            if before != after {
                                                HStack {
                                                    stage(c, before, "Было")
                                                    Text("→")
                                                    stage(c, after, "Стало")
                                                }
                                            } else {
                                                HStack {
                                                    Art(c.image(after)).frame(width: 52, height: 48)
                                                    VStack(alignment: .leading) {
                                                        Text("Вклад учтён").bold()
                                                        Text("Та же стадия · " + c.states[after].lowercased())
                                                    }.font(.caption)
                                                }
                                            }
                                        }.padding(12).campPanel()
                                    }
                                }
                                if assessment.supplies?.isEmpty != false {
                                    Text("Пока без подтверждённого вклада.").font(.subheadline)
                                }
                                DisclosureGroup(assessment.label) {
                                    VStack(alignment: .leading, spacing: 7) {
                                        Text(assessment.reason)
                                        Text(assessment.next)
                                        if !meal.notes.isEmpty { Text(meal.notes) }
                                    }.font(.subheadline).padding(.vertical, 5)
                                }
                                Button("Удалить запись") { deleting = true }.font(.footnote).underline().frame(
                                    maxWidth: .infinity, minHeight: 44)
                            }
                        }.padding(.horizontal, 16).padding(.vertical, 8)
                    }
                    HStack {
                        if r.ready {
                            CampButton(
                                title: r.assessment?.tone == "unknown" ? "Уточнить состав" : "Уточнить",
                                icon: "icon-notes"
                            ) { editing = true }
                        }
                        if previous && !r.ready { CampButton(title: "К уточнению") { previous = false } }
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
                            if r.reply == .notFood {
                                CampButton(title: "Уточнить запись", primary: true) { editing = true }
                            } else {
                                CampButton(
                                    title: r.accepted == nil ? "Повторить разбор" : "Повторить уточнение", primary: true
                                ) { session.retry(id) }
                            }
                        }
                    }.padding(.horizontal, 14).padding(.bottom, 5)
                }
                .sheet(isPresented: $album) { MealAlbum(meal: meal).presentationDragIndicator(.visible) }
                .fullScreenCover(isPresented: $editing) {
                    StoryCamera(original: r) {
                        editing = false
                        previous = false
                    }
                }
                .onAppear {
                    announceChange = r.ready && !r.seen
                    session.markSeen(id)
                }
                .onChange(of: r.due) {
                    if r.ready {
                        previous = false
                        announceChange = true
                        session.markSeen(id)
                    }
                }
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.campPaper.ignoresSafeArea()).buttonStyle(
            .plain
        )
        .alert("Удалить запись?", isPresented: $deleting) {
            Button("Оставить", role: .cancel) {}
            Button("Удалить", role: .destructive) { if session.remove(id, cancelling: false) { nav.back() } }
        } message: {
            Text("Еда и её вклад будут убраны из дневника. Монеты останутся.")
        }
        .alert(record?.accepted == nil ? "Отменить разбор?" : "Отменить уточнение?", isPresented: $cancelling) {
            Button("Продолжить разбор", role: .cancel) {}
            Button("Отменить", role: .destructive) {
                if session.remove(id, cancelling: true), record == nil { nav.back() }
            }
        }
    }
    private func destination(_ c: StoryDesign.Component) -> some View {
        VStack(alignment: .trailing) {
            Text("В лагере").font(.caption2)
            Text(c.name + " ›").font(.subheadline.bold())
        }.padding(7).campPanel(radius: 8)
    }
    private func stage(_ c: StoryDesign.Component, _ number: Int, _ caption: String) -> some View {
        VStack {
            Art(c.image(number)).frame(height: 49)
            Text(caption).font(.caption2)
            Text(c.states[number]).font(.caption.bold())
        }.frame(maxWidth: .infinity)
    }
}

private struct MealAlbum: View {
    let meal: MealDraft
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0
    var body: some View {
        VStack {
            HStack {
                Text("Фото \(index+1) из \(meal.photos.count)").font(.headline)
                Spacer()
                BackChip(label: "К записи", close: true) { dismiss() }
            }.padding()
            TabView(selection: $index) {
                ForEach(meal.photos.indices, id: \.self) { i in Art("dish-" + meal.photos[i]).padding(12).tag(i) }
            }.tabViewStyle(.page(indexDisplayMode: .never))
            Text(meal.title).campHeading()
            ScrollView(.horizontal) {
                HStack {
                    ForEach(meal.photos.indices, id: \.self) { i in
                        Button {
                            index = i
                        } label: {
                            PhotoPrint(key: meal.photos[i], size: 44).padding(4).border(
                                i == index ? Color.campPine : .clear)
                        }.accessibilityLabel("Фото \(i+1)")
                    }
                }
            }.fixedSize(horizontal: false, vertical: true).padding()
        }.background(Color.campPaper.ignoresSafeArea())
    }
}
