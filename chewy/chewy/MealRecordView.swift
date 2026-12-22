import SwiftUI

/// A page of the journal about one meal: its photo, and the pieces of the camp it fed.
/// The drawings carry the result; the words behind them open on a tap.
struct MealRecordView: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var reduced
    let id: UUID
    @State private var editing = false
    @State private var album = false
    @State private var previous = false
    @State private var announceChange = false
    @State private var deleting = false
    @State private var cancelling = false
    /// The words behind the drawings: details of the entry while it waits, of the result when it is ready.
    @State private var about = false
    /// The piece whose link to the meal is spelled out.
    @State private var opened: Direction?
    /// The pieces have taken the step this meal gave them. A new result shows the step once.
    @State private var landed = true
    @State private var arrival = 0
    private var record: Meal? { session.save.meals.first { $0.id == id } }

    var body: some View {
        Group {
            if let r = record { page(r) }
        }
        .buttonStyle(.plain)
        .alert("Delete this meal?", isPresented: $deleting) {
            Button("Keep it", role: .cancel) {}
            Button("Delete", role: .destructive) { if session.delete(id) { nav.back() } }
        } message: {
            Text("The meal and what it added to the camp will leave the journal. You keep the coins.")
        }
    }

    @ViewBuilder private func page(_ r: Meal) -> some View {
        let waiting = !r.isReady && !previous
        let meal = waiting ? r.input : r.accepted?.input ?? r.input
        let title = waiting ? r.title : r.accepted?.title ?? r.title
        JournalPage {
            BackChip(label: "Back") { if previous { previous = false } else { nav.back() } }
            Spacer()
            CampChip(icon: "info", label: waiting ? "Meal details" : "About this result") { about = true }
            if r.isReady { CampChip(icon: "trash", label: "Delete the meal") { deleting = true } }
        } sheet: {
            VStack(alignment: .leading, spacing: 14) {
                header(r, meal: meal, title: title, waiting: waiting)
                if waiting {
                    pending(r)
                } else if let result = r.accepted {
                    outcome(r, result)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        } actions: {
            actions(r, waiting: waiting)
        }
        .sheet(isPresented: $album) {
            MealAlbum(title: title, photos: meal.photos).presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $about) {
            FittedSheet { words(r, meal: meal, waiting: waiting) }
        }
        .fullScreenCover(isPresented: $editing) {
            StoryCamera(original: r) {
                editing = false
                previous = false
            }
        }
        .onAppear {
            announceChange = r.isNew
            if r.isNew && r.isReady { showArrival() }
            session.markSeen(id)
        }
        .onChange(of: r.accepted?.submission) {
            previous = false
            announceChange = true
            opened = nil
            showArrival()
            session.markSeen(id)
        }
        .task(id: arrival) {
            guard !landed else { return }
            try? await Task.sleep(for: .milliseconds(650))
            landed = true
        }
    }

    /// The pieces start from where the meal found them and step to where it left them.
    private func showArrival() {
        guard !reduced else { return }
        landed = false
        arrival += 1
    }

    // MARK: The photo and the name

    private func header(_ r: Meal, meal: MealInput, title: String, waiting: Bool) -> some View {
        HStack(alignment: .center, spacing: 16) {
            Button {
                album = true
            } label: {
                PhotoStack(photos: meal.photos, size: 92)
                    .overlay(alignment: .bottomTrailing) {
                        if waiting {
                            CampIcon("check").frame(width: 16, height: 16).padding(5)
                                .background(Color.campDock, in: Circle())
                                .overlay { Circle().strokeBorder(Color.campRim, lineWidth: 1.2) }
                                .accessibilityHidden(true)
                        }
                    }
            }
            .accessibilityLabel("Open the photo")
            .accessibilityValue(waiting ? Text("Photo saved") : Text(verbatim: ""))
            VStack(alignment: .leading, spacing: 7) {
                Text(title).campHeading(22).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    Text(r.time).font(.subheadline.weight(.semibold)).accessibilityLabel("Added at \(r.time)")
                    if meal.photos.count > 1 {
                        Button {
                            album = true
                        } label: {
                            HStack(spacing: 4) {
                                CampIcon("photos").frame(width: 22, height: 22)
                                Text(meal.photos.count, format: .number).font(.subheadline.weight(.bold))
                            }.frame(minHeight: 44)
                        }.accessibilityLabel("Photos · \(meal.photos.count)")
                    }
                }.foregroundStyle(Color.campDockInk.opacity(0.75))
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Waiting for the analysis

    @ViewBuilder private func pending(_ r: Meal) -> some View {
        HStack(alignment: r.issue == nil ? .center : .top, spacing: 12) {
            StatusMark(meal: r, size: 38)
            if let issue = r.issue {
                VStack(alignment: .leading, spacing: 4) {
                    Text(issue.title).campHeading(19)
                    Text(issue.message).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(r.status).campHeading(19)
            }
        }
        if r.accepted != nil { CampButton(title: "Open the previous result") { previous = true } }
    }

    // MARK: The result

    private struct Fed: Identifiable {
        let component: StoryDesign.Component
        let share: Contribution.Share
        let before, after: Int
        var id: String { component.id }
    }

    private func normalized(_ label: String) -> String {
        label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
    /// The pieces the meal fed, in the order of the camp: shelter, fire, supplies, garden.
    private func fed(by result: AcceptedResult) -> [Fed] {
        Direction.allCases.compactMap { direction in
            guard let c = session.campComponents.first(where: { $0.direction == direction }),
                let share = result.contribution.shares[direction]
            else { return nil }
            return Fed(
                component: c, share: share, before: result.before[direction] ?? 0,
                after: result.after[direction] ?? 0)
        }
    }
    /// The pieces that lost what an earlier version of this entry gave them.
    private func released(by result: AcceptedResult) -> [StoryDesign.Component] {
        session.campComponents.filter {
            result.contribution.shares[$0.direction] == nil
                && result.before[$0.direction] != result.after[$0.direction]
        }
    }

    @ViewBuilder private func outcome(_ r: Meal, _ result: AcceptedResult) -> some View {
        let summary = result.summary
        // Always in the order of the camp shelf: shelter, fire, supplies, garden.
        let fed = fed(by: result)
        let named = Set(summary.named)
        let placed = Set(fed.flatMap(\.share.sources).map(normalized))
        // Products that are clear and feed none of the pieces.
        let loose = (summary.seen + summary.named).filter { !placed.contains($0) }

        if previous && !r.isReady {
            Text("Previous result · an update is on its way").font(.caption.bold())
        }
        // Two pieces in a row; a piece left alone stands in the middle.
        ForEach(Array(stride(from: 0, to: fed.count, by: 2)), id: \.self) { start in
            HStack(alignment: .top, spacing: 10) {
                ForEach(fed[start..<min(start + 2, fed.count)]) { item in
                    piece(item, named: named)
                }
            }
            .frame(maxWidth: .infinity)
        }
        if let item = fed.first(where: { $0.component.direction == opened }) {
            link(item, today: r.day == session.today)
        }
        if summary.headline == .noted {
            Text(summary.headline.title).campHeading(17)
        }
        if !loose.isEmpty {
            FlowLayout(centred: false) {
                ForEach(loose, id: \.self) { ProductTag(text: $0, kind: named.contains($0) ? .named : .seen) }
            }
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText)
            .accessibilityLabel("Also in this meal: \(loose.joined(separator: ", "))")
        }
        if !summary.unclear.isEmpty {
            HStack(alignment: .top, spacing: 8) {
                CampIcon("question").frame(width: 30, height: 30)
                FlowLayout(centred: false) {
                    ForEach(summary.unclear, id: \.self) { ProductTag(text: $0, kind: .unclear) }
                }.padding(.top, 2)
            }
            .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText)
            .accessibilityLabel("Not clear yet: \(summary.unclear.joined(separator: ", "))")
        }
        if let hint = summary.headline.hint {
            Text(hint).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(summary.headline.title + ". " + hint)
        }
    }

    /// One piece of the camp: where the meal found it, where it left it, and the products that fed it.
    private func piece(_ item: Fed, named: Set<String>) -> some View {
        let c = item.component
        let sources = item.share.sources
        let stage = landed ? item.after : item.before
        let isOpen = opened == c.direction
        return Button {
            opened = isOpen ? nil : c.direction
        } label: {
            VStack(spacing: 9) {
                // Two pieces share a row on every screen: the drawings give way, never the page.
                HStack(alignment: .bottom, spacing: 3) {
                    if item.before != item.after {
                        Art(c.drawing(item.before)).frame(maxWidth: 46).frame(height: 50, alignment: .bottom)
                            .saturation(0.7).opacity(0.7)
                        CampIcon("arrow").frame(width: 16, height: 16).padding(.bottom, 11).opacity(0.8)
                    }
                    StylePiece(asset: c.asset, stage: stage, moving: !reduced)
                        .frame(maxWidth: 96).frame(height: 76, alignment: .bottom)
                }
                .frame(height: 78, alignment: .bottom)
                if !sources.isEmpty {
                    FlowLayout {
                        ForEach(sources, id: \.self) { source in
                            ProductTag(
                                text: normalized(source), kind: named.contains(normalized(source)) ? .named : .seen)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6).padding(.horizontal, 4)
            .background(isOpen ? Color.campSage.opacity(0.7) : .clear, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
        }
        .accessibilityLabel(c.name)
        .accessibilityValue(spoken(item, named: named))
        .accessibilityAddTraits(isOpen ? .isSelected : [])
    }

    /// The same link in words, for the person who asks and for VoiceOver.
    private func stages(_ item: Fed) -> String {
        let states = item.component.states
        return item.before == item.after ? states[item.after] : states[item.before] + " → " + states[item.after]
    }
    private func spoken(_ item: Fed, named: Set<String>) -> String {
        let products = item.share.sources.map { source in
            named.contains(normalized(source)) ? .localized("\(normalized(source)) (added by you)") : normalized(source)
        }
        return stages(item) + ". " + products.joined(separator: ", ") + " · " + item.component.mapping.lowercased()
    }

    private func link(_ item: Fed, today: Bool) -> some View {
        let c = item.component
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(c.name + " · " + c.mapping.lowercased()).font(.subheadline.bold())
                Text(stages(item)).font(.footnote)
            }
            Spacer(minLength: 0)
            if today {
                Button {
                    nav.locate(c.direction)
                } label: {
                    Text("See at camp").font(.footnote.bold()).padding(.horizontal, 12).frame(minHeight: 44)
                        .campSticker(.campDock, radius: 14, edge: 2)
                }.accessibilityLabel("Show at camp · \(c.name)")
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Color.campSage.opacity(0.7), in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: Actions

    private func actions(_ r: Meal, waiting: Bool) -> some View {
        let fromHistory = nav.path.dropLast().contains { page in
            if case .journal(.some) = page { return true }
            return false
        }
        let shelter = session.campComponents.first { $0.direction == .protein }?.drawing(2)
        return HStack(spacing: 10) {
            if r.isReady {
                CampButton(
                    title: r.accepted?.summary.headline.needsCorrection == true ? "Add ingredients" : "Edit",
                    icon: StyleV1.icon("pencil")
                ) { editing = true }
            }
            if previous && !r.isReady { CampButton(title: "Back to the update") { previous = false } }
            CampButton(
                title: fromHistory ? "Back to the day" : "Back to camp", primary: r.remedy == nil,
                icon: fromHistory ? nil : shelter
            ) {
                if fromHistory {
                    nav.back()
                } else {
                    nav.camp(after: r, session: session, announce: announceChange)
                }
            }
            if waiting {
                switch r.remedy {
                case .allow:
                    CampButton(title: "See what’s sent", primary: true, icon: StyleV1.icon("info")) {
                        session.asksConsent = true
                    }
                case .correct:
                    CampButton(title: "Edit the meal", primary: true, icon: StyleV1.icon("pencil")) { editing = true }
                case .retry:
                    CampButton(
                        title: r.accepted == nil ? "Try again" : "Try the update again", primary: true,
                        icon: StyleV1.icon("retry")
                    ) { session.retry(id) }
                case nil: EmptyView()
                }
            }
        }
    }

    // MARK: The words behind the drawings

    private func words(_ r: Meal, meal: MealInput, waiting: Bool) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(waiting ? "Meal details" : "About this result").campHeading(20)
                Spacer()
                BackChip(label: "Close", close: true) { about = false }
            }
            HStack(spacing: 8) {
                CampIcon(meal.portion.bowl).frame(width: 30, height: 30)
                Text("Portion: \(meal.portion.name.lowercased()).")
            }
            if !meal.notes.isEmpty { Text("Your notes: \(meal.notes)") }
            if waiting {
                if r.issue == nil { Text("When it’s ready, the result will show up at camp and in Today.") }
                // Without a result the meal is nothing but this request, and goes with it.
                if r.accepted == nil {
                    CampButton(title: "Delete the meal", icon: StyleV1.icon("trash")) { cancelling = true }
                } else {
                    CampButton(title: "Cancel the update") { cancelling = true }
                }
            } else {
                if let result = r.accepted {
                    ForEach(released(by: result)) { Text("\($0.name) · no longer fed by this meal") }
                }
                Text("A photo can’t tell how much salt or added sugar is in a meal.")
                Text("What a meal adds comes from the foods recognized in it.")
            }
        }
        .font(.subheadline).foregroundStyle(Color.campInk).fixedSize(horizontal: false, vertical: true)
        .padding(20).padding(.top, 8).frame(maxWidth: .infinity, alignment: .leading)
        .alert(r.accepted == nil ? "Delete this meal?" : "Cancel the update?", isPresented: $cancelling) {
            Button(r.accepted == nil ? "Keep it" : "Keep going", role: .cancel) {}
            Button(r.accepted == nil ? "Delete" : "Yes, cancel", role: .destructive) {
                about = false
                session.cancelPending(id)
                if record == nil { nav.back() }
            }
        } message: {
            Text(
                r.accepted == nil
                    ? "The meal and its photos will leave the journal. You keep the coins."
                    : "The previous result stays in the journal.")
        }
    }
}

extension Portion {
    /// The bowl that stands for the portion.
    var bowl: String {
        switch self {
        case .small: "bowl-small"
        case .regular: "bowl-regular"
        case .large: "bowl-large"
        }
    }
}
