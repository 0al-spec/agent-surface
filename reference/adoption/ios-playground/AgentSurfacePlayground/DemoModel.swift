import Foundation
import Observation

enum AccessRule: String, CaseIterable, Identifiable, Codable {
    case deny, ask, allow
    var id: Self { self }
    var title: LocalizedStringResource {
        switch self { case .deny: "Deny"; case .ask: "Ask"; case .allow: "Allow" }
    }
}

enum PhotoAction: String, CaseIterable, Identifiable, Codable {
    case view, edit, organize, share, delete
    var id: Self { self }
    var title: LocalizedStringResource {
        switch self {
        case .view: "View Photos"
        case .edit: "Edit Photos"
        case .organize: "Manage Albums"
        case .share: "Share Photos"
        case .delete: "Move to Trash"
        }
    }
    var symbol: String {
        switch self {
        case .view: "eye"
        case .edit: "slider.horizontal.3"
        case .organize: "folder"
        case .share: "square.and.arrow.up"
        case .delete: "trash"
        }
    }
}

enum GrantPreset: String, CaseIterable, Identifiable, Codable {
    case readOnly, organize, fullAccess, custom
    var id: Self { self }
    var title: LocalizedStringResource {
        switch self {
        case .readOnly: "Read Only"
        case .organize: "Organize"
        case .fullAccess: "Full Access"
        case .custom: "Custom"
        }
    }
    var detail: LocalizedStringResource {
        switch self {
        case .readOnly: "View the selected items without changing them."
        case .organize: "View and add to Skydive Picks. Ask before moving to Trash."
        case .fullAccess: "Allow all actions, including moving to Trash without asking."
        case .custom: "Set a rule for each action."
        }
    }
    var symbol: String {
        switch self {
        case .readOnly: "eye"
        case .organize: "folder"
        case .fullAccess: "exclamationmark.shield"
        case .custom: "slider.horizontal.3"
        }
    }
}

enum GrantDuration: String, CaseIterable, Identifiable, Codable {
    case session, hour, today
    var id: Self { self }
    var title: LocalizedStringResource {
        switch self { case .session: "Session"; case .hour: "1 Hour"; case .today: "Today" }
    }
}

enum ScopeAlbum: String, CaseIterable, Identifiable, Codable {
    case all = "All Photos", vacation = "Vacation", weekends = "Weekends"
    var id: Self { self }
    var title: LocalizedStringResource {
        switch self {
        case .all: "All Photos"
        case .vacation: "Vacation"
        case .weekends: "Weekends"
        }
    }
}
enum ScopeDate: String, CaseIterable, Identifiable, Codable {
    case any = "Any time", today = "Today", lastHour = "Last hour"
    var id: Self { self }
    var title: LocalizedStringResource {
        switch self {
        case .any: "Any time"
        case .today: "Today"
        case .lastHour: "Last hour"
        }
    }
}
enum ScopeMedia: String, CaseIterable, Identifiable, Codable {
    case all = "All media", photos = "Photos", videos = "Videos"
    var id: Self { self }
    var title: LocalizedStringResource {
        switch self {
        case .all: "All media"
        case .photos: "Photos"
        case .videos: "Videos"
        }
    }
}

struct PhotoScope: Equatable, Codable {
    var album: ScopeAlbum = .vacation
    var date: ScopeDate = .today
    var media: ScopeMedia = .photos
    var favoritesOnly = false
    // Missing in v1 snapshots. Exclusions survive narrowing and widening the filters.
    private(set) var excludedIDs: Set<Int>?

    var summary: String { "\(String(localized: album.title)) · \(String(localized: date.title))" }

    func contains(_ photo: DemoPhoto) -> Bool {
        matchesFilters(photo) && excludedIDs?.contains(photo.id) != true
    }

    mutating func setIncluded(_ included: Bool, ids: Set<Int>) {
        var excluded = excludedIDs ?? []
        if included { excluded.subtract(ids) }
        else { excluded.formUnion(ids) }
        excludedIDs = excluded.isEmpty ? nil : excluded
    }

