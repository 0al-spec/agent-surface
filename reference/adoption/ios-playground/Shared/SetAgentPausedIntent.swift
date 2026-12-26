import AppIntents
import Foundation

struct SetAgentPausedIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Pause or resume Skydive"
    static let isDiscoverable = false

    @Parameter(title: "Grant") var grantID: String
    @Parameter(title: "Paused") var paused: Bool

    init() {}

    init(grantID: UUID, paused: Bool) {
        self.grantID = grantID.uuidString
        self.paused = paused
    }

    func perform() async throws -> some IntentResult {
        // LiveActivityIntent executes in the containing app, including a cold launch.
        #if !WIDGET_EXTENSION
        if let id = UUID(uuidString: grantID) {
            await DemoRuntime.shared.setPaused(paused, grantID: id)
        }
        #endif
        return .result()
    }
}
