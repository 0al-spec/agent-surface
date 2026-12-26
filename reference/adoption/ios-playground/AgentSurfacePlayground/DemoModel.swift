import Foundation
import Observation

enum AccessRule: String, CaseIterable, Identifiable {
    case deny, ask, allow
    var id: Self { self }
    var title: LocalizedStringResource {
        switch self { case .deny: "Deny"; case .ask: "Ask"; case .allow: "Allow" }
    }
}

enum PhotoAction: String, CaseIterable, Identifiable {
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

enum GrantPreset: String, CaseIterable, Identifiable {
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
        case .readOnly: "View and search"
        case .organize: "Manage albums"
        case .fullAccess: "All available actions"
        case .custom: "Choose permissions"
        }
    }
    var symbol: String {
        switch self {
        case .readOnly: "eye"
        case .organize: "folder"
        case .fullAccess: "lock.open"
        case .custom: "slider.horizontal.3"
        }
    }
}

enum GrantDuration: String, CaseIterable, Identifiable {
    case session, hour, today
    var id: Self { self }
    var title: LocalizedStringResource {
        switch self { case .session: "Session"; case .hour: "1 Hour"; case .today: "Today" }
    }
}

enum ScopeAlbum: String, CaseIterable, Identifiable {
    case all = "All Photos", vacation = "Vacation", weekends = "Weekends"
    var id: Self { self }
}
enum ScopeDate: String, CaseIterable, Identifiable {
    case any = "Any time", today = "Today", lastHour = "Last hour"
    var id: Self { self }
}
enum ScopeMedia: String, CaseIterable, Identifiable {
    case all = "All media", photos = "Photos", videos = "Videos"
    var id: Self { self }
}

struct PhotoScope: Equatable {
    var album: ScopeAlbum = .vacation
    var date: ScopeDate = .today
    var media: ScopeMedia = .photos
    var favoritesOnly = false

    var summary: String { "\(album.rawValue) · \(date.rawValue)" }

    func contains(_ photo: DemoPhoto) -> Bool {
        (album == .all || photo.album == album)
        && (date == .any || (date == .today ? photo.hoursAgo < 24 : photo.hoursAgo < 1))
        && (media == .all || (media == .videos) == photo.isVideo)
        && (!favoritesOnly || photo.isFavorite)
    }
}

struct GrantDraft: Equatable {
    var preset: GrantPreset = .readOnly
    var duration: GrantDuration = .session
    var scope = PhotoScope()
    var rules: [PhotoAction: AccessRule] = [.view: .allow]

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

struct DemoPhoto: Identifiable, Equatable {
    let id: Int
    let asset: String
    let name: String
    let album: ScopeAlbum
    let hoursAgo: Double
    let isVideo: Bool
    let isFavorite: Bool
    let isDuplicate: Bool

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

struct DemoReceipt: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let detail: String
    let symbol: String
    let date: Date
}

enum RunState: Equatable {
    case inactive, running, paused, completed, revoked, expired
}

enum DemoSheet: String, Identifiable {
    case grant, activity, approval, about, history, trash
    var id: Self { self }
}

/// Deliberately local simulation. This model has no photo-library, network or ASP access.
@MainActor @Observable
final class DemoSession {
    var photos = DemoPhoto.samples
    var recentlyDeleted: [DemoPhoto] = []
    var grant: GrantDraft?
    var state: RunState = .inactive
    var progress = 0
    var workTotal = 0
    var receipts: [DemoReceipt] = []
    var sheet: DemoSheet?
    var islandExpanded = false
    var expiresAt: Date?
    var now = Date()
    var approvedPhotoIDs: Set<Int> = []
    var notice: String?
    var appearance = "System"
    private var workAction: PhotoAction = .view

    var isAuthorized: Bool {
        grant != nil && [.running, .paused, .completed].contains(state)
            && (expiresAt.map { now < $0 } ?? true)
    }
    var scopedPhotos: [DemoPhoto] { photos.filter { grant?.scope.contains($0) == true } }
    var duplicatePhotos: [DemoPhoto] { scopedPhotos.filter(\.isDuplicate) }
    var pendingPhotos: [DemoPhoto] { photos.filter { approvedPhotoIDs.contains($0.id) } }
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
        guard let expiresAt else { return "This session" }
        let minutes = max(0, Int(ceil(expiresAt.timeIntervalSince(now) / 60)))
        return minutes > 0 ? "\(minutes)m left" : "Expired"
    }

    func matching(_ scope: PhotoScope) -> [DemoPhoto] { photos.filter { scope.contains($0) } }

