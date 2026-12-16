import Foundation

/// Reads vehicle telemetry from the Mission Control backend.
/// Expected endpoint:  GET {baseURL}/api/vehicle/health   -> VehicleHealth JSON (see Models.swift / README)
struct MissionControlClient {
    let baseURL: String
    let token: String?

    /// The phone's own device token (after signing in) wins; the legacy shared access token is only a fallback.
    static func current(baseURL: String) -> MissionControlClient {
        MissionControlClient(baseURL: baseURL,
                             token: DeviceAuthKeychain.accessToken ?? KeychainStore.get(.missionControlToken))
    }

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
    // MARK: Maximo conditions â†’ user-approved work order (same shared backend service the web apps use)

    private var authHeaders: [String: String] {
        var headers = ["Accept": "application/json"]
        if let t = token, !t.isEmpty { headers["Authorization"] = "Bearer \(t)" }
        return headers
    }

    private func conditionRequest<T: Decodable>(_ path: String, method: String = "GET", body: Data? = nil,
                                                _ type: T.Type) async throws -> T {
        let (data, http) = try await HTTP.send(base: baseURL, path: path, method: method, headers: authHeaders,
                                               body: method == "POST" ? (body ?? Data("{}".utf8)) : nil, timeout: 30)
        guard (200..<300).contains(http.statusCode) else {
            // The backend sends client-safe messages in {"detail": "..."}.
            let detail = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["detail"] as? String
            throw APIError(detail ?? "Request failed (HTTP \(http.statusCode)).")
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw APIError("Unexpected response: \(error.localizedDescription)")
        }
    }

    private func encoded(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? s
    }

    func fetchConditions() async throws -> ConditionsSnapshot {
        try await conditionRequest("/api/vehicle/conditions", ConditionsSnapshot.self)
    }

    func createConditionWorkOrder(conditionID: String) async throws -> ConditionWorkOrderResult {
        try await conditionRequest("/api/vehicle/conditions/\(encoded(conditionID))/work-order", method: "POST",
                                   ConditionWorkOrderResult.self)
    }

    func dismissCondition(conditionID: String) async throws -> ConditionsSnapshot {
        try await conditionRequest("/api/vehicle/conditions/\(encoded(conditionID))/dismiss", method: "POST",
                                   ConditionsSnapshot.self)
    }

    func fetchConditionWorkOrder(wonum: String) async throws -> ConditionWorkOrder {
        try await conditionRequest("/api/vehicle/work-orders/\(encoded(wonum))", ConditionWorkOrder.self)
    }

    // MARK: Free-form HUD work orders. Mission Control talks to Maximo with its own server-side key.

    private struct CreatedHUDWorkOrder: Decodable { let wonum: String? }
    private struct HUDWorkOrderList: Decodable { let workOrders: [Row]; struct Row: Decodable { let wonum: String; let description: String; let status: String } }

    func createHUDWorkOrder(_ d: WorkOrderDraft) async throws -> String {
        let body = try JSONSerialization.data(withJSONObject: [
            "summary": d.summary, "details": d.details, "priority": d.priority, "worktype": d.workType
        ] as [String: Any])
        let r = try await conditionRequest("/api/vehicle/work-orders", method: "POST", body: body, CreatedHUDWorkOrder.self)
        return r.wonum ?? "created"
    }

    func recentHUDWorkOrders() async throws -> [WorkOrderSummary] {
        try await conditionRequest("/api/vehicle/work-orders", HUDWorkOrderList.self).workOrders
            .map { WorkOrderSummary(id: $0.wonum, wonum: $0.wonum, description: $0.description, status: $0.status) }
    }
}
