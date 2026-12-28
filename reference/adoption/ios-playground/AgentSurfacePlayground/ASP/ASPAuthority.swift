import CryptoKit
import Foundation
import Observation

struct ASPConsent {
    let id = ASPContract.id()
    let draft: GrantDraft
    let photoIDs: [Int]
    let expiresAt: Date
}

struct ASPApproval {
    let id = ASPContract.id()
    let invocation: ASPInvocation
    let expiresAt: Date
    var approved = false
}

/// Only called by the trusted host's consent callback. It is not exposed to the scripted agent.
enum ASPGrantIssuer {
    static func issue(_ consent: ASPConsent, ownerApproved: Bool, state: inout ASPStoredState,
                      at date: Date) throws {
        guard ownerApproved, date < consent.expiresAt,
              !state.consumedConsentIDs.contains(consent.id) else { throw ASPFailure("consent_invalid") }
        guard PhotoAction.allCases.contains(where: { consent.draft[rule: $0] != .deny }) else { throw ASPFailure("no_actions_selected") }
        let availableIDs = state.photos.filter { consent.draft.scope.contains($0) }.map(\.id).sorted()
        guard availableIDs == consent.photoIDs else { throw ASPFailure("consent_scope_changed") }
        guard !availableIDs.isEmpty else { throw ASPFailure("empty_photo_scope") }
        let requestedExpiry: Date
        switch consent.draft.duration {
        case .session, .hour: requestedExpiry = date.addingTimeInterval(3600)
        case .today: requestedExpiry = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: date)) ?? date
        }
        // Whole seconds are the wire representation; store the exact same value used in the hash.
        let expiresAt = Date(timeIntervalSince1970: floor(min(date.addingTimeInterval(86_400), requestedExpiry).timeIntervalSince1970))
        let identity = try ASPIdentity(at: date)
        try identity.verify(at: date)
        let id = UUID()
        let credential = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
        let document = ASPDocuments.grant(id: id, draft: consent.draft, photoIDs: consent.photoIDs,
                                          identity: identity, expiresAt: expiresAt)
        if let previous = state.grant { state.grantHistory.append(previous.document) }
        state.grant = ASPGrantRecord(id: id, document: document, draft: consent.draft,
                                    photoIDs: consent.photoIDs, expiresAt: expiresAt, identity: identity,
                                    credentialDigest: ASPJSON.digest(credential))
        state.runtimeCredential = credential
        state.sessionID = ASPContract.id()
        state.generation += 1
        state.paused = consent.draft[rule: .view] != .allow || consent.photoIDs.isEmpty
        state.consumedConsentIDs.insert(consent.id)
    }
}

enum ASPAuthorization {
    static func check(_ invocation: ASPInvocation, credential: Data, state: ASPStoredState,
                      approval: ASPApproval?, at date: Date, checkResources: Bool = true) throws {
        guard let grant = state.grant, !grant.revoked else { throw ASPFailure("grant_revoked") }
        guard date < grant.expiresAt else { throw ASPFailure("grant_expired") }
        guard ASPJSON.digest(credential) == grant.credentialDigest else { throw ASPFailure("credential_invalid") }
        guard grant.document.verifies("grant", field: "grant_hash"),
              grant.document == ASPDocuments.grant(id: grant.id, draft: grant.draft, photoIDs: grant.photoIDs,
                                                   identity: grant.identity, expiresAt: grant.expiresAt),
              invocation.grantID == grant.id.uuidString.lowercased(), invocation.grantHash == grant.hash else {
            throw ASPFailure("grant_binding_mismatch")
        }
        try grant.identity.verify(at: date)
        guard invocation.surfaceHash == ASPDocuments.surface["surface_hash"]?.string else { throw ASPFailure("surface_incompatible") }
        guard invocation.sessionID == state.sessionID, invocation.generation == state.generation else { throw ASPFailure("session_invalid") }
        guard grant.draft[rule: invocation.action] != .deny else { throw ASPFailure("action_denied") }
        guard !invocation.photoIDs.isEmpty, invocation.photoIDs.count <= 36,
              invocation.photoIDs.allSatisfy({ (0..<36).contains($0) }),
              invocation.photoIDs == Array(Set(invocation.photoIDs)).sorted(),
              !invocation.idempotencyKey.isEmpty, !invocation.executionID.isEmpty else { throw ASPFailure("schema_invalid") }
        guard Set(invocation.photoIDs).isSubset(of: Set(grant.photoIDs)) else { throw ASPFailure("resource_out_of_scope") }
        // Pausing stops autonomous work. A fresh owner-confirmed action may run while paused.
        guard !state.paused || approval?.approved == true else { throw ASPFailure("agent_paused") }
        if checkResources {
            guard Set(invocation.photoIDs).isSubset(of: Set(state.photos.map(\.id))) else { throw ASPFailure("resource_unavailable") }
            if grant.draft[rule: invocation.action] == .ask {
                guard let approval, approval.approved, invocation.approvalID == approval.id,
                      date < approval.expiresAt, sameApprovalInvocation(invocation, approval.invocation) else {
                    throw ASPFailure("approval_required")
                }
            }
        }
    }

