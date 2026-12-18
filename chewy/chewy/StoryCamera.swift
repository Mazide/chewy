import AVFoundation
import SwiftUI

private enum PhotoScreen { case lens, tray, gallery, correction }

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
    private var photo: String {
        draft.photos.indices.contains(selected) ? draft.photos[selected].demoKey : draft.cover
    }
    private var galleryOnly: Bool {
        #if DEBUG
            if ProcessInfo.processInfo.environment["CHEWY_STORY_CAMERA"] == "denied" { return true }
        #endif
        let access = AVCaptureDevice.authorizationStatus(for: .video)
        return access == .denied || access == .restricted
    }
    private var shooting: Bool { screen == .lens }
    private var dark: Bool { [.tray, .lens].contains(screen) }
    var body: some View {
        ZStack {
            (dark ? Color.campDark : Color.campPaper).ignoresSafeArea()
            if shooting && !galleryOnly {
                GeometryReader { geo in
                    DishPhoto(key: replacing ? photo : draft.cover).frame(
                        width: geo.size.width, height: geo.size.height)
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
        // A new entry survives closing the app with everything added so far.
        .onChange(of: draft) { if original == nil { session.updateDraft(draft) } }
    }

    private var camera: some View {
        VStack(spacing: 9) {
            HStack(spacing: 12) {
                BackChip(label: original != nil ? "К уточнению" : "Назад", dark: true, action: leave)
                Text(
                    shooting
                        ? (draft.photos.isEmpty ? "Добавить еду" : "Ещё фото этого блюда")
                        : draft.photos.count > 1 ? "Фото \(selected+1) из \(draft.photos.count)" : "Перед отправкой"
                ).font(.headline)
                Spacer()
                if let receipt, !shooting {
                    Text("+\(CampCalendar.coins(receipt))").font(.subheadline.bold()).foregroundStyle(Color.campGold)
                        .accessibilityLabel("+\(CampCalendar.coins(receipt)) за запись")
                }
            }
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
                    Image(decorative: "dish-" + photo).resizable().scaledToFit()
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
                                    PhotoPrint(key: draft.photos[index].demoKey, size: 44)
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
                        tool("Галерея", "icon-gallery") { openGallery() }
                        tool("Детали", "icon-notes") { details = true }
                    }
                    if !draft.notes.isEmpty { Text(draft.notes).font(.caption).lineLimit(2) }
                    HStack {
                        if galleryOnly {
                            tool("Ещё из галереи", "icon-gallery") { openGallery() }
                        } else {
                            tool("Ещё фото этого блюда", "icon-camera") {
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
                        }
                    }
                } else if !galleryOnly {
                    HStack {
                        tool("Галерея", "icon-gallery") { openGallery(replace: replacing) }
                        Spacer()
                        Button {
                            attach([replacing ? photo : draft.cover])
                        } label: {
                            VStack {
                                Art("icon-camera").padding(12).frame(width: 61, height: 61).background(
                                    Color.campGold, in: Circle()
                                ).overlay(Circle().strokeBorder(Color.campPine, lineWidth: 3))
                                Text(draft.photos.isEmpty ? "Снять блюдо" : "Снять кадр").font(.caption.bold())
                            }
                        }
                        Spacer()
                        if draft.photos.isEmpty {
                            tool("Детали", "icon-notes") { details = true }
                        } else {
                            tool("К записи", "icon-notes") {
                                replacing = false
                                screen = .tray
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 9)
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
                        Button {
                            if replacing {
                                choices = [dish.key]
                            } else if choices.contains(dish.key) {
                                choices.removeAll { $0 == dish.key }
                            } else {
                                choices.append(dish.key)
                            }
                        } label: {
                            ZStack(alignment: .bottomLeading) {
                                DishPhoto(key: dish.key).aspectRatio(1, contentMode: .fit)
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
                    }
                }.padding(.horizontal, 15)
            }
            CampButton(
                title: replacing
                    ? "Заменить снимок" : choices.isEmpty ? "Добавить фото" : "Добавить фото · \(choices.count)",
                primary: true
            ) { attach(choices) }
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
                            if !draft.photos.isEmpty { PhotoPrint(key: draft.cover) }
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
                .disabled(draft.photos.isEmpty || draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .padding(.horizontal)
        }.onAppear { if draft.name.isEmpty { draft.name = draft.title } }
    }

    private func openGallery(replace: Bool = false) {
        replacing = replace
        choices = []
        galleryBack = screen
        screen = .gallery
    }
    private func attach(_ keys: [String]) {
        guard !keys.isEmpty else { return }
        let added = keys.map { MealPhoto(id: UUID(), demoKey: $0) }
        var next = draft
        var position = next.photos.count
        if replacing, next.photos.indices.contains(selected) {
            position = selected
            next.photos[position] = added[0]
        } else {
            next.photos.append(contentsOf: added)
        }
        if original == nil && session.save.draft == nil {
            guard let coins = session.startDraft(next) else { return }
            receipt = coins
        } else {
            receipt = nil
        }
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
        onExit()
    }
    private func exit() {
        if original == nil { session.discardDraft() }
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
