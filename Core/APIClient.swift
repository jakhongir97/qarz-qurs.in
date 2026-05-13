import Foundation

/// APIClient is a singleton class responsible for making HTTP network requests to the API.
/// It supports asynchronous requests using Swift concurrency (async/await).
/// Request/response and JSON decoding run off the main actor.
class APIClient: ObservableObject {
    static let shared = APIClient()
    private let tokenStore: SessionTokenStore
    private let dataLoader: (URLRequest) async throws -> (Data, URLResponse)
    private let inFlightGETLock = NSLock()
    private var inFlightGETRequests: [String: Task<Data, Error>] = [:]
    
    init(
        tokenStore: SessionTokenStore = TokenManager.shared,
        dataLoader: @escaping (URLRequest) async throws -> (Data, URLResponse) = { request in
            try await URLSession.shared.data(for: request)
        }
    ) {
        self.tokenStore = tokenStore
        self.dataLoader = dataLoader
    }
    
    /// Performs a request to the specified endpoint expecting a Decodable response.
    /// - Parameters:
    ///   - endpoint: The API endpoint path.
    ///   - method: HTTP method (default is "GET").
    ///   - body: Optional Encodable body.
    /// - Returns: Decoded response of type T.
    func request<T: Decodable>(_ endpoint: APIEndpoints.Path, method: String = "GET", body: Encodable? = nil) async throws -> T {
        try await performRequest(endpoint, method: method, body: body)
    }

    /// Performs a request to the specified endpoint expecting a Decodable response.
    /// - Parameters:
    ///   - endpoint: The API endpoint path.
    ///   - method: HTTP method (default is "GET").
    ///   - body: Dictionary body.
    /// - Returns: Decoded response of type T.
    func request<T: Decodable>(_ endpoint: APIEndpoints.Path, method: String = "GET", body: [String: Any]) async throws -> T {
        try await performRequest(endpoint, method: method, body: AnyEncodable(body))
    }
    
    /// Performs a request expecting no response body (Void).
    /// - Parameters:
    ///   - endpoint: The API endpoint path.
    ///   - method: HTTP method (default is "POST").
    ///   - body: Optional Encodable body.
    func requestVoid(_ endpoint: APIEndpoints.Path, method: String = "POST", body: Encodable? = nil) async throws {
         try await performRequestVoid(endpoint, method: method, body: body)
    }

    /// Performs a request expecting no response body (Void).
    /// - Parameters:
    ///   - endpoint: The API endpoint path.
    ///   - method: HTTP method (default is "POST").
    ///   - body: Dictionary body.
    func requestVoid(_ endpoint: APIEndpoints.Path, method: String = "POST", body: [String: Any]) async throws {
         try await performRequestVoid(endpoint, method: method, body: AnyEncodable(body))
    }

    /// Performs a request and returns the raw response bytes.
    /// Useful for binary responses (CSV/PDF) or flexible payload parsing.
    func requestData(_ endpoint: APIEndpoints.Path, method: String = "GET", body: Encodable? = nil) async throws -> Data {
        try await performRequestData(endpoint, method: method, body: body)
    }

    /// Performs a request and returns raw response bytes.
    func requestData(_ endpoint: APIEndpoints.Path, method: String = "GET", body: [String: Any]) async throws -> Data {
        try await performRequestData(endpoint, method: method, body: AnyEncodable(body))
    }

    // MARK: - Private Helpers

    /// Prepares a URLRequest with common headers, token, and body.
    /// - Parameters:
    ///   - endpoint: The API endpoint path.
    ///   - method: HTTP method.
    ///   - body: Optional Encodable body.
    /// - Returns: Configured URLRequest.
    /// - Throws: APIError.invalidURL or encoding errors.
    private func prepareRequest(_ endpoint: APIEndpoints.Path, method: String, body: Encodable?) throws -> URLRequest {
        guard let url = endpoint.url else {
            throw APIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        
        if let token = tokenStore.getToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        if let body = body {
            // TODO: Optimize encoding for complex nested body structures if needed
            request.httpBody = try JSONEncoder().encode(body)
        }
        return request
    }
    
    private func performRequest<T: Decodable>(_ endpoint: APIEndpoints.Path, method: String, body: Encodable?) async throws -> T {
        let data = try await performRequestData(endpoint, method: method, body: body)
        
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            debugLogDecodingError(error, endpoint: endpoint)
            throw APIError.decodingError
        }
    }

