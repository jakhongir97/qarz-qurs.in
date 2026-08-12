import Foundation
import Combine
#if REALTIME_PUSHER
import PusherSwift
import NWWebSocket
#endif

private enum RealtimeConfig {
    private static let defaultHost = "ws-a11764e5-b16b-42e9-8ca2-716c97bd7556-reverb.laravel.cloud"
    private static let defaultPort = 443
    private static let defaultUseTLS = true
    private static let defaultAppKey = "miJ2um4aaHMpH5ENRaqq"
    private static let defaultBroadcastAuthURL = "https://qarz-qurs.uz/api/broadcasting/auth"
    private static let defaultPrivateChannelTemplate = "private-App.Models.User.%d"
    private static let defaultEventName = "scope.updated"

    // ponytail: Realtime stays opt-in until a deployed Reverb host passes a real-device handshake; enable REALTIME_ENABLED after that check.
    static var isEnabled: Bool {
        infoBool("REALTIME_ENABLED") ?? false
    }

    static var host: String {
        if let configured = infoString("REALTIME_HOST"),
           let normalized = normalizedHost(configured) {
            return normalized
        }
        return defaultHost
    }

    static var port: Int {
        guard let configured = infoInt("REALTIME_PORT"), (1...65535).contains(configured) else {
            return defaultPort
        }
        return configured
    }

    static var useTLS: Bool {
        infoBool("REALTIME_USE_TLS") ?? defaultUseTLS
    }

    static var appKey: String {
        infoString("REALTIME_APP_KEY") ?? defaultAppKey
    }

    static var broadcastAuthURL: String {
        if let configured = infoString("REALTIME_BROADCAST_AUTH_URL"),
           let normalized = normalizedURL(configured) {
            return normalized
        }
        if let derived = normalizedURL("\(APIEndpoints.baseURL)/broadcasting/auth") {
            return derived
        }
        return defaultBroadcastAuthURL
    }

    static var privateChannelTemplate: String {
        infoString("REALTIME_PRIVATE_CHANNEL_TEMPLATE") ?? defaultPrivateChannelTemplate
    }

    static var eventName: String {
        infoString("REALTIME_EVENT_NAME") ?? defaultEventName
    }

    static func privateChannelName(userId: Int) -> String {
        String(format: privateChannelTemplate, userId)
    }

    static var socketOrigin: String? {
        guard let configured = infoString("REALTIME_SOCKET_ORIGIN"),
              let url = URL(string: configured),
              let scheme = url.scheme,
              let host = url.host else {
            return nil
        }

        if let port = url.port,
           !((scheme == "https" && port == 443) || (scheme == "http" && port == 80)) {
            return "\(scheme)://\(host):\(port)"
        }

        return "\(scheme)://\(host)"
    }

    private static func infoValue(_ key: String) -> Any? {
        Bundle.main.object(forInfoDictionaryKey: key)
    }

    private static func infoString(_ key: String) -> String? {
        guard let raw = infoValue(key) else {
            return nil
        }

        if let stringValue = raw as? String {
            let trimmed = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let numberValue = raw as? NSNumber {
            return numberValue.stringValue
        }
        return nil
    }

    private static func infoInt(_ key: String) -> Int? {
        guard let raw = infoValue(key) else {
            return nil
        }

        if let intValue = raw as? Int {
            return intValue
        }
        if let numberValue = raw as? NSNumber {
            return numberValue.intValue
        }
        if let stringValue = raw as? String {
            let trimmed = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            return Int(trimmed)
        }
        return nil
    }

    private static func infoBool(_ key: String) -> Bool? {
        guard let raw = infoValue(key) else {
            return nil
        }

        if let boolValue = raw as? Bool {
            return boolValue
        }
        if let numberValue = raw as? NSNumber {
            return numberValue.boolValue
        }
        if let stringValue = raw as? String {
            let normalized = stringValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            switch normalized {
            case "1", "true", "yes":
                return true
            case "0", "false", "no":
                return false
            default:
                return nil
            }
        }
        return nil
    }

    private static func normalizedHost(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }

        if let url = URL(string: trimmed),
           let host = url.host,
           !host.isEmpty {
            let normalized = host.lowercased()
            if APIEndpoints.isLoopbackOnlyHost(normalized),
               !APIEndpoints.allowsLoopbackNetworking {
                return nil
            }
            if !APIEndpoints.allowsInsecureNetworking,
               APIEndpoints.isInsecureHostForProduction(normalized) {
                return nil
            }
            return normalized
        }

        let stripped = trimmed
            .replacingOccurrences(of: "ws://", with: "")
            .replacingOccurrences(of: "wss://", with: "")
        if let components = URLComponents(string: "https://\(stripped)"),
           let host = components.host,
           !host.isEmpty {
            let normalized = host.lowercased()
            if APIEndpoints.isLoopbackOnlyHost(normalized),
               !APIEndpoints.allowsLoopbackNetworking {
                return nil
            }
            if !APIEndpoints.allowsInsecureNetworking,
               APIEndpoints.isInsecureHostForProduction(normalized) {
                return nil
            }
            return normalized
        }

        let fallback = stripped.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !fallback.isEmpty else { return nil }

        if APIEndpoints.isLoopbackOnlyHost(fallback),
           !APIEndpoints.allowsLoopbackNetworking {
            return nil
        }

        if !APIEndpoints.allowsInsecureNetworking,
           APIEndpoints.isInsecureHostForProduction(fallback) {
            return nil
        }

        return fallback
    }

