import Foundation

enum ASPReceipt {
    static func make(role: String, invocation: ASPInvocation, grant: ASPGrantRecord?, reason: String?,
                     parent: String?, output: ASPJSON?, effects: ASPJSON?, at date: Date) -> ASPJSON {
        let decision = ASPDocuments.decision(role: role, reason: reason, at: date)
        var receipt: [String: ASPJSON] = [
            "receipt_id": .string(ASPContract.id()), "receipt_type": .string(role == "runtime" ? "runtime" : "app"),
            "grant_id": .string(invocation.grantID), "grant_hash": .string(invocation.grantHash),
            "session_id": .string(invocation.sessionID), "session_generation": .integer(invocation.generation),
            "trace_id": .string(invocation.traceID),
            "span_id": .string(role == "runtime" ? invocation.spanID : String(ASPContract.id().replacingOccurrences(of: "-", with: "").prefix(16))),
            "action_id": .string(invocation.action.aspID), "app_id": .string(ASPContract.appID),
            "surface_version": .string(ASPContract.version), "surface_hash": .string(invocation.surfaceHash),
            "actor_agent": .object([
                "agent_id": .string(ASPContract.agentID),
                "identity_evidence_hash": .string(grant.map { $0.identity.evidence.hash("agent-identity-evidence") } ?? "unavailable")
            ]),
            "runtime": .object(["runtime_id": .string(ASPContract.runtimeID)]),
            "subject": .object(["user": .string(ASPContract.userID)]),
            "idempotency_key": .string(invocation.idempotencyKey), "input_hash": .string(invocation.inputHash),
            "execution": invocation.execution, "execution_hash": .string(invocation.executionHash),
            "policy_decision": decision, "policy_decision_hash": decision["policy_decision_hash"]!,
            "timestamp": .string(ASPContract.date(date)),
            "result": .string(reason == nil ? (role == "runtime" ? "authorized_for_forwarding" : "success") : "denied")
        ]
        if let parent { receipt["parent_receipt_hash"] = .string(parent) }
        if let approvalID = invocation.approvalID { receipt["approval"] = .object(["approval_id": .string(approvalID)]) }
        if let output { receipt["output_hash"] = .string(output.hash("action-output")) }
        if let effects {
            receipt["actual_effects"] = effects
            receipt["actual_effects_hash"] = .string(effects.hash("actual-effects"))
            receipt["effect_outcome"] = .string(invocation.action.changesPhotos && reason == nil ? "applied" : "not_applied")
        }
        return ASPJSON.object(receipt).sealed("receipt", field: "receipt_hash", excluding: ["receipt_signatures"])
    }

    static func error(_ code: String) -> ASPJSON {
        .object(["type": .string("action.error"), "payload": .object(["code": .string(code), "effect_outcome": .string("not_applied")])])
    }

    static func response(invocation: ASPInvocation, appReceipt: ASPJSON, output: ASPJSON?, effects: ASPJSON?, denial: String?) -> ASPJSON {
        guard let output, let effects, denial == nil else { return error(denial ?? "execution_failed") }
        var payload = invocation.request()["payload"]!.members
        payload.removeValue(forKey: "input")
        payload["output"] = output
        payload["output_hash"] = .string(output.hash("action-output"))
        payload["actual_effects"] = effects
        payload["actual_effects_hash"] = .string(effects.hash("actual-effects"))
        payload["effect_outcome"] = appReceipt["effect_outcome"]
        payload["result"] = .string("success")
        payload["receipt_id"] = appReceipt["receipt_id"]
        payload["receipt_hash"] = appReceipt["receipt_hash"]
        payload["span_id"] = appReceipt["span_id"]
        return .object(["type": .string("action.result"), "payload": .object(payload)])
    }

    static func verifyRuntime(_ receipt: ASPJSON, invocation: ASPInvocation, grant: ASPGrantRecord?) -> Bool {
        verifyCommon(receipt, invocation: invocation, grant: grant?.document, role: "runtime")
            && receipt["result"] == .string("authorized_for_forwarding")
            && receipt["policy_decision"]?["outcome"] == .string("allow")
            && receipt["parent_receipt_hash"] == nil
            && receipt["span_id"] == .string(invocation.spanID)
    }