    static func sameApprovalInvocation(_ lhs: ASPInvocation, _ rhs: ASPInvocation) -> Bool {
        var lhs = lhs
        var rhs = rhs
        lhs.approvalID = nil
        rhs.approvalID = nil
        return lhs == rhs
    }
}

/// Owns the trusted local issuer, mediator and Photos application state. All authority transactions
/// are synchronous on one actor: no effect can race an approval, pause, expiry check or revocation.
@MainActor @Observable final class ASPSystem {
    private(set) var state = ASPStoredState()
    private let storage: any ASPStateStorage
    private(set) var startupFailure: String?
    private var hasStoredState = false
    private var consents: [String: ASPConsent] = [:]
    private var approvals: [String: ASPApproval] = [:]

    init(storage: any ASPStateStorage = ASPMemoryStore()) {
        self.storage = storage
        do {
            if var restored = try storage.load() {
                hasStoredState = true
                guard restored.version == 1 else { throw ASPFailure("store_version_unsupported") }
                // Reopening the process creates a new session generation. Old requests and pending
                // approvals cannot resume; the bounded Grant remains available for explicit Resume.
                restored.generation += 1
                restored.paused = true
                try storage.save(restored)
                state = restored
            }
        } catch { startupFailure = String(localized: "Protocol storage could not be opened. Access is disabled. Reset Demo to start a new local ledger.") }
    }

    var active: ASPGrantRecord? { state.grant }
    var exchanges: [ASPExchange] { state.exchanges }

    func prepareConsent(_ draft: GrantDraft, at date: Date) throws -> ASPConsent {
        try ready()
        let consent = ASPConsent(draft: draft, photoIDs: state.photos.filter { draft.scope.contains($0) }.map(\.id).sorted(),
                                 expiresAt: date.addingTimeInterval(120))
        consents[consent.id] = consent
        return consent
    }

    func issue(consentID: String, ownerApproved: Bool, at date: Date) throws {
        try ready()
        guard let consent = consents[consentID] else { throw ASPFailure("consent_invalid") }
        var next = state
        try ASPGrantIssuer.issue(consent, ownerApproved: ownerApproved, state: &next, at: date)
        try commit(next)
        consents.removeAll()
        approvals.removeAll()
    }

    func isAuthorized(at date: Date) -> Bool {
        guard startupFailure == nil, let grant = active, !grant.revoked, date < grant.expiresAt,
              grant.document.verifies("grant", field: "grant_hash") else { return false }
        return (try? grant.identity.verify(at: date)) != nil
    }

    func makeInvocation(action: PhotoAction, photoIDs: [Int]) throws -> ASPInvocation {
        try ready()
        guard let grant = active else { throw ASPFailure("grant_required") }
        return ASPInvocation(sessionID: state.sessionID, generation: state.generation,
                             grantID: grant.id.uuidString.lowercased(), grantHash: grant.hash,
                             surfaceHash: ASPDocuments.surface["surface_hash"]!.string!, action: action,
                             photoIDs: photoIDs.sorted())
    }

    func prepareApproval(action: PhotoAction, photoIDs: [Int], at date: Date) throws -> ASPApproval {
        guard isAuthorized(at: date), let grant = active, grant.draft[rule: action] != .deny else { throw ASPFailure("action_denied") }
        let invocation = try makeInvocation(action: action, photoIDs: photoIDs)
        guard Set(photoIDs).isSubset(of: Set(grant.photoIDs)), !photoIDs.isEmpty else { throw ASPFailure("resource_out_of_scope") }
        let approval = ASPApproval(invocation: invocation, expiresAt: min(grant.expiresAt, date.addingTimeInterval(120)))
        approvals[approval.id] = approval
        return approval
    }

    func confirmApproval(_ id: String, at date: Date) throws -> ASPExchange {
        guard var approval = approvals[id], date < approval.expiresAt else { throw ASPFailure("approval_invalid") }
        approval.approved = true
        approvals[id] = approval
        var invocation = approval.invocation
        invocation.approvalID = approval.id
        defer { approvals[id] = nil }
        return try perform(invocation, at: date)
    }

