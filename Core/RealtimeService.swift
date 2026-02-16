import Foundation
import Combine
import PusherSwift
import NWWebSocket

private enum RealtimeConfig {
    static let host = "ws-a11764e5-b16b-42e9-8ca2-716c97bd7556-reverb.laravel.cloud"
    static let port = 443
    static let useTLS = true
    static let appKey = "miJ2um4aaHMpH5ENRaqq"
    static let broadcastAuthURL = "https://qarz-qurs.uz/api/broadcasting/auth"
    static let privateChannelTemplate = "private-App.Models.User.%d"
    static let eventName = "scope.updated"

    static func privateChannelName(userId: Int) -> String {
        String(format: privateChannelTemplate, userId)
    }

    static var socketOrigin: String? {
        guard let url = URL(string: broadcastAuthURL),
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
}

extension Notification.Name {
    static let realtimeScopeUpdated = Notification.Name("RealtimeScopeUpdated")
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
        scopeType = try container.decodeIfPresent(ScopeType.self, forKey: .scopeType)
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
}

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
        let protocolVersion = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "protocol" })?
            .value ?? "7"
        socketOptions.setSubprotocols(["pusher-channels-protocol-\(protocolVersion)"])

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
        print("Realtime subscription failed: channel=\(name) data=\(data ?? "nil") error=\(String(describing: error))")
        #endif
    }

    nonisolated func debugLog(message: String) {
        #if DEBUG
        print("[Realtime] \(message)")
        #endif
    }
}
