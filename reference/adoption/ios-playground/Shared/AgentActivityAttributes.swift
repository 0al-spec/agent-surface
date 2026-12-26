import ActivityKit
import Foundation

struct AgentActivityAttributes: ActivityAttributes, Sendable {
    enum Status: String, Codable, Hashable, Sendable {
        case running, paused, needsAccess, completed, revoked, expired
    }

    struct ContentState: Codable, Hashable, Sendable {
        var status: Status
        var progress: Int
        var total: Int
        var organizing: Bool
        var scope: String
        var expiresAt: Date?

        var title: LocalizedStringResource {
            switch status {
            case .running: organizing ? "Organizing photos" : "Reviewing photos"
            case .paused: "Agent paused"
            case .needsAccess: "View access required"
            case .completed: "All done"
            case .revoked: "Access revoked"
            case .expired: "Access expired"
            }
        }

        var symbol: String {
            switch status {
            case .running: "photo.stack"
            case .paused: "pause.fill"
            case .needsAccess: "lock.fill"
            case .completed: "checkmark"
            case .revoked, .expired: "hand.raised.fill"
            }
        }

        var canPauseOrResume: Bool { status == .running || status == .paused }
    }

    let grantID: UUID
    let agentName: String

    var activityURL: URL {
        URL(string: "agentsurface://activity/\(grantID.uuidString)")!
    }
}
