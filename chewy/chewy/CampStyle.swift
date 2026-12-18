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
    func campHeading(_ size: CGFloat = 23) -> some View {
        font(.custom("Georgia-Bold", size: size, relativeTo: .title3))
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
        Button(action: action) {
            HStack(spacing: 7) {
                if let icon { Art(icon).frame(width: 25, height: 25) }
                Text(title).font(.subheadline.bold()).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: height)
            .foregroundStyle(
                enabled ? (primary ? Color.campCard : Color.campInk) : Color.campInk.opacity(0.45)
            )
            .campPanel(enabled ? (primary ? Color.campPine : Color.campCard) : Color.campLine.opacity(0.35))
        }.buttonStyle(.plain)
    }
}
struct BackChip: View {
    var label = "Назад"
    var close = false
    /// On photos and the dark camera background.
    var dark = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: close ? "xmark" : "arrow.left")
                .font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44)
                .foregroundStyle(dark ? Color.campCard : Color.campInk)
                .background(dark ? Color.black.opacity(0.35) : Color.campCard.opacity(0.93), in: Circle())
                .overlay(Circle().strokeBorder(dark ? Color.clear : Color.campLine))
        }.buttonStyle(.plain).accessibilityLabel(label)
    }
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
    /// Over the night camp.
    var dark = false
    @State private var explain = false
    var body: some View {
        Button {
            explain = true
        } label: {
            Text(CampCalendar.coins(session.save.coins)).font(.subheadline.bold())
                .padding(.horizontal, 12).frame(minHeight: 44)
                .foregroundStyle(dark ? Color.campCard : Color.campInk)
                .campPanel(dark ? Color.campNight.opacity(0.93) : Color.campCard.opacity(0.94))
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
    var body: some View { Image(decorative: name).resizable().scaledToFit() }
}
struct DishPhoto: View {
    let key: String
    var body: some View {
        GeometryReader { g in
            // Clipping hides the rest of a tall photo, but it would still catch taps meant for its neighbours.
            Image(decorative: "dish-" + key).resizable().scaledToFill().frame(
                width: g.size.width, height: g.size.height
            ).clipped().allowsHitTesting(false)
        }
    }
}
struct PhotoPrint: View {
    let key: String
    var size: CGFloat = 50
    var body: some View {
        DishPhoto(key: key).frame(width: size, height: size)
            .padding(3).background(Color.campCard).overlay(Rectangle().strokeBorder(Color.campLine))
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
                PhotoPrint(key: photos[1].demoKey, size: size).rotationEffect(.degrees(9)).offset(x: 3, y: -2)
            }
            if let cover = photos.first { PhotoPrint(key: cover.demoKey, size: size) }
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
