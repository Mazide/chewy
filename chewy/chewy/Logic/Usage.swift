import Foundation

/// What the beta counts: the events of `docs/VALIDATION.md` and nothing else. What a person eats and writes,
/// and the name of their friend, are never among them.
nonisolated enum UsageEvent: Equatable, Sendable {
    nonisolated enum Source: String, Sendable { case direct, push }

    /// A visit began. `named`: the friend has a name of the person's own; `reminded`: the reminder is on
    /// and the phone lets it through.
    case appOpen(Source, named: Bool, reminded: Bool)
    /// The introduction is over. `example`: the person tried the example instead of going straight to the camp.
    case onboardingDone(example: Bool)
    /// A new meal was sent. A correction is not another meal.
    case feed(portion: Portion, photos: Int)
    case shopBuy(zone: String)
    /// Another scenery for the camp, by the ID of the thing.
    case themeSwitch(String)

    var name: String {
        switch self {
        case .appOpen: "app_open"
        case .onboardingDone: "onboarding_done"
        case .feed: "feed"
        case .shopBuy: "shop_buy"
        case .themeSwitch: "theme_switch"
        }
    }
    var parameters: [String: String] {
        switch self {
        case .appOpen(let source, let named, let reminded):
            ["source": source.rawValue, "hero_named": String(named), "push_optin": String(reminded)]
        case .onboardingDone(let example): ["example": String(example)]
        case .feed(let portion, let photos): ["portion": portion.rawValue, "photos": String(photos)]
        case .shopBuy(let zone): ["item_kind": Self.kind(of: zone)]
        case .themeSwitch(let theme): ["theme": theme]
        }
    }
    /// The kinds of the plan: what Chewy wears, the pet, the scenery, and everything that stands in the camp.
    private static func kind(of zone: String) -> String {
        switch zone {
        case "outfit", "hat", "prop": "outfit"
        case "pet": "pet"
        case "background": "theme"
        default: "decor"
        }
    }
}

/// Where the events go. The session has one only when the build was given a key.
nonisolated protocol UsageLog: Sendable {
    /// The person's choice. Nothing is counted before it is known, and what waits is dropped when it is no.
    func allow(_ allowed: Bool)
    func record(_ event: UsageEvent)
}

#if DEBUG
    /// Shows a UI test what a build with the key says about the counts. It counts nothing.
    nonisolated struct SilentLog: UsageLog {
        func allow(_ allowed: Bool) {}
        func record(_ event: UsageEvent) {}
    }
#endif