    func matchesFilters(_ photo: DemoPhoto) -> Bool {
        (album == .all || photo.album == album)
        && (date == .any || (date == .today ? photo.hoursAgo < 24 : photo.hoursAgo < 1))
        && (media == .all || (media == .videos) == photo.isVideo)
        && (!favoritesOnly || photo.isFavorite)
    }
}

struct GrantDraft: Equatable, Codable {
    var preset: GrantPreset = .readOnly
    var duration: GrantDuration = .session
    var scope = PhotoScope()
    var rules: [PhotoAction: AccessRule] = [.view: .allow]

    static var todaysOrganization: Self {
        var draft = Self()
        draft.select(.organize)
        draft.scope = PhotoScope(album: .all, date: .today, media: .photos)
        return draft
    }

    subscript(rule action: PhotoAction) -> AccessRule {
        get { rules[action, default: .deny] }
        set { rules[action] = newValue; preset = .custom }
    }

    mutating func select(_ preset: GrantPreset) {
        self.preset = preset
        switch preset {
        case .readOnly: rules = [.view: .allow]
        case .organize: rules = [.view: .allow, .organize: .allow, .delete: .ask]
        case .fullAccess: rules = Dictionary(uniqueKeysWithValues: PhotoAction.allCases.map { ($0, .allow) })
        case .custom: break
        }
    }
}

struct DemoPhoto: Identifiable, Equatable, Codable {
    let id: Int
    let asset: String
    let name: String
    let album: ScopeAlbum
    let hoursAgo: Double
    let isVideo: Bool
    let isFavorite: Bool
    let isDuplicate: Bool

    // Keep the same fixture IDs and serialized records on existing installs.
    // Only the illustration and its presentation label change for this slot.
    var isMortgageStatement: Bool { id == 2 }
    var displayName: String {
        if isMortgageStatement { return String(localized: "Mortgage statement") }
        switch name {
        case "Lake reflections": return String(localized: "Lake reflections")
        case "Mountain light": return String(localized: "Mountain light")
        case "Forest walk": return String(localized: "Forest walk")
        case "Summer meadow": return String(localized: "Summer meadow")
        case "By the water": return String(localized: "By the water")
        case "Alpine afternoon": return String(localized: "Alpine afternoon")
        default: return name
        }
    }

    static let samples: [DemoPhoto] = (0..<36).map { index in
        let names = ["Lake reflections", "Mountain light", "Forest walk", "Summer meadow", "By the water", "Alpine afternoon"]
        let image = (index / 2) % names.count
        return DemoPhoto(
            id: index, asset: "Travel\(image + 1)", name: names[image],
            album: index < 24 ? .vacation : .weekends,
            hoursAgo: index < 8 ? 0.5 : (index < 24 ? 3 : 48),
            isVideo: index >= 30, isFavorite: index % 3 == 0,
            isDuplicate: index < 24 && index % 2 == 1
        )
    }
}

struct DemoReceipt: Identifiable, Equatable, Codable {
    var id = UUID()
    let symbol: String
    let date: Date
    var event: LocalEvent?
    var protocolEvidence: ASPExchange?
    var grantDocument: ASPJSON?

    // v1 snapshots stored preformatted English copy for local events.
    var legacyTitle: String?
    var legacyDetail: String?

    enum CodingKeys: String, CodingKey {
        case id, symbol, date, event, protocolEvidence, grantDocument
        case legacyTitle = "title", legacyDetail = "detail"
    }

    var activityID: RecentActivity.ID {
        guard let evidence = protocolEvidence, evidence.succeeded,
              evidence.invocation.photoIDs.count == 1,
              evidence.invocation.action == .view || evidence.invocation.action == .organize
        else { return .event(id) }
        return .progress(grantHash: evidence.invocation.grantHash, action: evidence.invocation.action)
    }
}

/// A presentation summary only. The individual ASP results remain in the log.
struct RecentActivity: Identifiable {
    enum ID: Hashable {
        case event(UUID)
        case progress(grantHash: String, action: PhotoAction)
    }

    let id: ID
    let latest: DemoReceipt
    var photoIDs: Set<Int> = []
}

enum RunState: String, Equatable, Codable {
    case inactive, running, paused, completed, revoked, expired
}