    func cancelApprovals() { approvals.removeAll() }

    func pause(_ paused: Bool, at date: Date) throws {
        guard isAuthorized(at: date) else { throw ASPFailure("grant_inactive") }
        if !paused, active?.draft[rule: .view] != .allow { throw ASPFailure("view_access_required") }
        guard state.paused != paused else { return }
        var next = state
        next.paused = paused
        next.generation += 1
        try commit(next)
        approvals.removeAll()
    }

    func revoke() throws {
        try storageReady()
        var next = state
        next.grant?.revoked = true
        next.paused = true
        next.runtimeCredential = nil
        next.generation += 1
        try commit(next)
        approvals.removeAll()
        consents.removeAll()
    }

    func restoreByOwner(_ ids: Set<Int>) throws {
        try storageReady()
        var next = state
        let photos = next.trash.filter { ids.contains($0.id) }
        guard !photos.isEmpty else { return }
        next.photos.append(contentsOf: photos)
        next.photos.sort { $0.id < $1.id }
        next.trash.removeAll { ids.contains($0.id) }
        next.clearChanges(.delete, ids: ids)
        next.revision += 1
        try commit(next)
    }

    /// Owner action in Photos, independent of delegated access. A running task may
    /// add more photos during confirmation. Undo only the exact additions reviewed.
    func undoByOwner(_ change: PhotoChange) throws {
        try storageReady()
        guard let current = state.pendingChanges.first(where: { $0.id == change.id }),
              change.grantID == current.grantID, change.action == current.action,
              !change.sources.isEmpty,
              change.sources.allSatisfy({ current.sources[$0.key] == $0.value })
        else { throw ASPFailure("change_unavailable") }
        let ids = change.photoIDs
        switch change.action {
        case .organize:
            var next = state
            next.organizedIDs.subtract(ids)
            next.clearChanges(.organize, ids: ids)
            // Keep completedIDs so the next tick cannot redo an undone addition.
            next.revision += 1
            try commit(next)
        case .delete:
            try restoreByOwner(ids)
        default:
            throw ASPFailure("change_unavailable")
        }
    }

    func reset() throws {
        // Explicit host reset is the only recovery from a corrupt/unreadable authority store.
        let next = ASPStoredState()
        try storage.save(next)
        state = next
        startupFailure = nil
        hasStoredState = true
        approvals.removeAll()
        consents.removeAll()
    }

    func migrateSamples(photos: [DemoPhoto], trash: [DemoPhoto]) throws {
        try storageReady()
        guard !hasStoredState, state.grant == nil, state.exchanges.isEmpty else { return }
        // Legacy UI snapshots are not authority. Accept only exact, known bundled sample records.
        let all = photos + trash
        guard Set(all.map(\.id)).count == DemoPhoto.samples.count, all.count == DemoPhoto.samples.count,
              all.allSatisfy({ DemoPhoto.samples.contains($0) }) else { return }
        var next = state
        next.photos = photos
        next.trash = trash
        try commit(next)
    }

    private func ready() throws {
        try storageReady()
        guard state.exchanges.count < 4096, state.runtimeReceipts.count < 4096,
              state.consumedConsentIDs.count < 4096 else { throw ASPFailure("local_ledger_full") }
    }

    private func storageReady() throws {
        guard startupFailure == nil else { throw ASPFailure("storage_unavailable") }
    }

    func commit(_ next: ASPStoredState) throws {
        try storage.save(next)
        state = next
        hasStoredState = true
    }

    // MARK: Runtime mediation

