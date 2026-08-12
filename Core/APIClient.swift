import Foundation

extension Notification.Name {
    static let apiSessionExpired = Notification.Name("APIClient.sessionExpired")
    static let apiIdentityVerificationRequired = Notification.Name("APIClient.identityVerificationRequired")
}

/// APIClient is a singleton class responsible for making HTTP network requests to the API.
/// It supports asynchronous requests using Swift concurrency (async/await).
/// Request/response and JSON decoding run off the main actor.
class APIClient: ObservableObject {
    private struct PreparedRequest {
        let urlRequest: URLRequest
        let session: SessionIdentitySnapshot
        /// The id this device put on the wire. Held beside the request because a
        /// response header is not always there to read it back off: a proxy error
        /// page carries none, and a request that timed out has no response at all.
        let correlationID: String
    }

    /// Tracks a single shared in-flight GET and the callers awaiting its result.
    /// Callers join via per-caller continuations so that cancelling one caller detaches
    /// only that caller (it receives CancellationError) without cancelling the shared
    /// request that other callers may still need.
    private final class InFlightGET {
        var task: Task<Data, Error>?
        var waiters: [UUID: CheckedContinuation<Data, Error>] = [:]
    }

#if DEBUG
    /// Swappable in DEBUG only, for the `-ui-state-debug` harness.
    ///
    /// The rig's states seed an `AppState` with a stub transport, but every
    /// screen the tab shell builds constructs its OWN view models against
    /// `.shared` — so the phone-only lane was rendering real, unauthenticated
    /// requests against dev and showing a "session expired" banner that the
    /// product state it demonstrates never produces. A lane that has to be
    /// explained is not a lane. Release keeps the immutable singleton.
    static var shared = APIClient()
#else
    static let shared = APIClient()
#endif
    private let tokenStore: SessionTokenStore
    private let dataLoader: (URLRequest) async throws -> (Data, URLResponse)
    private let inFlightGETLock = NSLock()
    private var inFlightGETRequests: [String: InFlightGET] = [:]
    