    func issue(_ draft: GrantDraft, at date: Date = .now) {
        now = date
        grant = draft
        approvedPhotoIDs = []
        progress = 0
        workTotal = matching(draft.scope).count
        workAction = draft[rule: .organize] == .allow ? .organize : .view
        let canStart = draft[rule: .view] == .allow && workTotal > 0
        state = canStart ? .running : .paused
        switch draft.duration {
        case .session: expiresAt = nil
        case .hour: expiresAt = date.addingTimeInterval(3600)
        case .today: expiresAt = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: date))
        }
        append("Access granted", detail: "\(draft.scope.summary). \(workTotal) matching items.", symbol: "checkmark.shield", at: date)
        sheet = nil
        islandExpanded = false
    }

    func tick(at date: Date = .now) {
        now = date
        if let expiresAt, date >= expiresAt, [.running, .paused, .completed].contains(state) {
            state = .expired
            approvedPhotoIDs = []
            append("Access expired", detail: "Skydive can no longer act in Photos.", symbol: "clock", at: date)
        }
        guard state == .running else { return }
        progress = min(progress + 1, workTotal)
        if progress == workTotal {
            state = .completed
            let title = isOrganizing ? "Organized \(workTotal) photos" : "Viewed \(workTotal) photos"
            append(title, detail: grant?.scope.summary ?? "", symbol: isOrganizing ? "folder.badge.checkmark" : "eye", at: date)
        }
    }

    func togglePause() {
        guard isAuthorized else { return }
        if state == .running {
            state = .paused
            append("Agent paused", detail: "Paused by you.", symbol: "pause.circle", at: .now)
        } else if needsViewAccess {
            sheet = .grant
        } else if state == .paused, workTotal > 0 {
            state = .running
            append("Agent resumed", detail: "Resumed by you.", symbol: "play.circle", at: .now)
        }
    }

    func revoke(at date: Date = .now) {
        guard grant != nil, state != .revoked else { return }
        state = .revoked
        approvedPhotoIDs = []
        islandExpanded = false
        append("Access revoked", detail: "All further agent actions are stopped.", symbol: "hand.raised", at: date)
        sheet = nil
    }

    func requestDeletion() {
        tickWithoutProgress()
        guard isAuthorized else { notice = "Grant access before asking Skydive to work with photos."; return }
        guard grant?[rule: .delete] != .deny else {
            notice = "Moving photos to Trash is denied by this Grant. Choose Edit Access to change it to Ask."
            return
        }
        guard !duplicatePhotos.isEmpty else { notice = "No duplicates in the current Photo Scope."; return }
        approvedPhotoIDs = Set(duplicatePhotos.map(\.id))
        sheet = .approval
    }

    @discardableResult
    func confirmDeletion(at date: Date = .now) -> Bool {
        now = date
        guard isAuthorized, grant?[rule: .delete] != .deny, !approvedPhotoIDs.isEmpty,
              approvedPhotoIDs.isSubset(of: Set(duplicatePhotos.map(\.id))) else {
            approvedPhotoIDs = []
            notice = "This approval is no longer valid. Review the current access and try again."
            sheet = nil
            return false
        }
        let count = approvedPhotoIDs.count
        recentlyDeleted.append(contentsOf: pendingPhotos)
        photos.removeAll { approvedPhotoIDs.contains($0.id) }
        approvedPhotoIDs = []
        append("Moved \(count) photos to Recently Deleted", detail: "Confirmed by you. Originals are kept in Recently Deleted and can be restored. Skydive cannot erase them permanently.", symbol: "trash", at: date)
        sheet = .activity
        return true
    }

    func declineDeletion() {
        approvedPhotoIDs = []
        append("Move to Trash declined", detail: "No photos were changed.", symbol: "hand.raised", at: now)
        sheet = .activity
    }

    func restorePhotos(_ ids: Set<Int>, at date: Date = .now) {
        let restored = recentlyDeleted.filter { ids.contains($0.id) }
        guard !restored.isEmpty else { return }
        photos.append(contentsOf: restored)
        photos.sort { $0.id < $1.id }
        recentlyDeleted.removeAll { ids.contains($0.id) }
        append("Restored \(restored.count) photos", detail: "Restored by you to their original albums. Agent access was not changed.", symbol: "arrow.uturn.backward", at: date)
    }

    func reset() {
        photos = DemoPhoto.samples
        recentlyDeleted = []
        grant = nil
        state = .inactive
        progress = 0
        workTotal = 0
        receipts = []
        approvedPhotoIDs = []
        expiresAt = nil
        islandExpanded = false
        sheet = nil
        notice = nil
    }

    private func tickWithoutProgress() {
        now = .now
        if let expiresAt, now >= expiresAt { state = .expired }
    }

    private func append(_ title: String, detail: String, symbol: String, at date: Date) {
        receipts.insert(DemoReceipt(title: title, detail: detail, symbol: symbol, date: date), at: 0)
    }
}
