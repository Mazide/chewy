import SwiftUI

extension Color {
    static let campPaper = Color(red: 0.966, green: 0.932, blue: 0.839)
    static let campCard = Color(red: 1, green: 0.969, blue: 0.874)
    static let campPine = Color(red: 0.145, green: 0.306, blue: 0.239)
    static let campInk = Color(red: 0.22, green: 0.196, blue: 0.137)
    static let campLine = Color(red: 0.80, green: 0.75, blue: 0.62)
    static let campGold = Color(red: 0.96, green: 0.87, blue: 0.64)
    static let campDark = Color(red: 0.11, green: 0.195, blue: 0.16)
    /// Selected tab, tile or chip.
    static let campSage = Color(red: 0.87, green: 0.88, blue: 0.69)
    static let campNight = Color(red: 0.14, green: 0.24, blue: 0.29)
    // The camp menu and what is written over the sky, from the Storybook camp.
    static let campDock = Color(red: 1, green: 0.953, blue: 0.839)
    static let campDockInk = Color(red: 0.145, green: 0.243, blue: 0.196)
    static let campRim = Color(red: 0.408, green: 0.282, blue: 0.176)
    static let campAmber = Color(red: 1, green: 0.733, blue: 0.345)
    static let campSkyText = Color(red: 1, green: 0.961, blue: 0.843)
    static let campSkyShade = Color(red: 0.094, green: 0.161, blue: 0.11)
}

/// Three corner radii for the whole app: chips, controls and cards, sheets.
enum CampRadius {
    static let small: CGFloat = 8
    static let medium: CGFloat = 12
    static let large: CGFloat = 16
}

extension View {
    func campPanel(_ fill: Color = Color.campCard, radius: CGFloat = CampRadius.medium) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: radius))
            .overlay {
                RoundedRectangle(cornerRadius: radius).strokeBorder(Color.campLine.opacity(0.85), lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
    /// The heavy rounded letters of the camp, in the text style nearest to the size.
    func campHeading(_ size: CGFloat = 23) -> some View {
        let style: Font.TextStyle =
            size >= 27 ? .title : size >= 21 ? .title2 : size >= 19 ? .title3 : size >= 16
            ? .headline : size >= 14 ? .subheadline : .footnote
        return font(.system(style, design: .rounded, weight: .heavy))
    }
}

/// A control gives way a little under the finger, like a card button.
struct CampPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.offset(y: configuration.isPressed ? 2 : 0)
    }
}

