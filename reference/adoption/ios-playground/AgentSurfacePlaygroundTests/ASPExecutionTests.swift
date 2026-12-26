import CryptoKit
import Foundation
import Testing
@testable import AgentSurfacePlayground

@MainActor
struct ASPExecutionTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func issued(_ preset: GrantPreset = .organize, store: ASPMemoryStore = ASPMemoryStore()) throws -> ASPSystem {
        let system = ASPSystem(storage: store)
        var draft = GrantDraft()
        draft.select(preset)
        draft.duration = .hour
        let consent = try system.prepareConsent(draft, at: start)
        try system.issue(consentID: consent.id, ownerApproved: true, at: start)
        return system
    }

    private func parent(for invocation: ASPInvocation, in system: ASPSystem) throws -> ASPJSON {
        let receipt = ASPReceipt.make(role: "runtime", invocation: invocation, grant: system.active,
                                      reason: nil, parent: nil, output: nil, effects: nil, at: start)
        var candidate = system.state
        candidate.runtimeReceipts[receipt["receipt_hash"]!.string!] = receipt
        try system.commit(candidate)
        return receipt
    }

    @Test func canonicalHashMatchesIndependentASPGoldenVector() throws {
        let document: ASPJSON = .object(["z": .integer(1), "a": .string("x")])
        #expect(document.canonical == "{\"a\":\"x\",\"z\":1}")
        #expect(document.hash("manifest") == "sha-256:Mckhl9gi8ePkXnuOJtPFNE1pe9LhilOGu1OgzxsXb8A")
        let unicode: ASPJSON = .object(["\u{fb33}": .integer(2), "😀": .integer(1), "\r": .string("\n\t\"\\")])
        #expect(unicode.canonical == "{\"\\r\":\"\\n\\t\\\"\\\\\",\"😀\":1,\"דּ\":2}")
        #expect(throws: (any Error).self) { try JSONDecoder().decode(ASPJSON.self, from: Data("1.5".utf8)) }
        let signed = document.sealed("grant", field: "grant_hash")
        #expect(signed.verifies("grant", field: "grant_hash"))
        #expect(!signed.setting("z", .integer(2)).verifies("grant", field: "grant_hash"))
        #expect(document.hash("grant") != document.hash("manifest"))
    }

    @Test func issuanceRequiresExactFreshUnconsumedConsentAndCommitsCredential() throws {
        let store = ASPMemoryStore()
        let system = ASPSystem(storage: store)
        let consent = try system.prepareConsent(GrantDraft(), at: start)
        #expect(throws: ASPFailure("consent_invalid")) { try system.issue(consentID: consent.id, ownerApproved: false, at: start) }
        #expect(system.active == nil)
        try system.issue(consentID: consent.id, ownerApproved: true, at: start)
        let grant = try #require(system.active)
        #expect(grant.photoIDs == Array(0..<24))
        #expect(grant.document.verifies("grant", field: "grant_hash"))
        #expect(grant.document["actions"] == .strings(["photos.read"]))
        #expect(grant.document["delegate"]?["identity_evidence"] == grant.document["credential_binding"]?["identity_evidence"])
        #expect(store.saved?.runtimeCredential?.count == 32)
        #expect(ASPJSON.digest(try #require(store.saved?.runtimeCredential)) == grant.credentialDigest)
        #expect(throws: ASPFailure("consent_invalid")) { try system.issue(consentID: consent.id, ownerApproved: true, at: start) }
        let stale = try system.prepareConsent(GrantDraft(), at: start)
        #expect(throws: ASPFailure("consent_invalid")) { try system.issue(consentID: stale.id, ownerApproved: true, at: start.addingTimeInterval(121)) }
    }

    @Test func failedIssuanceDoesNotConsumeConsentOrMintLiveAuthority() throws {
        let store = ASPMemoryStore()
        let system = ASPSystem(storage: store)
        let consent = try system.prepareConsent(GrantDraft(), at: start)
        store.failWrites = true
        #expect(throws: ASPFailure("storage_unavailable")) { try system.issue(consentID: consent.id, ownerApproved: true, at: start) }
        #expect(system.active == nil)
        #expect(system.state.runtimeCredential == nil)
        store.failWrites = false
        try system.issue(consentID: consent.id, ownerApproved: true, at: start)
        #expect(system.active != nil)
    }

    @Test func runtimeDeniesOutOfScopeAndDeniedActionsWithoutAnAppReceipt() throws {
        let system = try issued(.readOnly)
        for (action, ids, reason) in [(PhotoAction.view, [25], "resource_out_of_scope"), (.delete, [1], "action_denied")] {
            let result = try system.perform(system.makeInvocation(action: action, photoIDs: ids), at: start)
            #expect(result.denial == reason)
            #expect(result.appReceipt == nil)
            #expect(result.runtimeReceipt["result"] == .string("denied"))
            #expect(ASPReceipt.verify(result, grant: system.active))
        }
        #expect(system.state.photos.count == 36)
        #expect(system.state.trash.isEmpty)
        #expect(system.state.runtimeReceipts.isEmpty)
    }

    @Test func applicationIndependentlyRejectsWrongCredentialAndBroaderScope() throws {
        let system = try issued()
        let request = try system.makeInvocation(action: .organize, photoIDs: [0])
        let receipt = try parent(for: request, in: system)
        #expect(throws: ASPFailure("credential_invalid")) {
            try system.execute(request, request: request.request(parent: receipt["receipt_hash"]?.string),
                               credential: Data(repeating: 0, count: 32), runtimeReceipt: receipt, at: start)
        }
        let outside = try system.makeInvocation(action: .organize, photoIDs: [24])
        let falseAllow = try parent(for: outside, in: system)
        #expect(throws: ASPFailure("resource_out_of_scope")) {
            try system.execute(outside, request: outside.request(parent: falseAllow["receipt_hash"]?.string),
                               credential: system.state.runtimeCredential!, runtimeReceipt: falseAllow, at: start)
        }
        #expect(system.state.organizedIDs.isEmpty)
    }

    @Test func applicationRejectsUntrustedParentAndTamperedWireInput() throws {
        let system = try issued()
        let request = try system.makeInvocation(action: .organize, photoIDs: [0])
        let unregistered = ASPReceipt.make(role: "runtime", invocation: request, grant: system.active,
                                           reason: nil, parent: nil, output: nil, effects: nil, at: start)
        #expect(throws: ASPFailure("integrity_mismatch")) {
            try system.execute(request, request: request.request(parent: unregistered["receipt_hash"]?.string),
                               credential: system.state.runtimeCredential!, runtimeReceipt: unregistered, at: start)
        }
        let receipt = try parent(for: request, in: system)
        let wire = request.request(parent: receipt["receipt_hash"]?.string)
        let altered = wire.setting("payload", wire["payload"]!.setting("input_hash", .string("sha-256:wrong")))
        #expect(throws: ASPFailure("integrity_mismatch")) {
            try system.execute(request, request: altered, credential: system.state.runtimeCredential!, runtimeReceipt: receipt, at: start)
        }
        #expect(system.state.revision == 0)
    }

    @Test func effectReceiptAndReplayAreAtomicAndExactlyBound() throws {
        let store = ASPMemoryStore()
        let system = try issued(store: store)
        let invocation = try system.makeInvocation(action: .organize, photoIDs: [0, 2])
        let first = try system.perform(invocation, at: start)
        #expect(first.succeeded)
        #expect(system.state.organizedIDs == [0, 2])
        #expect(system.state.revision == 1)
        #expect(store.saved == system.state)
        #expect(ASPReceipt.verify(first, grant: system.active))
        #expect(first.appReceipt?["parent_receipt_hash"] == first.runtimeReceipt["receipt_hash"])
        #expect(first.appReceipt?["span_id"] != first.runtimeReceipt["span_id"])
        let replay = try system.perform(invocation, at: start.addingTimeInterval(1))
        #expect(replay == first)
        #expect(system.state.exchanges.count == 1)
        #expect(system.state.revision == 1)
        var tracedRetry = invocation
        tracedRetry.traceID = String(repeating: "a", count: 32)
        tracedRetry.spanID = String(repeating: "b", count: 16)
        #expect(try system.perform(tracedRetry, at: start).id == first.id)
        var conflicting = invocation
        conflicting.photoIDs = [4]
        #expect(throws: ASPFailure("idempotency_conflict")) { try system.perform(conflicting, at: start) }
        #expect(system.state.organizedIDs == [0, 2])
        try system.revoke()
        #expect(try system.perform(invocation, at: start).denial == "grant_revoked")
        #expect(system.state.revision == 1)
    }

    @Test func failedApplicationCommitLeavesEffectsAndResultAbsent() throws {
        let store = ASPMemoryStore()
        let system = try issued(store: store)
        let invocation = try system.makeInvocation(action: .organize, photoIDs: [0])
        let receipt = try parent(for: invocation, in: system)
        let before = system.state
        store.failWrites = true
        #expect(throws: ASPFailure("storage_unavailable")) {
            try system.execute(invocation, request: invocation.request(parent: receipt["receipt_hash"]?.string),
                               credential: system.state.runtimeCredential!, runtimeReceipt: receipt, at: start)
        }
        #expect(system.state == before)
        #expect(store.saved == before)
        store.failWrites = false
        #expect(try system.execute(invocation, request: invocation.request(parent: receipt["receipt_hash"]?.string),
                                   credential: system.state.runtimeCredential!, runtimeReceipt: receipt, at: start).succeeded)
        #expect(system.state.revision == 1)
    }

    @Test func approvalIsOneUseExactAndCannotOutliveGrantOrSession() throws {
        let system = try issued()
        let direct = try system.makeInvocation(action: .delete, photoIDs: [1, 3])
        #expect(try system.perform(direct, at: start).denial == "approval_required")
        let pending = try system.prepareApproval(action: .delete, photoIDs: [1, 3], at: start)
        let result = try system.confirmApproval(pending.id, at: start)
        #expect(result.succeeded)
        #expect(system.state.trash.map(\.id) == [1, 3])
        #expect(throws: ASPFailure("approval_invalid")) { try system.confirmApproval(pending.id, at: start) }
        let stale = try system.prepareApproval(action: .delete, photoIDs: [5], at: start)
        #expect(throws: ASPFailure("approval_invalid")) { try system.confirmApproval(stale.id, at: start.addingTimeInterval(121)) }
        let paused = try system.prepareApproval(action: .delete, photoIDs: [5], at: start)
        try system.pause(true, at: start)
        #expect(throws: ASPFailure("approval_invalid")) { try system.confirmApproval(paused.id, at: start) }
        let ownerConfirmed = try system.prepareApproval(action: .delete, photoIDs: [5], at: start)
        #expect(try system.confirmApproval(ownerConfirmed.id, at: start).succeeded)
        let revoked = try system.prepareApproval(action: .delete, photoIDs: [7], at: start)
        try system.revoke()
        #expect(throws: ASPFailure("approval_invalid")) { try system.confirmApproval(revoked.id, at: start) }
        #expect(system.state.trash.count == 3)
    }

    @Test func staleBindingsExpiryAndUnsortedInputsFailClosed() throws {
        let system = try issued()
        let original = try system.makeInvocation(action: .view, photoIDs: [0])
        var cases: [(ASPInvocation, String)] = []
        var changed = original; changed.grantHash = "sha-256:wrong"; cases.append((changed, "grant_binding_mismatch"))
        changed = original; changed.surfaceHash = "sha-256:wrong"; cases.append((changed, "surface_incompatible"))
        changed = original; changed.generation += 1; cases.append((changed, "session_invalid"))
        changed = original; changed.photoIDs = [1, 0]; cases.append((changed, "schema_invalid"))
        for (invocation, reason) in cases { #expect(try system.perform(invocation, at: start).denial == reason) }
        #expect(try system.perform(original, at: start.addingTimeInterval(3601)).denial == "grant_expired")
        #expect(system.state.photos == DemoPhoto.samples)
    }

    @Test func registrationHasRealSignatureAndRejectsTampering() throws {
        let identity = try ASPIdentity(at: start)
        try identity.verify(at: start)
        let key = try P256.Signing.PublicKey(x963Representation: identity.issuerPublicKey)
        let signature = try P256.Signing.ECDSASignature(rawRepresentation: identity.signature)
        #expect(!key.isValidSignature(signature, for: identity.artifact.setting("subject", .string("another-agent")).canonicalData))
        #expect(throws: ASPFailure("identity_invalid")) { try identity.verify(at: start.addingTimeInterval(86_401)) }
        var revoked = identity; revoked.revoked = true
        #expect(throws: ASPFailure("identity_invalid")) { try revoked.verify(at: start) }
    }

    @Test func exportOmitsAuthoritySecretsAndReceiptsDetectChangedOutput() throws {
        let system = try issued()
        let result = try system.perform(system.makeInvocation(action: .organize, photoIDs: [0]), at: start)
        let export = system.evidenceBundle
        #expect(!export.canonical.contains(system.state.runtimeCredential!.base64URL))
        #expect(!export.canonical.contains(system.active!.credentialDigest))
        #expect(!export.canonical.contains("runtimeCredential"))
        var changed = result.response
        changed = changed.setting("payload", changed["payload"]!.setting("output", .object(["photo_ids": .ids([25])])))
        let tampered = ASPExchange(id: result.id, date: result.date, invocation: result.invocation,
                                   runtimeReceipt: result.runtimeReceipt, appReceipt: result.appReceipt, response: changed, denial: nil)
        #expect(!ASPReceipt.verify(tampered, grant: system.active))
        _ = try system.perform(system.makeInvocation(action: .view, photoIDs: [25]), at: start)
        let approval = try system.prepareApproval(action: .delete, photoIDs: [1, 3], at: start)
        #expect(try system.confirmApproval(approval.id, at: start).succeeded)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("asp-execution-evidence.json")
        try Data(system.evidenceBundle.pretty.utf8).write(to: url, options: .atomic)
        print("ASP_EVIDENCE: \(url.path)")
    }

    @Test func restartPreservesCommittedEvidenceButFencesOldRequestsAndApprovals() throws {
        let store = ASPMemoryStore()
        let system = try issued(store: store)
        let request = try system.makeInvocation(action: .organize, photoIDs: [0])
        let result = try system.perform(request, at: start)
        let approval = try system.prepareApproval(action: .delete, photoIDs: [1], at: start)
        let relaunched = ASPSystem(storage: store)
        #expect(relaunched.state.organizedIDs == [0])
        #expect(relaunched.state.exchanges == [result])
        #expect(relaunched.state.paused)
        #expect(try relaunched.perform(request, at: start).denial == "session_invalid")
        #expect(throws: ASPFailure("approval_invalid")) { try relaunched.confirmApproval(approval.id, at: start) }
        try relaunched.pause(false, at: start)
        #expect(try relaunched.perform(relaunched.makeInvocation(action: .view, photoIDs: [2]), at: start).succeeded)
    }

    @Test func legacyUIGrantDoesNotBecomeAuthorityAndUnavailableStoreFailsClosed() throws {
        let old = DemoSession()
        old.issue(GrantDraft())
        let fresh = DemoSession()
        fresh.restore(old.snapshot)
        #expect(!fresh.isAuthorized)
        #expect(fresh.grant == nil)
        let broken = ASPSystem(storage: ASPUnavailableStore())
        #expect(broken.startupFailure != nil)
        #expect(!broken.isAuthorized(at: start))
        #expect(throws: ASPFailure("storage_unavailable")) { try broken.prepareConsent(GrantDraft(), at: start) }
        let corruptStore = UnreadableAuthorityStore()
        let corrupt = ASPSystem(storage: corruptStore)
        #expect(throws: ASPFailure("storage_unavailable")) { try corrupt.migrateSamples(photos: DemoPhoto.samples, trash: []) }
        #expect(corruptStore.writes == 0)
    }

    @Test func fullLedgerStillAllowsRevocationAndOwnerRecovery() throws {
        let system = try issued()
        let approval = try system.prepareApproval(action: .delete, photoIDs: [1], at: start)
        #expect(try system.confirmApproval(approval.id, at: start).succeeded)
        var full = system.state
        full.consumedConsentIDs = Set((0..<4096).map(String.init))
        try system.commit(full)
        #expect(throws: ASPFailure("local_ledger_full")) { try system.makeInvocation(action: .view, photoIDs: [0]) }
        try system.revoke()
        #expect(!system.isAuthorized(at: start))
        try system.restoreByOwner([1])
        #expect(system.state.photos == DemoPhoto.samples)
    }

    @Test func manualSelectionBindsConsentAndBothAuthorizationChecks() throws {
        let store = ASPMemoryStore()
        let system = ASPSystem(storage: store)
        var draft = GrantDraft.todaysOrganization
        draft.scope.setIncluded(false, ids: [0])
        draft.scope.date = .lastHour
        #expect(DemoPhoto.samples.filter(draft.scope.contains).count == 7)
        draft.scope.date = .today
        let consent = try system.prepareConsent(draft, at: start)
        #expect(consent.photoIDs == Array(1..<24))
        try system.issue(consentID: consent.id, ownerApproved: true, at: start)
        let grant = try #require(system.active)
        #expect(grant.document["constraints"]?[ASPContract.localProfile]?["photo_ids"] == .ids(consent.photoIDs))
        let blocked = try system.makeInvocation(action: .organize, photoIDs: [0, 1])
        #expect(try system.perform(blocked, at: start).denial == "resource_out_of_scope")
        let receipt = try parent(for: blocked, in: system)
        let request = blocked.request(parent: receipt["receipt_hash"]?.string)
        let credential = try #require(system.state.runtimeCredential)
        #expect(throws: ASPFailure("resource_out_of_scope")) {
            try system.execute(blocked, request: request, credential: credential, runtimeReceipt: receipt, at: start)
        }
        #expect(system.state.organizedIDs.isEmpty)
        let restarted = ASPSystem(storage: store)
        try restarted.pause(false, at: start)
        #expect(restarted.active?.draft.scope.excludedIDs == [0])
        #expect(restarted.active?.photoIDs == consent.photoIDs)
        draft.scope.setIncluded(false, ids: Set(1..<24))
        let empty = try restarted.prepareConsent(draft, at: start)
        #expect(throws: ASPFailure("empty_photo_scope")) {
            try restarted.issue(consentID: empty.id, ownerApproved: true, at: start)
        }
        #expect(restarted.active?.id == grant.id)
    }

    @Test func albumUndoPreservesPriorAndSubsequentAdditionsAndOriginalReceipts() throws {
        let store = ASPMemoryStore()
        let system = try issued(store: store)
        let original = try system.makeInvocation(action: .organize, photoIDs: [1])
        _ = try system.perform(original, at: start)
        let consent = try system.prepareConsent(.todaysOrganization, at: start)
        try system.issue(consentID: consent.id, ownerApproved: true, at: start)
        let request = try system.makeInvocation(action: .organize, photoIDs: [1, 2, 3])
        let result = try system.perform(request, at: start)
        let preview = try #require(system.state.pendingChanges.first)
        #expect(preview.photoIDs == [2, 3])
        let later = try system.makeInvocation(action: .organize, photoIDs: [4])
        _ = try system.perform(later, at: start)
        let before = system.state
        store.failWrites = true
        #expect(throws: ASPFailure("storage_unavailable")) { try system.undoByOwner(preview) }
        #expect(system.state == before)
        store.failWrites = false
        try system.undoByOwner(preview)
        #expect(system.state.organizedIDs == [1, 4])
        #expect(system.state.pendingChanges.first?.photoIDs == [4])
        #expect(system.active == before.grant)
        #expect(try system.perform(request, at: start) == result)
        #expect(system.state.organizedIDs == [1, 4])
        #expect(system.exchanges == before.exchanges)
        #expect(throws: ASPFailure("change_unavailable")) { try system.undoByOwner(preview) }
        try system.revoke()
        let reloaded = ASPSystem(storage: store)
        let remaining = try #require(reloaded.state.pendingChanges.first)
        try reloaded.undoByOwner(remaining)
        #expect(reloaded.state.organizedIDs == [1])
        #expect(reloaded.active?.revoked == true)
        #expect(reloaded.exchanges == before.exchanges)
    }

    @Test func undoTrashOnlyRestoresRemainderOfExactMove() throws {
        let system = try issued()
        let first = try system.prepareApproval(action: .delete, photoIDs: [1, 3], at: start)
        _ = try system.confirmApproval(first.id, at: start)
        let preview = try #require(system.state.pendingChanges.first)
        try system.restoreByOwner([1])
        let second = try system.prepareApproval(action: .delete, photoIDs: [1], at: start)
        _ = try system.confirmApproval(second.id, at: start)
        #expect(throws: ASPFailure("change_unavailable")) { try system.undoByOwner(preview) }
        let remainder = try #require(system.state.pendingChanges.first { $0.id == preview.id })
        #expect(remainder.photoIDs == [3])
        try system.revoke()
        try system.undoByOwner(remainder)
        #expect(system.state.trash.map(\.id) == [1])
        #expect(system.state.pendingChanges.count == 1)
        #expect(system.exchanges.count == 2)
    }

    @Test func legacyStateDecodesWithoutExclusionsOrUndoHistory() throws {
        let system = try issued()
        let data = try JSONEncoder().encode(system.state)
        let json = String(decoding: data, as: UTF8.self)
        #expect(!json.contains("excludedIDs"))
        #expect(!json.contains("\"changes\""))
        let reloaded = try JSONDecoder().decode(ASPStoredState.self, from: data)
        #expect(reloaded.grant?.draft.scope == PhotoScope())
        #expect(reloaded.pendingChanges.isEmpty)
    }

    @Test func dismissingApprovalDiscardsPendingAuthority() {
        let session = DemoSession()
        var draft = GrantDraft()
        draft.select(.organize)
        session.issue(draft)
        session.requestDeletion()
        #expect(!session.pendingPhotos.isEmpty)
        session.sheet = nil
        #expect(session.pendingPhotos.isEmpty)
        #expect(!session.confirmDeletion())
        #expect(session.photos == DemoPhoto.samples)
    }
}

@MainActor private final class UnreadableAuthorityStore: ASPStateStorage {
    var writes = 0
    func load() throws -> ASPStoredState? { throw ASPFailure("integrity_mismatch") }
    func save(_ state: ASPStoredState) throws { writes += 1 }
}