    /// The transport is the app's own session, not `URLSession.shared`: signing out
    /// clears the Keychain token, but the shared on-disk cache and cookie jar outlive
    /// it, so a cached `/me` or balances response could be served to whoever signs in
    /// next on the device. Auth is a Bearer header — nothing here needs cookies. Only
    /// the default loader touches this, so the injected-loader test seam never builds
    /// a session at all.
    private static let transport: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.httpCookieAcceptPolicy = .never
        return URLSession(configuration: configuration)
    }()

    init(
        tokenStore: SessionTokenStore = TokenManager.shared,
        dataLoader: @escaping (URLRequest) async throws -> (Data, URLResponse) = { request in
            try await APIClient.transport.data(for: request)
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
    ///   - headers: Per-request headers, applied over the standing set. This is
    ///     how a cash-loan command carries its `Idempotency-Key`
    ///     (`APIClientHeaders`), which the server reads from the header alone.
    /// - Returns: Decoded response of type T.
    func request<T: Decodable>(
        _ endpoint: APIEndpoints.Path,
        method: String = "GET",
        body: Encodable? = nil,
        headers: [String: String] = [:]
    ) async throws -> T {
        try await performRequest(endpoint, method: method, body: body, headers: headers)
    }

    /// Performs a request to the specified endpoint expecting a Decodable response.
    /// - Parameters:
    ///   - endpoint: The API endpoint path.
    ///   - method: HTTP method (default is "GET").
    ///   - body: Dictionary body.
    /// - Returns: Decoded response of type T.
    func request<T: Decodable>(
        _ endpoint: APIEndpoints.Path,
        method: String = "GET",
        body: [String: Any],
        headers: [String: String] = [:]
    ) async throws -> T {
        try await performRequest(endpoint, method: method, body: AnyEncodable(body), headers: headers)
    }

    /// Performs a request expecting no response body (Void).
    /// - Parameters:
    ///   - endpoint: The API endpoint path.
    ///   - method: HTTP method (default is "POST").
    ///   - body: Optional Encodable body.
    func requestVoid(
        _ endpoint: APIEndpoints.Path,
        method: String = "POST",
        body: Encodable? = nil,
        headers: [String: String] = [:]
    ) async throws {
         try await performRequestVoid(endpoint, method: method, body: body, headers: headers)
    }

    /// Performs a request expecting no response body (Void).
    /// - Parameters:
    ///   - endpoint: The API endpoint path.
    ///   - method: HTTP method (default is "POST").
    ///   - body: Dictionary body.
    func requestVoid(
        _ endpoint: APIEndpoints.Path,
        method: String = "POST",
        body: [String: Any],
        headers: [String: String] = [:]
    ) async throws {
         try await performRequestVoid(endpoint, method: method, body: AnyEncodable(body), headers: headers)
    }

    /// §8's one multipart path (backend §6) — a method, not a parallel client:
    /// it rides the same prepareRequest (auth, standing headers, correlation
    /// id) and the same response pipeline as every JSON call, differing only
    /// in how the body is encoded.
    func uploadMultipart<T: Decodable>(
        _ endpoint: APIEndpoints.Path,
        fileData: Data,
        fileName: String,
        mimeType: String,
        fields: [String: String] = [:],
        headers: [String: String] = [:]
    ) async throws -> T {
        let prepared = try prepareRequest(endpoint, method: "POST", body: nil)
        var request = prepared.urlRequest
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }

        let boundary = "qq-\(UUID().uuidString)"
        request.setValue(
            "multipart/form-data; boundary=\(boundary)",
            forHTTPHeaderField: "Content-Type"
        )

        var body = Data()
        for (name, value) in fields.sorted(by: { $0.key < $1.key }) {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".utf8))
            body.append(Data("\(value)\r\n".utf8))
        }
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data(
            "Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n".utf8
        ))
        body.append(Data("Content-Type: \(mimeType)\r\n\r\n".utf8))
        body.append(fileData)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        request.httpBody = body

        let data = try await loadRequestData(
            PreparedRequest(
                urlRequest: request,
                session: prepared.session,
                correlationID: prepared.correlationID
            ),
            isVoid: false
        )
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            debugLogDecodingError(error, endpoint: endpoint)
            throw APIError.decodingError
        }
    }

    /// Performs a request and returns the raw response bytes.
    /// Useful for binary responses (CSV/PDF) or flexible payload parsing.
    func requestData(
        _ endpoint: APIEndpoints.Path,
        method: String = "GET",
        body: Encodable? = nil,
        headers: [String: String] = [:]
    ) async throws -> Data {
        try await performRequestData(endpoint, method: method, body: body, headers: headers)
    }

    /// Performs a request and returns raw response bytes.
    func requestData(
        _ endpoint: APIEndpoints.Path,
        method: String = "GET",
        body: [String: Any],
        headers: [String: String] = [:]
    ) async throws -> Data {
        try await performRequestData(endpoint, method: method, body: AnyEncodable(body), headers: headers)
    }

    // MARK: - Private Helpers

    /// Prepares a URLRequest with common headers, token, and body.
    /// - Parameters:
    ///   - endpoint: The API endpoint path.
    ///   - method: HTTP method.
    ///   - body: Optional Encodable body.
    /// - Returns: Configured URLRequest.
    /// - Throws: APIError.invalidURL or encoding errors.
    private func prepareRequest(
        _ endpoint: APIEndpoints.Path,
        method: String,
        body: Encodable?,
        headers: [String: String] = [:]
    ) throws -> PreparedRequest {
        guard let url = endpoint.url else {
            throw APIError.invalidURL
        }
        let session = tokenStore.captureSessionIdentity()
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // The app carries its own language switcher, so the device's Accept-Language
        // is the wrong signal. Send the in-app choice with q-weighted fallbacks so a
        // server that only localizes some strings still degrades within the same
        // family the user can read, never to the device language.
        request.setValue(Self.acceptLanguageHeader(), forHTTPHeaderField: "Accept-Language")

        // `X-Locale` and the client-attribution set. Sent on every request rather
        // than only on the cash-loan routes that read them, so no call site can
        // omit the one header whose absence costs a 409 on an acceptance.
        for (field, value) in APIClientHeaders.standingHeaders() {
            request.setValue(value, forHTTPHeaderField: field)
        }

        // Minted here rather than only read back off the response.
        // `CorrelationId::fromRequest` (`CorrelationId.php:14-22`) prefers an
        // inbound `X-Correlation-ID` over anything it would generate itself, and
        // `CorrelateRequests` logs the incoming request under it before the route
        // runs (`CorrelateRequests.php:22-23,30-33`). So a failure that never
        // produced a readable response — a timeout, a dropped connection, a proxy
        // that answered HTML — still has an id that names it in the backend log,
        // which is the only case the response-header capture could never cover.
        let correlationID = Self.makeCorrelationID()
        request.setValue(correlationID, forHTTPHeaderField: APIClientHeaders.correlationID)

        if let token = session.token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        // Last, so a caller can deliberately override any of the above — pinning
        // `X-Locale` to the locale a document was actually rendered under, for
        // instance, even if the user switched language between the two calls.
        for (field, value) in headers {
            request.setValue(value, forHTTPHeaderField: field)
        }

        if let body = body {
            request.httpBody = try JSONEncoder().encode(body)
        }
        return PreparedRequest(
            urlRequest: request,
            session: session,
            correlationID: correlationID
        )
    }

    /// One id per request, in a shape `CorrelationId::normalize`
    /// (`CorrelationId.php:39-47`) passes through untouched: it strips everything
    /// outside `[\w.:-]` and truncates at 191 characters, so an underscored UUID
    /// arrives in the log exactly as it left. The `ios` marker says which side
    /// minted it, next to the server's own `corr_<uuid>` fallback.
    private static func makeCorrelationID() -> String {
        "corr_ios_\(UUID().uuidString.lowercased())"
    }

    /// The `Accept-Language` value for the app's selected language, primary first
    /// then q-weighted fallbacks. uz falls back to ru before en (a ru reader is far
    /// more likely in this market than an en one); ru and en fall back to each other
    /// before uz.
    ///
    /// Reads the persisted snapshot rather than `LocalizationManager.shared.language`:
    /// this runs on whatever task issued the request, and that `@Published` is mutated
    /// on the main actor by the in-app language switcher.
    private static func acceptLanguageHeader(
        language: LocalizationManager.Language = LocalizationManager.storedLanguage
    ) -> String {
        switch language {
        case .uzbek:   return "uz, ru;q=0.8, en;q=0.5"
        // Latin Uzbek ranks straight after Cyrillic: where no Cyrillic
        // translation exists the server answers in Latin anyway (§0.0.21), so
        // naming it second asks for the fold the server is going to perform
        // rather than letting Russian win it.
        case .uzbekCyrillic: return "uz-Cyrl, uz;q=0.9, ru;q=0.8, en;q=0.5"
        case .russian: return "ru, en;q=0.8, uz;q=0.5"
        case .english: return "en, ru;q=0.8, uz;q=0.5"
        }
    }

    private func performRequest<T: Decodable>(
        _ endpoint: APIEndpoints.Path,
        method: String,
        body: Encodable?,
        headers: [String: String] = [:]
    ) async throws -> T {
        let data = try await performRequestData(endpoint, method: method, body: body, headers: headers)

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            debugLogDecodingError(error, endpoint: endpoint)
            throw APIError.decodingError
        }
    }

    private func performRequestVoid(
        _ endpoint: APIEndpoints.Path,
        method: String,
        body: Encodable?,
        headers: [String: String] = [:]
    ) async throws {
        _ = try await performRequestData(
            endpoint,
            method: method,
            body: body,
            headers: headers,
            isVoid: true
        )
    }

    private func performRequestData(
        _ endpoint: APIEndpoints.Path,
        method: String,
        body: Encodable?,
        headers: [String: String] = [:],
        isVoid: Bool = false
    ) async throws -> Data {
        let request = try prepareRequest(endpoint, method: method, body: body, headers: headers)
        return try await loadRequestData(request, isVoid: isVoid)
    }

    private func loadRequestData(_ request: PreparedRequest, isVoid: Bool) async throws -> Data {
        guard let key = inFlightGETKey(for: request.urlRequest) else {
            return try await executeRequestData(request, isVoid: isVoid)
        }

        return try await joinInFlightGET(for: key) {
            try await self.executeRequestData(request, isVoid: isVoid)
        }
    }

    private func executeRequestData(_ preparedRequest: PreparedRequest, isVoid: Bool) async throws -> Data {
        let request = preparedRequest.urlRequest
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
                error: APIError.invalidResponse,
                duration: Date().timeIntervalSince(debugStartedAt)
            )
            #endif
            throw APIError.invalidResponse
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
            // Whose 401 is this? Only our own authenticator's means the bearer is
            // dead. Laravel renders that one as `{"message":"Unauthenticated.",
            // "code":"unauthenticated"}` — verified byte-identical on prod and dev.
            //
            // A 401 carrying any OTHER code came from an upstream service whose
            // status the API re-emits verbatim: `MyIdGateway` maps everything
            // below 500 straight through, and MyID answers 401 to every
            // credential problem OUR SERVER has with it — wrong or unprovisioned
            // `MYID_CLIENT_ID`/`SECRET`, or a stale cached provider token. Tearing
            // the session down for those signed the user out, wiped the Keychain
            // and reset onboarding to the phone screen because a foreign service
            // rejected credentials the user does not own and cannot fix. It also
            // destroyed the evidence: the failing step showed nothing at all.
            let payload = serverErrorPayload(
                response: httpResponse,
                data: data,
                sentCorrelationID: preparedRequest.correlationID
            )
            guard payload.code == nil || payload.code == "unauthenticated" else {
                throw APIError.serverError(payload)
            }
            guard tokenStore.isCurrentSession(preparedRequest.session),
                  tokenStore.clearToken(ifMatches: preparedRequest.session.token) else {
                throw APIError.staleSession
            }
            if preparedRequest.session.isAuthenticated {
                NotificationCenter.default.post(name: .apiSessionExpired, object: nil)
            }
            throw APIError.unauthorized
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            let payload = serverErrorPayload(
                response: httpResponse,
                data: data,
                sentCorrelationID: preparedRequest.correlationID
            )
            // Protected profile, contacts, and money routes use this code to ask
            // the app for MyID without expiring the phone-authenticated session.
            if payload.code == "identity.verification_required",
               preparedRequest.session.isAuthenticated,
               tokenStore.isCurrentSession(preparedRequest.session) {
                NotificationCenter.default.post(name: .apiIdentityVerificationRequired, object: nil)
            }
            throw APIError.serverError(payload)
        }
        guard tokenStore.isCurrentSession(preparedRequest.session) else {
            throw APIError.staleSession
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
        // `X-Locale` changes the body, not just its presentation: an acceptance
        // document is rendered in one language and its `content_hash` covers that
        // language. Two GETs of the same URL under different locales are two
        // different responses and must not share an in-flight entry, or the
        // second caller would accept a hash for text it never displayed.
        let locale = request.value(forHTTPHeaderField: APIClientHeaders.locale) ?? ""
        return "GET \(url) auth:\(authorization.hashValue) locale:\(locale)"
    }

    /// Awaits the shared in-flight GET for `key`, creating it if needed. Deduplicates
    /// concurrent identical GETs while honoring per-caller `Task` cancellation: a cancelled
    /// caller resumes promptly with `CancellationError` and detaches, and the shared request
    /// keeps running for any remaining callers, self-removing on completion.
    private func joinInFlightGET(
        for key: String,
        operation: @escaping () async throws -> Data
    ) async throws -> Data {
        let waiterID = UUID()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Data, Error>) in
                inFlightGETLock.lock()
                if let entry = inFlightGETRequests[key] {
                    entry.waiters[waiterID] = continuation
                    inFlightGETLock.unlock()
                    return
                }

                let entry = InFlightGET()
                entry.waiters[waiterID] = continuation
                inFlightGETRequests[key] = entry
                entry.task = Task { [weak self] in
                    let result: Result<Data, Error>
                    do {
                        result = .success(try await operation())
                    } catch {
                        result = .failure(error)
                    }
                    self?.completeInFlightGET(for: key, result: result)
                    return try result.get()
                }
                inFlightGETLock.unlock()
            }
        } onCancel: {
            inFlightGETLock.lock()
            let continuation = inFlightGETRequests[key]?.waiters.removeValue(forKey: waiterID)
            inFlightGETLock.unlock()
            continuation?.resume(throwing: CancellationError())
        }
    }

    private func completeInFlightGET(for key: String, result: Result<Data, Error>) {
        inFlightGETLock.lock()
        let entry = inFlightGETRequests.removeValue(forKey: key)
        inFlightGETLock.unlock()
        guard let entry else { return }
        for continuation in entry.waiters.values {
            continuation.resume(with: result)
        }
    }
    
    /// Keeps the whole failure instead of flattening it into a sentence. The old
    /// `"\(message) [\(code)]"` string lost `code` entirely whenever the body was
    /// Laravel's validation shape, so every code-based lookup silently no-opped on
    /// exactly the responses that carry field errors. Status, code, field errors
    /// and the retry hint now travel together.
    private func serverErrorPayload(
        response: HTTPURLResponse,
        data: Data,
        sentCorrelationID: String
    ) -> APIErrorPayload {
        let decoded = try? JSONDecoder().decode(ServerErrorPayload.self, from: data)
        // The throttle answers with the seconds twice: in the body and in the
        // standard header. Prefer the body, fall back to the header, so a proxy
        // that rewrites one of the two still yields a real countdown.
        let headerRetryAfter = response.value(forHTTPHeaderField: "Retry-After")
            .flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }

        return APIErrorPayload(
            status: response.statusCode,
            code: Self.trimmedNonEmpty(decoded?.code),
            message: Self.trimmedNonEmpty(decoded?.message),
            fieldErrors: decoded?.errors ?? [:],
            retryAfter: decoded?.retryAfter ?? headerRetryAfter,
            // Every response from the app's own middleware carries one and the
            // backend logs are keyed on it. Carrying it on the failure is what
            // lets a support conversation name the exact request instead of the
            // approximate minute. Falling back to the id this client sent covers
            // the failures that never reached that middleware — a proxy 404, a
            // gateway 502 — where the response header is absent but the request
            // log, if there is one, is filed under our value.
            correlationID: Self.trimmedNonEmpty(
                response.value(forHTTPHeaderField: APIClientHeaders.correlationID)
            ) ?? sentCorrelationID
        )
    }

    private static func trimmedNonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    // MARK: - Debug Logging

    private func debugLogDecodingError(_ error: Error, endpoint: APIEndpoints.Path) {
#if DEBUG
        print("❌ Decoding Error for \(NetworkLogRedaction.sanitizedEndpointPath(endpoint.string)): \(error)")
#endif
    }
}