    private static func verifyCommon(_ receipt: ASPJSON, invocation: ASPInvocation, grant: ASPJSON?, role: String) -> Bool {
        guard let grant, let decision = receipt["policy_decision"],
              grant.verifies("grant", field: "grant_hash"),
              grant["grant_id"] == .string(invocation.grantID), grant["grant_hash"] == .string(invocation.grantHash),
              receipt.verifies("receipt", field: "receipt_hash", excluding: ["receipt_signatures"]),
              receipt["receipt_signatures"] == nil,
              decision.verifies("policy-decision", field: "policy_decision_hash"),
              receipt["policy_decision_hash"] == decision["policy_decision_hash"],
              decision["enforcer"] == .object(["type": .string(role), "id": .string(role == "runtime" ? ASPContract.runtimeID : ASPContract.appID)]),
              receipt["receipt_type"] == .string(role == "runtime" ? "runtime" : "app"),
              receipt["grant_id"] == .string(invocation.grantID), receipt["grant_hash"] == .string(invocation.grantHash),
              receipt["session_id"] == .string(invocation.sessionID), receipt["session_generation"] == .integer(invocation.generation),
              receipt["trace_id"] == .string(invocation.traceID), receipt["action_id"] == .string(invocation.action.aspID),
              receipt["app_id"] == .string(ASPContract.appID), receipt["surface_version"] == .string(ASPContract.version),
              receipt["surface_hash"] == .string(invocation.surfaceHash),
              receipt["idempotency_key"] == .string(invocation.idempotencyKey), receipt["input_hash"] == .string(invocation.inputHash),
              receipt["execution"] == invocation.execution, receipt["execution_hash"] == .string(invocation.executionHash),
              receipt["subject"] == .object(["user": .string(ASPContract.userID)]),
              receipt["runtime"] == .object(["runtime_id": .string(ASPContract.runtimeID)]),
              let identity = grant["delegate"]?["identity_evidence"],
              receipt["actor_agent"] == .object(["agent_id": .string(ASPContract.agentID), "identity_evidence_hash": .string(identity.hash("agent-identity-evidence"))]) else { return false }
        let expectedApproval = invocation.approvalID.map { ASPJSON.object(["approval_id": .string($0)]) }
        return receipt["approval"] == expectedApproval
    }

    /// Hash/link and invocation validation, not portable producer authentication.
    static func verify(_ exchange: ASPExchange, grant: ASPGrantRecord?) -> Bool {
        verify(exchange, grantDocument: grant?.document)
    }

    static func verify(_ exchange: ASPExchange, grantDocument: ASPJSON?) -> Bool {
        if exchange.appReceipt == nil {
            return verifyCommon(exchange.runtimeReceipt, invocation: exchange.invocation, grant: grantDocument, role: "runtime")
                && exchange.denial != nil
        }
        guard let app = exchange.appReceipt,
              verifyCommon(exchange.runtimeReceipt, invocation: exchange.invocation, grant: grantDocument, role: "runtime"),
              exchange.runtimeReceipt["result"] == .string("authorized_for_forwarding"),
              exchange.runtimeReceipt["policy_decision"]?["outcome"] == .string("allow"),
              exchange.runtimeReceipt["parent_receipt_hash"] == nil,
              exchange.runtimeReceipt["span_id"] == .string(exchange.invocation.spanID),
              verifyCommon(app, invocation: exchange.invocation, grant: grantDocument, role: "application"),
              app["parent_receipt_hash"] == exchange.runtimeReceipt["receipt_hash"],
              app["span_id"] != exchange.runtimeReceipt["span_id"] else { return false }
        if exchange.denial != nil { return app["result"] == .string("denied") }
        guard let payload = exchange.response["payload"], let output = payload["output"], let effects = payload["actual_effects"] else { return false }
        let expectedResponse = response(invocation: exchange.invocation, appReceipt: app, output: output, effects: effects, denial: nil)
        return exchange.response == expectedResponse
            && ASPDocuments.validOutput(output, for: exchange.invocation)
            && effects == ASPDocuments.effects(for: exchange.invocation)
            && app["effect_outcome"] == .string(exchange.invocation.action.changesPhotos ? "applied" : "not_applied")
            && payload["output_hash"] == .string(output.hash("action-output")) && app["output_hash"] == payload["output_hash"]
            && payload["actual_effects_hash"] == .string(effects.hash("actual-effects"))
            && app["actual_effects"] == effects && app["actual_effects_hash"] == payload["actual_effects_hash"]
            && app["result"] == .string("success")
            && app["policy_decision"]?["outcome"] == .string("allow")
    }
}
