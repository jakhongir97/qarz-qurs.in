import Foundation

enum ScopeContext: Hashable {
    case group(Int)
    case pair(Int)

    var id: Int {
        switch self {
        case .group(let id): return id
        case .pair(let id): return id
        }
    }

    var scopeType: ScopeType {
        switch self {
        case .group: return .group
        case .pair: return .pair
        }
    }
}

enum PushNotificationEntityKind: Hashable {
    case expense
    case debt
    case expenseBundle
    case payment
    case groupMember
    case unknown(String)

    init?(rawValue: String?) {
        guard let rawValue = ScopeContextResolver.stringValue(rawValue) else {
            return nil
        }

        switch ScopeContextResolver.normalizedEnumKey(rawValue) {
        case "EXPENSE":
            self = .expense
        case "DEBT":
            self = .debt
        case "EXPENSE_BUNDLE", "BUNDLE":
            self = .expenseBundle
        case "PAYMENT", "OBLIGATION":
            self = .payment
        case "GROUP_MEMBER", "MEMBER":
            self = .groupMember
        default:
            self = .unknown(rawValue)
        }
    }

    var rawValue: String {
        switch self {
        case .expense:
            return "expense"
        case .debt:
            return "debt"
        case .expenseBundle:
            return "expense_bundle"
        case .payment:
            return "payment"
        case .groupMember:
            return "group_member"
        case .unknown(let rawValue):
            return rawValue
        }
    }
}

struct PushNotificationEntity: Hashable {
    let kind: PushNotificationEntityKind
    let id: Int?

    init?(rawType: String?, id: Int?) {
        guard let kind = PushNotificationEntityKind(rawValue: rawType) else {
            return nil
        }

        self.kind = kind
        self.id = id
    }
}

struct PushNotificationRoute: Hashable {
    let context: ScopeContext
    let eventType: String?
    let entity: PushNotificationEntity?
    let actorId: Int?
    let payload: [String: APIEnumValue]?
    let occurredAt: String?

    init(
        context: ScopeContext,
        eventType: String? = nil,
        entity: PushNotificationEntity? = nil,
        actorId: Int? = nil,
        payload: [String: APIEnumValue]? = nil,
        occurredAt: String? = nil
    ) {
        self.context = context
        self.eventType = eventType
        self.entity = entity
        self.actorId = actorId
        self.payload = payload
        self.occurredAt = occurredAt
    }

    var scopeUpdatedEvent: ScopeUpdatedEvent {
        ScopeUpdatedEvent(
            type: eventType ?? "push.notification",
            scopeType: context.scopeType,
            scopeId: context.id,
            actorId: actorId,
            entityType: entity?.kind.rawValue,
            entityId: entity?.id,
            payload: payload
        )
    }

    var notificationFingerprint: String {
        let scopeName = context.scopeType == .group ? "group" : "pair"
        let scopeId = String(context.id)
        let entityKind = entity?.kind.rawValue ?? ""
        let entityId = entity?.id.map { String($0) } ?? ""
        let actorId = actorId.map { String($0) } ?? ""

        return [
            scopeName,
            scopeId,
            eventType ?? "",
            entityKind,
            entityId,
            actorId,
            occurredAt ?? ""
        ].joined(separator: "|")
    }
}

/// A push that belongs to no pair and no group — §5's receipt events land on
/// the Activity tab, whose inbox is account-wide by design (a receipt can span
/// scopes since §0.0.10). Deliberately a closed set keyed on `data.type` alone:
/// an unknown scope-less type must stay unroutable rather than yank the user
/// to a tab that cannot explain why.
struct ActivityPushDestination: Hashable {
    static let receiptEventTypes: Set<String> = [
        "receipt_recorded",
        "receipt_disputed",
        "receipt_finalized",
    ]

    let eventType: String
    let occurredAt: String?

    /// Dual-delivery dedupe (`content-available:1` sends every alert twice);
    /// same job as `PushNotificationRoute.notificationFingerprint`.
    var fingerprint: String {
        ["activity", eventType, occurredAt ?? ""].joined(separator: "|")
    }
}