#if DEBUG
enum NetworkLogRedaction {
    static func isSensitiveKey(_ key: String) -> Bool {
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
            "cardnumber",
            "clienthash",
            "invitelink"
        ].contains { normalized.contains($0) }
        || [
            // Every wire key in this contract that carries a PERSON'S NAME.
            // `first_name`/`last_name`/`full_name` were listed and the rest were
            // not, so the log read as complete while printing the same person one
            // line further down:
            //   `display_name`  — `GET /me`, `GET /contacts` (§13.1), `GET /users`,
            //                     `GET /me/blocks`, and sent by `PUT /me/name`
            //                     (`Models/User.swift:455`,
            //                     `Models/Moderation.swift:228`,
            //                     `Features/ContactsViewModel.swift:32`). A contacts
            //                     sync prints the chosen name of the whole address book.
            //   `creditor_name`,
            //   `debtor_name`   — `acceptance_document.summary` (§7.3), i.e. BOTH
            //                     parties' MyID legal names, on every debt/expense
            //                     show carrying a pending acceptance row
            //                     (`Models/Obligation.swift:1087-1088`).
            //   `verified_name` — the counterparty's MyID legal name on a cash
            //                     handover (`Models/CashLoan.swift:233`).
            //   `name`          — a participant's name. No response in the handoff
            //                     uses a bare `name` for a label or an enum, so this
            //                     is always a person here
            //                     (`Models/ExpenseBundle.swift:384`).
            // Exact matches, not substrings: `currency_code`-style keys and any
            // future `*_name` label must not be swept up by a `contains("name")`.
            "name",
            "firstname",
            "lastname",
            "middlename",
            "fullname",
            "displayname",
            "verifiedname",
            "creditorname",
            "debtorname",
            "birthdate",
            "dateofbirth",
            "gender",
            "pinfl",
            "passdata",
            "deviceid",
            "verificationid",
            "documentnumber",
            "passport",
            "email",
            "address",
            "body",
            "acceptancetext",
            "resultcode",
            "comparisonvalue"
        ].contains(normalized)
    }

    static func normalizeKey(_ key: String) -> String {
        key
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: "-", with: "")
    }

    static func sanitizedEndpointPath(_ path: String) -> String {
        path.replacingOccurrences(
            of: #"/verifications/[^/?]+"#,
            with: "/verifications/<redacted>",
            options: .regularExpression
        )
    }

    static func sanitizedURLString(for url: URL?) -> String {
        guard let url,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return "<invalid-url>"
        }

        components.queryItems = components.queryItems?.map { item in
            guard isSensitiveKey(item.name) else { return item }
            return URLQueryItem(name: item.name, value: "<redacted>")
        }

        return sanitizedEndpointPath(components.string ?? url.absoluteString)
            .replacingOccurrences(of: "%3Credacted%3E", with: "<redacted>")
            .replacingOccurrences(of: "%3credacted%3e", with: "<redacted>")
    }

    /// Parent keys whose plain `id` child is a one-time capability rather than a
    /// row number.
    ///
    /// `sanitizedEndpointPath` exists for one reason: to turn
    /// `/auth/myid/verifications/{id}/complete` into `<redacted>`. But §2.5
    /// answers that call with `{"token": …, "user": …, "verification": {"id":
    /// "<uuid>", …}}` — key is a plain `id`, so the log entry stripped the uuid
    /// from its URL line and printed the same uuid back three lines down under
    /// `Result:`. The URL sanitiser closed nothing on its own.
    ///
    /// Scoped to the enclosing key on purpose. `id` is an integer row number
    /// nearly everywhere in this contract (`user.id` in this very response,
    /// `debt.id`, `participants[].id`), and blanket-redacting it would hide the
    /// one field that says WHICH row a response is about — the opposite of what
    /// this log is for.
    private static let capabilityIDParentKeys: Set<String> = [
        "verification",
        "verifications"
    ]

    /// The body, printed in full shape with every sensitive VALUE replaced.
    ///
    /// A field COUNT is useless when the thing you are debugging is WHICH field
    /// the server objected to, so the shape is printed whole and only values are
    /// replaced — the same `isSensitiveKey` list the URL and header sanitisers
    /// use, applied recursively. A passport number, a bearer token or a MyID
    /// one-time code never reaches the console; `{"message": …, "code":
    /// "identity.myid.request_failed"}` does.
    ///
    /// There is no Release arm in here and there must not be one: this whole
    /// enum sits inside the `#if DEBUG` that opens at `APIClient.swift:486`, so
    /// a Release build never reaches this function and never puts a request or
    /// response body in the device log, whatever its keys. (The `#else` bodies
    /// that used to sit here returned `"<JSON object N fields omitted>"` and
    /// friends. Nested inside an outer `#if DEBUG` they could not compile under
    /// any configuration, while reading exactly as if a live Release path
    /// existed.)
    ///
    /// `isResponse` spares the error envelope's machine `code`. `isSensitiveKey`
    /// treats "code" as a credential, which is right for a REQUEST — that is the
    /// OTP and the MyID one-time code. Applied to a response it redacted the one
    /// field the log exists to show: a 400 printed as
    /// `{"code": "<redacted>", "message": "Unable to confirm the MyID session."}`,
    /// hiding `identity.myid.request_failed` from the person reading the log to
    /// find exactly that. Responses do not carry one-time codes; requests do.
    static func sanitizedBodyDescription(_ data: Data?, isResponse: Bool = false) -> String? {
        guard let data, !data.isEmpty else { return nil }

        if let object = try? JSONSerialization.jsonObject(with: data) {
            return prettyPrinted(redacting: object, isResponse: isResponse)
        }

        // The parse above is without `.fragmentsAllowed`, so a top-level JSON
        // scalar — a bare quoted string, which is exactly the shape a lone token
        // or capability arrives in — fails it and used to fall through to the
        // free-text branch below and print verbatim. Re-parsing with fragments
        // allowed is how that case gets recognised. A scalar carries no key to
        // put to `isSensitiveKey`, so its value is omitted rather than guessed
        // at; this is the branch the old dead `#else` arm named and never
        // reached.
        if (try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])) != nil {
            return "<JSON scalar \(data.count)B omitted>"
        }

        if let text = String(data: data, encoding: .utf8) {
            return plainTextPreview(text, byteCount: data.count)
        }
        return "<binary \(data.count)B omitted>"
    }

    /// How much of a non-JSON body is worth printing.
    ///
    /// This branch used to emit 2000 raw characters with no redaction of any
    /// kind. A Laravel/Ignition debug page, or a proxy/WAF page that echoes the
    /// request it denied, echoes the request HEADERS with it — so
    /// `Authorization: Bearer …` went to the console whole, from the one branch
    /// the key walk cannot reach.
    private static let plainTextPreviewLimit = 500

    /// A non-JSON body is an HTML error page or a proxy's plain text. It has no
    /// keys to walk, so redaction here works on SHAPE: cut to the line that
    /// carries the diagnosis, then scrub credential-shaped runs out of what is
    /// left, using the same `isSensitiveKey` list as the JSON walk so the rule
    /// keeps one owner. The byte count travels along so nobody reads the preview
    /// as the whole body.
    private static func plainTextPreview(_ text: String, byteCount: Int) -> String {
        let lines = text.components(separatedBy: .newlines)
        let firstLine = lines
            .first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
            .map { $0.trimmingCharacters(in: .whitespaces) } ?? ""

        var preview = String(firstLine.prefix(plainTextPreviewLimit))
        // Cut BEFORE scrubbing, so the regex work is bounded by this constant
        // rather than by whatever a minified 2MB error page decided to put on
        // one line — this runs on the thread that just took the response.
        if firstLine.count > plainTextPreviewLimit {
            preview += "…"
        }
        if preview.hasPrefix("<"), let title = htmlTitle(in: text) {
            preview += " <title>\(title)</title>"
        }

        let scrubbed = redactedFreeText(preview)
        guard !scrubbed.isEmpty else {
            return "<non-JSON \(byteCount)B, no printable first line>"
        }
        return "<non-JSON \(byteCount)B> \(scrubbed)"
    }

    /// The document title of an HTML error body. `<!DOCTYPE html>` is a true
    /// statement about the response and a useless one, while gateways and WAFs
    /// put the actual diagnosis ("504 Gateway Time-out") in the title — so a
    /// first-line-only preview of markup would say nothing but "not JSON".
    /// Bounded to the head of the document: this runs on the response thread.
    private static func htmlTitle(in text: String) -> String? {
        let head = String(text.prefix(8000))
        guard let range = head.range(
            of: #"<title[^>]*>[^<]{0,200}</title>"#,
            options: [.regularExpression, .caseInsensitive]
        ) else {
            return nil
        }
        let tag = head[range]
        guard let contentStart = tag.firstIndex(of: ">"),
              let closingTag = tag.range(of: "</", options: .backwards) else {
            return nil
        }
        let inner = tag[tag.index(after: contentStart)..<closingTag.lowerBound]
        let trimmed = inner.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// The two shapes a credential takes in text that has no JSON structure:
    /// `Key: value` — one header per line, value running to the end of the line,
    /// which is how an echoed request block is printed — and `key=value`, which
    /// is an echoed request line or a form body. Group 1 is the key, group 2 the
    /// value; the key is put to `isSensitiveKey`, so this shares its list with
    /// the JSON walk and the query-string sanitiser instead of keeping a second
    /// one that would drift.
    private static let freeTextPairPatterns: [String] = [
        #"(?im)^[ \t]*([A-Za-z][A-Za-z0-9_-]*)[ \t]*:[ \t]*(.+)$"#,
        #"([A-Za-z][A-Za-z0-9_-]*)=([^&\s"'<>]+)"#
    ]

    private static func redactedFreeText(_ text: String) -> String {
        // A bare `Bearer eyJ…` with no header name in front of it: a quoted curl
        // line, or a proxy naming the credential it just rejected. The pair
        // patterns below cannot see this one — there is no key next to it.
        var scrubbed = text.replacingOccurrences(
            of: #"(?i)\bBearer\s+[A-Za-z0-9._~+/=-]{8,}"#,
            with: "Bearer <redacted>",
            options: .regularExpression
        )
        for pattern in freeTextPairPatterns {
            scrubbed = redactingSensitivePairs(in: scrubbed, pattern: pattern)
        }
        return scrubbed
    }

    /// Replaces group 2 wherever group 1 is a sensitive key. Rebuilt over
    /// `NSString` offsets because that is the coordinate space
    /// `NSRegularExpression` reports in, and a body can carry any UTF-16.
    private static func redactingSensitivePairs(in text: String, pattern: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let source = text as NSString
        var rebuilt = ""
        var cursor = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: source.length)) {
            let keyRange = match.range(at: 1)
            let valueRange = match.range(at: 2)
            guard keyRange.location != NSNotFound,
                  valueRange.location != NSNotFound,
                  valueRange.location >= cursor,
                  isSensitiveKey(source.substring(with: keyRange)) else {
                continue
            }
            rebuilt += source.substring(
                with: NSRange(location: cursor, length: valueRange.location - cursor)
            )
            rebuilt += "<redacted>"
            cursor = valueRange.location + valueRange.length
        }
        guard cursor > 0 else { return text }
        return rebuilt + source.substring(from: cursor)
    }

    /// The JSON with every sensitive value replaced, printed over several lines.
    private static func prettyPrinted(redacting object: Any, isResponse: Bool) -> String {
        let redacted = redactedValue(
            object,
            isResponse: isResponse,
            isTopLevel: true,
            parentKey: ""
        )
        guard JSONSerialization.isValidJSONObject(redacted),
              let data = try? JSONSerialization.data(
                withJSONObject: redacted,
                options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
              ),
              let text = String(data: data, encoding: .utf8) else {
            return "\(redacted)"
        }
        return text
    }

    private static func redactedValue(
        _ value: Any,
        isResponse: Bool,
        isTopLevel: Bool,
        parentKey: String
    ) -> Any {
        if let dictionary = value as? [String: Any] {
            return dictionary.reduce(into: [String: Any]()) { result, entry in
                let normalized = normalizeKey(entry.key)
                // The exemption belongs to the ERROR ENVELOPE, and §1.4 puts that
                // envelope at the top level — `{message, code, errors}` is what
                // `ServerErrorPayload` decodes. Threading `isResponse` down the
                // whole tree handed the exemption to every nested `code` as well,
                // including `agreements[].document_payload` (§11.10): a
                // server-defined blob whose keys this client does not control, so
                // a `code` appearing inside one would have printed unredacted.
                let isErrorEnvelopeCode = isResponse && isTopLevel && normalized == "code"
                let isCapabilityID = normalized == "id"
                    && capabilityIDParentKeys.contains(parentKey)
                let isSensitive = (!isErrorEnvelopeCode && isSensitiveKey(entry.key))
                    || isCapabilityID
                result[entry.key] = isSensitive
                    ? "<redacted>"
                    : redactedValue(
                        entry.value,
                        isResponse: isResponse,
                        isTopLevel: false,
                        parentKey: normalized
                    )
            }
        }
        if let array = value as? [Any] {
            // Elements inherit the ARRAY's key rather than losing it: the parent
            // of every `{"id": …}` inside `verifications` is `verifications`.
            return array.map {
                redactedValue(
                    $0,
                    isResponse: isResponse,
                    isTopLevel: false,
                    parentKey: parentKey
                )
            }
        }
        return value
    }
}