struct CampButton: View {
    let title: String
    var primary = false
    var icon: String? = nil
    var height: CGFloat = 47
    var action: () -> Void
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        // The main action of a screen is the amber of the camera in the camp menu; the rest are its cream.
        Button(action: action) {
            HStack(spacing: 7) {
                if let icon { Art(icon).frame(width: 26, height: 26) }
                Text(title).font(.subheadline.bold()).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: height)
            .foregroundStyle(Color.campDockInk.opacity(enabled ? 1 : 0.45))
            .campSticker(
                enabled ? (primary ? Color.campAmber : Color.campDock) : Color.campPaper, edge: enabled ? 3 : 1)
        }.buttonStyle(CampPress())
    }
}
struct BackChip: View {
    var label = "Назад"
    var close = false
    let action: () -> Void
    var body: some View { CampChip(icon: close ? "close" : "back", label: label, action: action) }
}
struct PageHeader: View {
    let title: String
    var subtitle: String? = nil
    var backLabel = "В лагерь"
    var wallet = false
    var action: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            BackChip(label: backLabel, action: action)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).campHeading(22)
                if let subtitle { Text(subtitle).font(.caption) }
            }
            Spacer()
            if wallet { WalletChip() }
        }.padding(.horizontal, 16).padding(.vertical, 7)
    }
}
struct WalletChip: View {
    @Environment(CampSession.self) private var session
    /// Over the camp: a pill with a coin, as the Storybook camp draws it.
    var coin = false
    @State private var explain = false
    var body: some View {
        Button {
            explain = true
        } label: {
            if coin {
                HStack(spacing: 6) {
                    // A dark edge, a bright rim and a groove around the face of the coin.
                    Circle().fill(Color(red: 0.933, green: 0.698, blue: 0.286))
                        .padding(1).background(Color(red: 0.796, green: 0.514, blue: 0.176), in: Circle())
                        .padding(2).background(Color(red: 1, green: 0.855, blue: 0.447), in: Circle())
                        .padding(1).background(Color(red: 0.518, green: 0.333, blue: 0.161), in: Circle())
                        .frame(width: 13, height: 13).accessibilityHidden(true)
                    Text(CampCalendar.coins(session.save.coins)).font(.subheadline.bold())
                }
                .padding(.horizontal, 12).frame(minHeight: 44)
                .foregroundStyle(Color(red: 0.161, green: 0.22, blue: 0.18))
                .background(Color(red: 1, green: 0.949, blue: 0.812), in: Capsule())
                .overlay { Capsule().strokeBorder(Color.campRim, lineWidth: 1.5) }
                .background { Capsule().fill(Color.campRim).offset(y: 2) }
            } else {
                Text(CampCalendar.coins(session.save.coins)).font(.subheadline.bold())
                    .padding(.horizontal, 12).frame(minHeight: 44)
                    .foregroundStyle(Color.campInk).campPanel(Color.campCard.opacity(0.94))
            }
        }.buttonStyle(.plain)
            .alert("Монеты за регулярность", isPresented: $explain) {
                Button("Понятно") {}
            } message: {
                Text(
                    "Сейчас ×\(session.multiplierText). Первое фото каждой новой записи сразу приносит монеты. Множитель растёт, когда ты добавляешь еду в разные дни. После долгого перерыва он постепенно снижается. Монеты, вещи и пройденный путь остаются с тобой."
                )
            }
    }
}
struct Art: View {
    let name: String
    init(_ name: String) { self.name = name }
    var body: some View {
        // The drawings of the style are vector files; the rest are images of the asset catalogue.
        if name.hasPrefix("v1-icon-") {
            CampIcon(String(name.dropFirst("v1-icon-".count)))
        } else if name.hasPrefix("v1-") {
            StyleArt(name)
        } else {
            Image(decorative: name).resizable().scaledToFit()
        }
    }
}
extension MealPhoto {
    /// A bundled example dish, only to draw it.
    static func example(_ key: String) -> MealPhoto { MealPhoto(id: UUID(uuid: UUID_NULL), demoKey: key) }
}

nonisolated extension PhotoStore {
    /// The file of a photo as the analysis takes it. An example dish travels like a photo the person took.
    func file(of photo: MealPhoto) -> Data? {
        guard let key = photo.demoKey else { return try? Data(contentsOf: url(of: photo.id)) }
        return UIImage(named: "dish-" + key)?.jpegData(compressionQuality: 0.9).flatMap { Self.prepared($0) }
    }
}

/// Small pictures and whole photos of the person, decoded once. Whole ones are heavy, so only a few stay.
private let ownPictures: NSCache<NSString, UIImage> = {
    let cache = NSCache<NSString, UIImage>()
    cache.totalCostLimit = 48 * 1024 * 1024
    return cache
}()

extension CampSession {
    /// Longest side of a small picture, in pixels: enough for a print in a list on any screen.
    static let printSide = 400

    private func name(of photo: UUID, large: Bool) -> NSString {
        "\(photo.uuidString)-\(large ? "whole" : "print")" as NSString
    }
    /// A picture that is already decoded, without waiting.
    func knownPicture(of photo: UUID, large: Bool) -> UIImage? {
        ownPictures.object(forKey: name(of: photo, large: large))
    }
    /// A stored photo for the screen: whole, or small for a print in a list.
    func picture(of photo: UUID, large: Bool) async -> UIImage? {
        if let known = knownPicture(of: photo, large: large) { return known }
        let photos = photos
        let side = large ? PhotoStore.side : Self.printSide
        let picture = await Task.detached(priority: .userInitiated) {
            photos.image(of: photo, side: side).map { UIImage(cgImage: $0) }
        }.value
        if let picture, let pixels = picture.cgImage {
            ownPictures.setObject(
                picture, forKey: name(of: photo, large: large), cost: pixels.bytesPerRow * pixels.height)
        }
        return picture
    }
}