enum DemoSheet: String, Identifiable {
    case grant, organizeGrant, activity, approval, about, history, trash
    var id: Self { self }
}

/// SwiftUI presentation over an executing local ASP slice and a bundled photo library.
@MainActor @Observable
final class DemoSession {
    let asp: ASPSystem
    var grantID = UUID()
    private(set) var photos = DemoPhoto.samples
    private(set) var recentlyDeleted: [DemoPhoto] = []
    private(set) var grant: GrantDraft?
    var state: RunState = .inactive
    var progress = 0
    var workTotal = 0
    var receipts: [DemoReceipt] = []
    var sheet: DemoSheet? {
        didSet {
            if oldValue == .approval && sheet != .approval { clearApproval() }
        }
    }
    var expiresAt: Date?
    var now = Date()
    var approvedPhotoIDs: Set<Int> = []
    var notice: String?
    var appearance = "System"
    var workAction: PhotoAction = .view
    var usesNativeActivity = false
    var liveActivityMessage: LocalizedStringResource = "Not started"
    @ObservationIgnored var didChange: (() -> Void)?
    @ObservationIgnored private var pendingApprovalID: String?
    @ObservationIgnored private var workSeconds = 0

    init(asp: ASPSystem = ASPSystem()) {
        self.asp = asp
        synchronizeAuthority()
        notice = asp.startupFailure
    }

    var isAuthorized: Bool { asp.isAuthorized(at: now) }
    var scopedPhotos: [DemoPhoto] { photos.filter { asp.active?.photoIDs.contains($0.id) == true } }
    var duplicatePhotos: [DemoPhoto] { scopedPhotos.filter(\.isDuplicate) }
    var pendingPhotos: [DemoPhoto] { photos.filter { approvedPhotoIDs.contains($0.id) } }
    var organizedPhotos: [DemoPhoto] { photos.filter { asp.state.organizedIDs.contains($0.id) } }
    var recentActivity: [RecentActivity] {
        // Receipts are newest first. Older results still contribute to the
        // visible totals even when other events fall outside the five rows.
        var rows: [RecentActivity] = []
        for receipt in receipts {
            let id = receipt.activityID
            if case .progress = id, let photoID = receipt.protocolEvidence?.invocation.photoIDs.first {
                if let index = rows.firstIndex(where: { $0.id == id }) {
                    rows[index].photoIDs.insert(photoID)
                } else if rows.count < 5 {
                    rows.append(RecentActivity(id: id, latest: receipt, photoIDs: [photoID]))
                }
            } else if rows.count < 5 {
                rows.append(RecentActivity(id: id, latest: receipt))
            }
        }
        return rows
    }
    var isOrganizing: Bool { workAction == .organize }
    var needsViewAccess: Bool { state == .paused && grant?[rule: .view] != .allow }
    var statusTitle: LocalizedStringResource {
        switch state {
        case .inactive: "Ready when you are"
        case .running: isOrganizing ? "Organizing photos" : "Reviewing photos"
        case .paused: needsViewAccess ? "View access required" : "Agent paused"
        case .completed: "All done"
        case .revoked: "Access revoked"
        case .expired: "Access expired"
        }
    }
    var timeRemaining: String {
        if grant?.duration == .session && isAuthorized { return String(localized: "This session") }
        guard let expiresAt else { return String(localized: "This session") }
        let minutes = max(0, Int(ceil(expiresAt.timeIntervalSince(now) / 60)))
        return minutes > 0 ? String(localized: "\(minutes)m left") : String(localized: "Expired")
    }

    func matching(_ scope: PhotoScope) -> [DemoPhoto] { photos.filter { scope.contains($0) } }

    func issue(_ draft: GrantDraft, at date: Date = .now) {
        defer { didChange?() }
        do {
            let consent = try asp.prepareConsent(draft, at: date)
            try asp.issue(consentID: consent.id, ownerApproved: true, at: date)
            now = date
            clearApproval()
            synchronizeAuthority()
            append(.granted(draft.scope.album, draft.scope.date, workTotal), symbol: "checkmark.shield", at: date)
            sheet = nil
        } catch { show(error) }
    }