private final class NetworkDebugLogger {
    struct Trace {
        let order: Int
        let id: String
        let method: String
        let url: String
        let parametersDescription: String
        let isVoid: Bool

        var orderMarker: String {
            "#\(String(format: "%03d", order))"
        }
    }

    static let shared = NetworkDebugLogger()

    private let orderLock = NSLock()
    private let emissionLock = NSLock()
    private var nextOrder = 0
    /// The ceiling on ANY single logged value — query string, request body and
    /// response body all pass through `truncated`. Generous on purpose: an error
    /// body is a few hundred bytes and must never be cut, so this exists only to
    /// stop a list endpoint from turning one log entry into a console flood.
    private let bodyPreviewLimit = 20_000

    private init() {}

    func trace(for request: URLRequest, isVoid: Bool) -> Trace {
        Trace(
            order: makeOrder(),
            id: Self.makeID(),
            method: request.httpMethod ?? "GET",
            url: NetworkLogRedaction.sanitizedURLString(for: request.url),
            parametersDescription: requestParametersDescription(for: request),
            isVoid: isVoid
        )
    }

    func logResponse(trace: Trace, statusCode: Int, data: Data, duration: TimeInterval) {
        var lines = baseLines(for: trace)

        lines.append("")
        lines.append(responseLine(for: trace, status: "\(statusCode)", duration: duration, byteCount: data.count))

        if trace.isVoid {
            lines.append("Result: -")
        } else if let responseBodyPreview = NetworkLogRedaction.sanitizedBodyDescription(data, isResponse: true) {
            // Through `truncated`, not straight to the lines. Printing the body
            // instead of a field count made `bodyPreviewLimit` matter and at the
            // same time stopped reaching it: the only remaining caller was the
            // query-string branch, so `GET /enums` (76 currencies) and
            // `GET /pairs/{pair}/history?limit=50` dumped their whole
            // pretty-printed payload through one `print()`, holding
            // `emissionLock` on the thread that just took the response.
            appendMultilineValue(
                label: "Result:",
                value: truncated(responseBodyPreview),
                to: &lines
            )
        } else {
            lines.append("Result: -")
        }

        lines.append("--- End debug ---")
        emit(lines)
    }

