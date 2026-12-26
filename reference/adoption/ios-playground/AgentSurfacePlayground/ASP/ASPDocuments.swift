import CryptoKit
import Foundation

extension PhotoAction {
    var aspID: String {
        switch self {
        case .view: "photos.read"
        case .edit: "photos.mark-edited"
        case .organize: "photos.add-to-agent-album"
        case .share: "photos.prepare-share"
        case .delete: "photos.move-to-trash"
        }
    }
    var changesPhotos: Bool { self == .edit || self == .organize || self == .delete }
    var executionMode: String { changesPhotos ? "commit" : self == .share ? "propose" : "read" }
}

enum ASPDocuments {
    static let exposure: ASPJSON = .object([
        "classes": .strings(["demo.photo-metadata"]), "redaction": .object(["mode": .string("none")]),
        "retention": .object(["mode": .string("user_managed")])
    ])
    static let inputSchema: ASPJSON = .object([
        "$schema": .string("https://json-schema.org/draft/2020-12/schema"),
        "type": .string("object"), "additionalProperties": .bool(false),
        "required": .strings(["photo_ids"]),
        "properties": .object(["photo_ids": .object([
            "type": .string("array"), "minItems": .integer(1), "maxItems": .integer(36),
            "uniqueItems": .bool(true), "items": .object(["type": .string("integer"), "minimum": .integer(0), "maximum": .integer(35)])
        ])])
    ])

    static let outputSchema: ASPJSON = .object([
        "$schema": .string("https://json-schema.org/draft/2020-12/schema"),
        "type": .string("object"), "additionalProperties": .bool(false),
        "required": .strings(["photo_ids", "count", "revision", "operation"]),
        "properties": .object([
            "photo_ids": inputSchema["properties"]!["photo_ids"]!,
            "count": .object(["type": .string("integer"), "minimum": .integer(1), "maximum": .integer(36)]),
            "revision": .object(["type": .string("integer"), "minimum": .integer(0)]),
            "operation": .object(["type": .string("string"), "enum": .strings(PhotoAction.allCases.map(\.aspID))])
        ])
    ])

    static func effects(for invocation: ASPInvocation) -> ASPJSON {
        guard invocation.action.changesPhotos else { return .array([]) }
        return .array([.object([
            "effect_id": .string(invocation.action.aspID), "operation": .string("update"),
            "resource_type": .string("demo.photo"), "resource_keys": .strings(invocation.photoIDs.map { "photo:\($0)" }),
            "visibility": .string("private"), "boundary": .string("internal"),
            "reversibility": .string("irreversible"), "domain": .string("data")
        ])])
    }

    static func validOutput(_ output: ASPJSON, for invocation: ASPInvocation) -> Bool {
        guard case .integer(let revision) = output["revision"], revision >= 0 else { return false }
        return output == .object(["photo_ids": .ids(invocation.photoIDs), "count": .integer(invocation.photoIDs.count),
                                  "revision": .integer(revision), "operation": .string(invocation.action.aspID)])
    }

    static let surface: ASPJSON = {
        let actions = PhotoAction.allCases.map { action -> ASPJSON in
            var declaration: [String: ASPJSON] = [
                "id": .string(action.aspID), "scope": .string(action.aspID),
                "risk": .string(action == .delete ? "destructive" : action.changesPhotos ? "write" : "read"),
                "side_effect": .bool(action.changesPhotos), "approval": .string("user_or_app"),
                "idempotency": .string("required"),
                "idempotency_normalization": .object(["profile": .string("asp-json-normalization-v1")]),
                "input_hash_profile": .string("asp-jcs-sha-256"), "execution_hash_profile": .string("asp-jcs-sha-256"),
                "input_schema": .string(ASPContract.actionLocation + "/input.schema.json"),
                "input_schema_hash": .string(inputSchema.hash("action-input-schema")),
                "output_schema": .string(ASPContract.actionLocation + "/output.schema.json"),
                "execution": .object(["mode": .string(action.executionMode), "operation_id": .string(action.aspID)]),
                "receipt": .string("required"), "data_exposure": exposure
            ]
            if action.changesPhotos {
                declaration["effects"] = .array([.object([
                    "effect_id": .string(action.aspID), "operation": .string("update"),
                    "resource_type": .string("demo.photo"), "visibility": .string("private"),
                    "boundary": .string("internal"), "reversibility": .string("irreversible"),
                    "domain": .string("data")
                ])])
            }
            return .object(declaration)
        }
        return ASPJSON.object([
            "protocol": .string("agent-surface/0.1"), "app_id": .string(ASPContract.appID), "issuer": .string(ASPContract.issuer),
            "surface_version": .string(ASPContract.version), "surface_mode": .string("standard"),
            "agent_api": .object(["action_url": .string(ASPContract.actionLocation)]),
            "actions": .array(actions),
            "scopes": .array(PhotoAction.allCases.map { .object(["id": .string($0.aspID)]) }),
            "data_classes": .array([.object([
                "id": .string("demo.photo-metadata"), "classification": .string("private"),
                "label": .string("Sample photo metadata"), "description": .string("Sample photo identifiers, counts and local operation results.")
            ])]),
            ASPContract.localProfile: .object([
                "transport": .string("in-process"), "credential_profile": .string("compatibility_bearer"),
                "identity_profile": .string(ASPContract.localProfile + "/identity"),
                "resource_constraints": .string("exact-photo-ids"), "approval": .string("host-owned-one-use"),
                "receipt_delivery": .string("private-immutable-local-store"),
                "recovery": .string("owner-only; no ASP recovery action advertised")
            ])
        ]).sealed("manifest", field: "surface_hash")
    }()

