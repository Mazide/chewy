import AVFoundation
import SwiftUI

private enum PhotoScreen { case lens, tray, inspect, gallery, correction }

struct StoryCamera: View {
    @Environment(CampSession.self) private var session
    @Environment(CampNavigation.self) private var nav
    var original: CampRecord?
    let onExit: () -> Void
    @State private var screen: PhotoScreen
    @State private var draft: MealDraft
    @State private var galleryBack: PhotoScreen = .lens
    @State private var selected = 0
    @State private var choices: [String] = []
    @State private var replacing = false
    @State private var receipt: Int?
    @State private var created = Date()
    @State private var entryDay = CampCalendar.key(.now)
    @State private var showReceipt = false
    @State private var entryID = UUID()
    @State private var details = false
    @State private var exiting = false
    @State private var removed: (Int, String)?
    init(original: CampRecord? = nil, onExit: @escaping () -> Void) {
        self.original = original
        self.onExit = onExit
        _draft = State(initialValue: original?.submitted ?? MealDraft())
        _screen = State(initialValue: original == nil ? .lens : .correction)
    }
    private var photo: String { draft.photos.indices.contains(selected) ? draft.photos[selected] : draft.cover }
    private var galleryOnly: Bool {
        #if DEBUG
            if ProcessInfo.processInfo.environment["CHEWY_STORY_CAMERA"] == "denied" { return true }
        #endif
        let access = AVCaptureDevice.authorizationStatus(for: .video)
        return access == .denied || access == .restricted
    }
    private var shooting: Bool { screen == .lens }
    private var dark: Bool { [.tray, .lens, .inspect].contains(screen) }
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
            Button("Выйти", role: .destructive, action: onExit)
        } message: {
            Text(
                original == nil
                    ? "Снимки этой записи ещё не отправлены на разбор." : "Прежний разбор останется в дневнике.")
        }
    }

    private var camera: some View {
        VStack(spacing: 9) {
            HStack {
                Button {
                    leave()
                } label: {
                    Image(systemName: "arrow.left").frame(width: 44, height: 44).background(
                        .black.opacity(0.35), in: Circle())
                }.accessibilityLabel(original != nil ? "К уточнению" : "Назад")
                VStack(alignment: .leading) {
                    Text(
                        screen == .inspect
                            ? "Фото \(selected+1) из \(draft.photos.count)"
                            : shooting
                                ? (draft.photos.isEmpty ? "Добавить еду" : "Ещё фото этого блюда") : "Перед отправкой"
                    ).font(.headline)
                    if screen == .inspect && draft.photos.count > 1 {
                        Text(selected == 0 ? "Обложка записи" : "Дополнительный снимок").font(.caption)
                    }
                }
                Spacer()
                if screen != .inspect { WalletChip(compact: true) }
            }
            if let receipt, !shooting, screen != .inspect {
                HStack {
                    if showReceipt {
                        VStack(alignment: .leading) {
                            Text("+\(CampCalendar.coins(receipt)) за запись").bold()
                            Text("×\(session.multiplierText) за регулярность")
                        }.font(.caption)
                    }
                    Spacer()
                    Text(
                        session.campHour < 6 || session.campHour >= 21
                            ? "☾  До утра…"
                            : Date.now.timeIntervalSince(created) < 60 ? "♥  Ура, ты здесь!" : "♪  Хорошо у костра."
                    ).font(.caption.bold()).foregroundStyle(Color(red: 0.46, green: 0.21, blue: 0.17)).padding(7)
                        .campPanel(radius: 14)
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
                if screen == .inspect {
                    HStack {
                        if !galleryOnly {
                            tool("Переснять", "icon-camera") {
                                replacing = true
                                screen = .lens
                            }
                        }
                        tool("Заменить из галереи", "icon-gallery") { openGallery(replace: true) }
                        tool("Убрать фото", "icon-notes", removePhoto)
                    }
                }
                GeometryReader { geo in
                    Image(decorative: "dish-" + photo).resizable().scaledToFit()
                        .border(Color.campGold, width: 2).frame(width: geo.size.width, height: geo.size.height)
                }
            }
            if let removed {
                Button("Вернуть снимок") {
                    selected = min(removed.0, draft.photos.count)
                    draft.photos.insert(removed.1, at: selected)
                    self.removed = nil
                    screen = .inspect
                }.font(.subheadline.bold()).padding(8)
            }
            VStack(spacing: 9) {
                if !shooting {
                    HStack {
                        Text("Одна запись").font(.subheadline.bold())
                        Text("\(draft.photos.count) фото").font(.caption)
                        Spacer()
                        tool("Галерея", "icon-gallery") { openGallery() }
                        tool("Детали", "icon-notes") { details = true }
                    }
                    ScrollView(.horizontal) {
                        HStack {
                            ForEach(draft.photos.indices, id: \.self) { index in
                                Button {
                                    selected = index
                                    screen = .inspect
                                } label: {
                                    PhotoPrint(key: draft.photos[index], size: 44)
                                        .overlay(alignment: .bottomTrailing) {
                                            Text("\(index+1)").font(.caption2.bold()).foregroundStyle(Color.campInk)
                                                .padding(2).background(Color.campGold)
                                        }
                                        .padding(3).overlay(
                                            RoundedRectangle(cornerRadius: 5).stroke(
                                                selected == index ? Color.campGold : .clear))
                                }.accessibilityLabel("Фото \(index+1) из \(draft.photos.count)")
                            }
                        }.padding(2)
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
                                .frame(maxWidth: .infinity, minHeight: 49).campPanel(Color.campGold).foregroundStyle(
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
            .padding(9).background(shooting ? .clear : Color.campDark, in: RoundedRectangle(cornerRadius: 12))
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
                            }.clipShape(RoundedRectangle(cornerRadius: 12))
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
                        if draft.photos.isEmpty { openGallery() } else { screen = .inspect }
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
        if original == nil && receipt == nil {
            let date = Date.now
            guard let amount = session.startEntry(at: date) else { return }
            receipt = amount
            created = date
            entryDay = CampCalendar.key(date)
            showReceipt = true
        } else {
            showReceipt = false
        }
        if replacing, draft.photos.indices.contains(selected) {
            draft.photos[selected] = keys[0]
            screen = .inspect
        } else {
            selected = draft.photos.count
            draft.photos.append(contentsOf: keys)
            screen = original == nil ? .tray : .inspect
        }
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
        guard
            session.submit(
                id: original?.id ?? entryID, created: original?.created ?? created, day: original?.day ?? entryDay,
                draft: draft, revision: original != nil)
        else { return }
        onExit()
    }
    private func leave() {
        if original != nil {
            screen = .correction
            return
        }
        if screen == .inspect || (shooting && !draft.photos.isEmpty) {
            replacing = false
            screen = .tray
        } else if draft.photos.isEmpty && draft.notes.isEmpty {
            onExit()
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
    @Binding var value: Int
    var body: some View {
        VStack(alignment: .leading) {
            Text("Порция").bold()
            Picker("Порция", selection: $value) {
                ForEach(Array(["Небольшая", "Обычная", "Большая"].enumerated()), id: \.offset) { index, name in
                    Text(name).tag(index)
                }
            }.pickerStyle(.segmented)
        }
    }
}
private struct MealDetails: View {
    @Environment(\.dismiss) private var dismiss
    @State var draft: MealDraft
    let done: (MealDraft) -> Void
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