    func logFailure(trace: Trace, error: Error, duration: TimeInterval) {
        var lines = baseLines(for: trace)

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
                        let value = NetworkLogRedaction.isSensitiveKey(queryItem.name) ? "<redacted>" : (queryItem.value ?? "")
                        return "\(queryItem.name)=\(value)"
                    }
                    .joined(separator: "&")
            )
        }

        guard let httpBody = request.httpBody, !httpBody.isEmpty else {
            return "-"
        }

        if (try? JSONSerialization.jsonObject(with: httpBody)) != nil {
            // Same cap as the query-string branch above and the response below:
            // a bulk request body (a contacts sync posts the whole address book)
            // is as long as any list response.
            return truncated(
                NetworkLogRedaction.sanitizedBodyDescription(httpBody) ?? "<JSON body omitted>"
            )
        }

        if let text = String(data: httpBody, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !text.isEmpty {
            return "<non-JSON text \(httpBody.count)B omitted>"
        }

        return "<binary \(httpBody.count)B>"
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
    let retryAfter: Int?

    private enum CodingKeys: String, CodingKey {
        case message
        case code
        case errors
        case retryAfter = "retry_after"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // Each field is tolerated independently. A synthesized decoder aborts the
        // WHOLE payload on one type mismatch, which would throw away the `code`
        // over an unexpected `retry_after` — the single field the client can most
        // afford to lose.
        message = (try? container.decodeIfPresent(String.self, forKey: .message)) ?? nil
        code = (try? container.decodeIfPresent(String.self, forKey: .code)) ?? nil
        errors = (try? container.decodeIfPresent([String: [String]].self, forKey: .errors)) ?? nil
        if let seconds = (try? container.decodeIfPresent(Int.self, forKey: .retryAfter)) ?? nil {
            retryAfter = seconds
        } else if let seconds = (try? container.decodeIfPresent(String.self, forKey: .retryAfter)) ?? nil {
            retryAfter = Int(seconds)
        } else {
            retryAfter = nil
        }
    }
}