    private static func normalizedURL(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = url.host?.lowercased() else {
            return nil
        }

        if APIEndpoints.isLoopbackOnlyHost(host),
           !APIEndpoints.allowsLoopbackNetworking {
            return nil
        }

        if !APIEndpoints.allowsInsecureNetworking {
            guard scheme == "https" else { return nil }
            guard !APIEndpoints.isInsecureHostForProduction(host) else { return nil }
        }

        if trimmed.hasSuffix("/") {
            return String(trimmed.dropLast())
        }
        return trimmed
    }
}

extension Notification.Name {
    static let realtimeScopeUpdated = Notification.Name("RealtimeScopeUpdated")
    /// §5: a receipt event arrived by push. Scope-less — receipts are
    /// account-wide — so it cannot ride `.realtimeScopeUpdated`, whose event
    /// requires a pair or group.
    static let receiptsUpdated = Notification.Name("CashReceiptsUpdated")
}

struct ScopeUpdatedEvent: Decodable, Hashable {
    let type: String
    let scopeType: ScopeType?
    let scopeId: Int?
    let actorId: Int?
    let entityType: String?
    let entityId: Int?
    let payload: [String: APIEnumValue]?

    enum CodingKeys: String, CodingKey {
        case type
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case actorId = "actor_id"
        case entityType = "entity_type"
        case entityId = "entity_id"
        case payload
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = (try? container.decode(String.self, forKey: .type)) ?? "unknown"
        // Lenient: an unknown scope type costs the field, not the event
        // (handoff §19.1) — every neighbouring field here already tolerates.
        scopeType = try? container.decodeIfPresent(ScopeType.self, forKey: .scopeType)
        scopeId = ScopeUpdatedEvent.decodeIntIfPresent(container: container, key: .scopeId)
        actorId = ScopeUpdatedEvent.decodeIntIfPresent(container: container, key: .actorId)
        entityType = try container.decodeIfPresent(String.self, forKey: .entityType)
        entityId = ScopeUpdatedEvent.decodeIntIfPresent(container: container, key: .entityId)
        payload = try container.decodeIfPresent([String: APIEnumValue].self, forKey: .payload)
    }

    private static func decodeIntIfPresent(
        container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> Int? {
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return Int(stringValue)
        }
        return nil
    }

    init(
        type: String = "scope.updated",
        scopeType: ScopeType? = nil,
        scopeId: Int? = nil,
        actorId: Int? = nil,
        entityType: String? = nil,
        entityId: Int? = nil,
        payload: [String: APIEnumValue]? = nil
    ) {
        self.type = type
        self.scopeType = scopeType
        self.scopeId = scopeId
        self.actorId = actorId
        self.entityType = entityType
        self.entityId = entityId
        self.payload = payload
    }
}