    private func performRequestVoid(_ endpoint: APIEndpoints.Path, method: String, body: Encodable?) async throws {
        _ = try await performRequestData(endpoint, method: method, body: body, isVoid: true)
    }

    private func performRequestData(
        _ endpoint: APIEndpoints.Path,
        method: String,
        body: Encodable?,
        isVoid: Bool = false
    ) async throws -> Data {
        let request = try prepareRequest(endpoint, method: method, body: body)
        return try await loadRequestData(request, isVoid: isVoid)
    }

    private func loadRequestData(_ request: URLRequest, isVoid: Bool) async throws -> Data {
        guard let key = inFlightGETKey(for: request) else {
            return try await executeRequestData(request, isVoid: isVoid)
        }

        let task = getOrCreateInFlightGETRequest(for: key) {
            try await self.executeRequestData(request, isVoid: isVoid)
        }
        return try await task.value
    }

    private func executeRequestData(_ request: URLRequest, isVoid: Bool) async throws -> Data {
        #if DEBUG
        let debugTrace = NetworkDebugLogger.shared.trace(for: request, isVoid: isVoid)
        let debugStartedAt = Date()
        #endif

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await dataLoader(request)
        } catch {
            #if DEBUG
            NetworkDebugLogger.shared.logFailure(
                trace: debugTrace,
                error: error,
                duration: Date().timeIntervalSince(debugStartedAt)
            )
            #endif
            throw error
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            #if DEBUG
            NetworkDebugLogger.shared.logFailure(
                trace: debugTrace,
                error: APIError.serverError("Unknown response"),
                duration: Date().timeIntervalSince(debugStartedAt)
            )
            #endif
            throw APIError.serverError("Unknown response")
        }

        #if DEBUG
        NetworkDebugLogger.shared.logResponse(
            trace: debugTrace,
            statusCode: httpResponse.statusCode,
            data: data,
            duration: Date().timeIntervalSince(debugStartedAt)
        )
        #endif

        if httpResponse.statusCode == 401 {
            clearToken()
            throw APIError.unauthorized
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw APIError.serverError(serverErrorMessage(statusCode: httpResponse.statusCode, data: data))
        }

        return data
    }

    private func inFlightGETKey(for request: URLRequest) -> String? {
        guard (request.httpMethod ?? "GET").uppercased() == "GET",
              request.httpBody == nil,
              let url = request.url?.absoluteString else {
            return nil
        }

        let authorization = request.value(forHTTPHeaderField: "Authorization") ?? ""
        return "GET \(url) auth:\(authorization.hashValue)"
    }

    private func getOrCreateInFlightGETRequest(
        for key: String,
        operation: @escaping () async throws -> Data
    ) -> Task<Data, Error> {
        inFlightGETLock.lock()
        defer { inFlightGETLock.unlock() }
        if let existingTask = inFlightGETRequests[key] {
            return existingTask
        }

        let task = Task<Data, Error> {
            try await operation()
        }
        inFlightGETRequests[key] = task
        Task { [weak self] in
            _ = try? await task.value
            self?.removeInFlightGETRequest(for: key)
        }
        return task
    }

    private func removeInFlightGETRequest(for key: String) {
        inFlightGETLock.lock()
        defer { inFlightGETLock.unlock() }
        inFlightGETRequests[key] = nil
    }
    
    private func clearToken() {
        tokenStore.clearToken()
    }

    private func serverErrorMessage(statusCode: Int, data: Data) -> String {
        if let payload = try? JSONDecoder().decode(ServerErrorPayload.self, from: data) {
            let message = payload.message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let code = payload.code?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let validationMessage = payload.validationMessage
            if !message.isEmpty, let validationMessage {
                return "\(message) \(validationMessage)"
            }
            if !message.isEmpty && !code.isEmpty {
                return "\(message) [\(code)]"
            }
            if !message.isEmpty {
                return message
            }
            if !code.isEmpty {
                return "Server error [\(code)]"
            }
        }
        return String(format: "request_failed".localized, statusCode)
    }

    // MARK: - Debug Logging

    private func debugLogDecodingError(_ error: Error, endpoint: APIEndpoints.Path) {
#if DEBUG
        print("❌ Decoding Error for \(endpoint.string): \(error)")
#endif
    }
}

#if DEBUG
private final class NetworkDebugLogger {
    struct Trace {
        let order: Int
        let id: String
        let method: String
        let url: String
        let parametersDescription: String
        let requestBodyPreview: String?
        let isVoid: Bool