/// A server failure kept whole. The backend contract (§1 "Errors") guarantees a
/// stable machine `code` on every domain failure, Laravel's own `errors` map on a
/// validation failure, and `retry_after` seconds on a throttle — and it guarantees
/// nothing about `message`, which is English and may be reworded at any time.
/// Those parts have to reach the UI together: code and field errors coexist on the
/// same 422, and only `status` says what the user is allowed to do next.
struct APIErrorPayload: Equatable {
    /// The HTTP status. Contract §1 keys the recovery grammar off this, not off `code`.
    let status: Int
    /// The stable machine code. The ONLY thing localization may switch on.
    let code: String?
    /// The server's English sentence. Diagnostics only — it must never be shown.
    let message: String?
    /// Laravel's validation map, field name to sentences. Present ALONGSIDE `code`,
    /// never instead of it.
    let fieldErrors: [String: [String]]
    /// Seconds the server asked us to wait before retrying (429).
    let retryAfter: Int?
    /// When the response landed, so a countdown is anchored to the moment the
    /// server measured from rather than to whenever a view happens to appear.
    let receivedAt: Date
    /// The `X-Correlation-ID` the server stamped on this response. Backend logs
    /// are keyed on it, so it is the one value worth quoting in a bug report.
    let correlationID: String?