// Everything below this line is the Pusher/Reverb transport. Realtime is
// disabled in BOTH configurations (INFOPLIST_KEY_REALTIME_ENABLED = NO), so for
// 1.0.0 the PusherSwift package is not linked at all — which also keeps
// TweetNacl, its transitive dependency, out of the binary and off the
// export-compliance answer. The config, the event model and the
// `Notification.Name` above stay unconditional: `PushNotificationManager` and
// `RealtimeScopeObserver` post and observe those regardless of transport.
//
// The switch is the explicit `REALTIME_PUSHER` flag rather than
// `canImport(PusherSwift)`. `canImport` reads whatever is visible in the module
// cache, which is shared across every project on the machine, so a leftover
// PusherSwift from an older build made this branch compile itself back in and
// then failed on `CTweetNacl` — a module two levels down the dependency that is
// no longer in the graph. A flag nobody sets by accident cannot do that.
//
// To re-enable: add the PusherSwift package product back to the app target, add
// REALTIME_PUSHER to SWIFT_ACTIVE_COMPILATION_CONDITIONS, and set
// INFOPLIST_KEY_REALTIME_ENABLED = YES. This file needs no edit.
//
// One thing DOES need an edit at that point, and it is not in this file:
// `/api/broadcasting/auth` sits behind the `identity.verified` middleware
// (`routes/channels.php:8-10`, `bootstrap/app.php:29-32`), so a phone-only
// session cannot subscribe at all. `AppState` calls `start(userId:token:)` as
// soon as a session activates, which for a user part-way through onboarding is
// before MyID — the subscribe would 403 in a retry loop against a gate that
// cannot open until verification finishes. Gate that call on
// `identityAccessState == .verified` when the transport comes back.
//
// Parity in the meantime is real rather than assumed: `BroadcastScopeUpdateAction`
// queues an equivalent APNs push for every event and `PushNotificationManager`
// feeds it into the same `.realtimeScopeUpdated` notification this file would
// post. The residual gap is a user who denied notifications and stays parked on
// one screen — they see nothing new until they pull to refresh.
#if REALTIME_PUSHER

private final class ReverbAuthRequestBuilder: NSObject, AuthRequestBuilderProtocol {
    private let authEndpoint: URL
    private let tokenProvider: () -> String?

    init(authEndpoint: URL, tokenProvider: @escaping () -> String?) {
        self.authEndpoint = authEndpoint
        self.tokenProvider = tokenProvider
        super.init()
    }

    func requestFor(socketID: String, channelName: String) -> URLRequest? {
        guard let token = tokenProvider(), !token.isEmpty else {
            return nil
        }

        var request = URLRequest(url: authEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        var components = URLComponents()
        components.queryItems = [
            URLQueryItem(name: "socket_id", value: socketID),
            URLQueryItem(name: "channel_name", value: channelName)
        ]
        request.httpBody = components.percentEncodedQuery?.data(using: .utf8)
        return request
    }
}

@MainActor
final class RealtimeService: NSObject, ObservableObject {
    static let shared = RealtimeService()

    @Published private(set) var isConnected = false
    @Published private(set) var lastScopeUpdatedEvent: ScopeUpdatedEvent?

    private var pusher: Pusher?
    private var channel: PusherChannel?
    private var channelName: String?
    private var callbackId: String?
    private var currentUserId: Int?
    private var authToken: String?
    private var authBuilder: ReverbAuthRequestBuilder?

    private override init() {
        super.init()
    }

    func start(userId: Int, token: String) {
        guard RealtimeConfig.isEnabled else {
            stop()
            return
        }

        let normalizedToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedToken.isEmpty else {
            stop()
            return
        }

        let shouldReconnect =
            pusher == nil ||
            currentUserId != userId ||
            authToken != normalizedToken

        guard shouldReconnect else {
            return
        }

        stop()

        guard let authURL = URL(string: RealtimeConfig.broadcastAuthURL) else {
            return
        }

        currentUserId = userId
        authToken = normalizedToken

        let builder = ReverbAuthRequestBuilder(authEndpoint: authURL) { [weak self] in
            self?.authToken
        }
        authBuilder = builder

        let options = PusherClientOptions(
            authMethod: .authRequestBuilder(authRequestBuilder: builder),
            host: .host(RealtimeConfig.host),
            port: RealtimeConfig.port,
            useTLS: RealtimeConfig.useTLS
        )

        let client = Pusher(key: RealtimeConfig.appKey, options: options)
        configureSocketHandshake(for: client)
        client.connection.reconnectAttemptsMax = 5
        client.delegate = self
        pusher = client

        let privateChannelName = RealtimeConfig.privateChannelName(userId: userId)
        channelName = privateChannelName

        let subscribedChannel = client.subscribe(privateChannelName)
        channel = subscribedChannel
        callbackId = subscribedChannel.bind(eventName: RealtimeConfig.eventName) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleScopeUpdated(event)
            }
        }

