import Foundation

// MARK: - Models

struct PendingBrowserRequest: Decodable, Equatable {
    let requestId: String
    let label: String          // "Tesla / FLX804664" or "Browser"
    let domain: String?
    let ip: String?
    let expiresAt: String
}

struct BrowserSession: Decodable, Identifiable, Equatable {
    let id: String
    let label: String
    let host: String?
    let status: String
    let createdAt: String
    let lastSeenAt: String
    let expiresAt: String
}

private struct SessionsEnvelope: Decodable { let sessions: [BrowserSession] }

private struct EnrollResponse: Decodable {
    let accessToken: String
    let approvalSecret: String
    let email: String
}

/// Non-secret setup values the backend returns after sign-in. Maximo credentials are never part of it:
/// the phone reaches Maximo only through Mission Control, using its own revocable device token.
struct IOSConfig: Decodable {
    struct Vehicle: Decodable { let assetNum: String; let name: String? }
    struct Maximo: Decodable { let configured: Bool; let siteId: String?; let orgId: String? }
    struct Tesla: Decodable { let connected: Bool; let emails: [String] }
    let email: String
    let tesla: Tesla?
    let vehicle: Vehicle?
    let maximo: Maximo
}

/// Step 1 of connecting a Tesla account: Tesla's own sign-in page, plus the callback URLs the app must capture.
struct TeslaStartResponse: Decodable {
    let status: String                 // "authorize" | "connected" (a token was already on file)
    let sessionId: String?
    let authUrl: String?
    let callbacks: [String]?
    let message: String?
}

struct TeslaConnectResult: Decodable {
    struct Vehicle: Decodable { let name: String; let model: String; let state: String }
    let status: String
    let email: String?
    let message: String?
    let vehicles: [Vehicle]?
}

enum ISODate {
    /// The backend sends UTC like 2026-11-24T16:38:42.316042Z (microseconds); trim to milliseconds for ISO8601DateFormatter.
    static func parse(_ s: String) -> Date? {
        let trimmed = s.replacingOccurrences(of: #"(\.\d{3})\d+"#, with: "$1", options: .regularExpression)
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: trimmed) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: trimmed)
    }
}

// MARK: - Client

/// Talks to /api/auth/device/ios/* on the Mission Control backend (HTTPS only; plain HTTP only for local-network hosts).
struct DeviceAuthClient {
    let baseURL: String

    private let prefix = "/api/auth/device/ios"

    private func requireSecure() throws {
        guard let comps = URLComponents(string: baseURL.trimmingCharacters(in: .whitespacesAndNewlines)),
              let host = comps.host?.lowercased() else { throw APIError("Enter the Mission Control URL in Settings first.") }
        if comps.scheme == "https" { return }
        let local = host == "localhost" || host == "127.0.0.1" || host.hasSuffix(".local")
        if comps.scheme == "http" && local { return }
        throw APIError("Mission Control sign-in requires an https:// URL.")
    }

    private func call<T: Decodable>(_ path: String, method: String = "POST", body: [String: Any]? = nil,
                                    token: String? = nil, as type: T.Type) async throws -> T {
        let data = try await raw(path, method: method, body: body, token: token)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        do { return try decoder.decode(type, from: data) } catch {
            throw APIError("Unexpected response from Mission Control.")
        }
    }

    @discardableResult
    private func raw(_ path: String, method: String, body: [String: Any]?, token: String?) async throws -> Data {
        try requireSecure()
        var headers = ["Accept": "application/json"]
        if let token { headers["Authorization"] = "Bearer \(token)" }
        let payload = try body.map { try JSONSerialization.data(withJSONObject: $0) }
        let (data, http) = try await HTTP.send(base: baseURL, path: prefix + path, method: method,
                                               headers: headers, body: method == "GET" ? nil : (payload ?? Data("{}".utf8)),
                                               timeout: 20)
        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401 && token != nil { throw APIError("This iPhone was signed out of Mission Control. Sign in again.") }
            // The backend sends client-safe text in {"detail": "..."}.
            let detail = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["detail"] as? String
            throw APIError(detail ?? "Request failed (HTTP \(http.statusCode)).")
        }
        return data
    }

    /// One-time sign-in with the existing Mission Control account. Password is sent over HTTPS and never stored.
    func enroll(email: String, password: String, deviceName: String) async throws {
        let r = try await call("/enroll", body: ["email": email, "password": password, "device_name": deviceName],
                               as: EnrollResponse.self)
        try DeviceAuthKeychain.saveApprovalSecret(r.approvalSecret)   // throws if no passcode is set
        DeviceAuthKeychain.saveSession(accessToken: r.accessToken, email: r.email)
    }

    func lookup(code: String, token: String) async throws -> PendingBrowserRequest {
        try await call("/lookup", body: ["code": code], token: token, as: PendingBrowserRequest.self)
    }

    /// `approvalSecret` is only supplied after Face ID / Touch ID / passcode succeeded.
    func decide(requestId: String, approve: Bool, approvalSecret: String?, token: String) async throws {
        var body: [String: Any] = ["request_id": requestId, "approve": approve]
        if let approvalSecret { body["approval_secret"] = approvalSecret }
        try await raw("/decide", method: "POST", body: body, token: token)
    }

    func config(token: String) async throws -> IOSConfig {
        try await call("/config", method: "GET", token: token, as: IOSConfig.self)
    }

    func teslaStart(email: String, token: String) async throws -> TeslaStartResponse {
        try await call("/tesla/start", body: ["email": email], token: token, as: TeslaStartResponse.self)
    }

    /// `redirectURL` is the callback Tesla's sign-in ended on; the server checks its `state` before using the code.
    func teslaComplete(sessionId: String, redirectURL: String, token: String) async throws -> TeslaConnectResult {
        try await call("/tesla/complete", body: ["session_id": sessionId, "redirect_url": redirectURL],
                       token: token, as: TeslaConnectResult.self)
    }

    func sessions(token: String) async throws -> [BrowserSession] {
        try await call("/sessions", method: "GET", token: token, as: SessionsEnvelope.self).sessions
    }

    func revoke(sessionId: String, token: String) async throws {
        let id = sessionId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? sessionId
        try await raw("/sessions/\(id)/revoke", method: "POST", body: nil, token: token)
    }

    func unenroll(token: String) async throws {
        try await raw("/unenroll", method: "POST", body: nil, token: token)
    }
}
