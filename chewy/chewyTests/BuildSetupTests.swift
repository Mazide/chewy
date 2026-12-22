import Foundation
import Testing

@testable import chewy

/// What `Config/Chewy.xcconfig` may say, and what a build makes of it.
struct BuildSetupTests {
    @Test func withoutValuesNothingLeavesThePhone() {
        for values in [[:], ["ChewyServer": "", "ChewyPrivacyPolicy": " ", "ChewyTelemetryApp": ""]] {
            let setup = BuildSetup(values)
            #expect(setup.server == nil && setup.partner == nil && setup.policy == nil && setup.telemetry == nil)
        }
    }
    /// The project is committed without anybody's addresses and keys: this build is a Debug one of the tests.
    @Test func theProjectHoldsNoAddresses() throws {
        let config = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Config/Chewy.xcconfig")
        let values = try String(contentsOf: config, encoding: .utf8).split(separator: "\n")
            .filter { $0.hasPrefix("CHEWY_") }
        #expect(
            values.filter { !$0.hasSuffix("=") } == ["CHEWY_ANALYSIS_PARTNER = gemini"], "put them into a local file")
    }
    @Test func aServerIsAskedOverTLS() {
        let setup = BuildSetup(["ChewyServer": "camp.example.com:8443", "ChewyServerToken": "word-of-the-server-0123"])
        #expect(setup.server?.base.absoluteString == "https://camp.example.com:8443")
        #expect(setup.server?.token == "word-of-the-server-0123")
        #expect(setup.partner == nil, "nobody but the server")
        #expect(BuildSetup(["ChewyServer": "camp.example.com"]).server?.token == nil)
        #expect(BuildSetup(["ChewyServer": "127.0.0.1:8787"]).server?.base.absoluteString == "http://127.0.0.1:8787")
        #expect(BuildSetup(["ChewyServer": "camp.example.com/v1"]).server == nil, "only an address")
    }
    /// The consent page could not say who gets the photos.
    @Test func anUnknownPartnerGetsNothing() {
        let known = BuildSetup(["ChewyServer": "camp.example.com", "ChewyAnalysisPartner": "gemini"])
        #expect(known.server != nil && known.partner == .gemini)
        let unknown = BuildSetup(["ChewyServer": "camp.example.com", "ChewyAnalysisPartner": "somebody"])
        #expect(unknown.server == nil && unknown.partner == nil)
    }
    @Test func thePolicyAndTheKeyOfTelemetry() {
        let setup = BuildSetup([
            "ChewyPrivacyPolicy": "chewy.example.com/privacy", "ChewyTelemetryApp": "APP",
            "ChewyTelemetrySpace": "camp",
        ])
        #expect(setup.policy?.absoluteString == "https://chewy.example.com/privacy")
        #expect(setup.telemetry == .init(app: "APP", space: "camp"))
        #expect(BuildSetup(["ChewyTelemetryApp": "APP"]).telemetry == nil, "both or nothing")
    }
    @Test func theWordCoversWhatWasSaid() {
        let alone = Consent(partner: nil, date: moment(5))
        let both = Consent(partner: .gemini, date: moment(5))
        #expect(alone.covers(nil) && !alone.covers(.gemini))
        #expect(both.covers(nil) && both.covers(.gemini))
        var older = both
        older.version = Consent.currentVersion - 1
        #expect(!older.covers(nil) && !older.covers(.gemini), "the promises have changed since")
    }
}
