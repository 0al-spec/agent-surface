import ActivityKit
import OSLog
import UIKit

/// One app-process owner is shared by SwiftUI and LiveActivityIntent.
@MainActor
final class DemoRuntime {
    static let shared = DemoRuntime()
    let session: DemoSession

    private let store = DemoSessionStore()
    private let logger = Logger(subsystem: "org.zeroal.AgentSurfacePlayground", category: "LiveActivity")
    private var foreground = false
    private var ticker: Task<Void, Never>?
    private var updateTask: Task<Void, Never>?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    private var activityID: String?
    private var attemptedGrantID: UUID?
    private var lastContent: AgentActivityAttributes.ContentState?

    private init() {
        do { session = DemoSession(asp: ASPSystem(storage: try ASPSealedStore())) }
        catch { session = DemoSession(asp: ASPSystem(storage: ASPUnavailableStore())) }
        #if DEBUG
        let reset = ProcessInfo.processInfo.arguments.contains("--reset-demo")
        #else
        let reset = false
        #endif
        if reset { session.reset() }
        else if let saved = store.load() { session.restore(saved) }
        session.didChange = { [weak self] in self?.sessionChanged() }
    }

    func becameActive() {
        foreground = true
        finishBackgroundTask()
        session.refreshAuthorization()
        sessionChanged()
    }

    func enteredBackground() {
        foreground = false
        sessionChanged()
    }

    func setPaused(_ paused: Bool, grantID: UUID) async {
        session.setPaused(paused, for: grantID)
        await updateTask?.value
    }

    func retryLiveActivity() {
        attemptedGrantID = nil
        sessionChanged()
    }

    func saveAppearance() { store.save(session.snapshot) }

    private func sessionChanged() {
        store.save(session.snapshot)
        ensureExecutionTime()
        let previous = updateTask
        updateTask = Task { [weak self] in
            await previous?.value
            guard let self else { return }
            await synchronizeActivity()
            if !foreground && session.state != .running { finishBackgroundTask() }
        }
    }

    private func ensureExecutionTime() {
        if !foreground && session.state == .running && backgroundTask == .invalid {
            backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Finish sample photo task") { [weak self] in
                Task { @MainActor in
                    self?.session.pauseForBackgroundLimit()
                    self?.finishBackgroundTask()
                }
            }
            if backgroundTask == .invalid { session.pauseForBackgroundLimit() }
        }
        guard foreground || backgroundTask != .invalid else {
            ticker?.cancel()
            ticker = nil
            return
        }
        guard ticker == nil else { return }
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                guard let self else { return }
                session.tick()
            }
        }
    }

    private func finishBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
        if !foreground {
            ticker?.cancel()
            ticker = nil
        }
    }

    private func synchronizeActivity() async {
        // Reconcile system-owned activities after app termination, reset or a new grant.
        for existing in Activity<AgentActivityAttributes>.activities
        where existing.attributes.grantID != session.grantID || session.grant == nil {
            await SystemActivity.end(id: existing.id, content: nil, policy: .immediate)
        }
        // Keep only the identifier across suspension points. ActivityKit's object is
        // non-Sendable; resolve a fresh handle for each serialized update.
        let grantID = session.grantID
        let activity = Activity<AgentActivityAttributes>.activities.first {
            $0.attributes.grantID == grantID && ($0.activityState == .active || $0.activityState == .stale)
        }
        let wasUsingNativeActivity = session.usesNativeActivity
        if activityID != activity?.id {
            activityID = activity?.id
            lastContent = nil
            session.usesNativeActivity = activity != nil
        }
        if activity != nil { attemptedGrantID = session.grantID }

        let state = session.liveActivityState
        let terminal = [.completed, .revoked, .expired].contains(state.status) || session.grant == nil
        if terminal {
            if let activity {
                let policy: ActivityUIDismissalPolicy = state.status == .completed
                    ? .after(.now.addingTimeInterval(60)) : .immediate
                await SystemActivity.end(id: activity.id, content: ActivityContent(state: state, staleDate: nil), policy: policy)
            }
            activityID = nil
            session.usesNativeActivity = false
            session.liveActivityMessage = session.grant == nil ? "Not started" : "Ended"
            return
        }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            if let activity { await SystemActivity.end(id: activity.id, content: nil, policy: .immediate) }
            activityID = nil
            session.usesNativeActivity = false
            session.liveActivityMessage = "Disabled in Settings"
            return
        }
        let freshness = state.status == .running ? Date.now.addingTimeInterval(15) : nil
        let staleDate = [freshness, state.expiresAt].compactMap { $0 }.min()
        let content = ActivityContent(state: state, staleDate: staleDate)
        if let activity {
            if activity.activityState == .dismissed || activity.activityState == .ended {
                activityID = nil
                session.usesNativeActivity = false
                session.liveActivityMessage = "Dismissed"
                return
            }
            // State changes are immediate; coalesce progress updates to every two photos.
            if lastContent?.status != state.status || lastContent?.scope != state.scope
                || abs((lastContent?.progress ?? -2) - state.progress) >= 2 {
                await SystemActivity.update(id: activity.id, content: content)
                lastContent = state
            }
            session.usesNativeActivity = true
            session.liveActivityMessage = "On"
        } else if foreground && attemptedGrantID != session.grantID {
            attemptedGrantID = session.grantID
            do {
                let activity = try Activity.request(
                    attributes: AgentActivityAttributes(grantID: session.grantID, agentName: "Skydive"),
                    content: content, pushType: nil)
                activityID = activity.id
                lastContent = state
                session.usesNativeActivity = true
                session.liveActivityMessage = "On"
                logger.info("Started Live Activity for grant \(self.session.grantID)")
            } catch {
                session.usesNativeActivity = false
                session.liveActivityMessage = "Unavailable"
                logger.error("Live Activity request failed: \(error.localizedDescription)")
            }
        } else if attemptedGrantID == session.grantID {
            session.usesNativeActivity = false
            if wasUsingNativeActivity { session.liveActivityMessage = "Dismissed" }
        }
    }

}

/// ActivityKit handles stay on the generic executor for its concurrent APIs;
/// only Sendable identifiers and content cross the app's main-actor boundary.
private enum SystemActivity {
    @concurrent static func update(id: String, content: ActivityContent<AgentActivityAttributes.ContentState>) async {
        guard let activity = Activity<AgentActivityAttributes>.activities.first(where: { $0.id == id }) else { return }
        await activity.update(content)
    }

    @concurrent static func end(id: String, content: ActivityContent<AgentActivityAttributes.ContentState>?,
                                policy: ActivityUIDismissalPolicy) async {
        guard let activity = Activity<AgentActivityAttributes>.activities.first(where: { $0.id == id }) else { return }
        await activity.end(content, dismissalPolicy: policy)
    }
}
