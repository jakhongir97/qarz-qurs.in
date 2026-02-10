
import Foundation

enum APIError: Error, LocalizedError {
    case invalidURL
    case noData
    case decodingError
    case serverError(String)
    case unauthorized

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid request URL."
        case .noData:
            return "No data received from server."
        case .decodingError:
            return "Failed to decode server response."
        case .serverError(let message):
            return message
        case .unauthorized:
            return "Session expired. Please log in again."
        }
    }
}

class APIClient: ObservableObject {
    static let shared = APIClient()
    
    private init() {}
    
    func request<T: Decodable>(_ endpoint: APIEndpoints.Path, method: String = "GET", body: Encodable? = nil) async throws -> T {
        try await performRequest(endpoint, method: method, body: body)
    }

    func request<T: Decodable>(_ endpoint: APIEndpoints.Path, method: String = "GET", body: [String: Any]) async throws -> T {
        try await performRequest(endpoint, method: method, body: AnyEncodable(body))
    }
    
    // Helper for Void response (204 or empty body)
    func requestVoid(_ endpoint: APIEndpoints.Path, method: String = "POST", body: Encodable? = nil) async throws {
         _ = try await performRequestVoid(endpoint, method: method, body: body)
    }

    func requestVoid(_ endpoint: APIEndpoints.Path, method: String = "POST", body: [String: Any]) async throws {
         _ = try await performRequestVoid(endpoint, method: method, body: AnyEncodable(body))
    }

    // INTERNAL implementation to avoid dup
    private func performRequest<T: Decodable>(_ endpoint: APIEndpoints.Path, method: String, body: Encodable?) async throws -> T {
        guard let url = endpoint.url else { throw APIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        
        if let token = TokenManager.shared.getToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        if let body = body {
            request.httpBody = try? JSONEncoder().encode(body)
        }
        
        print("🚀 [Request] \(method) \(url.absoluteString)")
        if let headers = request.allHTTPHeaderFields { print("   Headers: \(headers)") }

        logJSON(request.httpBody, label: "Request Body")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else { throw APIError.serverError("Unknown response") }
        
        print("📥 [Response] \(httpResponse.statusCode) \(url.absoluteString)")
        logJSON(data, label: "Response Body")
        
        if httpResponse.statusCode == 401 {
             DispatchQueue.main.async { TokenManager.shared.clearToken() }
             throw APIError.unauthorized
        }

        if !(200...299).contains(httpResponse.statusCode) {
            throw APIError.serverError(serverErrorMessage(statusCode: httpResponse.statusCode, data: data))
        }
        
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
             print("❌ Decoding Error: \(error)")
             throw APIError.decodingError
        }
    }

    private func performRequestVoid(_ endpoint: APIEndpoints.Path, method: String, body: Encodable?) async throws -> Void {
        guard let url = endpoint.url else { throw APIError.invalidURL }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        
        if let token = TokenManager.shared.getToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body = body {
            request.httpBody = try? JSONEncoder().encode(body)
        }
        
        print("🚀 [Request Void] \(method) \(url.absoluteString)")
        if let headers = request.allHTTPHeaderFields { print("   Headers: \(headers)") }

        logJSON(request.httpBody, label: "Request Body")
        
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else { throw APIError.serverError("Unknown response") }
        
        print("📥 [Response Void] \(httpResponse.statusCode) \(url.absoluteString)")
        logJSON(data, label: "Response Body")

         if httpResponse.statusCode == 401 {
             DispatchQueue.main.async { TokenManager.shared.clearToken() }
             throw APIError.unauthorized
        }
        if !(200...299).contains(httpResponse.statusCode) {
            throw APIError.serverError(serverErrorMessage(statusCode: httpResponse.statusCode, data: data))
        }
    }

    private func serverErrorMessage(statusCode: Int, data: Data) -> String {
        if let payload = try? JSONDecoder().decode(ServerErrorPayload.self, from: data) {
            let message = payload.message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let code = payload.code?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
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
        return "Request failed with status \(statusCode)."
    }
    func logJSON(_ data: Data?, label: String) {
        guard let data = data, !data.isEmpty else { return }
        do {
            let jsonObject = try JSONSerialization.jsonObject(with: data, options: [])
            let prettyData = try JSONSerialization.data(withJSONObject: jsonObject, options: [.prettyPrinted])
            if let prettyString = String(data: prettyData, encoding: .utf8) {
                print("   \(label): \n\(prettyString)")
                return
            }
        } catch {
            // Not valid JSON, just print string
        }
        
        if let string = String(data: data, encoding: .utf8) {
            print("   \(label): \(string)")
        }
    }
}

// Type eraser for dictionary encoding
struct AnyEncodable: Encodable {
    let value: Any

    init(_ value: Any) {
        self.value = value
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if let intVal = value as? Int { try container.encode(intVal) }
        else if let doubleVal = value as? Double { try container.encode(doubleVal) }
        else if let strVal = value as? String { try container.encode(strVal) }
        else if let boolVal = value as? Bool { try container.encode(boolVal) }
        else if let arrayVal = value as? [Any] {
            var unkeyedContainer = encoder.unkeyedContainer()
            for item in arrayVal {
                 // For simplicity in MVP, assume simple types in array or string
                 if let i = item as? Int { try unkeyedContainer.encode(i) }
                 else if let s = item as? String { try unkeyedContainer.encode(s) }
                 // Recursive handling for AnyEncodable array items would go here for complex objects
            }
        } else if let dictVal = value as? [String: Any] {
             var keyedContainer = encoder.container(keyedBy: DynamicKey.self)
             for (key, val) in dictVal {
                 let dynamicKey = DynamicKey(stringValue: key)!
                 // Simplified encoding logic for flat dictionaries
                 if let i = val as? Int { try keyedContainer.encode(i, forKey: dynamicKey) }
                 else if let s = val as? String { try keyedContainer.encode(s, forKey: dynamicKey) }
                 else if let d = val as? Double { try keyedContainer.encode(d, forKey: dynamicKey) }
                 else if let b = val as? Bool { try keyedContainer.encode(b, forKey: dynamicKey) }
                 else if let arr = val as? [Int] { try keyedContainer.encode(arr, forKey: dynamicKey) } 
             }
        }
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
}