enum ScopeContextResolver {
    static func resolveContext(from data: Data) -> ScopeContext? {
        guard !data.isEmpty,
              let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        if let nested = dictionaryValue(payload["data"]),
           let context = resolveContext(from: nested) {
            return context
        }

        return resolveContext(from: payload)
    }

    static func resolveContext(from payload: [String: Any]) -> ScopeContext? {
        if let pairId = intValue(payload["pair_id"]) {
            return .pair(pairId)
        }
        if let groupId = intValue(payload["group_id"]) {
            return .group(groupId)
        }

        let contextId = intValue(payload["context_id"]) ?? intValue(payload["scope_id"])
        let typeRaw = stringValue(payload["context_type"]) ?? stringValue(payload["scope_type"])

        guard let contextId, let typeRaw else { return nil }
        switch normalizedEnumKey(typeRaw) {
        case "PAIR":
            return .pair(contextId)
        case "GROUP":
            return .group(contextId)
        default:
            return nil
        }
    }

    static func resolvePushRoute(fromUserInfo userInfo: [AnyHashable: Any]) -> PushNotificationRoute? {
        let payload = dictionaryValue(userInfo) ?? [:]
        return resolvePushRoute(from: payload)
    }

    /// The scope-less sibling of `resolvePushRoute`, consulted only after the
    /// scoped resolve returned nil.
    static func resolveActivityDestination(fromUserInfo userInfo: [AnyHashable: Any]) -> ActivityPushDestination? {
        let payload = notificationDataPayload(from: dictionaryValue(userInfo) ?? [:])
        guard let type = stringValue(payload["type"]),
              ActivityPushDestination.receiptEventTypes.contains(type) else {
            return nil
        }
        return ActivityPushDestination(
            eventType: type,
            occurredAt: stringValue(payload["at"])
        )
    }

    static func resolvePushRoute(from payload: [String: Any]) -> PushNotificationRoute? {
        let resolvedPayload = notificationDataPayload(from: payload)
        guard let context = resolveContext(from: resolvedPayload) else {
            return nil
        }

        return PushNotificationRoute(
            context: context,
            eventType: stringValue(resolvedPayload["type"]),
            entity: PushNotificationEntity(
                rawType: stringValue(resolvedPayload["entity_type"]),
                id: intValue(resolvedPayload["entity_id"])
            ),
            actorId: intValue(resolvedPayload["actor_id"]),
            payload: apiEnumDictionaryValue(resolvedPayload["payload"]),
            occurredAt: stringValue(resolvedPayload["at"])
        )
    }

    static func resolveContext(fromUserInfo userInfo: [AnyHashable: Any]) -> ScopeContext? {
        resolvePushRoute(fromUserInfo: userInfo)?.context
    }

    static func dictionaryValue(_ value: Any?) -> [String: Any]? {
        switch value {
        case let dictionary as [String: Any]:
            return dictionary
        case let dictionary as [AnyHashable: Any]:
            var normalized: [String: Any] = [:]
            for (key, value) in dictionary {
                guard let key = key as? String else { continue }
                normalized[key] = value
            }
            return normalized
        default:
            return nil
        }
    }

    static func intValue(_ value: Any?) -> Int? {
        switch value {
        case let intValue as Int:
            return intValue
        case let stringValue as String:
            return Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        case let numberValue as NSNumber:
            return numberValue.intValue
        default:
            return nil
        }
    }

    static func stringValue(_ value: Any?) -> String? {
        guard let value else { return nil }
        if let stringValue = value as? String {
            let normalized = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            return normalized.isEmpty ? nil : normalized
        }
        if let numberValue = value as? NSNumber {
            return numberValue.stringValue
        }
        return nil
    }

    static func normalizedEnumKey(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "_")
            .uppercased()
    }

    private static func notificationDataPayload(from payload: [String: Any]) -> [String: Any] {
        if let nested = dictionaryValue(payload["data"]) {
            return nested
        }
        return payload
    }

    private static func apiEnumDictionaryValue(_ value: Any?) -> [String: APIEnumValue]? {
        guard let dictionary = dictionaryValue(value),
              JSONSerialization.isValidJSONObject(dictionary),
              let data = try? JSONSerialization.data(withJSONObject: dictionary),
              let decoded = try? JSONDecoder().decode([String: APIEnumValue].self, from: data) else {
            return nil
        }

        return decoded
    }
}