    init(
        status: Int,
        code: String? = nil,
        message: String? = nil,
        fieldErrors: [String: [String]] = [:],
        retryAfter: Int? = nil,
        receivedAt: Date = Date(),
        correlationID: String? = nil
    ) {
        self.status = status
        self.code = code
        self.message = message
        self.fieldErrors = fieldErrors
        self.retryAfter = retryAfter
        self.receivedAt = receivedAt
        self.correlationID = correlationID
    }

    var recovery: APIErrorRecovery {
        switch status {
        case 401: return .reauthenticate
        case 403: return .notAllowed
        case 404: return .refresh
        case 409: return .refetch
        case 422: return .fieldError
        case 429: return .countdown(seconds: retryAfter ?? 0)
        default: return .retry
        }
    }

    /// The moment a throttled call may be tried again, or nil when nothing is
    /// throttled. Replaces the hardcoded 60s cooldown: the server is the only
    /// party that knows how long its own window has left to run.
    var retryAvailableAt: Date? {
        guard case .countdown(let seconds) = recovery, seconds > 0 else { return nil }
        return receivedAt.addingTimeInterval(TimeInterval(seconds))
    }

    /// The server's sentences for one form field, for screens that render errors
    /// next to the input that caused them. The field key ("amount",
    /// "participants.0.user_id") is backend diction and stays out of the UI.
    func fieldMessages(for field: String) -> [String] {
        fieldErrors[field] ?? []
    }

