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
    /// Everything that is not a money entity this screen can open, carried
    /// VERBATIM. The pair-message push (`entity_type: "message"` since §0.0.22,
    /// `pair_message` before it) lands here on purpose rather than as a case of
    /// its own: the cases above exist to answer "which detail screen does a tap
    /// open", and a message opens none — the thread it belongs to is already the
    /// screen the push routes to. What has to survive is the string, which
    /// `rawValue` hands to `ScopeUpdatedEvent.entityType`, where
    /// `RealtimeRefreshSupport.isPairMessageEntity` reads it and reloads the
    /// words (`Core/RealtimeScopeObserver.swift`).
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
/// scopes since §0.0.10), and so do §0.0.17's due-date reminders, which name a
/// record but no scope. Deliberately closed sets keyed on `data.type` alone:
/// an unknown scope-less type must stay unroutable rather than yank the user
/// to a tab that cannot explain why.
struct ActivityPushDestination: Hashable {
    static let receiptEventTypes: Set<String> = [
        "receipt_recorded",
        "receipt_disputed",
        "receipt_finalized",
    ]

    /// §0.0.17's three unrequested reminders: `due_today` and `due_overdue` at
    /// 09:00 Tashkent to both parties, `manual_reminder` when the creditor
    /// presses the button.
    ///
    /// They belong in this scope-less set rather than in a deep link because
    /// nothing in them names a scope: `data.payload` carries the record
    /// (`obligation_id`/`debt_id`) and, on the `due_*` pair, `source_type` +
    /// `source_id` — and `source_type` is the obligation-source enum
    /// (1 DEBT / 2 EXPENSE / 3 EXPENSE_BUNDLE, §14 shared table), not a pair or
    /// a group. `DebtDetailView` is built as `(scope:debtId:)`, so a debt screen
    /// cannot be opened from that alone. Activity is where the obligation list
    /// is account-wide, so the row the reminder is about is on the screen the
    /// tap lands on.
    static let reminderEventTypes: Set<String> = [
        "due_today",
        "due_overdue",
        "manual_reminder",
    ]

    /// Which family the push came from — it decides which refresh the client
    /// posts, not where the tap goes (both land on Activity).
    enum Kind: Hashable {
        case receipt
        case reminder
    }

    let kind: Kind
    let eventType: String
    let occurredAt: String?
    /// The record a reminder is about (`obligation_id`, `debt_id` or
    /// `source_id` out of `data.payload`), carried for the fingerprint alone.
    ///
    /// §0.0.17 is explicit that each reminder fires at most once and that the
    /// client must not de-duplicate — but the transport still delivers every
    /// alert twice (`content-available: 1`), which is what the fingerprint
    /// window exists for. Two obligations falling due in the same 09:00 batch
    /// share both `type` and `at`, so without the record id the second one
    /// reads as the first one's echo and is dropped: the de-duplication §0.0.17
    /// forbids, arrived at by accident.
    let entityKey: String?

    init(
        kind: Kind = .receipt,
        eventType: String,
        occurredAt: String?,
        entityKey: String? = nil
    ) {
        self.kind = kind
        self.eventType = eventType
        self.occurredAt = occurredAt
        self.entityKey = entityKey
    }

    /// Dual-delivery dedupe (`content-available:1` sends every alert twice);
    /// same job as `PushNotificationRoute.notificationFingerprint`.
    var fingerprint: String {
        ["activity", eventType, occurredAt ?? "", entityKey ?? ""].joined(separator: "|")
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
        guard let type = stringValue(payload["type"]) else { return nil }

        if ActivityPushDestination.receiptEventTypes.contains(type) {
            return ActivityPushDestination(
                kind: .receipt,
                eventType: type,
                occurredAt: stringValue(payload["at"])
            )
        }

        guard ActivityPushDestination.reminderEventTypes.contains(type) else {
            return nil
        }

        // §0.0.17 puts the reminder's own identifiers one level deeper than
        // every other push, inside `data.payload`. Only the record id is read,
        // and only for the fingerprint: `title`, `amount_minor` and
        // `currency_code` sit in the same object and are deliberately left
        // there — §14.4 makes a push a refresh trigger and nothing more, and a
        // sum read out of a payload is a sum nobody refetched.
        let reminderPayload = dictionaryValue(payload["payload"]) ?? [:]
        let recordId = intValue(reminderPayload["obligation_id"])
            ?? intValue(reminderPayload["debt_id"])
            ?? intValue(reminderPayload["source_id"])

        return ActivityPushDestination(
            kind: .reminder,
            eventType: type,
            occurredAt: stringValue(payload["at"]),
            entityKey: recordId.map(String.init)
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
