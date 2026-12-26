# Executable local ASP slice

This informative sample executes selected Agent Surface Protocol contracts over
a bundled Photos application. A Grant is authority used by the application,
not just a UI selection. It is **not a complete ASP implementation, an
interoperability qualification, or a security boundary around arbitrary code**.

The baseline is commit `4c4d5b0ed59e45e69c7294163fa725b20cbb9434`:

| Source | Version | SHA-256 of source bytes |
| --- | --- | --- |
| `drafts/modules/core.md` | `0.1.0-draft.3` | `ec35cebe1b1fb718d7dc3c4c5b03350dd808e896842c97b165a3bf91f8814659` |
| `drafts/modules/authorization.md` | `0.1.0-draft.5` | `463cfad1fb88ae97f2d496a9f61a27589885a7a07b85db1c0612a7a4feb5269d` |
| `drafts/agent-surface.md` | informative aggregate | `19bbe3e5e59ccdad4d8560517981f9e9b7fe6d321a9d659f88ebc4db85733188` |

The local deployment identifier is
`https://github.com/0al-spec/agent-surface/reference/adoption/ios-playground/profiles/local-v1`.
This document defines its local extensions; it does not add a normative ASP
profile. Do not substitute it for Host-Provisioned Bearer: that profile permits
only non-persisted proposals, whereas this sample executes local writes.

## Roles and execution

```text
SwiftUI consent → ASPGrantIssuer → immutable Grant + runtime credential
                                        │
Scripted sample task → runtime mediation │
                         │              │
                         ├─ Runtime Receipt (finalized before forwarding)
                         ▼              ▼
                    Photos admission → local effect + App Receipt
                         │                  (one atomic store replacement)
                         ▼
                    result verification → progress / Activity Log
```

`ASPGrantIssuer`, runtime mediation and Photos admission are distinct entry
points within one trusted app process. The executor independently rechecks
current authority even when the runtime produced an allow decision. The scripted
task receives no credential in its input or result. It is not an external model.
The host, code, OS Keychain and application storage are trusted. An arbitrary
in-process extension could bypass Swift access control; no isolation claim is
made for that case.

All authority transactions run synchronously on the main actor. There is no
suspension between final admission and state commit. Do not extend these
functions with external side effects or `await` and assume the same transaction
guarantee still holds.

## Issuance and authority

- **Allow N Photos** consumes a fresh host-owned consent record, binding the
  selected draft and exact current photo IDs. The record expires after 120
  seconds and is consumed once in the same durable transaction as issuance.
  Missing/negative consent, a changed matching set, an expired record, and an
  empty action or photo selection cannot issue authority. Failed storage writes do not
  consume consent or activate credentials.
- Each issuance creates a new ID, canonical `grant_hash`, random 256-bit
  credential, local agent registration and session tuple. The Grant pins the
  user, runtime, agent identity evidence, application, issuer, surface version
  and hash, exact logical action location, actions, scopes and constraints.
- The credential is a **development compatibility bearer**, held by the local
  runtime. Its digest is bound to the app-owned Grant record. Possession of a
  Grant ID, hash, public registration, or receipt is not authorization.
  Proof-bound credentials are not implemented.
- Session and Hour Grants expire after at most one hour; Today expires at local
  midnight, capped at 24 hours. Stored expiry is the exact whole-second UTC
  value in the hashed Grant. Revocation invalidates authority and discards the
  credential. New issuance replaces the active Grant and fences old requests.
- Restart and pause/resume advance the session generation. Restart preserves
  committed effects and history, starts paused, and discards pending approvals.
  A legacy UserDefaults Grant is never upgraded to authority; it requires fresh
  consent. Only exact bundled photo records and appearance can migrate.

The `constraints[local-v1]` extension contains sorted unique `photo_ids` and
`action_rules` keyed by exact action ID. Photos removes individually excluded
IDs from the filter results before issuing the Grant. The same exact list
governs reads, album additions and approvals. IDs are a consent-time snapshot; new
matching photos do not enter a Grant. Unknown IDs/actions/rules are not accepted
by the typed local interface. A narrower policy may remove IDs/actions, change
Allow to Ask or Deny, or Ask to Deny, and shorten expiry. This sample always
issues a fresh Grant after a UI change; it does not implement delegation or
in-place mutation of the hashed object.