    static func grant(id: UUID, draft: GrantDraft, photoIDs: [Int], identity: ASPIdentity,
                      expiresAt: Date) -> ASPJSON {
        let evidence = identity.evidence
        let actions = PhotoAction.allCases.filter { draft[rule: $0] != .deny }
        return ASPJSON.object([
            "grant_id": .string(id.uuidString.lowercased()),
            "subject": .object(["user": .string(ASPContract.userID)]),
            "delegate": .object(["runtime": .string(ASPContract.runtimeID), "agent": .string(ASPContract.agentID), "identity_evidence": evidence]),
            "resource_server": .object([
                "app_id": .string(ASPContract.appID), "issuer": .string(ASPContract.issuer),
                "surface_version": .string(ASPContract.version), "surface_hash": surface["surface_hash"]!
            ]),
            "locations": .strings([ASPContract.actionLocation]),
            "actions": .strings(actions.map(\.aspID)), "scopes": .strings(actions.map(\.aspID)),
            "constraints": .object([
                "expires_at": .string(ASPContract.date(expiresAt)),
                "credential_release": .object(["mode": .string("deny")]),
                ASPContract.localProfile: .object([
                    "photo_ids": .ids(photoIDs),
                    "action_rules": .object(Dictionary(uniqueKeysWithValues: PhotoAction.allCases.map { ($0.aspID, .string(draft[rule: $0].rawValue)) }))
                ])
            ]),
            "data_exposure": .array(actions.map { action in
                exposure.setting("source", .object(["kind": .string("action"), "id": .string(action.aspID)]))
            }),
            "credential_profile": .string("compatibility_bearer"),
            "credential_binding": .object([
                "method": .string("bearer"), "runtime_id": .string(ASPContract.runtimeID),
                "agent_id": .string(ASPContract.agentID), "identity_evidence": evidence
            ]),
            "audit": .object(["local_receipt": .string("required"), "app_receipt": .string("required")])
        ]).sealed("grant", field: "grant_hash")
    }

    static func decision(role: String, reason: String?, at date: Date) -> ASPJSON {
        ASPJSON.object([
            "type": .string("policy.decision"), "decision_id": .string(ASPContract.id()),
            "enforcer": .object(["type": .string(role), "id": .string(role == "runtime" ? ASPContract.runtimeID : ASPContract.appID)]),
            "outcome": .string(reason == nil ? "allow" : "deny"),
            "policy": .object(["id": .string(ASPContract.localProfile), "version": .string("1")]),
            "reason_code": .string(reason ?? "grant_authorized"), "matched_rules": .strings([reason ?? "exact-grant-and-resource-binding"]),
            "safe_to_show": .string(reason == nil ? "The action is within the current Grant." : "The action was not authorized: \(reason!)."), "evaluated_at": .string(ASPContract.date(date))
        ]).sealed("policy-decision", field: "policy_decision_hash")
    }
}

/// Local registration, signed by this installation. It is not an OpenAI passport or remote attestation.
struct ASPIdentity: Codable, Equatable {
    let issuerPublicKey: Data
    let artifact: ASPJSON
    let signature: Data
    let expiresAt: Date
    var revoked = false

