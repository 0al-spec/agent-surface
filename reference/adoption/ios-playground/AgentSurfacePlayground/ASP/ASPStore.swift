import CryptoKit
import Foundation
import Security

struct ASPGrantRecord: Codable, Equatable {
    let id: UUID
    let document: ASPJSON
    let draft: GrantDraft
    let photoIDs: [Int]
    let expiresAt: Date
    let identity: ASPIdentity
    let credentialDigest: String
    var revoked = false
    var completedIDs: Set<Int> = []
    var hash: String { document["grant_hash"]!.string! }
}

/// Local Photos bookkeeping. Each outstanding change refers to the exchanges that
/// actually changed membership. An album run groups additions under one Grant.
struct PhotoChange: Identifiable, Codable, Hashable {
    let id: String
    let grantID: String
    let action: PhotoAction
    let date: Date
    var sources: [Int: String]
    var photoIDs: Set<Int> { Set(sources.keys) }
}

struct ASPStoredState: Codable, Equatable {
    var version = 1
    var photos = DemoPhoto.samples
    var trash: [DemoPhoto] = []
    var organizedIDs: Set<Int> = []
    var editedIDs: Set<Int> = []
    // Older ledgers have no reliable before-state. Don't infer it from their receipts.
    private var changes: [PhotoChange]?
    var pendingChanges: [PhotoChange] { changes ?? [] }
    var revision = 0
    var grant: ASPGrantRecord?
    var grantHistory: [ASPJSON] = []
    // Confidential runtime material is only persisted inside the sealed local store.
    var runtimeCredential: Data?
    var sessionID = ASPContract.id()
    var generation = 1
    var paused = true
    var consumedConsentIDs: Set<String> = []
    var runtimeReceipts: [String: ASPJSON] = [:]
    var exchanges: [ASPExchange] = []

    mutating func track(_ exchange: ASPExchange, addedIDs: Set<Int>) {
        let request = exchange.invocation
        guard !addedIDs.isEmpty else { return }
        var pending = pendingChanges
        let sources = Dictionary(uniqueKeysWithValues: addedIDs.map { ($0, exchange.id) })
        if request.action == .organize,
           let index = pending.firstIndex(where: { $0.action == .organize && $0.grantID == request.grantID }) {
            pending[index].sources.merge(sources) { _, latest in latest }
        } else {
            pending.insert(PhotoChange(id: exchange.id, grantID: request.grantID, action: request.action,
                                       date: exchange.date, sources: sources), at: 0)
        }
        changes = pending
    }

    mutating func clearChanges(_ action: PhotoAction, ids: Set<Int>) {
        changes = pendingChanges.compactMap { change in
            guard change.action == action else { return change }
            var remaining = change
            remaining.sources = change.sources.filter { !ids.contains($0.key) }
            return remaining.sources.isEmpty ? nil : remaining
        }
    }
}

@MainActor protocol ASPStateStorage: AnyObject {
    func load() throws -> ASPStoredState?
    func save(_ state: ASPStoredState) throws
}

@MainActor final class ASPMemoryStore: ASPStateStorage {
    var saved: ASPStoredState?
    var failWrites = false
    func load() throws -> ASPStoredState? { saved }
    func save(_ state: ASPStoredState) throws {
        if failWrites { throw ASPFailure("storage_unavailable") }
        saved = state
    }
}

@MainActor final class ASPUnavailableStore: ASPStateStorage {
    func load() throws -> ASPStoredState? { throw ASPFailure("storage_unavailable") }
    func save(_ state: ASPStoredState) throws { throw ASPFailure("storage_unavailable") }
}

/// Atomic file replacement commits library changes, deduplication state and receipts together.
/// AES-GCM protects authority at rest; the device-only key is kept in Keychain, never UserDefaults.
@MainActor final class ASPSealedStore: ASPStateStorage {
    private let url: URL
    private let service = "org.zeroal.AgentSurfacePlayground.asp-ledger"
    private var cachedKey: SymmetricKey?
    private let associatedData = Data("ASP Photos local store v1".utf8)

    init() throws {
        let directory = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                    appropriateFor: nil, create: true)
        url = directory.appendingPathComponent("asp-ledger-v1.sealed")
    }

    func load() throws -> ASPStoredState? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        let clear = try AES.GCM.open(AES.GCM.SealedBox(combined: data), using: key(create: false), authenticating: associatedData)
        let state = try JSONDecoder().decode(ASPStoredState.self, from: clear)
        guard state.version == 1 else { throw ASPFailure("store_version_unsupported") }
        return state
    }

    func save(_ state: ASPStoredState) throws {
        let data = try JSONEncoder().encode(state)
        let sealed = try AES.GCM.seal(data, using: key(create: true), authenticating: associatedData)
        guard let combined = sealed.combined else { throw ASPFailure("storage_unavailable") }
        try combined.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        var excluded = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        // Exclusion is metadata, not the authority commit. A failure cannot turn a successful
        // atomic write into an apparent rollback that would admit the same effect twice.
        try? excluded.setResourceValues(values)
    }

    private func key(create: Bool) throws -> SymmetricKey {
        if let cachedKey { return cachedKey }
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrService as String: service, kSecAttrAccount as String: "ledger-v1"]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query.merging([kSecReturnData as String: true]) { _, new in new } as CFDictionary, &result)
        if status == errSecSuccess, let data = result as? Data, data.count == 32 {
            let key = SymmetricKey(data: data)
            cachedKey = key
            return key
        }
        guard status == errSecItemNotFound, create else { throw ASPFailure("secure_store_unavailable") }
        let key = SymmetricKey(size: .bits256)
        let data = key.withUnsafeBytes { Data($0) }
        let attributes = query.merging([
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]) { _, new in new }
        guard SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess else { throw ASPFailure("secure_store_unavailable") }
        cachedKey = key
        return key
    }
}