## Registered local identity

The identity evidence envelope follows the pluggable identity-evidence shape.
Its concrete subprofiles are local:

- `local-v1/identity-json`: the exact closed registration object constructed by
  `ASPIdentity`, with issuer, agent subject, runtime, program version/action list,
  issuance and expiry. The program declaration identifies the compiled demo
  recipe; it is not binary attestation or a developer-signed Agent Passport.
- `local-v1/identity-digest`: SHA-256 of that object's canonical UTF-8 bytes,
  encoded as unpadded base64url with `sha-256:`. This is **not** the Minimal Agent
  Passport YAML artifact hash profile.
- `local-v1/identity-es256`: P-256 / SHA-256 signature over those same bytes,
  64-byte `R || S` representation. CryptoKit signs and verifies. The freshly
  generated issuer private key is discarded after registration.
- `local-v1/issuer-pin`: SHA-256 of the public key's X9.63 representation.
  The accepted public pin is the one in the authenticated host registration,
  never one supplied by an action request or an exported document.
- `local-v1/identity-expiry` and `local-v1/local-registration`: the host's exact
  registration expires within 24 hours, has a local revoked flag, and is checked
  at every admission. There is no remote status cache or key discovery. A new
  registration/key requires new consent and a new Grant; old records remain
  historical evidence only.

The registration is for **Skydive, a local demo agent**. It is not verification
by OpenAI, Apple or a public passport authority. An exported public key is not
an independently trusted issuer.

## Actions, approvals and effects

| UI capability | Action | Mode | Actual local behavior |
| --- | --- | --- | --- |
| View Photos | `photos.read` | `read` | Returns authorized sample IDs and operation metadata |
| Edit Photos | `photos.mark-edited` | `commit` | Sets local edit markers; no image editing pipeline |
| Manage Albums | `photos.add-to-agent-album` | `commit` | Adds items to the visible Skydive Picks collection |
| Share Photos | `photos.prepare-share` | `propose` | Produces a local, non-persisted share proposal; never delivers externally |
| Move to Trash | `photos.move-to-trash` | `commit` | Moves exact sample records to Recently Deleted |

The ordinary task exercises View/Organize. Trash exercises approval and a batch
write. Editing and sharing have local handlers but no automatic demo journey.
There is no permanent-delete action. Every action accepts the same closed
`photo_ids` input, 1–36 distinct integers from 0–35 in ascending order. The
adapter sorts selections before forming the request; the executor rejects a
non-canonical wire selection rather than hashing one value and executing another.
The bundled schemas are included in the export. There is no generic remote
JSON Schema resolver or arbitrary JSON request parser.

Ask uses a **host-owned approval reference**, not the optional ASP Approval
Receipt Profile. A pending record captures the full invocation, Grant/hash,
surface, session/generation, action, exact input, execution, idempotency key and
trace. Only the host confirmation callback approves it, within 120 seconds and
the Grant's remaining lifetime. It is consumed with the admitted result and
invalidated on pause, new issuance, revocation, dismissal, or restart. Allow
may still show a confirmation for the user-initiated Trash demonstration.
Neither confirmation nor an allow receipt overrides application admission.

Only completed application effects count toward progress. The executor checks
the current Grant, credential, identity lifecycle, tuple, action permission,
exact resource membership, live sample existence, approval and wire/hash/parent
bindings. It obtains the complete parent receipt from the private immutable
runtime store, not an unverified parent hash. Out-of-scope runtime denials do
not dispatch to Photos or invent an application execution receipt.