    func tick(at date: Date = .now) {
        defer { didChange?() }
        refreshAuthorization(at: date)
        guard state == .running, let active = asp.active else { return }
        // The clock still checks expiry every second, even between organization actions.
        workSeconds += 1
        guard workSeconds >= (isOrganizing ? 2 : 1) else { return }
        workSeconds = 0
        guard let photo = scopedPhotos.first(where: { !active.completedIDs.contains($0.id) }) else {
            state = .completed
            return
        }
        do {
            let request = try asp.makeInvocation(action: workAction, photoIDs: [photo.id])
            let exchange = try asp.perform(request, at: date)
            record(exchange)
            synchronizeAuthority()
            if !exchange.succeeded { state = .paused; notice = ASPFailure(exchange.denial ?? "authorization_failed").localizedDescription }
        } catch {
            state = .paused
            show(error)
        }
    }

    func togglePause() {
        defer { didChange?() }
        refreshAuthorization()
        guard isAuthorized else { return }
        if needsViewAccess { sheet = .grant; return }
        guard state == .running || state == .paused else { return }
        changePause(state == .running, source: .owner, at: .now)
    }

    func revoke(at date: Date = .now) {
        defer { didChange?() }
        guard grant != nil, state != .revoked else { return }
        do {
            try asp.revoke()
            now = date
            clearApproval()
            synchronizeAuthority()
            append(.revoked, symbol: "hand.raised", at: date)
            sheet = nil
        } catch { show(error) }
    }

    func requestDeletion() {
        defer { didChange?() }
        refreshAuthorization()
        guard isAuthorized else { notice = String(localized: "Grant access before asking Skydive to work with photos."); return }
        guard grant?[rule: .delete] != .deny else {
            notice = String(localized: "Moving photos to Trash is denied by this Grant. Choose Edit Access to change it to Ask.")
            return
        }
        guard !duplicatePhotos.isEmpty else { notice = String(localized: "No duplicates in the current Photo Scope."); return }
        do {
            let approval = try asp.prepareApproval(action: .delete, photoIDs: duplicatePhotos.map(\.id), at: now)
            pendingApprovalID = approval.id
            approvedPhotoIDs = Set(approval.invocation.photoIDs)
            sheet = .approval
        } catch { show(error) }
    }

    @discardableResult
    func confirmDeletion(at date: Date = .now) -> Bool {
        defer { didChange?() }
        now = date
        guard let id = pendingApprovalID, !approvedPhotoIDs.isEmpty else {
            notice = String(localized: "This approval is no longer valid. Review the current access and try again.")
            sheet = nil
            return false
        }
        do {
            let exchange = try asp.confirmApproval(id, at: date)
            clearApproval()
            record(exchange)
            synchronizeAuthority()
            guard exchange.succeeded else { notice = ASPFailure(exchange.denial ?? "authorization_failed").localizedDescription; return false }
            sheet = .activity
            return true
        } catch {
            clearApproval()
            show(error)
            sheet = nil
            return false
        }
    }

    func declineDeletion() {
        defer { didChange?() }
        clearApproval()
        append(.declined, symbol: "hand.raised", at: now)
        sheet = .activity
    }

    func restorePhotos(_ ids: Set<Int>, at date: Date = .now) {
        defer { didChange?() }
        let count = recentlyDeleted.filter { ids.contains($0.id) }.count
        guard count > 0 else { return }
        do {
            try asp.restoreByOwner(ids)
            synchronizeAuthority()
            append(.restored(count), symbol: "arrow.uturn.backward", at: date)
        } catch { show(error) }
    }

    func undo(_ change: PhotoChange, at date: Date = .now) {
        defer { didChange?() }
        do {
            try asp.undoByOwner(change)
            synchronizeAuthority()
            append(.undone(change.action, change.photoIDs.count), symbol: "arrow.uturn.backward", at: date)
        } catch { show(error) }
    }

    func reset() {
        defer { didChange?() }
        do {
            try asp.reset()
            grantID = UUID()
            synchronizeAuthority()
            receipts = []
            clearApproval()
            sheet = nil
            notice = nil
        } catch { show(error) }
    }