    func perform(_ invocation: ASPInvocation, at date: Date) throws -> ASPExchange {
        try ready()
        let credential = state.runtimeCredential ?? Data()
        let approval = invocation.approvalID.flatMap { approvals[$0] }
        let existing = state.exchanges.first { $0.invocation.grantID == invocation.grantID && $0.invocation.idempotencyKey == invocation.idempotencyKey && $0.succeeded }
        do {
            try ASPAuthorization.check(invocation, credential: credential, state: state, approval: approval, at: date, checkResources: existing == nil)
        } catch let failure as ASPFailure {
            let receipt = ASPReceipt.make(role: "runtime", invocation: invocation, grant: active,
                                          reason: failure.code, parent: nil, output: nil, effects: nil, at: date)
            let denied = ASPExchange(id: ASPContract.id(), date: date, invocation: invocation,
                                     runtimeReceipt: receipt, appReceipt: nil,
                                     response: ASPReceipt.error(failure.code), denial: failure.code)
            var next = state
            next.exchanges.append(denied)
            try commit(next)
            return denied
        }
        if let existing {
            guard existing.invocation.sameExecution(as: invocation) else { throw ASPFailure("idempotency_conflict") }
            // Replay is still authorized at both boundaries. No fresh receipt or second effect.
            return try execute(existing.invocation, request: existing.request, credential: credential,
                               runtimeReceipt: existing.runtimeReceipt, at: date)
        }
        let receipt = ASPReceipt.make(role: "runtime", invocation: invocation, grant: active,
                                      reason: nil, parent: nil, output: nil, effects: nil, at: date)
        var next = state
        next.runtimeReceipts[receipt["receipt_hash"]!.string!] = receipt
        try commit(next) // Finalize and retain runtime evidence before forwarding.
        do {
            return try execute(invocation, request: invocation.request(parent: receipt["receipt_hash"]?.string),
                               credential: credential, runtimeReceipt: receipt, at: date)
        } catch let failure as ASPFailure {
            // Rejection before application admission is not an application execution receipt.
            let denied = ASPExchange(id: ASPContract.id(), date: date, invocation: invocation,
                                     runtimeReceipt: receipt, appReceipt: nil,
                                     response: ASPReceipt.error(failure.code), denial: failure.code)
            var deniedState = state
            deniedState.exchanges.append(denied)
            try commit(deniedState)
            return denied
        }
    }

    // MARK: Photos application admission — independently callable, never trusts a runtime verdict

    func execute(_ invocation: ASPInvocation, request: ASPJSON, credential: Data,
                 runtimeReceipt: ASPJSON, at date: Date) throws -> ASPExchange {
        try ready()
        let parent = runtimeReceipt["receipt_hash"]?.string ?? ""
        let existing = state.exchanges.first { $0.invocation.grantID == invocation.grantID && $0.invocation.idempotencyKey == invocation.idempotencyKey && $0.succeeded }
        let approval = invocation.approvalID.flatMap { approvals[$0] }
        try ASPAuthorization.check(invocation, credential: credential, state: state, approval: approval, at: date, checkResources: existing == nil)
        guard request == invocation.request(parent: parent),
              state.runtimeReceipts[parent] == runtimeReceipt,
              ASPReceipt.verifyRuntime(runtimeReceipt, invocation: invocation, grant: active) else { throw ASPFailure("integrity_mismatch") }
        if let existing {
            guard existing.invocation.sameExecution(as: invocation) else { throw ASPFailure("idempotency_conflict") }
            return existing
        }

        var next = state
        let selected = state.photos.filter { invocation.photoIDs.contains($0.id) }
        var output: ASPJSON?
        var effects: ASPJSON?
        do {
            switch invocation.action {
            case .view, .share: break // Share is a local, non-persisted proposal; no external delivery.
            case .edit: next.editedIDs.formUnion(invocation.photoIDs)
            case .organize: next.organizedIDs.formUnion(invocation.photoIDs)
            case .delete:
                next.trash.append(contentsOf: selected)
                next.photos.removeAll { invocation.photoIDs.contains($0.id) }
            }
            if invocation.action.changesPhotos { next.revision += 1 }
            if invocation.action == .view || invocation.action == .organize {
                next.grant?.completedIDs.formUnion(invocation.photoIDs)
            }
            output = .object([
                "photo_ids": .ids(invocation.photoIDs), "count": .integer(selected.count),
                "revision": .integer(next.revision), "operation": .string(invocation.action.aspID)
            ])
            effects = ASPDocuments.effects(for: invocation)
        }
        let appReceipt = ASPReceipt.make(role: "application", invocation: invocation, grant: active,
                                         reason: nil, parent: parent, output: output, effects: effects, at: date)
        let response = ASPReceipt.response(invocation: invocation, appReceipt: appReceipt, output: output, effects: effects, denial: nil)
        let exchange = ASPExchange(id: ASPContract.id(), date: date, invocation: invocation,
                                  runtimeReceipt: runtimeReceipt, appReceipt: appReceipt, response: response, denial: nil)
        guard ASPReceipt.verify(exchange, grant: active) else { throw ASPFailure("result_verification_failed") }
        if invocation.action == .organize {
            next.track(exchange, addedIDs: next.organizedIDs.subtracting(state.organizedIDs))
        } else if invocation.action == .delete {
            next.track(exchange, addedIDs: Set(invocation.photoIDs))
        }
        next.exchanges.append(exchange)
        // The effect is a change to this candidate value. If persistence fails, neither the live
        // library nor idempotency/receipt state changes, and no success is returned.
        try commit(next)
        if let approvalID = invocation.approvalID { approvals[approvalID] = nil }
        return exchange
    }
}
