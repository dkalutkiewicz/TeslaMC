import Foundation

/// Reads vehicle telemetry from the Mission Control backend.
/// Expected endpoint:  GET {baseURL}/api/vehicle/health   -> VehicleHealth JSON (see Models.swift / README)
struct MissionControlClient {
    let baseURL: String
    let token: String?

    func fetchHealth() async throws -> VehicleHealth {
        var headers = ["Accept": "application/json"]
        if let t = token, !t.isEmpty { headers["Authorization"] = "Bearer \(t)" }
        let (data, _) = try await HTTP.json(base: baseURL, path: "/api/vehicle/health", headers: headers)
        do {
            return try JSONDecoder().decode(VehicleHealth.self, from: data)
        } catch {
            throw APIError("Unexpected health payload: \(error.localizedDescription)")
        }
    }
}
