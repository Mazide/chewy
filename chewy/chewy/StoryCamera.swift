import AVFoundation
import PhotosUI
import SwiftUI

private enum PhotoScreen { case lens, tray, gallery, correction }
/// Why a photo did not join the entry.
private enum PhotoProblem {
    case shot, file
    var title: String { self == .shot ? "Не получилось сделать снимок" : "Не удалось добавить снимок" }
    var hint: String { self == .shot ? "Попробуй ещё раз." : "Попробуй другой снимок." }
}

struct StoryCamera: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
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
    @State private var details = false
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
        _screen = State(initialValue: .correction)
    }
    /// Continues the entry that was open when the app closed, if there is one.
    init(continuing saved: MealDraft?, onExit: @escaping () -> Void) {
        self.onExit = onExit
        _draft = State(initialValue: saved?.input ?? MealInput())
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
    private var dark: Bool { [.tray, .lens].contains(screen) }
    var body: some View {
        ZStack {
            (dark ? Color.campDark : Color.campPaper).ignoresSafeArea()
            if shooting && !galleryOnly {
                GeometryReader { geo in
                    Group {
                        if session.examples { DishPhoto(photo: example) } else if let feed { CameraPreview(feed: feed) }
                    }.frame(width: geo.size.width, height: geo.size.height)
                    LinearGradient(
                        colors: [.black.opacity(0.56), .clear, .black.opacity(0.65)], startPoint: .top,
                        endPoint: .bottom)
                }.ignoresSafeArea()
            }
            switch screen {
            case .gallery: gallery
            case .correction: correction
            default: camera
            }
        }
        .foregroundStyle(dark ? Color.campCard : Color.campInk)
        .buttonStyle(.plain)
        .sheet(isPresented: $details) {
            MealDetails(draft: draft) { result in
                draft = result
                details = false
            }
            .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
        }
        .alert(original == nil ? "Выйти из записи?" : "Отменить изменения?", isPresented: $exiting) {
            if original == nil && !draft.photos.isEmpty { Button("Сохранить и разобрать", action: submit) }
            Button("Продолжить", role: .cancel) {}
            Button("Выйти", role: .destructive, action: exit)
        } message: {
            Text(
                original == nil
                    ? "Снимки этой записи ещё не отправлены на разбор." : "Прежний разбор останется в дневнике.")
        }
        .alert(
            problem?.title ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } }),
            presenting: problem
        ) { _ in
            Button("Понятно") {}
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
    }

    private var camera: some View {
        VStack(spacing: 9) {
            HStack(spacing: 12) {
                BackChip(label: original != nil ? "К уточнению" : "Назад", action: leave)
                Text(
                    shooting
                        ? (draft.photos.isEmpty ? "Добавить еду" : "Ещё фото этого блюда")
                        : draft.photos.count > 1 ? "Фото \(selected+1) из \(draft.photos.count)" : "Перед отправкой"
                ).font(.headline)
                Spacer()
                if busy {
                    ProgressView().tint(Color.campGold).accessibilityLabel("Добавляем снимок")
                } else if let receipt, !shooting {
                    Text("+\(CampCalendar.coins(receipt))").font(.subheadline.bold()).foregroundStyle(Color.campGold)
                        .accessibilityLabel("+\(CampCalendar.coins(receipt)) за запись")
                }
            }
            if !shooting, !draft.photos.isEmpty {
                HeroMood(state: session.hero).frame(maxWidth: .infinity, alignment: .trailing)
            }
            Group {
            if shooting {
                Spacer()
                if galleryOnly {
                    VStack(spacing: 10) {
                        Art("icon-gallery").frame(width: 60, height: 60)
                        Text("Камера недоступна").campHeading()
                        Text("Выбери один или несколько снимков этого блюда.").multilineTextAlignment(.center)
                        CampButton(title: "Выбрать из галереи", primary: true) { openGallery() }
                    }.padding(18).foregroundStyle(Color.campInk).campPanel()
                } else {
                    Finder().stroke(Color.campGold, style: StrokeStyle(lineWidth: 2.5, lineCap: .round)).aspectRatio(
                        1, contentMode: .fit
                    ).padding(.horizontal, 34).accessibilityHidden(true)
                }
                Spacer()
            } else {
                GeometryReader { geo in
                    MealPicture(photo: photo, side: max(geo.size.width, geo.size.height)) {
                        $0.resizable().scaledToFit()
                    }
                        .clipShape(RoundedRectangle(cornerRadius: CampRadius.medium))
                        .overlay(alignment: .topTrailing) {
                            Menu {
                                if !galleryOnly {
                                    Button("Переснять", systemImage: "camera") {
                                        replacing = true
                                        screen = .lens
                                    }
                                }
                                Button("Заменить из галереи", systemImage: "photo.on.rectangle") {
                                    openGallery(replace: true)
                                }
                                Button("Убрать фото", systemImage: "trash", role: .destructive, action: removePhoto)
                            } label: {
                                Image(systemName: "ellipsis").font(.system(size: 17, weight: .semibold))
                                    .frame(width: 44, height: 44).background(.black.opacity(0.45), in: Circle())
                                    .padding(8)
                            }.accessibilityLabel("Действия со снимком")
                        }
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            if let removed {
                Button("Вернуть снимок") {
                    selected = min(removed.0, draft.photos.count)
                    draft.photos.insert(removed.1, at: selected)
                    self.removed = nil
                    screen = .tray
                }.font(.subheadline.bold()).padding(8)
            }
            VStack(spacing: 9) {
                if !shooting {
                    HStack {
                    ScrollView(.horizontal) {
                        HStack {
                            ForEach(draft.photos.indices, id: \.self) { index in
                                Button {
                                    selected = index
                                } label: {
                                    PhotoPrint(photo: draft.photos[index], size: 44)
                                        .overlay(alignment: .bottomTrailing) {
                                            Text("\(index+1)").font(.caption2.bold()).foregroundStyle(Color.campInk)
                                                .padding(2).background(Color.campGold)
                                        }
                                        .padding(3).overlay(
                                            RoundedRectangle(cornerRadius: CampRadius.small).stroke(
                                                selected == index ? Color.campGold : .clear, lineWidth: 2))
                                }.accessibilityLabel("Фото \(index+1) из \(draft.photos.count)")
                            }
                        }.padding(2)
                    }
                        if draft.room > 0 { tool("Галерея", "icon-gallery") { openGallery() } }
                        tool("Детали", StyleV1.icon("notes")) { details = true }
                    }
                    if draft.room == 0 {
                        Text("В одной записи до \(GameConfig.mealPhotos) снимков.").font(.caption)
                    }
                    if !draft.notes.isEmpty { Text(draft.notes).font(.caption).lineLimit(2) }
                    HStack {
                        if draft.room == 0 {
                            EmptyView()
                        } else if galleryOnly {
                            tool("Ещё из галереи", "icon-gallery") { openGallery() }
                        } else {
                            tool("Ещё фото этого блюда", StyleV1.icon("camera")) {
                                replacing = false
                                screen = .lens
                            }
                        }
                        Button {
                            if original == nil { submit() } else { screen = .correction }
                        } label: {
                            Text(original == nil ? "Сохранить и разобрать  →" : "К уточнению").font(.subheadline.bold())
                                .frame(maxWidth: .infinity, minHeight: 50).campPanel(Color.campGold).foregroundStyle(
                                    Color.campInk)
                        }.accessibilityLabel(original == nil ? "Сохранить и разобрать" : "К уточнению")
                    }
                } else if !galleryOnly {
                    HStack {
                        tool("Галерея", "icon-gallery") { openGallery(replace: replacing) }
                        Spacer()
                        Button(action: shoot) {
                            VStack {
                                Art(StyleV1.icon("camera")).padding(12).frame(width: 61, height: 61).background(
                                    Color.campGold, in: Circle()
                                ).overlay(Circle().strokeBorder(Color.campPine, lineWidth: 3))
                                Text(draft.photos.isEmpty ? "Снять блюдо" : "Снять кадр").font(.caption.bold())
                            }
                        }.disabled(!(session.examples || feed != nil))
                        Spacer()
                        if draft.photos.isEmpty {
                            tool("Детали", StyleV1.icon("notes")) { details = true }
                        } else {
                            tool("К записи", StyleV1.icon("notes")) {
                                replacing = false
                                screen = .tray
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 9)
            }
            // The way back stays open while a photo is on its way; the rest waits for it.
            .disabled(busy)
        }.padding(.horizontal, 14).padding(.vertical, 6)
    }

    private func tool(_ title: String, _ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Art(icon).frame(width: 26, height: 26)
                Text(title).font(.caption2.bold()).multilineTextAlignment(.center)
            }.padding(.horizontal, 4).frame(minWidth: 44, minHeight: 44)
        }
    }

    private var gallery: some View {
        VStack(spacing: 12) {
            PageHeader(
                title: replacing ? "Замена снимка" : "Галерея",
                subtitle: replacing
                    ? "Выбери один кадр" : draft.photos.isEmpty ? "Выбери фото одного блюда" : "Ещё фото этого блюда",
                backLabel: "Назад к записи"
            ) { screen = galleryBack }
            ScrollView {
                LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 10) {
                    ForEach(StoryDesign.current.dishes, id: \.key) { dish in
                        // The entry takes only as many photos as it has room for.
                        let blocked = !replacing && !choices.contains(dish.key) && choices.count >= draft.room
                        Button {
                            if replacing {
                                choices = [dish.key]
                            } else if choices.contains(dish.key) {
                                choices.removeAll { $0 == dish.key }
                            } else if choices.count < draft.room {
                                choices.append(dish.key)
                            }
                        } label: {
                            ZStack(alignment: .bottomLeading) {
                                DishPhoto(photo: .example(dish.key)).aspectRatio(1, contentMode: .fit)
                                LinearGradient(
                                    colors: [.clear, .black.opacity(0.72)], startPoint: .center, endPoint: .bottom)
                                Text(dish.label).font(.subheadline.bold()).foregroundStyle(.white).padding(9)
                            }.clipShape(RoundedRectangle(cornerRadius: CampRadius.medium))
                                .overlay(alignment: .topTrailing) {
                                    let index = choices.firstIndex(of: dish.key)
                                    Text(
                                        index.map { String(replacing ? selected + 1 : draft.photos.count + $0 + 1) }
                                            ?? ""
                                    )
                                    .font(.caption.bold()).foregroundStyle(.white).frame(width: 24, height: 24)
                                    .background(index == nil ? .black.opacity(0.2) : Color.campPine, in: Circle())
                                    .overlay(Circle().stroke(.white)).padding(6)
                                }
                        }.accessibilityLabel("Выбрать фото: \(dish.label)")
                            .accessibilityAddTraits(choices.contains(dish.key) ? .isSelected : [])
                            .disabled(blocked).opacity(blocked ? 0.45 : 1)
                    }
                }.padding(.horizontal, 15)
            }
            CampButton(
                title: replacing
                    ? "Заменить снимок" : choices.isEmpty ? "Добавить фото" : "Добавить фото · \(choices.count)",
                primary: true
            ) { attach(choices.map { MealPhoto(id: UUID(), demoKey: $0) }, over: target) }
            .disabled(choices.isEmpty).padding(.horizontal, 15)
        }.padding(.bottom, 5)
    }
    private var correction: some View {
        VStack {
            PageHeader(title: "Уточнить блюдо", backLabel: "К разбору") { exiting = true }
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Button {
                        selected = 0
                        if draft.photos.isEmpty { openGallery() } else { screen = .tray }
                    } label: {
                        HStack {
                            if !draft.photos.isEmpty { PhotoPrint(photo: draft.photos.first) }
                            Text("Снимки · \(draft.photos.count)").bold()
                            Spacer()
                            Text("Изменить ›")
                        }.padding().campPanel()
                    }
                    Text("Название блюда").bold()
                    TextField("Название блюда", text: $draft.name).padding().campPanel()
                    PortionPicker(value: $draft.portion)
                    Text("Что уточнить?").bold()
                    TextField("Например, соус с йогуртом", text: $draft.notes, axis: .vertical).lineLimit(2...5)
                        .padding().campPanel()
                    Text("Пока идёт уточнение, в дневнике виден прежний разбор.").font(.footnote)
                }.padding()
            }
            CampButton(title: "Отправить уточнение", primary: true, action: submit)
                .disabled(
                    draft.photos.isEmpty || busy
                        || (!knownName.isEmpty && draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                )
                .padding(.horizontal)
        }.onAppear { if draft.name.isEmpty { draft.name = knownName } }
    }
    /// The name the dish already has: from its example or from the analysis.
    /// A dish nobody has named yet is sent without a name, and the analysis suggests one.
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
        screen = .tray
        removed = nil
        replacing = false
    }
    private func removePhoto() {
        guard draft.photos.indices.contains(selected) else { return }
        removed = (selected, draft.photos.remove(at: selected))
        selected = max(0, min(selected, draft.photos.count - 1))
        if draft.photos.isEmpty { screen = original == nil ? .lens : .correction }
    }
    private func submit() {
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
        if original != nil {
            screen = .correction
            return
        }
        if shooting && !draft.photos.isEmpty {
            replacing = false
            screen = .tray
        } else if draft.photos.isEmpty && draft.notes.isEmpty {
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
private struct PortionPicker: View {
    @Binding var value: Portion
    var body: some View {
        VStack(alignment: .leading) {
            Text("Порция").bold()
            Picker("Порция", selection: $value) {
                ForEach(Portion.allCases, id: \.self) { Text($0.name).tag($0) }
            }.pickerStyle(.segmented)
        }
    }
}
private struct MealDetails: View {
    @Environment(\.dismiss) private var dismiss
    @State var draft: MealInput
    let done: (MealInput) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Детали записи").campHeading()
                Spacer()
                BackChip(label: "Закрыть", close: true) { dismiss() }
            }
            PortionPicker(value: $draft.portion)
            TextField("Состав, соус или размер порции", text: $draft.notes, axis: .vertical).lineLimit(2...5).padding()
                .campPanel()
            CampButton(title: "Готово", primary: true) { done(draft) }
            Spacer(minLength: 0)
        }.padding(20).padding(.top, 14).frame(maxWidth: .infinity).background(Color.campPaper)
    }
}
