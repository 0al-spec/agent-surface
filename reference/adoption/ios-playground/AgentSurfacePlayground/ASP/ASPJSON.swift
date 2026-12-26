import CryptoKit
import Foundation

/// The local slice constructs typed I-JSON values; it does not accept arbitrary JSON text.
/// Numbers in its schemas are safe integers. No floating-point coercion is performed.
indirect enum ASPJSON: Equatable, Codable, Sendable {
    case object([String: ASPJSON]), array([ASPJSON]), string(String), integer(Int), bool(Bool), null

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else if let value = try? container.decode(Int.self), (-9_007_199_254_740_991...9_007_199_254_740_991).contains(value) { self = .integer(value) }
        else if let value = try? container.decode(String.self) { self = .string(value) }
        else if let value = try? container.decode([ASPJSON].self) { self = .array(value) }
        else { self = .object(try container.decode([String: ASPJSON].self)) }
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .integer(let value):
            guard (-9_007_199_254_740_991...9_007_199_254_740_991).contains(value) else { throw ASPFailure("schema_invalid") }
            try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    subscript(_ key: String) -> ASPJSON? {
        guard case .object(let members) = self else { return nil }
        return members[key]
    }
    var string: String? { if case .string(let value) = self { value } else { nil } }
    var members: [String: ASPJSON] { if case .object(let value) = self { value } else { [:] } }
    func setting(_ key: String, _ value: ASPJSON?) -> ASPJSON {
        var result = members
        result[key] = value
        return .object(result)
    }
    static func strings(_ values: [String]) -> ASPJSON { .array(values.map(Self.string)) }
    static func ids(_ values: [Int]) -> ASPJSON { .array(values.map(Self.integer)) }

    /// RFC 8785 serialization for the safe-integer value domain used by this slice.
    var canonical: String {
        switch self {
        case .object(let members):
            return "{" + members.keys.sorted { $0.utf16.lexicographicallyPrecedes($1.utf16) }
                .map { Self.quoted($0) + ":" + members[$0]!.canonical }.joined(separator: ",") + "}"
        case .array(let values): return "[" + values.map(\.canonical).joined(separator: ",") + "]"
        case .string(let value): return Self.quoted(value)
        case .integer(let value): return String(value)
        case .bool(let value): return value ? "true" : "false"
        case .null: return "null"
        }
    }
    var canonicalData: Data { Data(canonical.utf8) }
    var pretty: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? canonical
    }

    func hash(_ kind: String, excluding: [String] = []) -> String {
        let view = excluding.reduce(self) { $0.setting($1, nil) }
        let wrapper = ASPJSON.object(["domain": .string(ASPContract.base + "/hash/" + kind + "/v1"), "object": view])
        return Self.digest(wrapper.canonicalData)
    }
    func sealed(_ kind: String, field: String, excluding: [String] = []) -> ASPJSON {
        setting(field, .string(hash(kind, excluding: [field] + excluding)))
    }
    func verifies(_ kind: String, field: String, excluding: [String] = []) -> Bool {
        self[field]?.string == hash(kind, excluding: [field] + excluding)
    }
    static func digest(_ data: Data) -> String { "sha-256:" + Data(SHA256.hash(data: data)).base64URL }

    private static func quoted(_ value: String) -> String {
        var result = "\""
        for scalar in value.unicodeScalars {
            switch scalar.value {
            case 0x22: result += "\\\""
            case 0x5c: result += "\\\\"
            case 0x08: result += "\\b"
            case 0x09: result += "\\t"
            case 0x0a: result += "\\n"
            case 0x0c: result += "\\f"
            case 0x0d: result += "\\r"
            case 0..<0x20: result += String(format: "\\u%04x", scalar.value)
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result + "\""
    }
}

extension Data {
    var base64URL: String { base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
}

struct ASPFailure: Error, LocalizedError, Equatable {
    let code: String
    init(_ code: String) { self.code = code }
    var errorDescription: String? { "ASP: \(code.replacingOccurrences(of: "_", with: " "))" }
}

enum ASPContract {
    static let base = "https://github.com/0al-spec/agent-surface"
    static let localProfile = base + "/reference/adoption/ios-playground/profiles/local-v1"
    static let appID = "org.zeroal.photos-playground"
    static let runtimeID = "org.zeroal.playground.runtime"
    static let agentID = "org.zeroal.playground.skydive"
    static let userID = "local-device-owner"
    // Exact logical audiences, never fetched. Local calls are not an HTTPS transport implementation.
    static let issuer = "https://issuer.playground.invalid"
    static let actionLocation = "https://photos.playground.invalid/asp/actions"
    static let version = "1.0.0"
    static func date(_ date: Date) -> String { date.formatted(.iso8601.year().month().day().dateSeparator(.dash).time(includingFractionalSeconds: false).timeSeparator(.colon).timeZone(separator: .omitted)) }
    static func id() -> String { UUID().uuidString.lowercased() }
}