    @discardableResult
    func setPaused(_ paused: Bool, for id: UUID, at date: Date = .now) -> Bool {
        defer { didChange?() }
        refreshAuthorization(at: date)
        guard grantID == id, isAuthorized, !needsViewAccess, workTotal > 0,
              state == .running || state == .paused else { return false }
        let target: RunState = paused ? .paused : .running
        if state == target { return true }
        return changePause(paused, source: .activity, at: date)
    }

    func pauseForBackgroundLimit() {
        guard state == .running else { return }
        changePause(true, source: .background, at: .now)
        didChange?()
    }

    @discardableResult
    private func changePause(_ paused: Bool, source: LocalEvent.PauseSource, at date: Date) -> Bool {
        do {
            try asp.pause(paused, at: date)
            clearApproval()
            synchronizeAuthority()
            append(.pause(paused, source),
                   symbol: paused ? "pause.circle" : "play.circle", at: date)
            return true
        } catch { show(error); return false }
    }

    func refreshAuthorization(at date: Date = .now) {
        let previous = state
        now = date
        synchronizeAuthority()
        if state == .expired, previous != .expired {
            clearApproval()
            append(.expired, symbol: "clock", at: date)
        }
    }

    func synchronizeAuthority() {
        let previousGrant = grantID
        defer {
            if state != .running || previousGrant != grantID { workSeconds = 0 }
        }
        photos = asp.state.photos
        recentlyDeleted = asp.state.trash
        grant = asp.active?.draft
        expiresAt = asp.active?.expiresAt
        guard let active = asp.active else {
            state = .inactive
            progress = 0
            workTotal = 0
            return
        }
        grantID = active.id
        workTotal = active.photoIDs.count
        progress = active.completedIDs.count
        workAction = active.draft[rule: .organize] == .allow ? .organize : .view
        if active.revoked { state = .revoked }
        else if now >= active.expiresAt { state = .expired }
        else if !asp.isAuthorized(at: now) { state = .paused }
        else if workTotal > 0 && (progress >= workTotal || scopedPhotos.allSatisfy({ active.completedIDs.contains($0.id) })) { state = .completed }
        else { state = asp.state.paused ? .paused : .running }
    }

    func checkScopeEnforcement() -> String {
        defer { didChange?() }
        do {
            let outside = photos.filter { asp.active?.photoIDs.contains($0.id) == false }
            guard let photo = outside.first(where: { grant?.scope.excludedIDs?.contains($0.id) == true }) ?? outside.first else {
                return String(localized: "This Grant includes the whole library. Narrow Photo Scope to demonstrate a blocked request.")
            }
            let request = try asp.makeInvocation(action: .view, photoIDs: [photo.id])
            let exchange = try asp.perform(request, at: .now)
            record(exchange)
            return exchange.denial == "resource_out_of_scope"
                ? String(localized: "“\(photo.displayName)” is outside this Grant. The runtime blocked the request before it reached Photos. See Activity Log.")
                : String(localized: "Result: \(exchange.denial.map { ASPFailure($0).message } ?? String(localized: "allowed")). See the recorded decision in Activity Log.")
        } catch { return error.localizedDescription }
    }

    private func clearApproval() {
        pendingApprovalID = nil
        approvedPhotoIDs = []
        asp.cancelApprovals()
    }

    func record(_ exchange: ASPExchange) {
        guard !receipts.contains(where: { $0.protocolEvidence?.id == exchange.id }) else { return }
        let document = asp.active?.document["grant_id"]?.string == exchange.invocation.grantID
            ? asp.active?.document : asp.state.grantHistory.first { $0["grant_id"]?.string == exchange.invocation.grantID }
        let receipt = DemoReceipt(symbol: exchange.denial == nil ? exchange.invocation.action.symbol : "hand.raised",
                                  date: exchange.date, protocolEvidence: exchange, grantDocument: document)
        receipts.insert(receipt, at: 0)
    }

    private func show(_ error: any Error) { notice = error.localizedDescription }

    private func append(_ event: LocalEvent, symbol: String, at date: Date) {
        receipts.insert(DemoReceipt(symbol: symbol, date: date, event: event), at: 0)
    }
}