/// Loads a photo of a meal — the person's own file or a bundled example — and hands over the picture.
struct MealPicture<Content: View>: View {
    @Environment(CampSession.self) private var session
    @Environment(\.displayScale) private var scale
    let photo: MealPhoto?
    /// Longest side on the screen, in points.
    let side: CGFloat
    @ViewBuilder let content: (Image) -> Content
    @State private var loaded: (photo: UUID, large: Bool, picture: UIImage)?

    /// The person's own photo to load, if this is one.
    private var own: UUID? { photo?.demoKey == nil ? photo?.id : nil }
    private var large: Bool { side * scale > CGFloat(CampSession.printSide) }
    var body: some View {
        Group {
            if let key = photo?.demoKey {
                content(Image(decorative: "dish-" + key))
            } else if let own, let picture = picture(of: own) {
                content(Image(uiImage: picture))
            } else {
                Color.campLine.opacity(0.35)
            }
        }
        .task(id: [own?.uuidString ?? "", large ? "whole" : "print"]) {
            guard let own else { return }
            let large = large
            if let picture = await session.picture(of: own, large: large) { loaded = (own, large, picture) }
        }
    }
    /// What can be shown right now. The small picture stands in while the whole one is read.
    private func picture(of photo: UUID) -> UIImage? {
        if let loaded, loaded.photo == photo, loaded.large == large { return loaded.picture }
        return session.knownPicture(of: photo, large: large)
            ?? session.knownPicture(of: photo, large: false)
            ?? (loaded?.photo == photo ? loaded?.picture : nil)
    }
}
struct DishPhoto: View {
    let photo: MealPhoto?
    var body: some View {
        GeometryReader { g in
            // Clipping hides the rest of a tall photo, but it would still catch taps meant for its neighbours.
            MealPicture(photo: photo, side: max(g.size.width, g.size.height)) { $0.resizable().scaledToFill() }
                .frame(width: g.size.width, height: g.size.height).clipped().allowsHitTesting(false)
        }
    }
}
struct PhotoPrint: View {
    let photo: MealPhoto?
    var size: CGFloat = 50
    var body: some View {
        // A print with its paper border; a large one is held by a strip of tape.
        DishPhoto(photo: photo).frame(width: size, height: size)
            .padding(max(3, size * 0.06)).background(Color.campCard)
            .overlay(Rectangle().strokeBorder(Color.campRim.opacity(0.4)))
            .overlay(alignment: .top) {
                if size >= 60 {
                    Rectangle().fill(Color.campAmber.opacity(0.6))
                        .frame(width: size * 0.36, height: size * 0.14)
                        .rotationEffect(.degrees(5)).offset(y: -size * 0.07)
                }
            }
            .rotationEffect(.degrees(-3))
    }
}
struct GardenArt: View {
    let id: String

    static func aspectRatio(_ id: String) -> CGFloat {
        let name = id == "garden-lush" ? id : "garden-flowers"
        guard let size = UIImage(named: name)?.size else { return 1 }
        return (id == "garden-bloom" ? 2 : 1) * size.width / size.height
    }
    var body: some View {
        if id == "garden-bloom" {
            HStack(spacing: -10) {
                Art("garden-flowers")
                Art("garden-flowers").scaleEffect(x: -1)
            }
        } else {
            Art(id == "flowers" ? "garden-flowers" : id)
        }
    }
}

struct PhotoStack: View {
    let photos: [MealPhoto]
    let size: CGFloat
    var body: some View {
        ZStack {
            if photos.count > 1 {
                PhotoPrint(photo: photos[1], size: size).rotationEffect(.degrees(9)).offset(x: 3, y: -2)
            }
            if let cover = photos.first { PhotoPrint(photo: cover, size: size) }
        }.padding(2)
    }
}

/// Analysis state of a meal: ready and new, ready and seen, or still in progress.
struct RecordStatus: View {
    let meal: Meal
    var body: some View {
        Label(
            meal.status,
            systemImage: meal.issue != nil
                ? "exclamationmark.circle" : meal.isReady ? (meal.isNew ? "circle.fill" : "checkmark") : "clock"
        ).font(.caption).labelStyle(.titleAndIcon)
    }
}