Effects, immutable response, idempotency record and receipt are one value
committed through atomic file replacement. A failed write leaves the live
library unchanged. Exact retries under remaining authority return the original
response and receipts without applying another effect. Transport trace/span IDs
are not part of the idempotency fingerprint; a retry retains the original
result's trace. A reused key with a different bound invocation is rejected. Grant/session invalidation takes
precedence over replay. Records are bounded; reaching the ledger limit stops
new work instead of dropping evidence silently.

Photos records each new album membership and each move to Trash with its
source exchange ID in the sealed transaction. The Activity Log groups album
additions by Grant and keeps trash batches separate. An owner can preview
and undo the remaining changes even after revocation or restart. A preview
cannot undo later additions or another move of a restored photo. Undo
preserves the original receipts, completed work and the Grant. Older stores
without this bookkeeping still support manual recovery in Recently Deleted.

Owner recovery is a host action,
not delegated ASP recovery. Because no independently authorized `revert`
companion is implemented, the surface conservatively declares protocol effects
`irreversible`, as required when protocol recovery is unavailable. This does
not mean the UI permanently erases sample content. No unsupported rollback or
ASP Revert claim is made.

## Hashes, receipts and persistence

The slice uses ASP's domain-separated `asp-jcs-sha-256` hashes for surface,
Grant, input, execution, output, policy decision, actual effects, identity
evidence envelope and receipts, including prescribed self-hash/signature
exclusions. Canonical JSON uses UTF-16 object-key ordering and the RFC 8785
string escaping rules. **Its numeric domain is safe integers only**; it does
not claim a general ECMAScript floating-point JCS serializer. Current schemas
need no decimal numeric values.

Runtime and app receipts have different spans/decisions and identical action
bindings. An app receipt links to the finalized runtime receipt, includes the
actual output/effects hashes, and is verified against the saved invocation.
`ASPReceipt.verify` checks hashes, role, identity, input/execution, parent,
output schema/selection and declared effects. UI owner events are explicitly
labelled local activity records, not ASP receipts.

Base **unsigned receipts** are used. The protected local store authenticates
the installation's own record source. Exported receipt hashes prove neither a
producer's identity nor a trusted timestamp; an attacker who replaces an entire
unsigned export can recompute its hashes. No receipt-signing profile is claimed.

The authority/effect ledger is AES-GCM sealed, with a device-only Keychain key
and file protection compatible with finite background work. Credentials do not
enter UI state, UserDefaults, receipts, logs or export. Unreadable/tampered
storage fails closed; it does not silently issue replacement authority. The
host's explicit Reset Demo replaces the local ledger. There is no hardware
anti-rollback counter, recovery from a lost Keychain key, or claim of protection
from a compromised OS/host process.

Source retention is explicitly `user_managed`: local result and activity
records remain until Reset Demo. The processing disclosure describes this
bundled demo only. It does not attest to network isolation. No source data is sent to an
external model or provider. The inspector/export is a deliberate owner action.

## Coverage boundary and independent inspection

The exported `zeroal-photos-local-evidence/1` document is a local diagnostic
bundle, **not** an ASP Portable Replay Bundle. Its surface is the locally pinned
action contract used by this executor, not a discoverable full Core service.
The logical `.invalid` HTTPS audience/schema URLs are identifiers resolved to
bundled objects, never contacted. In-process calls do not satisfy HTTPS/TLS,
OAuth, DPoP or network endpoint conformance requirements.

Not implemented: Core event delivery, remote discovery/session handshake,
subscription/event lifecycle, OAuth token exchange, MCP/ACP adapters, budgets,
cross-process isolation, protocol recovery, portable receipt signatures and
independent implementation interoperability. No conformance bundle badge is
inferred from this test suite.

`scripts/verify-evidence.py` independently checks an exported document's
selected schema invariants, canonical hashes, chain bindings, output/effect
links and lack of credential fields using Python's standard library. This is
an additional consistency check, not a second ASP runtime or certification.

```sh
python3 scripts/verify-evidence.py fixtures/local-execution.json
```

The fixture is generated by the Swift execution test (issued Grant, successful
album action, blocked out-of-scope read, approved Trash action). Its public
registration is sample evidence, never a production trust anchor.