    init(at date: Date) throws {
        let key = P256.Signing.PrivateKey()
        issuerPublicKey = key.publicKey.x963Representation
        expiresAt = date.addingTimeInterval(86_400)
        artifact = .object([
            "issuer": .string(ASPContract.issuer), "subject": .string(ASPContract.agentID),
            "runtime": .string(ASPContract.runtimeID), "kind": .string("registered-local-demo-agent"),
            "program": .object(["version": .string("1"), "actions": .strings(PhotoAction.allCases.map(\.aspID))]),
            "issued_at": .string(ASPContract.date(date)), "expires_at": .string(ASPContract.date(expiresAt))
        ])
        signature = try key.signature(for: artifact.canonicalData).rawRepresentation
        // Issuer signing key is deliberately not retained. The trusted registration and public pin
        // live in the authenticated app-owned store; a request cannot supply a new trust anchor.
    }

    var evidence: ASPJSON {
        .object([
            "profile": .string(ASPContract.base + "/profiles/agent-identity-evidence/v1"),
            "format_profile": .string(ASPContract.localProfile + "/identity-json"),
            "artifact_digest": .object(["profile": .string(ASPContract.localProfile + "/identity-digest"), "value": .string(ASPJSON.digest(artifact.canonicalData))]),
            "issuer": .string(ASPContract.issuer), "subject": .string(ASPContract.agentID),
            "verification_profile": .string(ASPContract.localProfile + "/identity-es256"),
            "key_binding": .object(["profile": .string(ASPContract.localProfile + "/issuer-pin"), "value": .string(ASPJSON.digest(issuerPublicKey))]),
            "lifecycle": .object([
                "freshness_profile": .string(ASPContract.localProfile + "/identity-expiry"),
                "status_profile": .string(ASPContract.localProfile + "/local-registration"),
                "status_ref": .string("urn:zeroal:playground:registration")
            ])
        ])
    }

    func verify(at date: Date) throws {
        guard !revoked, date < expiresAt else { throw ASPFailure("identity_invalid") }
        let key = try P256.Signing.PublicKey(x963Representation: issuerPublicKey)
        let signature = try P256.Signing.ECDSASignature(rawRepresentation: signature)
        guard key.isValidSignature(signature, for: artifact.canonicalData) else { throw ASPFailure("identity_invalid") }
    }
}

struct ASPInvocation: Codable, Equatable {
    var sessionID: String
    var generation: Int
    var grantID: String
    var grantHash: String
    var surfaceHash: String
    var action: PhotoAction
    var photoIDs: [Int]
    var idempotencyKey = ASPContract.id()
    var executionID = ASPContract.id()
    var traceID = ASPContract.id().replacingOccurrences(of: "-", with: "")
    var spanID = String(ASPContract.id().replacingOccurrences(of: "-", with: "").prefix(16))
    var approvalID: String?
    var input: ASPJSON { .object(["photo_ids": .ids(photoIDs)]) }
    var execution: ASPJSON { .object(["mode": .string(action.executionMode), "execution_id": .string(executionID)]) }
    var inputHash: String { input.hash("action-input") }
    var executionHash: String { execution.hash("action-execution") }

    func sameExecution(as other: ASPInvocation) -> Bool {
        var lhs = self
        var rhs = other
        lhs.traceID = ""; rhs.traceID = ""
        lhs.spanID = ""; rhs.spanID = ""
        return lhs == rhs
    }

    func request(parent: String? = nil) -> ASPJSON {
        var payload: [String: ASPJSON] = [
            "session_id": .string(sessionID), "session_generation": .integer(generation),
            "grant_id": .string(grantID), "grant_hash": .string(grantHash), "surface_hash": .string(surfaceHash),
            "action_id": .string(action.aspID), "idempotency_key": .string(idempotencyKey),
            "trace_id": .string(traceID), "span_id": .string(spanID), "input": input,
            "input_hash": .string(inputHash), "execution": execution, "execution_hash": .string(executionHash)
        ]
        if let parent { payload["parent_receipt_hash"] = .string(parent) }
        if let approvalID { payload["approval"] = .object(["approval_id": .string(approvalID)]) }
        return .object(["type": .string("action.request"), "payload": .object(payload)])
    }
}

struct ASPExchange: Codable, Equatable, Identifiable {
    let id: String
    let date: Date
    let invocation: ASPInvocation
    let runtimeReceipt: ASPJSON
    let appReceipt: ASPJSON?
    let response: ASPJSON
    let denial: String?
    var succeeded: Bool { denial == nil && appReceipt != nil }
    var request: ASPJSON { invocation.request(parent: runtimeReceipt["receipt_hash"]?.string) }
}