        var orderMarker: String {
            "#\(String(format: "%03d", order))"
        }
    }

    static let shared = NetworkDebugLogger()

    private let orderLock = NSLock()
    private let emissionLock = NSLock()
    private var nextOrder = 0
    private let bodyPreviewLimit = 20_000

    private init() {}

    func trace(for request: URLRequest, isVoid: Bool) -> Trace {
        Trace(
            order: makeOrder(),
            id: Self.makeID(),
            method: request.httpMethod ?? "GET",
            url: sanitizedURLString(for: request.url),
            parametersDescription: requestParametersDescription(for: request),
            requestBodyPreview: bodyPreview(from: request.httpBody, preserveTopLevelCode: false),
            isVoid: isVoid
        )
    }

    func logResponse(trace: Trace, statusCode: Int, data: Data, duration: TimeInterval) {
        var lines = baseLines(for: trace)

        if let requestBodyPreview = trace.requestBodyPreview {
            appendMultilineValue(label: "Request Body:", value: requestBodyPreview, to: &lines)
        }

        lines.append("")
        lines.append(responseLine(for: trace, status: "\(statusCode)", duration: duration, byteCount: data.count))

        if trace.isVoid {
            lines.append("Result: -")
        } else if let responseBodyPreview = bodyPreview(from: data, preserveTopLevelCode: true) {
            appendMultilineValue(label: "Result:", value: responseBodyPreview, to: &lines)
        } else {
            lines.append("Result: -")
        }

        lines.append("--- End debug ---")
        emit(lines)
    }

    func logFailure(trace: Trace, error: Error, duration: TimeInterval) {
        var lines = baseLines(for: trace)

        if let requestBodyPreview = trace.requestBodyPreview {
            appendMultilineValue(label: "Request Body:", value: requestBodyPreview, to: &lines)
        }

        lines.append("")
        lines.append(responseLine(for: trace, status: failureStatus(for: error), duration: duration, byteCount: nil))
        lines.append("Error: \(compactErrorDescription(error))")
        lines.append("--- End debug ---")
        emit(lines)
    }

    private func makeOrder() -> Int {
        orderLock.lock()
        defer { orderLock.unlock() }
        nextOrder += 1
        return nextOrder
    }