    /// The app's own names for the fields the server rejected, in a stable order.
    ///
    /// The VALUES of `errors` are English server prose and may never be shown
    /// (contract §1), but the KEYS are stable machine diction, and which field
    /// failed is the one fact the reader needs to fix it. Until now their mere
    /// presence was consumed — the whole map collapsed into one generic
    /// "check the details" — so a rejected participant and a rejected amount
    /// read identically.
    ///
    /// Indexed keys (`participants.3.share_amount`) collapse to their field, so
    /// four bad shares name the field once rather than four times.
    var localizedInvalidFieldNames: [String] {
        var seen = Set<String>()
        var names: [String] = []
        for key in fieldErrors.keys.sorted() {
            guard let localizationKey = Self.fieldNameLocalizationKey(forServerField: key) else {
                continue
            }
            guard seen.insert(localizationKey).inserted else { continue }
            names.append(localizationKey.localized)
        }
        return names
    }

    /// Maps a Laravel validation key to the label this app already shows above
    /// the input. Unmapped keys are deliberately dropped rather than echoed:
    /// backend diction ("paid_by_user_id") is not UI copy in any language.
    private static func fieldNameLocalizationKey(forServerField field: String) -> String? {
        // `participants.3.share_amount` -> `participants.share_amount`
        let collapsed = field
            .split(separator: ".")
            .filter { Int($0) == nil }
            .joined(separator: ".")

        switch collapsed {
        case "amount", "per_member_amount", "total_amount":
            return "label_amount"
        case "participants.share_amount", "participants.planned_amount":
            return "label_share"
        case "participants", "participants.user_id", "creditor_id", "paid_by_user_id":
            return "label_participants"
        case "currency_code", "pay_currency_code", "source_currency_code":
            return "label_currency"
        case "title":
            return "title"
        // Every free-text blob this app posts, under the one label it shows for
        // them: a pair message `body`, a debt/expense/bundle `note`, a group
        // `description`. Unmapped, an over-long or empty one of these collapsed
        // to the bare "check the details" on forms whose only free-text input is
        // that very field.
        //
        // `reason` is deliberately NOT here. It is free text on a cash-loan
        // decline/cancel but the picked ENUM value on `POST /reports`
        // (`ModerationStore.submitReport`) — one wire key, two meanings — and
        // calling the report sheet's reason list "Note" is exactly the wrong
        // copy this function's default arm exists to prevent.
        case "body", "note", "description":
            return "label_note"
        // `name` is the group RENAME field — `PATCH /groups/{group}` validates
        // `name` while create validates `title` (UpdateGroupController) — and
        // `display_name` is the profile name. Each gets the label its own screen
        // puts above the input; neither screen has a field called "Title".
        case "name":
            return "label_group_name"
        case "display_name":
            return "placeholder_display_name"
        case "due_date", "period":
            return "label_due_date"
        case "mode":
            return "label_mode"
        // The MyID session's own validators. Without these a 422 on
        // `POST /auth/myid/session` fell through to the bare "check the details"
        // sentence, in front of a birth date and a passport number the screen had
        // just ticked green — naming nothing the reader could act on.
        case "phone_number", "phone", "phone_confirmation_token":
            return "phone_number"
        case "birth_date":
            return "auth_date_of_birth"
        case "pass_data":
            return "auth_passport_data"
        default:
            return nil
        }
    }
}

/// The backend contract's §1 status policy, in one place. What a failure lets the
/// person do next is decided by the HTTP status alone — a 403 must never render a
/// live Retry, and a 429 must count down rather than invite an immediate refusal.
enum APIErrorRecovery: Equatable {
    /// 401 — token missing or expired; log out and re-authenticate.
    case reauthenticate
    /// 403 — not allowed. Show the error and offer NO retry: the answer will not change.
    case notAllowed
    /// 404 — gone or out of scope; refresh the list rather than repeat the call.
    case refresh
    /// 409 — valid request, wrong state; refetch and show what is actually true now.
    case refetch
    /// 422 — validation or business rule; surface it on the field or the action.
    case fieldError
    /// 429 — rate limited; count the server's window down, then allow a retry.
    case countdown(seconds: Int)
    /// 503 and anything unclassified — a plain retry screen.
    case retry

    /// Whether a Retry affordance may be offered right now. A countdown only
    /// permits it once the server's window has already elapsed.
    var allowsRetry: Bool {
        switch self {
        case .notAllowed, .refresh:
            return false
        case .countdown(let seconds):
            return seconds <= 0
        case .reauthenticate, .refetch, .fieldError, .retry:
            return true
        }
    }
}

enum APIError: Error, LocalizedError {
    case invalidURL
    case noData
    case decodingError
    /// The transport returned something that is not an HTTP response at all —
    /// a developer-facing anomaly with no server sentence to show, so it must
    /// never carry raw English into the UI.
    case invalidResponse
    /// A non-2xx answer, carried whole. It used to be a flattened sentence, which
    /// forced every consumer to substring-match prose to learn anything about it.
    case serverError(APIErrorPayload)
    case unauthorized
    case staleSession

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "invalid_url".localized
        case .noData:
            return "no_data".localized
        case .decodingError:
            return "decoding_error".localized
        case .invalidResponse:
            return "unknown_error_message".localized
        case .serverError(let payload):
            // Resolved off the machine code, never off the server's English
            // sentence, so `localizedDescription` cannot leak foreign prose into
            // a ru/uz screen that reads it directly.
            return ErrorMessageResolver.readableMessage(for: payload)
        case .unauthorized:
            return "session_expired".localized
        case .staleSession:
            return "error_try_again".localized
        }
    }
}

/// The transport now preserves the server's own `retry_after`, so the auth
/// countdowns can stop guessing 60 seconds — the server is the only party that
/// knows how much of its window is left. `AuthRetryAdvice` already reads the wait
/// through this protocol, so this conformance is all it needed.
extension APIError: ServerRetryAdvising {
    var retryAfterSeconds: Int? {
        guard case .serverError(let payload) = self else { return nil }
        return payload.retryAfter
    }
}
