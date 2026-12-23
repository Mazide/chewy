import UIKit

/// The icon on the Home Screen wears what Chewy wears. iOS only switches between icons that came with the app,
/// so every look is drawn beforehand, by `tools/export_home_icons.mjs`. The main icon is Chewy as he comes.
@MainActor enum HomeIcon {
    private static var last: Task<Void, Never>?

    /// iOS tells about a new icon in a window of its own, and App Review wants the person to be behind every
    /// change: this follows a look the person has just put on and never runs by itself.
    static func show(_ name: String?) {
        let before = last
        // iOS refuses an icon while it is still busy with the one before.
        last = Task {
            await before?.value
            await change(to: name)
        }
    }
    private static func change(to name: String?) async {
        #if DEBUG
            // That window would lie over every UI test that dresses Chewy. The test of the icon asks for it.
            let env = ProcessInfo.processInfo.environment
            if env["CHEWY_TEST_SESSION"] != nil, env["CHEWY_TEST_ICON"] != "1" { return }
        #endif
        let app = UIApplication.shared
        guard app.supportsAlternateIcons, app.alternateIconName != name else { return }
        // The camp is fine without it: an icon that could not change follows the next look.
        try? await app.setAlternateIconName(name)
    }
}

@MainActor extension CampSave {
    /// The icon to switch to, `nil` for the main one.
    var homeIcon: String? { portrait == CampSave().portrait ? nil : portrait }
    /// The picture of the icon, also for the screens of the app. It is named by what an icon shows of the look,
    /// in the order of `tools/export_home_icons.mjs`: the clothes are out of its sight, and the freckles would be
    /// too small.
    var portrait: String {
        guard dressesIcon != false else { return CampSave().portrait }
        let look = mirrorChoices
        var parts = ["chewy", look["skin"]!, look["hair"]!]
        if wornHat != "none" { parts.append(String(wornHat.dropFirst("hat-".count))) }
        if let glasses = look["eyewear"], glasses != "none" { parts.append(glasses) }
        if look["moustache"] == "true" { parts.append("moustache") }
        return parts.joined(separator: "-")
    }
}
