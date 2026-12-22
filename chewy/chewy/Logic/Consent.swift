import Foundation

/// The person's word that their meal photos may leave the phone. Nothing of a meal is sent without it.
nonisolated struct Consent: Codable, Equatable, Sendable {
    /// Who sees the photos besides the app's own server. The raw value is the name the server gives its provider:
    /// it passes nothing on unless the request brings the same word.
    nonisolated enum Partner: String, Codable, CaseIterable, Sendable {
        case gemini
        /// As the person reads it.
        var name: String {
            switch self {
            case .gemini: "Google Gemini"
            }
        }
    }
    /// The server deletes what was sent after this many days: `KEEP_DAYS` in `server/app.py`.
    static let keepDays = 30
    /// Grows when the words of `ConsentPage` promise something else. Then the person is asked again.
    static let currentVersion = 1

    var version = currentVersion
    /// `nil`: nobody but the app's own server.
    let partner: Partner?
    let date: Date

    /// Whether it answers the question the app would ask now.
    func covers(_ partner: Partner?) -> Bool {
        version == Self.currentVersion && (partner == nil || partner == self.partner)
    }
}
