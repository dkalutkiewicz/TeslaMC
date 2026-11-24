import Foundation

struct CreatedWorkOrder {
    let wonum: String?
    let href: String?
}

struct WorkOrderSummary: Identifiable {
    let id: String
    let wonum: String
    let description: String
    let status: String
}

/// Maximo Application Suite REST client (Object Structure MXAPIWO, API-key auth).
struct MaximoClient {
    let baseURL: String      // e.g. https://main.manage.<domain>
    let apiKey: String
    let siteID: String
    let orgID: String

    private var baseHeaders: [String: String] {
        ["apikey": apiKey, "Accept": "application/json"]
    }

    func createWorkOrder(_ draft: WorkOrderDraft) async throws -> CreatedWorkOrder {
        var payload: [String: Any] = [
            "description": "[HUD] " + draft.summary,
            "description_longdescription": draft.details,
            "worktype": draft.workType,
            "wopriority": draft.priority,
            "siteid": siteID,
            "orgid": orgID
        ]
        if let a = draft.assetNum, !a.isEmpty { payload["assetnum"] = a }

        let body = try JSONSerialization.data(withJSONObject: payload)
        var headers = baseHeaders
        headers["Content-Type"] = "application/json"
        headers["properties"] = "wonum,description,status,href"

        let (data, http) = try await HTTP.json(base: baseURL,
                                               path: "/maximo/api/os/mxapiwo",
                                               method: "POST",
                                               headers: headers,
                                               body: body,
                                               timeout: 30)
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        return CreatedWorkOrder(
            wonum: obj?["wonum"] as? String,
            href: (obj?["href"] as? String) ?? http.value(forHTTPHeaderField: "Location"))
    }

    /// Most recent work orders created by the HUD (description starts with "[HUD]").
    func recentHUDWorkOrders() async throws -> [WorkOrderSummary] {
        let query = [
            URLQueryItem(name: "lean", value: "1"),
            URLQueryItem(name: "oslc.select", value: "wonum,description,status"),
            URLQueryItem(name: "oslc.where", value: "description=\"[HUD]%\""),
            URLQueryItem(name: "oslc.orderBy", value: "-reportdate"),
            URLQueryItem(name: "oslc.pageSize", value: "5")
        ]
        let (data, _) = try await HTTP.json(base: baseURL,
                                            path: "/maximo/api/os/mxapiwo",
                                            query: query,
                                            headers: baseHeaders,
                                            timeout: 30)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        let members = (root["member"] as? [[String: Any]]) ?? (root["rdfs:member"] as? [[String: Any]]) ?? []
        return members.compactMap { m in
            guard let wonum = m["wonum"] as? String else { return nil }
            return WorkOrderSummary(id: wonum,
                                    wonum: wonum,
                                    description: m["description"] as? String ?? "",
                                    status: m["status"] as? String ?? "")
        }
    }
}
