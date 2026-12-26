#!/usr/bin/env python3
"""Independent consistency checks for the Photos local ASP slice; not conformance."""

import argparse
import base64
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile

BASE = "https://github.com/0al-spec/agent-surface"
PROFILE = BASE + "/reference/adoption/ios-playground/profiles/local-v1"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "duplicate JSON member: " + key)
        result[key] = value
    return result


def safe_integer(token):
    value = int(token)
    require(token != "-0" and abs(value) <= 9007199254740991, "unsupported JSON number")
    return value


def unsupported_number(_):
    raise ValueError("this local profile accepts safe integers only")


def canonical(value):
    if isinstance(value, dict):
        return "{" + ",".join(canonical(key) + ":" + canonical(value[key])
                              for key in sorted(value, key=lambda item: item.encode("utf-16-be"))) + "}"
    if isinstance(value, list):
        return "[" + ",".join(map(canonical, value)) + "]"
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"), allow_nan=False)


def b64(data):
    return base64.urlsafe_b64encode(data).decode().rstrip("=")


def unb64(text):
    return base64.urlsafe_b64decode(text + "=" * (-len(text) % 4))


def digest(data):
    return "sha-256:" + b64(hashlib.sha256(data).digest())


def object_hash(kind, value, excluded=()):
    view = {key: item for key, item in value.items() if key not in excluded} if excluded else value
    return digest(canonical({"domain": BASE + "/hash/" + kind + "/v1", "object": view}).encode())


def check_hash(value, kind, field, excluded=()):
    require(value[field] == object_hash(kind, value, (field, *excluded)), kind + " hash mismatch")


def verify_signature(registration, scratch):
    key = unb64(registration["issuer_public_key_x963"])
    signature = unb64(registration["signature_es256_raw"])
    require(len(key) == 65 and key[0] == 4 and len(signature) == 64, "bad P-256 registration encoding")
    spki = bytes.fromhex("3059301306072a8648ce3d020106082a8648ce3d030107034200") + key

    def der_integer(raw):
        raw = raw.lstrip(b"\x00") or b"\x00"
        if raw[0] & 0x80:
            raw = b"\x00" + raw
        return b"\x02" + bytes([len(raw)]) + raw

    body = der_integer(signature[:32]) + der_integer(signature[32:])
    with tempfile.TemporaryDirectory(prefix="asp-registration-", dir=scratch) as temp:
        root = Path(temp)
        encoded = base64.b64encode(spki).decode()
        (root / "public.pem").write_text("-----BEGIN PUBLIC KEY-----\n" + encoded + "\n-----END PUBLIC KEY-----\n")
        (root / "signature.der").write_bytes(b"\x30" + bytes([len(body)]) + body)
        (root / "artifact.json").write_bytes(canonical(registration["artifact"]).encode())
        completed = subprocess.run(["openssl", "dgst", "-sha256", "-verify", str(root / "public.pem"),
                                    "-signature", str(root / "signature.der"), str(root / "artifact.json")],
                                   capture_output=True, text=True, check=False)
        require(completed.returncode == 0, "registration signature verification failed")


