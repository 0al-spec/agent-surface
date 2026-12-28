import Foundation

/// Store the facts for owner actions. Protocol actions already have an ASPExchange.
enum LocalEvent: Codable, Equatable {
    enum PauseSource: String, Codable { case owner, activity, background }
    case granted(ScopeAlbum, ScopeDate, Int)
    case revoked, declined, expired
    case restored(Int)
    case undone(PhotoAction, Int)
    case pause(Bool, PauseSource)

    var title: String {
        switch self {
        case .granted: String(localized: "Access granted")
        case .revoked: String(localized: "Access revoked")
        case .declined: String(localized: "Move to Trash declined")
        case .expired: String(localized: "Access expired")
        case .restored(let count), .undone(.delete, let count): String(localized: "Restored \(count) photos")
        case .undone(_, let count): String(localized: "Removed \(count) photos from Skydive Picks")
        case .pause(let paused, _): paused ? String(localized: "Agent paused") : String(localized: "Agent resumed")
        }
    }

    var detail: String {
        switch self {
        case let .granted(album, date, count):
            let scope = PhotoScope(album: album, date: date).summary
            return String(localized: "\(scope). \(count) exact items. Issued by this device’s local ASP authority.")
        case .revoked:
            return String(localized: "The application authority revoked the Grant and discarded its credential.")
        case .declined:
            return String(localized: "No photos were changed.")
        case .expired:
            return String(localized: "Skydive can no longer act in Photos.")
        case .restored:
            return String(localized: "Restored by you to their original albums. Agent access was not changed.")
        case .undone:
            return String(localized: "Undone by you in Photos. Skydive’s access and original receipts are unchanged.")
        case .pause(_, .background):
            return String(localized: "Background time ended. Resume to continue.")
        case .pause(_, .activity):
            return String(localized: "Changed from Live Activity.")
        case .pause(let paused, .owner):
            return paused ? String(localized: "Paused by you.") : String(localized: "Resumed by you.")
        }
    }

    // Decode only the known v1 presentation strings. Unknown entries keep their original wording.
    static func legacy(title: String, detail: String) -> Self? {
        switch title {
        case "Access granted":
            let fields = detail.components(separatedBy: ". ")
            let scope = fields[0].components(separatedBy: " · ")
            guard fields.count > 1, scope.count == 2, let album = ScopeAlbum(rawValue: scope[0]),
                  let date = ScopeDate(rawValue: scope[1]), let count = Int(fields[1].prefix(while: \.isNumber))
            else { return nil }
            return .granted(album, date, count)
        case "Access revoked": return .revoked
        case "Move to Trash declined": return .declined
        case "Access expired": return .expired
        case "Agent paused", "Agent resumed":
            let source: PauseSource = detail.hasPrefix("Background") ? .background :
                detail == "Changed from Live Activity." ? .activity : .owner
            return .pause(title == "Agent paused", source)
        default:
            guard let count = title.split(separator: " ").dropFirst().first.flatMap({ Int($0) }) else { return nil }
            if title.hasPrefix("Removed ") { return .undone(.organize, count) }
            if title.hasPrefix("Restored ") {
                return detail.hasPrefix("Undone") ? .undone(.delete, count) : .restored(count)
            }
            return nil
        }
    }
}

extension DemoReceipt {
    private var localEvent: LocalEvent? {
        if let event { return event }
        guard let legacyTitle, let legacyDetail else { return nil }
        return .legacy(title: legacyTitle, detail: legacyDetail)
    }

    var title: String {
        guard let exchange = protocolEvidence else { return localEvent?.title ?? legacyTitle ?? "" }
        if let denial = exchange.denial {
            return String(localized: "Blocked · \(ASPFailure(denial).message)")
        }
        let count = exchange.invocation.photoIDs.count
        switch exchange.invocation.action {
        case .view: return String(localized: "Viewed \(count) photos")
        case .organize: return String(localized: "Added \(count) photos to Skydive Picks")
        case .delete: return String(localized: "Moved \(count) photos to Recently Deleted")
        case .edit: return String(localized: "Marked \(count) photos as edited")
        case .share: return String(localized: "Prepared a local share proposal")
        }
    }

    var detail: String {
        guard let exchange = protocolEvidence else { return localEvent?.detail ?? legacyDetail ?? "" }
        if exchange.denial != nil {
            return String(localized: "No photo changes were made. The recorded policy decision explains why access was refused.")
        }
        return String(localized: "Authorized under the recorded ASP Grant. This result and its receipts were saved together by Photos.")
    }
}