    private static func makeID() -> String {
        String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(8)).uppercased()
    }

    private func baseLines(for trace: Trace) -> [String] {
        [
            "--- Start debug ---",
            "🚀 \(trace.orderMarker) [Request] id=\(trace.id) \(trace.method) \(trace.url) | params=\(trace.parametersDescription)"
        ]
    }

    private func responseLine(
        for trace: Trace,
        status: String,
        duration: TimeInterval,
        byteCount: Int?
    ) -> String {
        let durationMs = Int((duration * 1000).rounded())
        let size = byteCount.map { " | \(formattedByteCount($0))" } ?? ""
        return "📥 \(trace.orderMarker) [Response] \(status) | \(durationMs)ms\(size)"
    }

    private func failureStatus(for error: Error) -> String {
        if let urlError = error as? URLError, urlError.code == .cancelled {
            return "CANCELLED"
        }
        return "FAILED"
    }

    private func compactErrorDescription(_ error: Error) -> String {
        if let urlError = error as? URLError {
            return "\(urlError.code)(\(urlError.code.rawValue))"
        }
        return collapsedWhitespace(String(describing: error))
    }

    private func appendMultilineValue(label: String, value: String, to lines: inout [String]) {
        if value.contains("\n") {
            lines.append(label)
            lines.append(contentsOf: value.components(separatedBy: .newlines))
        } else {
            lines.append("\(label) \(value)")
        }
    }

    private func emit(_ lines: [String]) {
        emissionLock.lock()
        defer { emissionLock.unlock() }
        print(lines.joined(separator: "\n") + "\n")
    }

    private func requestParametersDescription(for request: URLRequest) -> String {
        if let url = request.url,
           let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let queryItems = components.queryItems,
           !queryItems.isEmpty {
            return truncated(
                queryItems
                    .map { queryItem in
                        let value = isSensitiveKey(queryItem.name) ? "<redacted>" : (queryItem.value ?? "")
                        return "\(queryItem.name)=\(value)"
                    }
                    .joined(separator: "&")
            )
        }

        guard let httpBody = request.httpBody, !httpBody.isEmpty else {
            return "-"
        }

        if let jsonObject = try? JSONSerialization.jsonObject(with: httpBody) {
            return truncated(requestValueDescription(sanitizedValue(jsonObject, keyHint: nil, depth: 0, preserveTopLevelCode: false)))
        }

        if let text = String(data: httpBody, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !text.isEmpty {
            return truncated(collapsedWhitespace(text))
        }

        return "<binary \(httpBody.count)B>"
    }

    private func requestValueDescription(_ value: Any) -> String {
        if value is NSNull {
            return "null"
        }

        if let dictionary = value as? [String: Any] {
            guard !dictionary.isEmpty else { return "-" }
            let keys = dictionary.keys.sorted()
            let rendered = keys.prefix(8).compactMap { key -> String? in
                guard let value = dictionary[key] else { return nil }
                return "\(key)=\(requestValueDescription(value))"
            }
            let suffix = keys.count > rendered.count ? ", +\(keys.count - rendered.count)" : ""
            return rendered.joined(separator: ", ") + suffix
        }

        if let dictionary = value as? [AnyHashable: Any] {
            var normalized: [String: Any] = [:]
            for (key, value) in dictionary {
                normalized[String(describing: key)] = value
            }
            return requestValueDescription(normalized)
        }

        if let array = value as? [Any] {
            let rendered = array.prefix(4).map(requestValueDescription)
            let suffix = array.count > rendered.count ? ", +\(array.count - rendered.count)" : ""
            return "[\(rendered.joined(separator: ", "))\(suffix)]"
        }

        if let text = value as? String {
            let collapsed = collapsedWhitespace(text)
            if collapsed.rangeOfCharacter(from: CharacterSet(charactersIn: " ,{}[]|")) == nil {
                return collapsed
            }
            return "\"\(truncated(collapsed, limit: 72).replacingOccurrences(of: "\"", with: "\\\""))\""
        }

        return String(describing: value)
    }

    private func bodyPreview(from data: Data?, preserveTopLevelCode: Bool) -> String? {
        guard let data, !data.isEmpty else {
            return nil
        }

        if let object = try? JSONSerialization.jsonObject(with: data),
           let prettyJSON = prettyJSONString(
               from: sanitizedValue(
                   object,
                   keyHint: nil,
                   depth: 0,
                   preserveTopLevelCode: preserveTopLevelCode
               )
           ) {
            return truncated(prettyJSON)
        }

        if let text = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !text.isEmpty {
            return truncated(text)
        }

        return "<binary \(data.count)B>"
    }

    private func prettyJSONString(from object: Any) -> String? {
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(
                  withJSONObject: object,
                  options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
              ),
              let string = String(data: data, encoding: .utf8) else {
            return nil
        }
        return string
    }

    private func sanitizedValue(
        _ value: Any,
        keyHint: String?,
        depth: Int,
        preserveTopLevelCode: Bool
    ) -> Any {
        if let keyHint, isSensitiveKey(keyHint) {
            let normalizedKey = normalizeKey(keyHint)
            if preserveTopLevelCode, normalizedKey == "code", depth == 1 {
                return value
            }
            return "<redacted>"
        }

        if let dictionary = value as? [String: Any] {
            var sanitized: [String: Any] = [:]
            for (key, nestedValue) in dictionary {
                sanitized[key] = sanitizedValue(
                    nestedValue,
                    keyHint: key,
                    depth: depth + 1,
                    preserveTopLevelCode: preserveTopLevelCode
                )
            }
            return sanitized
        }

        if let dictionary = value as? [AnyHashable: Any] {
            var sanitized: [String: Any] = [:]
            for (key, nestedValue) in dictionary {
                let keyString = String(describing: key)
                sanitized[keyString] = sanitizedValue(
                    nestedValue,
                    keyHint: keyString,
                    depth: depth + 1,
                    preserveTopLevelCode: preserveTopLevelCode
                )
            }
            return sanitized
        }

        if let array = value as? [Any] {
            return array.map {
                sanitizedValue(
                    $0,
                    keyHint: keyHint,
                    depth: depth + 1,
                    preserveTopLevelCode: preserveTopLevelCode
                )
            }
        }

        if value is NSNull || value is String || value is NSNumber || value is Bool {
            return value
        }

        return String(describing: value)
    }

    private func sanitizedURLString(for url: URL?) -> String {
        guard let url,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return "<invalid-url>"
        }

        components.queryItems = components.queryItems?.map { item in
            guard isSensitiveKey(item.name) else {
                return item
            }
            return URLQueryItem(name: item.name, value: "<redacted>")
        }

        return (components.string ?? url.absoluteString)
            .replacingOccurrences(of: "%3Credacted%3E", with: "<redacted>")
            .replacingOccurrences(of: "%3credacted%3e", with: "<redacted>")
    }

    private func formattedByteCount(_ byteCount: Int) -> String {
        guard byteCount >= 1024 else {
            return "\(byteCount)B"
        }

        let kilobytes = Double(byteCount) / 1024
        guard kilobytes >= 1024 else {
            return formattedDecimal(kilobytes, suffix: "KB")
        }

        return formattedDecimal(kilobytes / 1024, suffix: "MB")
    }

    private func formattedDecimal(_ value: Double, suffix: String) -> String {
        let formatted = String(format: "%.1f", value)
        if formatted.hasSuffix(".0") {
            return "\(formatted.dropLast(2))\(suffix)"
        }
        return "\(formatted)\(suffix)"
    }

    private func truncated(_ value: String, limit: Int? = nil) -> String {
        let maxLength = limit ?? bodyPreviewLimit
        guard value.count > maxLength else {
            return value
        }

        let endIndex = value.index(value.startIndex, offsetBy: maxLength)
        return "\(value[..<endIndex])... [truncated \(value.count - maxLength) chars]"
    }

    private func collapsedWhitespace(_ value: String) -> String {
        value
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    private func isSensitiveKey(_ key: String) -> Bool {
        let normalized = normalizeKey(key)
        if normalized == "code" {
            return true
        }
        return [
            "authorization",
            "token",
            "password",
            "pin",
            "secret",
            "session",
            "cookie",
            "otp",
            "phone",
            "verificationcode",
            "accesscode",
            "cvv",
            "cardnumber"
        ].contains { normalized.contains($0) }
    }

    private func normalizeKey(_ key: String) -> String {
        key
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: "-", with: "")
    }
}
#endif