def verify(bundle, signature=False, scratch=None):
    require(bundle["format"] == "zeroal-photos-local-evidence/1", "unsupported export format")
    require(bundle["profile"] == PROFILE, "unsupported local profile")
    forbidden = {"runtimeCredential", "credentialDigest", "access_token", "refresh_token", "execution_token", "private_key"}

    def no_secrets(value):
        if isinstance(value, dict):
            require(not forbidden.intersection(value), "confidential authority member in export")
            for child in value.values():
                no_secrets(child)
        elif isinstance(value, list):
            for child in value:
                no_secrets(child)

    no_secrets(bundle)
    surface, grant = bundle["surface"], bundle["grant"]
    check_hash(surface, "manifest", "surface_hash")
    check_hash(grant, "grant", "grant_hash")
    require(grant["resource_server"] == {"app_id": surface["app_id"], "issuer": surface["issuer"],
                                         "surface_version": surface["surface_version"], "surface_hash": surface["surface_hash"]},
            "Grant resource-server binding mismatch")
    require(grant["locations"] == [surface["agent_api"]["action_url"]], "Grant audience mismatch")
    identity = grant["delegate"]["identity_evidence"]
    require(identity == grant["credential_binding"]["identity_evidence"], "delegate/credential evidence mismatch")
    require(grant["credential_profile"] == "compatibility_bearer", "wrong credential profile")
    require(grant["audit"] == {"local_receipt": "required", "app_receipt": "required"}, "wrong audit contract")
    registration = bundle["local_registration"]
    require(identity["artifact_digest"]["value"] == digest(canonical(registration["artifact"]).encode()), "identity artifact digest mismatch")
    require(identity["key_binding"]["value"] == digest(unb64(registration["issuer_public_key_x963"])), "issuer key pin mismatch")
    if signature:
        verify_signature(registration, scratch)

    declarations = {action["id"]: action for action in surface["actions"]}
    for declaration in declarations.values():
        require(declaration["input_schema_hash"] == object_hash("action-input-schema", bundle["input_schema"]), "input schema hash mismatch")
    require(set(grant["actions"]).issubset(declarations), "undeclared granted action")
    require(grant["scopes"] == grant["actions"], "local scope/action projection mismatch")
    for exposure in grant["data_exposure"]:
        source = exposure["source"]
        require(source["kind"] == "action" and source["id"] in grant["actions"], "bad exposure source")
        require({key: value for key, value in exposure.items() if key != "source"} == declarations[source["id"]]["data_exposure"], "exposure projection mismatch")

    bindings = ("grant_id", "grant_hash", "session_id", "session_generation", "trace_id", "action_id", "surface_hash", "idempotency_key", "input_hash", "execution", "execution_hash")
    receipts, successes, denials = 0, 0, 0
    ids_seen = set()
    for exchange in bundle["exchanges"]:
        request, runtime = exchange["request"]["payload"], exchange["runtime_receipt"]
        require(exchange["request"]["type"] == "action.request", "wrong request type")
        require(request["grant_id"] == grant["grant_id"] and request["grant_hash"] == grant["grant_hash"], "request/Grant mismatch")
        require(request["surface_hash"] == surface["surface_hash"], "request/surface mismatch")
        require(request["input_hash"] == object_hash("action-input", request["input"]), "input hash mismatch")
        require(request["execution_hash"] == object_hash("action-execution", request["execution"]), "execution hash mismatch")
        require(request["execution"]["mode"] == declarations[request["action_id"]]["execution"]["mode"], "execution mode mismatch")
        require(request["parent_receipt_hash"] == runtime["receipt_hash"], "request/parent mismatch")

        for role, field in (("runtime", "runtime_receipt"), ("application", "app_receipt")):
            if field not in exchange:
                continue
            receipt = exchange[field]
            check_hash(receipt, "receipt", "receipt_hash", ("receipt_signatures",))
            require("receipt_signatures" not in receipt, "unexpected receipt signatures")
            require(receipt["receipt_id"] not in ids_seen, "duplicate receipt ID")
            ids_seen.add(receipt["receipt_id"])
            require(receipt["receipt_type"] == ("app" if role == "application" else "runtime"), "wrong receipt role")
            require(all(receipt[key] == request[key] for key in bindings), "receipt/invocation binding mismatch")
            require(receipt.get("approval") == request.get("approval"), "approval reference mismatch")
            require(receipt["subject"] == grant["subject"], "subject mismatch")
            require(receipt["runtime"]["runtime_id"] == grant["delegate"]["runtime"], "runtime mismatch")
            require(receipt["actor_agent"] == {"agent_id": grant["delegate"]["agent"], "identity_evidence_hash": object_hash("agent-identity-evidence", identity)}, "agent identity mismatch")
            decision = receipt["policy_decision"]
            check_hash(decision, "policy-decision", "policy_decision_hash")
            require(receipt["policy_decision_hash"] == decision["policy_decision_hash"], "decision reference mismatch")
            require(decision["enforcer"]["type"] == role, "wrong decision enforcer")
            receipts += 1

        if "app_receipt" not in exchange:
            require(exchange["response"]["type"] == "action.error", "missing application evidence")
            if runtime["result"] == "denied":
                require(runtime["policy_decision"]["outcome"] == "deny", "denial/decision mismatch")
            denials += 1
            continue
        app, response = exchange["app_receipt"], exchange["response"]["payload"]
        require(app["parent_receipt_hash"] == runtime["receipt_hash"], "broken runtime/application chain")
        require("parent_receipt_hash" not in runtime and app["span_id"] != runtime["span_id"], "bad receipt trace topology")
        require(runtime["result"] == "authorized_for_forwarding" and app["result"] == "success", "bad result state")
        require(app["policy_decision"]["outcome"] == runtime["policy_decision"]["outcome"] == "allow", "successful effect without authorization")
        require(request["action_id"] in grant["actions"], "effect outside action grant")
        require(set(request["input"]["photo_ids"]).issubset(grant["constraints"][PROFILE]["photo_ids"]), "effect outside resource grant")
        require(response["receipt_hash"] == app["receipt_hash"] and response["receipt_id"] == app["receipt_id"], "response receipt mismatch")
        require(response["output_hash"] == app["output_hash"] == object_hash("action-output", response["output"]), "output binding mismatch")
        require(response["output"]["photo_ids"] == request["input"]["photo_ids"], "output selected different photos")
        require(response["output"]["count"] == len(request["input"]["photo_ids"]), "wrong output count")
        require(response["actual_effects"] == app["actual_effects"], "response effects mismatch")
        require(response["actual_effects_hash"] == app["actual_effects_hash"] == object_hash("actual-effects", response["actual_effects"]), "effect hash mismatch")
        declaration = declarations[request["action_id"]]
        expected = []
        if declaration["side_effect"]:
            expected = [{**declaration["effects"][0], "resource_keys": [f"photo:{item}" for item in request["input"]["photo_ids"]]}]
        require(response["actual_effects"] == expected, "effects exceed local declaration")
        require(response["effect_outcome"] == app["effect_outcome"] == ("applied" if expected else "not_applied"), "wrong effect outcome")
        successes += 1
    return {"grant_hash": grant["grant_hash"], "receipts_verified": receipts,
            "successful_actions": successes, "blocked_requests": denials,
            "registration_signature": "verified_with_exported_public_key" if signature else "not_checked",
            "producer_trust": "not_established_by_export", "conformance": "not_assessed"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", type=Path)
    parser.add_argument("--verify-registration-signature", action="store_true")
    parser.add_argument("--scratch-dir", type=Path)
    args = parser.parse_args()
    bundle = json.loads(args.file.read_text(), object_pairs_hook=unique_object,
                        parse_int=safe_integer, parse_float=unsupported_number, parse_constant=unsupported_number)
    print(json.dumps(verify(bundle, args.verify_registration_signature, args.scratch_dir), indent=2))


if __name__ == "__main__":
    main()
