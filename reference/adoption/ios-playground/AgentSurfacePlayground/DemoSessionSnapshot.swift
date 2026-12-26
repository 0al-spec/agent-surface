import Foundation

struct DemoSessionSnapshot: Codable, Equatable {
    var grantID: UUID
    var photos: [DemoPhoto]
    var recentlyDeleted: [DemoPhoto]
    var grant: GrantDraft?
    var state: RunState
    var progress: Int
    var workTotal: Int
    var workAction: PhotoAction
    var receipts: [DemoReceipt]
    var expiresAt: Date?
    var appearance: String
}

extension DemoSession {
    var snapshot: DemoSessionSnapshot {
        DemoSessionSnapshot(grantID: grantID, photos: photos, recentlyDeleted: recentlyDeleted,
                            grant: grant, state: state, progress: progress, workTotal: workTotal,
                            workAction: workAction, receipts: receipts, expiresAt: expiresAt,
                            appearance: appearance)
    }

    func restore(_ snapshot: DemoSessionSnapshot, at date: Date = .now) {
        grantID = snapshot.grantID
        photos = snapshot.photos
        recentlyDeleted = snapshot.recentlyDeleted
        grant = snapshot.grant
        state = snapshot.state == .running ? .paused : snapshot.state
        progress = snapshot.progress
        workTotal = snapshot.workTotal
        workAction = snapshot.workAction
        receipts = snapshot.receipts
        expiresAt = snapshot.expiresAt
        appearance = snapshot.appearance
        // Pending approvals and presentation state never survive a process restart.
        approvedPhotoIDs = []
        sheet = nil
        islandExpanded = false
        refreshAuthorization(at: date)
    }

    var liveActivityState: AgentActivityAttributes.ContentState {
        let status: AgentActivityAttributes.Status
        switch state {
        case .running: status = .running
        case .paused: status = needsViewAccess ? .needsAccess : .paused
        case .completed: status = .completed
        case .expired: status = .expired
        case .inactive, .revoked: status = .revoked
        }
        return .init(status: status, progress: progress, total: workTotal, organizing: isOrganizing,
                     scope: grant?.scope.summary ?? "", expiresAt: expiresAt)
    }
}

struct DemoSessionStore {
    var defaults = UserDefaults.standard
    private let key = "agent-surface.session.v1"

    func load() -> DemoSessionSnapshot? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(DemoSessionSnapshot.self, from: data)
    }

    func save(_ snapshot: DemoSessionSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: key)
    }
}