// Type eraser for dictionary encoding
struct AnyEncodable: Encodable {
    let value: Any

    init(_ value: Any) {
        self.value = value
    }

    func encode(to encoder: Encoder) throws {
        try Self.encode(value, to: encoder)
    }

    private static func encode(_ value: Any, to encoder: Encoder) throws {
        if value is NSNull {
            var container = encoder.singleValueContainer()
            try container.encodeNil()
            return
        }

        if let dictionary = value as? [String: Any] {
            var keyedContainer = encoder.container(keyedBy: DynamicKey.self)
            for (key, nestedValue) in dictionary {
                guard let dynamicKey = DynamicKey(stringValue: key) else {
                    continue
                }
                try keyedContainer.encode(AnyEncodable(nestedValue), forKey: dynamicKey)
            }
            return
        }

        if let array = value as? [Any] {
            var unkeyedContainer = encoder.unkeyedContainer()
            for nestedValue in array {
                try unkeyedContainer.encode(AnyEncodable(nestedValue))
            }
            return
        }

        if let encodable = value as? any Encodable {
            try encodable.encode(to: encoder)
            return
        }

        throw EncodingError.invalidValue(
            value,
            EncodingError.Context(
                codingPath: encoder.codingPath,
                debugDescription: "Unsupported JSON value type: \(String(describing: type(of: value)))"
            )
        )
    }
}

struct DynamicKey: CodingKey {
    var stringValue: String
    init?(stringValue: String) { self.stringValue = stringValue }
    var intValue: Int?
    init?(intValue: Int) { return nil }
}

private struct ServerErrorPayload: Decodable {
    let message: String?
    let code: String?
    let errors: [String: [String]]?

    var validationMessage: String? {
        guard let errors, !errors.isEmpty else { return nil }
        let messages = errors
            .sorted { $0.key < $1.key }
            .flatMap { field, messages in
                messages.map { "\(field): \($0)" }
            }
        guard !messages.isEmpty else { return nil }
        return messages.joined(separator: " ")
    }
}
enum APIError: Error, LocalizedError {
    case invalidURL
    case noData
    case decodingError
    case serverError(String)
    case unauthorized

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "invalid_url".localized
        case .noData:
            return "no_data".localized
        case .decodingError:
            return "decoding_error".localized
        case .serverError(let message):
            return message
        case .unauthorized:
            return "session_expired".localized
        }
    }
}
