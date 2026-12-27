import Foundation

enum APIError: Error {
    case http(status: Int, body: Data)
    /// There is no usable sign-in any more.
    case signedOut
}

/// All requests to Supabase. An actor, so only one token refresh runs at a time.
actor SupabaseClient {
    struct AuthReply {
        let status: Int
        let json: [String: Any]
        var accessToken: String? { (json["access_token"] as? String).flatMap { $0.isEmpty ? nil : $0 } }
        var refreshToken: String? { (json["refresh_token"] as? String).flatMap { $0.isEmpty ? nil : $0 } }
        var isSuccess: Bool { (200..<300).contains(status) && accessToken != nil && refreshToken != nil }
    }

    private let http: URLSession
    private let storage: SessionStorage
    private var session: PatientSession?
    private var refreshTask: Task<PatientSession, Error>?
    private var onSignedOut: (@Sendable () -> Void)?

    init(http: URLSession? = nil, storage: SessionStorage) {
        if let http {
            self.http = http
        } else {
            // Ephemeral: health data is not written to the phone's web cache.
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 30
            config.timeoutIntervalForResource = 45
            self.http = URLSession(configuration: config)
        }
        self.storage = storage
        session = storage.load()
    }

    var currentSession: PatientSession? { session }

    func setOnSignedOut(_ action: @escaping @Sendable () -> Void) { onSignedOut = action }

    // MARK: Sign-in

    func passwordSignIn(email: String, password: String) async throws -> AuthReply {
        try await auth("token?grant_type=password", method: "POST", body: ["email": email, "password": password])
    }

    func start(_ newSession: PatientSession) {
        refreshTask?.cancel()
        refreshTask = nil
        session = newSession
        storage.save(newSession)
    }

    func signOut() async {
        let token = session?.accessToken
        forgetSession()
        // Also end the sign-in on the server. Signing out here must work offline too.
        if let token { await revoke(accessToken: token) }
    }

    func revoke(accessToken: String) async {
        _ = try? await auth("logout?scope=local", method: "POST", body: [:], bearer: accessToken)
    }

    /// Returns the HTTP status.
    func updatePassword(_ password: String, accessToken: String) async throws -> Int {
        try await auth("user", method: "PUT", body: ["password": password], bearer: accessToken).status
    }

    // MARK: Tables

    func select<Row: Decodable>(_ table: String, _ query: [String: String]) async throws -> [Row] {
        try JSONDecoder().decode([Row].self, from: await rest(table, query: query, method: "GET"))
    }

    /// Updates rows and returns how many were really changed.
    func update(_ table: String, _ query: [String: String], _ values: [String: Any]) async throws -> Int {
        let body = try JSONSerialization.data(withJSONObject: values)
        return Self.rowCount(try await rest(table, query: query, method: "PATCH", body: body, prefer: "return=representation"))
    }

    func upsert(_ table: String, onConflict: String, _ values: [String: Any]) async throws -> Int {
        let body = try JSONSerialization.data(withJSONObject: values)
        return Self.rowCount(try await rest(table, query: ["on_conflict": onConflict], method: "POST", body: body,
                                            prefer: "resolution=merge-duplicates,return=representation"))
    }

    /// Adds one row. Throws `APIError.http` with status 409 when it already exists.
    func insert(_ table: String, _ values: [String: Any]) async throws {
        let body = try JSONSerialization.data(withJSONObject: values)
        _ = try await rest(table, query: [:], method: "POST", body: body, prefer: "return=minimal")
    }

    private static func rowCount(_ data: Data) -> Int {
        ((try? JSONSerialization.jsonObject(with: data)) as? [Any])?.count ?? 0
    }

    // MARK: Requests

    private func rest(_ table: String, query: [String: String], method: String, body: Data? = nil, prefer: String? = nil) async throws -> Data {
        guard let used = session else { throw APIError.signedOut }
        var parts = URLComponents(url: AppConfig.supabaseURL.appending(path: "rest/v1/\(table)"), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { parts.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) } }
        var request = URLRequest(url: parts.url!)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let prefer { request.setValue(prefer, forHTTPHeaderField: "Prefer") }

        var (data, status) = try await send(request, bearer: used.accessToken)
        if status == 401 {
            let fresh = try await refreshed(insteadOf: used)
            (data, status) = try await send(request, bearer: fresh.accessToken)
            if status == 401 {
                forgetSession()
                throw APIError.signedOut
            }
        }
        guard (200..<300).contains(status) else { throw APIError.http(status: status, body: data) }
        return data
    }

    /// Gets a new access token. The patient is signed out only when Supabase
    /// rejects the refresh token, not when the connection is bad.
    private func refreshed(insteadOf used: PatientSession) async throws -> PatientSession {
        guard let current = session, current.patientId == used.patientId else { throw APIError.signedOut }
        if current.accessToken != used.accessToken { return current }
        if let refreshTask { return try await refreshTask.value }

        let task = Task { () throws -> PatientSession in
            let reply = try await auth("token?grant_type=refresh_token", method: "POST", body: ["refresh_token": current.refreshToken])
            // The patient may have signed out while this was running.
            guard session == current else { throw APIError.signedOut }
            if reply.isSuccess, let access = reply.accessToken, let refresh = reply.refreshToken {
                var fresh = current
                fresh.accessToken = access
                fresh.refreshToken = refresh
                session = fresh
                storage.save(fresh)
                return fresh
            }
            if [400, 401, 403].contains(reply.status) {
                forgetSession()
                throw APIError.signedOut
            }
            throw APIError.http(status: reply.status, body: Data())
        }
        refreshTask = task
        defer { if refreshTask == task { refreshTask = nil } }
        return try await task.value
    }

    private func forgetSession() {
        session = nil
        storage.clear()
        onSignedOut?()
    }

    private func auth(_ path: String, method: String, body: [String: Any], bearer: String? = nil) async throws -> AuthReply {
        var request = URLRequest(url: URL(string: "auth/v1/\(path)", relativeTo: AppConfig.supabaseURL)!)
        request.httpMethod = method
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let (data, status) = try await send(request, bearer: bearer ?? AppConfig.supabaseAnonKey)
        return AuthReply(status: status, json: ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any]) ?? [:])
    }

    private func send(_ request: URLRequest, bearer: String) async throws -> (Data, Int) {
        var request = request
        request.setValue(AppConfig.supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await http.data(for: request)
        return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
    }
}