        client.connect()
    }

    func stop() {
        if let callbackId, let channel {
            channel.unbind(eventName: RealtimeConfig.eventName, callbackId: callbackId)
        }

        if let channelName {
            pusher?.unsubscribe(channelName)
        }

        pusher?.connection.reconnectAttemptsMax = 0
        pusher?.disconnect()

        pusher = nil
        channel = nil
        channelName = nil
        callbackId = nil
        currentUserId = nil
        authToken = nil
        authBuilder = nil
        isConnected = false
    }

    private func handleScopeUpdated(_ event: PusherEvent) {
        guard let scopeUpdated = decodeScopeUpdatedEvent(from: event.data) else {
            return
        }

        lastScopeUpdatedEvent = scopeUpdated
        NotificationCenter.default.post(name: .realtimeScopeUpdated, object: scopeUpdated)
    }

    private func decodeScopeUpdatedEvent(from dataString: String?) -> ScopeUpdatedEvent? {
        guard let dataString, !dataString.isEmpty else {
            return nil
        }

        let decoder = JSONDecoder()
        if let data = dataString.data(using: .utf8),
           let event = try? decoder.decode(ScopeUpdatedEvent.self, from: data) {
            return event
        }

        guard let data = dataString.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let payload = object as? [String: Any] else {
            return nil
        }

        if let nestedString = payload["data"] as? String,
           let nestedData = nestedString.data(using: .utf8),
           let event = try? decoder.decode(ScopeUpdatedEvent.self, from: nestedData) {
            return event
        }

        if let nestedObject = payload["data"] as? [String: Any],
           let nestedData = try? JSONSerialization.data(withJSONObject: nestedObject),
           let event = try? decoder.decode(ScopeUpdatedEvent.self, from: nestedData) {
            return event
        }

        return nil
    }

    private func configureSocketHandshake(for client: Pusher) {
        guard let url = URL(string: client.connection.url) else {
            return
        }

        let socketOptions = NWWebSocket.defaultOptions
        if let origin = RealtimeConfig.socketOrigin {
            socketOptions.setAdditionalHeaders([("Origin", origin)])
            #if DEBUG
            print("[Realtime] Using WebSocket Origin header: \(origin)")
            #endif
        }

        let socket = NWWebSocket(url: url, options: socketOptions)
        client.connection.socket = socket
        client.connection.socket.delegate = client.connection
    }
}

extension RealtimeService: PusherDelegate {
    nonisolated func changedConnectionState(from old: ConnectionState, to new: ConnectionState) {
        Task { @MainActor [weak self] in
            self?.isConnected = (new == .connected)
        }
    }

    nonisolated func failedToSubscribeToChannel(name: String, response: URLResponse?, data: String?, error: NSError?) {
        #if DEBUG
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        print("[Realtime] Subscription failed status=\(status) responseBytes=\(data?.utf8.count ?? 0) errorCode=\(error?.code ?? 0)")
        #endif
    }

    nonisolated func debugLog(message _: String) {}
}

#else

/// The no-transport build. Same surface `AppState` calls (`shared`, `start`,
/// `stop`) and the same published state, so nothing upstream branches on
/// whether realtime is compiled in. `isConnected` stays false, which is exactly
/// what `RealtimeConfig.isEnabled == false` meant anyway.
final class RealtimeService: NSObject, ObservableObject {
    static let shared = RealtimeService()

    @Published private(set) var isConnected = false
    @Published private(set) var lastScopeUpdatedEvent: ScopeUpdatedEvent?

    private override init() {
        super.init()
    }

    func start(userId _: Int, token _: String) {}

    func stop() {}
}

#endif
