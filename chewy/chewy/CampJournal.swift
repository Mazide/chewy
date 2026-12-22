import SwiftUI

/// The page of a day in the journal: the pieces of the camp as the day left them, and its meals.
struct CampJournal: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var reduced
    let archivedDay: String?
    private var day: String { archivedDay ?? session.today }
    /// The piece of the camp the person asked about.
    @State private var expanded: Direction?
    /// The sentence behind the line about the day is open.
    @State private var explained = false
    /// The words about how food changes the camp are open.
    @State private var learning = false
    private var history: Bool { archivedDay != nil }
    private static let grass = Color(red: 0.725, green: 0.788, blue: 0.545)

    var body: some View {
        let entries = session.save.meals(on: day)
        let past = Set(session.save.days + session.save.meals.map(\.day)).filter { $0 < day }.sorted(by: >)
        JournalPage {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(history ? "A day at camp" : "Today").campHeading(29)
                        Text(CampCalendar.label(day)).font(.footnote.weight(.medium)).opacity(0.75)
                    }
                    Spacer()
                    BackChip(label: "Close the journal", close: true, action: nav.back)
                }
                if entries.isEmpty {
                    VStack(spacing: 10) {
                        Art(StyleV1.icon("camera")).frame(width: 54, height: 54).padding(14)
                            .background(Color.campCard).overlay(Rectangle().strokeBorder(Color.campRim.opacity(0.4)))
                            .rotationEffect(.degrees(-4))
                        Text(past.isEmpty ? "No meals yet" : "No meals yet today").campHeading(20)
                        if past.isEmpty {
                            Text("Your first meal will show up here, photo and all.").font(.subheadline)
                                .multilineTextAlignment(.center)
                        }
                    }.padding(.vertical, 22).frame(maxWidth: .infinity)
                } else {
                    shelf(entries)
                    if entries.contains(where: { $0.accepted != nil }) { verdict(entries) }
                    rows(entries, about: expanded)
                }
                if !history {
                    // Whoever began with the introduction can look up here what it began to tell.
                    if session.save.firstDays != nil { lesson }
                    if session.offersReminder { ReminderRow() }
                }
                if !history && !past.isEmpty {
                    let earlier = session.save.meals.reversed().filter {
                        $0.day < day && (!$0.isReady || $0.isNew)
                    }
                    if !earlier.isEmpty {
                        Text("From earlier days").campHeading(15)
                        rows(earlier, about: nil)
                    }
                    Text("Past meals").campHeading(15)
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(past, id: \.self) { key in
                                Button {
                                    nav.open(.journal(key))
                                } label: {
                                    Text(CampCalendar.short(key)).font(.footnote.bold())
                                        .padding(.horizontal, 12).frame(minHeight: 44)
                                        .campSticker(.campDock, radius: 14, edge: 2)
                                }.accessibilityLabel("Day · \(CampCalendar.label(key))")
                            }
                        }.padding(.bottom, 3)
                    }.scrollIndicators(.hidden)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        } actions: {
            if !history {
                CampButton(title: "Add a meal", primary: true, icon: StyleV1.icon("camera")) {
                    nav.open(.capture)
                }
            }
        }.buttonStyle(.plain)
    }

    private var pieces: [StoryDesign.Component] {
        Direction.allCases.compactMap { direction in session.campComponents.first { $0.direction == direction } }
    }

    /// The four pieces as the meals of the day left them, standing on the grass of the stop.
    @ViewBuilder private func shelf(_ entries: [Meal]) -> some View {
        let stages = session.save.stages(on: day)
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(pieces) { c in
                shelfPiece(c, stage: stages[c.direction] ?? 0, entries: entries)
            }
        }
        .padding(.horizontal, 6).padding(.vertical, 4)
        .background(Self.grass, in: RoundedRectangle(cornerRadius: 18))
        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Color.campRim.opacity(0.35), lineWidth: 1) }
        if let c = pieces.first(where: { $0.direction == expanded }) {
            let sources = entries.flatMap { $0.accepted?.contribution.shares[c.direction]?.sources ?? [] }
            let names = Array(Set(sources.map { $0.lowercased() })).sorted()
            VStack(alignment: .leading, spacing: 6) {
                Text(c.name + " · " + c.mapping.lowercased()).font(.subheadline.bold())
                Text(c.states[stages[c.direction] ?? 0]).font(.footnote)
                if names.isEmpty {
                    Text("Nothing confirmed here yet.").font(.footnote)
                } else {
                    FlowLayout(centred: false) { ForEach(names, id: \.self) { ProductTag(text: $0) } }
                }
            }
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.campSage.opacity(0.7), in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private func shelfPiece(_ c: StoryDesign.Component, stage: Int, entries: [Meal]) -> some View {
        let sources = entries.flatMap { $0.accepted?.contribution.shares[c.direction]?.sources ?? [] }
        let fed: String = sources.isEmpty ? .localized("Nothing yet") : Set(sources).sorted().shortList
        let spoken: String = c.name + " · " + c.states[stage] + ". " + fed
        let chosen = expanded == c.direction
        return Button {
            expanded = chosen ? nil : c.direction
        } label: {
            StylePiece(asset: c.asset, stage: stage, moving: !reduced)
                .frame(height: 64, alignment: .bottom).frame(maxWidth: .infinity)
                .background(alignment: .bottom) {
                    Ellipse().fill(Color(red: 0.2, green: 0.3, blue: 0.15).opacity(0.18))
                        .frame(height: 9).padding(.horizontal, 12).offset(y: 3)
                }
                .padding(.horizontal, 2).padding(.top, 8).padding(.bottom, 10)
                .background(chosen ? Color.white.opacity(0.4) : Color.clear, in: RoundedRectangle(cornerRadius: 14))
                .contentShape(Rectangle())
        }
        .accessibilityLabel(c.mapping)
        .accessibilityValue(spoken)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    /// How food changes the camp: a line that opens into the four pieces and what helps each of them.
    @ViewBuilder private var lesson: some View {
        Button {
            learning.toggle()
        } label: {
            HStack(spacing: 8) {
                CampIcon("info").frame(width: 26, height: 26)
                Text("How food changes the camp").font(.subheadline.bold())
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.caption.bold()).rotationEffect(.degrees(learning ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityValue(learning ? "Open" : "Closed")
        if learning {
            VStack(alignment: .leading, spacing: 12) {
                Text("The camp changes with the meals in today’s journal. One meal can help several things at once.")
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(pieces) { c in
                    HStack(spacing: 12) {
                        Art(c.drawing(2)).frame(width: 48, height: 48).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.name).font(.subheadline.bold())
                            if let lesson = Self.lessons[c.direction] {
                                Text(lesson).fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }.accessibilityElement(children: .combine)
                }
            }
            .font(.subheadline).padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.campSage.opacity(0.7), in: RoundedRectangle(cornerRadius: 16))
        }
    }
    /// Storybook says the same in Russian (`FirstDayJournal.jsx`).
    private static let lessons: [Direction: LocalizedStringResource] = [
        .protein: "Protein, like the one in chickpeas, helps Chewy put up the tent.",
        .fiberRichCarbs: "Fiber-rich carbs, like the ones in oatmeal, keep the fire going.",
        .unsaturatedFats: "Nuts and olive oil help Chewy stock up for the trail.",
        .vegetablesFruit: "Veggies, fruit and berries help the daisies grow.",
    ]

    /// One line about the day; its sentence opens on a tap.
    private func verdict(_ entries: [Meal]) -> some View {
        let verdict = MealRules.verdict(of: entries.compactMap(\.accepted))
        return Button {
            explained.toggle()
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Group {
                    switch verdict.key {
                    case .unclear: CampIcon("question")
                    case .varied: CampIcon("star")
                    case .vegetables:
                        Art(pieces.first { $0.direction == .vegetablesFruit }?.drawing(1) ?? StyleV1.icon("notes"))
                    case .building: CampIcon("notes")
                    }
                }.frame(width: 26, height: 26)
                VStack(alignment: .leading, spacing: 3) {
                    Text(verdict.title).font(.subheadline.bold())
                    if explained { Text(verdict.text).font(.subheadline).fixedSize(horizontal: false, vertical: true) }
                }.frame(minHeight: 26)
                Spacer(minLength: 0)
            }.contentShape(Rectangle())
        }
        .accessibilityLabel(verdict.title).accessibilityValue(verdict.text)
    }

    /// The meals as prints with their names. `about` keeps in view the meals that fed that piece.
    private func rows(_ meals: [Meal], about: Direction?) -> some View {
        ForEach(meals) { meal in
            let result = meal.isReady ? meal.accepted : nil
            let fed = pieces.filter { result?.contribution.shares[$0.direction] != nil }
            Button {
                nav.open(.record(meal.id))
            } label: {
                HStack(spacing: 13) {
                    PhotoStack(photos: meal.input.photos, size: 50)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(meal.title).campHeading(16).lineLimit(2).multilineTextAlignment(.leading)
                        HStack(spacing: 7) {
                            Text(meal.time).font(.caption.weight(.semibold)).opacity(0.7)
                            ForEach(fed) { c in
                                Art(c.drawing(result?.after[c.direction] ?? 0)).frame(width: 26, height: 24, alignment: .bottom)
                            }
                            if result?.summary.headline == .partial { CampIcon("question").frame(width: 20, height: 20) }
                        }
                    }
                    Spacer(minLength: 0)
                    StatusMark(meal: meal, size: 28)
                }
                .padding(.vertical, 3).contentShape(Rectangle())
            }
            .accessibilityLabel(spoken(meal, fed: fed))
            .opacity(about == nil || fed.contains(where: { $0.direction == about }) ? 1 : 0.35)
            if meal.remedy == .retry {
                CampButton(
                    title: meal.accepted == nil ? "Try again" : "Try the update again",
                    icon: StyleV1.icon("retry")
                ) {
                    session.retry(meal.id)
                }
            }
        }
    }

    /// What the row of a meal says to VoiceOver: the words the drawings stand for.
    /// The arrow is only for a piece this meal moved on.
    private func spoken(_ meal: Meal, fed: [StoryDesign.Component]) -> String {
        var parts = [meal.meta, meal.title, meal.status]
        if let result = meal.accepted {
            parts += fed.map { c in
                let after = result.after[c.direction] ?? 0
                let moved = (result.before[c.direction] ?? 0) != after
                return moved ? c.name + " → " + c.states[after].lowercased() : c.name
            }
        }
        return parts.joined(separator: ", ")
    }
}

/// The prints of one meal, one at a time. The small prints say which one is open and how many there are.
struct MealAlbum: View {
    let title: String
    let photos: [MealPhoto]
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0
    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                Text(title).campHeading(20).lineLimit(2)
                Spacer(minLength: 0)
                BackChip(label: "Back to the meal", close: true) { dismiss() }
            }
            TabView(selection: $index) {
                ForEach(photos.indices, id: \.self) { i in
                    MealPicture(photo: photos[i], side: 800) { picture in
                        picture.resizable().scaledToFit()
                            .padding(9).background(Color.campCard)
                            .overlay { Rectangle().strokeBorder(Color.campRim.opacity(0.45)) }
                            .overlay(alignment: .top) {
                                Rectangle().fill(Color.campAmber.opacity(0.6)).frame(width: 82, height: 22)
                                    .rotationEffect(.degrees(i.isMultiple(of: 2) ? 4 : -3)).offset(y: -11)
                            }
                            .rotationEffect(.degrees(i.isMultiple(of: 2) ? -1.2 : 1.2))
                            .shadow(color: .black.opacity(0.14), radius: 5, y: 3)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isImage)
            .accessibilityLabel("Photo \(index + 1) of \(photos.count)")
            if photos.count > 1 {
                HStack(spacing: 6) {
                    ForEach(photos.indices, id: \.self) { i in
                        Button {
                            index = i
                        } label: {
                            PhotoPrint(photo: photos[i], size: 40).padding(4)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 6)
                                        .strokeBorder(Color.campAmber, lineWidth: i == index ? 2.5 : 0)
                                }
                        }
                        .accessibilityLabel("Photo \(i + 1)").accessibilityAddTraits(i == index ? .isSelected : [])
                    }
                }
            }
        }
        .padding(.horizontal, 14).padding(.top, 14).padding(.bottom, 10)
        .foregroundStyle(Color.campInk).buttonStyle(.plain).background(Color.campPaper.ignoresSafeArea())
    }
}
