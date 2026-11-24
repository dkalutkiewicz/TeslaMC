import Foundation

/// HashiCorp Vault client (KV v2 read + AppRole login + health).
/// The HUD uses Vault as the single source for API keys, which are then cached in the iOS Keychain.
struct VaultClient {
    let baseURL: String
    let token: String

    /// Human-readable health, e.g. "Active, unsealed". Works even when Vault is sealed (HTTP 503).
    func healthSummary() async throws -> String {
        let (data, _) = try await HTTP.send(base: baseURL,
                                            path: "/v1/sys/health",
                                            query: [URLQueryItem(name: "standbyok", value: "true")])
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        guard let obj else { throw APIError("Vault did not return a health document") }
        let initialized = obj["initialized"] as? Bool ?? false
        let sealed = obj["sealed"] as? Bool ?? true
        if !initialized { return "Reachable, NOT initialized" }
        if sealed { return "Reachable, SEALED – unseal Vault first" }
        return "Reachable, unsealed"
    }

    /// Reads a KV v2 secret and returns its string fields.
    func readKV2(mount: String, path: String) async throws -> [String: String] {
        let (data, _) = try await HTTP.json(base: baseURL,
                                            path: "/v1/\(mount)/data/\(path)",
                                            headers: ["X-Vault-Token": token])
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let outer = root["data"] as? [String: Any],
              let inner = outer["data"] as? [String: Any] else {
            throw APIError("Unexpected Vault response – is the mount KV v2?")
        }
        return inner.compactMapValues { $0 as? String }
    }

    /// AppRole login; returns a client token.
    static func loginAppRole(baseURL: String, roleID: String, secretID: String) async throws -> String {
        let body = try JSONSerialization.data(withJSONObject: ["role_id": roleID, "secret_id": secretID])
        let (data, _) = try await HTTP.json(base: baseURL,
                                            path: "/v1/auth/approle/login",
                                            method: "POST",
                                            body: body)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let auth = root["auth"] as? [String: Any],
              let token = auth["client_token"] as? String else {
            throw APIError("AppRole login returned no token")
        }
        return token
    }
}
