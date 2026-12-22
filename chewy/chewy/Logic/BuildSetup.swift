import Foundation

/// What `Config/Chewy.xcconfig` tells a build about the world outside. The values come through `Config/Info.plist`.
nonisolated struct BuildSetup: Sendable {
    /// The analysis server of a Release build.
    let server: ServerLink?
    /// Who the server shows the photos to.
    let partner: Consent.Partner?
    /// The page with the privacy policy.
    let policy: URL?
    /// Where the events of the beta go. `nil`: nothing is counted.
    let telemetry: TelemetryKey?

    /// The app and the namespace of the account in TelemetryDeck.
    nonisolated struct TelemetryKey: Equatable, Sendable { let app, space: String }

    init(_ values: [String: Any]) {
        func value(_ key: String) -> String? {
            let text = (values[key] as? String ?? "").trimmingCharacters(in: .whitespaces)
            return text.isEmpty ? nil : text
        }
        let named = value("ChewyAnalysisPartner")
        partner = named.flatMap(Consent.Partner.init)
        // A partner this version has no words for: nobody could be asked properly, so nothing is sent.
        let known = named == nil || partner != nil
        // Addresses have no scheme there: "//" starts a comment in an xcconfig file.
        server = value("ChewyServer").flatMap { host in
            guard known else { return nil }
            let scheme = ServerLink.isThisComputer(host.split(separator: ":").first.map(String.init)) ? "http" : "https"
            let token = value("ChewyServerToken").map { "/#token=" + $0 } ?? ""
            return ServerLink(line: scheme + "://" + host + token)
        }
        policy = value("ChewyPrivacyPolicy").flatMap { URL(string: "https://" + $0) }
        telemetry = value("ChewyTelemetryApp").flatMap { app in
            value("ChewyTelemetrySpace").map { TelemetryKey(app: app, space: $0) }
        }
    }

    static let current = BuildSetup(Bundle.main.infoDictionary ?? [:])
}
