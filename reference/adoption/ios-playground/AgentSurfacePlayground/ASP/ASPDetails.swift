import SwiftUI
import UniformTypeIdentifiers

extension ASPSystem {
    /// This is a local diagnostic export, not an ASP Portable Replay Bundle.
    /// Explicitly selects public documents; credential and storage keys never enter this projection.
    var evidenceBundle: ASPJSON {
        var bundle: [String: ASPJSON] = [
            "format": .string("zeroal-photos-local-evidence/1"),
            "profile": .string(ASPContract.localProfile),
            "assurance": .string("Local execution and hash/link verification. Unsigned receipts; no independent producer authentication or network interoperability claim."),
            "surface": ASPDocuments.surface, "input_schema": ASPDocuments.inputSchema, "output_schema": ASPDocuments.outputSchema,
            "session": .object(["session_id": .string(state.sessionID), "session_generation": .integer(state.generation)]),
            "exchanges": .array(exchanges.filter { $0.invocation.grantHash == active?.hash }.map { exchange in
                var item: [String: ASPJSON] = ["request": exchange.request, "response": exchange.response, "runtime_receipt": exchange.runtimeReceipt]
                if let receipt = exchange.appReceipt { item["app_receipt"] = receipt }
                return .object(item)
            })
        ]
        if let active {
            bundle["grant"] = active.document
            bundle["grant_status"] = .string(active.revoked ? "revoked" : Date.now >= active.expiresAt ? "expired" : "active")
            bundle["local_registration"] = .object([
                "artifact": active.identity.artifact,
                "signature_es256_raw": .string(active.identity.signature.base64URL),
                "issuer_public_key_x963": .string(active.identity.issuerPublicKey.base64URL),
                "trust": .string("Public pin from this app’s sealed registration. An export alone is not a trust anchor.")
            ])
        }
        return .object(bundle)
    }
}

struct ProtocolDetails: View {
    let session: DemoSession
    @State private var exporting = false
    @State private var exportDocument = ASPEvidenceDocument(text: "")
    @State private var scopeResult: String?

    var body: some View {
        List {
            Section {
                Label("Local ASP execution", systemImage: "checkmark.shield")
                    .font(.headline)
                Text("Photos checks the Grant before each action. The runtime and Photos keep separate, linked receipts.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            if let active = session.asp.active {
                Section("Agent Grant") {
                    LabeledContent("Status") {
                        Text(session.isAuthorized ? "Active" : active.revoked ? "Revoked" : "Expired")
                    }
                    LabeledContent("Issuer", value: String(localized: "This installation"))
                    LabeledContent("Agent", value: String(localized: "Skydive · local demo"))
                    LabeledContent("Photo scope") { Text("\(active.photoIDs.count) exact items") }
                    LabeledContent("Session generation", value: "\(session.asp.state.generation)")
                    LabeledContent("Expires") { Text(active.expiresAt, style: .time) }
                    NavigationLink("View Grant JSON") { JSONDocumentView(title: "Agent Grant", document: active.document) }
                        .accessibilityIdentifier("protocol.grant")
                    HashValue(label: "Grant hash", value: active.hash)
                }
                Section {
                    let current = session.asp.exchanges.filter { $0.invocation.grantHash == active.hash }
                    LabeledContent("Completed actions", value: "\(current.filter(\.succeeded).count)")
                    LabeledContent("Blocked requests", value: "\(current.filter { $0.denial != nil }.count)")
                    LabeledContent("Receipt signatures", value: String(localized: "Not requested"))
                    NavigationLink("View Surface JSON") { JSONDocumentView(title: "Local surface", document: ASPDocuments.surface) }
                    Button("Check Photo Scope", systemImage: "hand.raised") { scopeResult = session.checkScopeEnforcement() }
                        .accessibilityIdentifier("protocol.checkScope")
                    if let scopeResult {
                        Text(scopeResult).font(.subheadline).foregroundStyle(.secondary)
                            .accessibilityIdentifier("protocol.scopeResult")
                    }
                    Button("Export Evidence", systemImage: "square.and.arrow.up") {
                        exportDocument = ASPEvidenceDocument(text: session.asp.evidenceBundle.pretty)
                        exporting = true
                    }
                } header: { Text("Evidence") } footer: {
                    Text("Check Photo Scope attempts to read an item outside the current Grant. The same authorization path records the result. Export includes public protocol documents, without credentials.")
                }
            }
            Section("What this demonstrates") {
                Text("Consent-bound issuance, credential checks, exact resource scope, expiry, revocation, one-use approval and idempotent execution.")
                Text("The issuer, runtime and Photos run inside this app. The agent and library are samples. This is a local protocol slice, not a sandbox for an untrusted agent or a full ASP conformance claim.")
                Text("Receipt hashes bind the recorded inputs, decisions and results. Exported unsigned receipts do not independently authenticate their producers. The local registration signature identifies this installation’s demo agent, not OpenAI.")
                Text("Session access lasts at most one hour. No real photo library, network account or external share destination is connected.")
            }.font(.subheadline)
        }
        .navigationTitle("Protocol Details")
        .navigationBarTitleDisplayMode(.inline)
        .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .json,
                      defaultFilename: "Photos-ASP-Evidence") { result in
            if case .failure(let error) = result { session.notice = error.localizedDescription }
        }
    }
}

struct ProtocolReceiptDetails: View {
    let exchange: ASPExchange
    let grant: ASPJSON?
    var body: some View {
        Section {
            Label(ASPReceipt.verify(exchange, grantDocument: grant) ? "Hashes and bindings verified" : "Evidence could not be verified",
                  systemImage: ASPReceipt.verify(exchange, grantDocument: grant) ? "checkmark.circle" : "exclamationmark.triangle")
            LabeledContent("Action", value: exchange.invocation.action.aspID)
                .font(.caption.monospaced())
            LabeledContent("Outcome", value: exchange.denial.map { ASPFailure($0).message } ?? String(localized: "Applied"))
            NavigationLink("Runtime Receipt") { JSONDocumentView(title: "Runtime Receipt", document: exchange.runtimeReceipt) }
            if let app = exchange.appReceipt {
                NavigationLink("Photos Receipt") { JSONDocumentView(title: "Photos Receipt", document: app) }
            }
            NavigationLink("Action Request") { JSONDocumentView(title: "Action Request", document: exchange.request) }
            NavigationLink("Action Result") { JSONDocumentView(title: "Action Result", document: exchange.response) }
            if let grant { NavigationLink("Bound Grant") { JSONDocumentView(title: "Agent Grant", document: grant) } }
        } header: { Text("ASP evidence") } footer: {
            Text(exchange.appReceipt == nil
                 ? "No application execution receipt exists for this request. A runtime denial prevents dispatch; a pre-admission application rejection performs no effect."
                 : "Photos committed this local result and its receipt together. Hashes verify content and links; these receipts are unsigned.")
        }
    }
}

struct HashValue: View {
    let label: LocalizedStringResource
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.subheadline)
            Text(value).font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct JSONDocumentView: View {
    let title: LocalizedStringResource
    let document: ASPJSON
    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            Text(document.pretty).font(.system(.caption, design: .monospaced)).textSelection(.enabled).padding(20)
        }
        .navigationTitle(Text(title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ShareLink(item: document.pretty) { Label("Share JSON", systemImage: "square.and.arrow.up") } }
    }
}

struct ASPEvidenceDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var text: String
    init(text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents, let text = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadCorruptFile) }
        self.text = text
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: Data(text.utf8)) }
}
