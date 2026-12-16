import Foundation

// Maximo Condition Monitoring → user-approved work order.
// These mirror GET /api/vehicle/conditions (JSON is snake_case; decoded with .convertFromSnakeCase).
// The app never decides what is actionable: limits, the PM and any existing work order all come from the backend,
// which reads them from Maximo.

struct ConditionPoint: Codable, Identifiable, Hashable {
    let pointnum: String
    let metername: String
    let label: String          // "Front Left"
    let code: String           // "FL"
    let measure: String        // "Tire Pressure"
    let reading: Double?
    let unit: String?
    let state: String          // ok | warning | action
    let direction: String?     // low | high
    let limit: Double?         // the Maximo action limit that was crossed

    var id: String { pointnum }
    var isActionable: Bool { state == "action" }
}

struct ConditionWorkOrderTask: Codable, Hashable {
    let description: String?
    let status: String?
}

struct ConditionWorkOrder: Codable, Identifiable, Hashable {
    let wonum: String
    let status: String
    let statusDescription: String?
    let description: String?
    let assetnum: String
    let pmnum: String?
    let jpnum: String?
    let createdAt: String?
    let tasks: [ConditionWorkOrderTask]?

    var id: String { wonum }
    var statusText: String { statusDescription ?? status }
}

struct VehicleCondition: Codable, Identifiable, Hashable {
    let id: String
    let headline: String
    let summary: String
    let unit: String?
    let recommended: Double?   // display-only target (e.g. 42 PSI)
    let pmnum: String?
    let jobPlan: String?
    let points: [ConditionPoint]
    let affected: [String]
    let workOrder: ConditionWorkOrder?
    let canCreate: Bool
    let dismissed: Bool

    var actionable: [ConditionPoint] { points.filter(\.isActionable) }
    var threshold: Double? { actionable.first?.limit }
}

struct ConditionsSnapshot: Codable {
    let assetnum: String
    let status: String         // normal | action_required
    let conditions: [VehicleCondition]
}

struct ConditionWorkOrderResult: Codable {
    let created: Bool
    let alreadyExists: Bool
    let message: String
    let conditionId: String
    let workOrder: ConditionWorkOrder
}

enum ConditionFormat {
    static func value(_ v: Double?, unit: String?) -> String {
        guard let v else { return "—" }
        let n = v.rounded() == v ? String(format: "%.0f", v) : String(format: "%.1f", v)
        return unit.map { "\(n) \($0)" } ?? n
    }
}
