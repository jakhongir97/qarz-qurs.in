import Foundation

/// APIClient is a singleton class responsible for making HTTP network requests to the API.
/// It supports asynchronous requests using Swift concurrency (async/await).
/// Request/response and JSON decoding run off the main actor.
class APIClient: ObservableObject {
    static let shared = APIClient()
    private let tokenStore: SessionTokenStore
    private let dataLoader: (URLRequest) async throws -> (Data, URLResponse)
    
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

        debugLogRequest(method: method, url: request.url!, body: request.httpBody, isVoid: isVoid)
        
        let (data, response) = try await dataLoader(request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.serverError("Unknown response")
        }

        debugLogResponse(statusCode: httpResponse.statusCode, url: request.url!, data: data, isVoid: isVoid)

        if httpResponse.statusCode == 401 {
            clearToken()
            throw APIError.unauthorized
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            throw APIError.serverError(serverErrorMessage(statusCode: httpResponse.statusCode, data: data))
        }

        return data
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
    
    private func debugLogRequest(method: String, url: URL, body: Data?, isVoid: Bool = false) {
#if DEBUG
        let prefix = isVoid ? "🚀 [Request Void]" : "🚀 [Request]"
        print("\(prefix) \(method) \(url.absoluteString)")
        if let body {
            print("   Payload bytes: \(body.count)")
            if let prettyBody = debugFormattedBody(body) {
                print("   Payload body:")
                print(debugIndent(prettyBody, prefix: "      "))
            }
        }
#endif
    }

    private func debugLogResponse(statusCode: Int, url: URL, data: Data?, isVoid: Bool = false) {
#if DEBUG
        let prefix = isVoid ? "📥 [Response Void]" : "📥 [Response]"
        print("\(prefix) \(statusCode) \(url.absoluteString)")
        if let data {
            print("   Response bytes: \(data.count)")
            if let prettyBody = debugFormattedBody(data) {
                print("   Response body:")
                print(debugIndent(prettyBody, prefix: "      "))
            }
        }
#endif
    }

    private func debugLogDecodingError(_ error: Error, endpoint: APIEndpoints.Path) {
#if DEBUG
        print("❌ Decoding Error for \(endpoint.string): \(error)")
#endif
    }

    private func debugFormattedBody(_ data: Data) -> String? {
        guard !data.isEmpty else { return nil }
        if let object = try? JSONSerialization.jsonObject(with: data),
           JSONSerialization.isValidJSONObject(object),
           let prettyData = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
           let prettyString = String(data: prettyData, encoding: .utf8) {
            return debugTruncated(prettyString)
        }

        if let rawString = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !rawString.isEmpty {
            return debugTruncated(rawString)
        }

        return nil
    }

    private func debugTruncated(_ text: String, maxLength: Int = 4000) -> String {
        guard text.count > maxLength else { return text }
        let endIndex = text.index(text.startIndex, offsetBy: maxLength)
        return "\(text[..<endIndex])\n... [truncated \(text.count - maxLength) chars]"
    }

    private func debugIndent(_ text: String, prefix: String) -> String {
        text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { prefix + $0 }
            .joined(separator: "\n")
    }
}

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
