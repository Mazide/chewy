import AVFoundation
import PhotosUI
import SwiftUI

private enum PhotoScreen { case lens, tray, gallery, correction }
/// Why a photo did not join the entry.
private enum PhotoProblem {
    case shot, file
    var title: LocalizedStringResource { self == .shot ? "Couldn’t take the photo" : "Couldn’t add the photo" }
    var hint: LocalizedStringResource { self == .shot ? "Please try again." : "Try another photo." }
}

struct StoryCamera: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    @Environment(\.scenePhase) private var phase
    /// The meal being corrected. Without it the camera writes a new entry.
    var original: Meal?
    let onExit: () -> Void
    @State private var screen: PhotoScreen
    @State private var draft: MealInput
    @State private var galleryBack: PhotoScreen = .lens
    @State private var selected = 0
    @State private var choices: [String] = []
    @State private var replacing = false
    /// Coins for the first photo, until the next one is added.
    @State private var receipt: Int?
    /// The note as it is being written. It joins the entry when the writing ends.
    @State private var notes: String
    @FocusState private var writing: Bool
    @State private var exiting = false
    @State private var removed: (Int, MealPhoto)?
    /// The camera of the phone, from the first time its picture is needed.
    @State private var feed: CameraFeed?
    @State private var access = AVCaptureDevice.authorizationStatus(for: .video)
    /// The system gallery is open.
    @State private var picking = false
    @State private var picked: [PhotosPickerItem] = []
    /// A photo is being taken or stored.
    @State private var busy = false
    /// The camera was left: a photo still on its way belongs to no entry.
    @State private var closed = false
    @State private var problem: PhotoProblem?
    init(original: Meal, onExit: @escaping () -> Void) {
        self.original = original
        self.onExit = onExit
        _draft = State(initialValue: original.input)
        _notes = State(initialValue: original.input.notes)
        _screen = State(initialValue: .correction)
    }
    /// Continues the entry that was open when the app closed, if there is one.
    init(continuing saved: MealDraft?, onExit: @escaping () -> Void) {
        self.onExit = onExit
        _draft = State(initialValue: saved?.input ?? MealInput())
        _notes = State(initialValue: saved?.input.notes ?? "")
        _screen = State(initialValue: saved == nil ? .lens : .tray)
    }
    private var photo: MealPhoto? {
        draft.photos.indices.contains(selected) ? draft.photos[selected] : draft.photos.first
    }
    /// What the demo camera looks at: the dish of this entry, or the lunch.
    private var example: MealPhoto { .example((replacing ? photo : draft.photos.first)?.demoKey ?? "meal") }
    /// The photo that the next one replaces. Without it the next one is added after the last.
    private var target: Int? { replacing && draft.photos.indices.contains(selected) ? selected : nil }
    private var galleryOnly: Bool {
        #if DEBUG
            if ProcessInfo.processInfo.environment["CHEWY_STORY_CAMERA"] == "denied" { return true }
        #endif
        return access == .denied || access == .restricted || !(session.examples || CameraFeed.hasCamera)
    }
    private var shooting: Bool { screen == .lens }
    /// The page of the entry: of a new meal, or of a correction.
    private var page: PhotoScreen { original == nil ? .tray : .correction }
    var body: some View {
        ZStack {
            if shooting && !galleryOnly {
                Color.campDark.ignoresSafeArea()
                GeometryReader { geo in
                    Group {
                        if session.examples { DishPhoto(photo: example) } else if let feed { CameraPreview(feed: feed) }
                    }.frame(width: geo.size.width, height: geo.size.height)
                    LinearGradient(
                        colors: [.black.opacity(0.56), .clear, .black.opacity(0.65)], startPoint: .top,
                        endPoint: .bottom)
                }.ignoresSafeArea()
            } else if shooting {
                // No camera to look through: the way to the gallery lies over the stop.
                CampLandscape(cast: false).ignoresSafeArea()
                Color.black.opacity(0.34).ignoresSafeArea()
            }
            // Everything but the lens is a page of the journal, open at the stop.
            switch screen {
            case .lens: lens
            case .gallery: gallery
            case .tray, .correction: entry
            }
        }
        .foregroundStyle(Color.campInk)
        .buttonStyle(.plain)
        .alert(original == nil ? "Leave this meal?" : "Discard the changes?", isPresented: $exiting) {
            if original == nil && !draft.photos.isEmpty { Button("Save and analyze", action: submit) }
            Button("Keep editing", role: .cancel) {}
            Button("Leave", role: .destructive, action: exit)
        } message: {
            Text(
                original == nil
                    ? "The photos of this meal haven’t been sent yet." : "The previous result stays in the journal.")
        }
        .alert(
            Text(problem?.title ?? PhotoProblem.file.title),
            isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } }),
            presenting: problem
        ) { _ in
            Button("Got it") {}
        } message: {
            Text($0.hint)
        }
        .photosPicker(
            isPresented: $picking, selection: $picked, maxSelectionCount: replacing ? 1 : max(1, draft.room),
            selectionBehavior: .ordered, matching: .images
        )
        .onChange(of: picked) {
            guard !picked.isEmpty else { return }
            let items = picked
            let place = target
            picked = []
            // One file at a time: originals from the gallery are large.
            Task { await store(items.map { item in { try? await item.loadTransferable(type: Data.self) } }, over: place) }
        }
        // The camera of the phone works only while its picture is on the screen.
        .task(id: shooting && !session.examples) {
            guard shooting, !session.examples, !galleryOnly else {
                feed?.stop()
                return
            }
            if access == .notDetermined {
                _ = await AVCaptureDevice.requestAccess(for: .video)
                access = AVCaptureDevice.authorizationStatus(for: .video)
            }
            guard !galleryOnly, !Task.isCancelled else { return }
            let feed = feed ?? CameraFeed()
            self.feed = feed
            feed.start()
        }
        .onDisappear { feed?.stop() }
        // A new entry survives closing the app with everything added so far.
        .onChange(of: draft) { if original == nil { session.updateDraft(draft) } }
        // The note joins the entry when the writing ends. Return ends it: a note is a line or two.
        .onChange(of: writing) { if !writing { keepNotes() } }
        .onChange(of: phase) { if phase != .active { keepNotes() } }
        .onChange(of: notes) {
            guard notes.contains(where: \.isNewline) else { return }
            notes.removeAll(where: \.isNewline)
            writing = false
        }
    }

    // MARK: The lens

    private var lens: some View {
        VStack(spacing: 9) {
            HStack(spacing: 12) {
                BackChip(label: original != nil ? "Back to editing" : "Back", action: leave)
                Spacer()
                if busy { ProgressView().tint(Color.campGold).accessibilityLabel("Adding the photo") }
            }
            Group {
                Spacer()
                if galleryOnly {
                    JournalSheet {
                        VStack(spacing: 12) {
                            CampIcon("gallery").frame(width: 56, height: 56)
                            Text("The camera isn’t available").campHeading(21)
                            Text("Pick one or more photos of this meal.").font(.subheadline)
                                .multilineTextAlignment(.center)
                            CampButton(title: "Choose from your photos", primary: true) { openGallery() }
                        }.frame(maxWidth: .infinity)
                    }
                    if removed != nil { undo }
                    Spacer()
                } else {
                    Finder().stroke(Color.campGold, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .aspectRatio(1, contentMode: .fit).padding(.horizontal, 34).accessibilityHidden(true)
                    Spacer()
                    if removed != nil { undo }
                    // The camp's own camera button takes the shot; the prints of this dish wait beside it.
                    HStack {
                        CampChip(icon: "gallery", label: "Photo library", size: 52) { openGallery(replace: replacing) }
                        Spacer()
                        Button(action: shoot) {
                            Circle().fill(Color.campAmber)
                                .overlay { Circle().strokeBorder(Color.campRim, lineWidth: 2) }
                                .overlay { Art(StyleV1.icon("camera")).frame(width: 36, height: 36) }
                                .frame(width: 76, height: 76)
                                .background { Circle().fill(Color.campRim).offset(y: 3) }
                                .background { Circle().fill(Color.campDock).padding(-5) }
                        }
                        .buttonStyle(CampPress())
                        .accessibilityLabel(draft.photos.isEmpty ? "Take a photo" : "Take another photo")
                        .disabled(!(session.examples || feed != nil))
                        Spacer()
                        if draft.photos.isEmpty {
                            Color.clear.frame(width: 52, height: 52)
                        } else {
                            Button {
                                replacing = false
                                screen = page
                            } label: {
                                PhotoStack(photos: draft.photos, size: 38).frame(width: 52, height: 52)
                                    .overlay(alignment: .bottomTrailing) {
                                        Text(draft.photos.count, format: .number).font(.caption2.bold())
                                            .foregroundStyle(Color.campDockInk).frame(minWidth: 18, minHeight: 18)
                                            .background(Color.campAmber, in: Circle())
                                            .overlay { Circle().strokeBorder(Color.campRim, lineWidth: 1) }
                                    }
                            }.accessibilityLabel("Back to the meal")
                        }
                    }.padding(.vertical, 9)
                }
            }
            // The way back stays open while a photo is on its way; the rest waits for it.
            .disabled(busy)
        }.padding(.horizontal, 14).padding(.vertical, 6)
    }

    // MARK: The page of the entry

    private var entry: some View {
        JournalPage {
            BackChip(label: original != nil ? "Back to the result" : "Back", action: leave)
            Spacer()
            if original == nil, !draft.photos.isEmpty { HeroMood(state: session.hero) }
            if busy {
                ProgressView().tint(Color.campGold).accessibilityLabel("Adding the photo")
            } else if let receipt {
                // Coins for the first photo, as a coin.
                HStack(spacing: 4) {
                    CampIcon("coin").frame(width: 20, height: 20)
                    Text(verbatim: "+\(receipt)").font(.subheadline.bold())
                }
                .padding(.horizontal, 11).frame(minHeight: 36)
                .foregroundStyle(Color.campDockInk).campSticker(.campDock, radius: 18, edge: 2)
                .accessibilityElement(children: .ignore).accessibilityAddTraits(.isStaticText)
                .accessibilityLabel("+\(CampCalendar.coins(receipt)) for this meal")
            }
        } sheet: {
            VStack(spacing: 14) {
                if let photo { taped(photo) }
                if removed != nil { undo }
                strip
                if draft.room == 0 {
                    Text("Up to \(GameConfig.mealPhotos) photos per meal.").font(.caption)
                }
                if original != nil {
                    // The name the analysis gave is only a hint. Sent back, it would count as the person's word
                    // about what is in the dish.
                    TextField(
                        "Name of the dish", text: $draft.name,
                        prompt: Text(knownName.isEmpty ? .localized("Name of the dish") : knownName)
                            .foregroundStyle(Color.campInk.opacity(0.6))
                    ).campHeading(20).multilineTextAlignment(.center).submitLabel(.done).ruled()
                        // With a hint of its own the field would not say what it is for.
                        .accessibilityLabel("Name of the dish")
                }
                PortionBowls(value: $draft.portion)
                // The result asked about these, and it is out of sight here.
                if let open = original?.accepted?.summary.unclear, !open.isEmpty {
                    OpenQuestions(texts: open).frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack(alignment: .top, spacing: 8) {
                    CampIcon("pencil").frame(width: 24, height: 24)
                    TextField(
                        original == nil ? "Ingredients, sauce or portion size" : "For example, yogurt sauce",
                        text: $notes, axis: .vertical
                    ).lineLimit(1...4).focused($writing)
                }.ruled()
            }.frame(maxWidth: .infinity).disabled(busy)
        } actions: {
            CampButton(
                title: original == nil ? "Save and analyze" : "Send the update", primary: true,
                icon: StyleV1.icon("lens"), action: submit
            )
            .disabled(draft.photos.isEmpty || busy)
            // While a correction is analysed, the journal keeps the previous result.
            .accessibilityHint(
                original == nil
                    ? Text(verbatim: "") : Text("The journal shows the previous result until the update is ready."))
        }
    }

    /// The chosen photo as a print taped to the page, whole. Its corner holds what can be done with it.
    private func taped(_ photo: MealPhoto) -> some View {
        MealPicture(photo: photo, side: 420) { picture in
            picture.resizable().scaledToFit()
                .padding(8).background(Color.campCard)
                .overlay { Rectangle().strokeBorder(Color.campRim.opacity(0.45)) }
                .overlay(alignment: .top) {
                    Rectangle().fill(Color.campAmber.opacity(0.6)).frame(width: 74, height: 20)
                        .rotationEffect(.degrees(4)).offset(y: -10).accessibilityHidden(true)
                }
                .overlay(alignment: .topTrailing) {
                    Menu {
                        if !galleryOnly {
                            Button("Retake", systemImage: "camera") {
                                replacing = true
                                screen = .lens
                            }
                        }
                        Button("Replace from the library", systemImage: "photo.on.rectangle") {
                            openGallery(replace: true)
                        }
                        Button("Remove the photo", systemImage: "trash", role: .destructive, action: removePhoto)
                    } label: {
                        ChipFace(icon: "pencil", size: 40).padding(2).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Photo options").offset(x: 10, y: -6)
                }
                .rotationEffect(.degrees(-1.5))
        }
        .frame(maxWidth: .infinity).frame(height: 270).padding(.top, 8)
    }

    /// The other prints of the dish, and the ways to add one more.
    private var strip: some View {
        HStack(spacing: 10) {
            if draft.photos.count > 1 {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(draft.photos.indices, id: \.self) { index in
                            Button {
                                selected = index
                            } label: {
                                PhotoPrint(photo: draft.photos[index], size: 38).padding(4)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 7).strokeBorder(
                                            selected == index ? Color.campAmber : .clear, lineWidth: 2.5)
                                    }
                            }
                            .accessibilityLabel("Photo \(index + 1) of \(draft.photos.count)")
                            .accessibilityAddTraits(selected == index ? .isSelected : [])
                        }
                    }.padding(.vertical, 3).padding(.horizontal, 2)
                }.scrollIndicators(.hidden)
            } else {
                Spacer(minLength: 0)
            }
            if draft.room > 0 {
                if !galleryOnly {
                    add("camera", label: "Another photo of this meal") {
                        replacing = false
                        screen = .lens
                    }
                }
                add("gallery", label: galleryOnly ? "Another from the library" : "Photo library") { openGallery() }
            }
            if draft.photos.count <= 1 { Spacer(minLength: 0) }
        }
    }

    /// An empty place for one more print.
    private func add(_ icon: String, label: LocalizedStringResource, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            CampIcon(icon).frame(width: 26, height: 26).frame(width: 48, height: 48)
                .overlay {
                    RoundedRectangle(cornerRadius: 10).strokeBorder(
                        Color.campRim.opacity(0.7), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                }
                .overlay(alignment: .topTrailing) {
                    CampIcon("plus").frame(width: 18, height: 18).offset(x: 7, y: -7)
                }
                .padding(.top, 6).padding(.trailing, 6).contentShape(Rectangle())
        }.accessibilityLabel(label)
    }

    private var undo: some View {
        Button {
            guard let removed else { return }
            selected = min(removed.0, draft.photos.count)
            draft.photos.insert(removed.1, at: selected)
            self.removed = nil
            screen = page
        } label: {
            HStack(spacing: 6) {
                CampIcon("retry").frame(width: 20, height: 20)
                Text("Bring the photo back").font(.footnote.bold())
            }
            .padding(.horizontal, 12).frame(minHeight: 44).foregroundStyle(Color.campDockInk)
            .campSticker(.campDock, radius: 14, edge: 2)
        }.accessibilityLabel("Bring the photo back")
    }

    // MARK: The example gallery

    private var gallery: some View {
        JournalPage {
            BackChip(label: "Back to this meal") { screen = galleryBack }
            Spacer()
        } sheet: {
            VStack(spacing: 14) {
                Text(
                    replacing
                        ? "Pick one photo"
                        : draft.photos.isEmpty ? "Pick photos of one meal" : "Another photo of this meal"
                ).campHeading(17)
                LazyVGrid(columns: [.init(.flexible(), spacing: 14), .init(.flexible())], spacing: 16) {
                    ForEach(Array(StoryDesign.current.dishes.enumerated()), id: \.element.key) { place, dish in
                        // The entry takes only as many photos as it has room for.
                        let blocked = !replacing && !choices.contains(dish.key) && choices.count >= draft.room
                        let index = choices.firstIndex(of: dish.key)
                        Button {
                            if replacing {
                                choices = [dish.key]
                            } else if choices.contains(dish.key) {
                                choices.removeAll { $0 == dish.key }
                            } else if choices.count < draft.room {
                                choices.append(dish.key)
                            }
                        } label: {
                            // A print with its name written under the picture.
                            VStack(spacing: 5) {
                                DishPhoto(photo: .example(dish.key)).aspectRatio(1, contentMode: .fit)
                                Text(dish.label).font(.footnote.weight(.bold)).lineLimit(1)
                            }
                            .padding(7).background(Color.campCard)
                            .overlay {
                                Rectangle().strokeBorder(
                                    index == nil ? Color.campRim.opacity(0.4) : Color.campAmber,
                                    lineWidth: index == nil ? 1 : 3)
                            }
                            .overlay(alignment: .topTrailing) {
                                if let index {
                                    Text(String(replacing ? selected + 1 : draft.photos.count + index + 1))
                                        .font(.caption.bold()).foregroundStyle(Color.campDockInk)
                                        .frame(width: 26, height: 26).background(Color.campAmber, in: Circle())
                                        .overlay { Circle().strokeBorder(Color.campRim, lineWidth: 1.5) }
                                        .offset(x: 8, y: -8)
                                }
                            }
                            .rotationEffect(.degrees(place.isMultiple(of: 2) ? -1.2 : 1.2))
                        }
                        .accessibilityLabel("Choose a photo: \(dish.label)")
                        .accessibilityAddTraits(index == nil ? [] : .isSelected)
                        .disabled(blocked).opacity(blocked ? 0.45 : 1)
                    }
                }.padding(.top, 4)
            }.frame(maxWidth: .infinity)
        } actions: {
            CampButton(
                title: replacing
                    ? "Replace the photo" : choices.isEmpty ? "Add photos" : "Add photos · \(choices.count)",
                primary: true
            ) { attach(choices.map { MealPhoto(id: UUID(), demoKey: $0) }, over: target) }
            .disabled(choices.isEmpty)
        }
    }
    /// The name the dish already has: from its example or from the analysis.
    private var knownName: String { draft.exampleName ?? original?.accepted?.evidence.dishName ?? "" }

    private func openGallery(replace: Bool = false) {
        replacing = replace
        guard session.examples else { return pick() }
        choices = []
        galleryBack = screen
        screen = .gallery
    }
    /// The person's own photos come from the gallery of the phone.
    private func pick() {
        #if DEBUG
            // UI tests cannot drive the system gallery: the named example arrives as if it was picked there.
            if let key = ProcessInfo.processInfo.environment["CHEWY_STORY_PICK"] {
                let place = target
                let file = UIImage(named: "dish-" + key)?.jpegData(compressionQuality: 0.9)
                Task { await store([{ file }], over: place) }
                return
            }
        #endif
        picked = []
        picking = true
    }
    private func shoot() {
        let place = target
        guard !session.examples else {
            return attach([MealPhoto(id: UUID(), demoKey: example.demoKey)], over: place)
        }
        guard let feed, !busy else { return }
        busy = true
        Task {
            guard let file = await feed.shoot() else {
                busy = false
                if !closed { problem = .shot }
                return
            }
            await store([{ file }], over: place)
        }
    }
    /// Files from the camera or the gallery become photos of this entry.
    /// `place` is the photo they were meant to replace when the person asked for them.
    private func store(_ files: [() async -> Data?], over place: Int?) async {
        busy = true
        var photos: [MealPhoto] = []
        for file in files {
            if let file = await file(), let photo = await session.addPhoto(file) { photos.append(photo) }
        }
        busy = false
        guard !closed else { return }
        if photos.count < files.count { problem = .file }
        attach(photos, over: place)
    }
    private func attach(_ added: [MealPhoto], over place: Int?) {
        guard !added.isEmpty, !closed else { return }
        if original == nil, session.dropEmptyLeftover() {
            // The words were about the dish of that day.
            draft = MealInput()
            notes = ""
        }
        var next = draft
        var position = next.photos.count
        if let place, next.photos.indices.contains(place) {
            position = place
            next.photos[position] = added[0]
        } else {
            guard next.room > 0 else { return }
            next.photos.append(contentsOf: added.prefix(next.room))
        }
        if original == nil && session.save.draft == nil {
            guard let coins = session.startDraft(next) else { return }
            receipt = coins
        } else {
            receipt = nil
        }
        session.reactToPhoto()
        draft = next
        selected = position
        screen = page
        removed = nil
        replacing = false
    }
    private func removePhoto() {
        guard draft.photos.indices.contains(selected) else { return }
        removed = (selected, draft.photos.remove(at: selected))
        selected = max(0, min(selected, draft.photos.count - 1))
        if draft.photos.isEmpty { screen = original == nil ? .lens : .correction }
    }
    private func keepNotes() {
        let kept = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if draft.notes != kept { draft.notes = kept }
    }
    private func submit() {
        keepNotes()
        guard original.map({ session.revise($0.id, with: draft) }) ?? session.submitDraft(draft) else { return }
        closed = true
        session.closeCamera()
        onExit()
    }
    private func exit() {
        if original == nil { session.discardDraft() }
        closed = true
        session.closeCamera()
        onExit()
    }
    private func leave() {
        writing = false
        if shooting && (original != nil || !draft.photos.isEmpty) {
            replacing = false
            screen = page
        } else if original == nil && draft.photos.isEmpty && notes.isEmpty {
            exit()
        } else {
            exiting = true
        }
    }
}

