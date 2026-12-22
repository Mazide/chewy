import Foundation
import TelemetryDeck

/// Sends the events to TelemetryDeck. There is one only in a build with its key (`Config/Chewy.xcconfig`).
/// The library keeps what it could not send, turns the ID of the phone into a hash, and adds the sessions,
/// the version of the app, the language and the region; it is not asked for the model, the screen
/// or the settings of accessibility.
nonisolated final class UsageCounter: UsageLog {
    private let config: TelemetryDeck.Config
    /// One after another, in the order of the calls.
    private let work: AsyncStream<@Sendable () async -> Void>.Continuation

    init?(_ key: BuildSetup.TelemetryKey?) {
        guard let key else { return nil }
        config = TelemetryDeck.Config(appID: key.app, namespace: key.space)
        let (steps, work) = AsyncStream.makeStream(of: (@Sendable () async -> Void).self)
        self.work = work
        Task.detached { for await step in steps { await step() } }
    }

    func allow(_ allowed: Bool) {
        let config = config
        work.yield {
            // Before the library starts: it counts sessions by itself.
            await TelemetryDeck.setAnalyticsDisabled(!allowed)
            guard await TelemetryDeck.sessionID == nil else { return }
            try? await TelemetryDeck.initialize(
                configuration: config,
                processors: [
                    ValidationProcessor(), TestModeProcessor(), UserIdentifierProcessor(), SessionTrackingProcessor(),
                    AppInfoProcessor(), LocaleProcessor(),
                ])
        }
    }
    func record(_ event: UsageEvent) {
        work.yield { await TelemetryDeck.event(event.name, parameters: EventParameters(event.parameters)) }
    }
}