private struct Finder: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let length = rect.width * 0.15
        for (x, dx) in [(rect.minX, 1.0), (rect.maxX, -1.0)] {
            for (y, dy) in [(rect.minY, 1.0), (rect.maxY, -1.0)] {
                p.move(to: CGPoint(x: x + dx * length, y: y))
                p.addQuadCurve(to: CGPoint(x: x + dx * 3, y: y + dy * 3), control: CGPoint(x: x, y: y))
                p.addLine(to: CGPoint(x: x, y: y + dy * length))
            }
        }
        return p
    }
}
/// The portion as three bowls. The chosen one stands on its mat, with its name.
private struct PortionBowls: View {
    @Binding var value: Portion
    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(Portion.allCases, id: \.self) { portion in
                let chosen = portion == value
                Button {
                    value = portion
                } label: {
                    VStack(spacing: 1) {
                        CampIcon(portion.bowl).frame(width: 42, height: 42)
                        Text(portion.name).font(.caption2.weight(.bold)).opacity(chosen ? 1 : 0)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 5)
                    .background(chosen ? Color.campSage : .clear, in: RoundedRectangle(cornerRadius: 14))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14).strokeBorder(
                            Color.campRim.opacity(chosen ? 0.5 : 0), lineWidth: 1.2)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Portion: \(portion.name.lowercased())")
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }
}

extension View {
    /// A line of the page to write on.
    fileprivate func ruled() -> some View {
        padding(.vertical, 6).overlay(alignment: .bottom) {
            Rectangle().fill(Color.campRim.opacity(0.35)).frame(height: 1.5)
        }
    }
}
