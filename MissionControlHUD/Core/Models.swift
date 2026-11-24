import Foundation

// MARK: - Vehicle data (JSON contract with the Mission Control backend)

struct TirePressures: Codable, Equatable {
    var frontLeft: Double
    var frontRight: Double
    var rearLeft: Double
    var rearRight: Double
    var minimum: Double { min(frontLeft, frontRight, rearLeft, rearRight) }
}

struct VehicleHealth: Codable, Equatable {
    var vehicleName: String?
    var vin: String?
    var assetNum: String?          // Maximo asset number for this vehicle
    var healthScore: Int           // 0...100
    var batteryPercent: Int
    var rangeMiles: Double
    var tirePSI: TirePressures
    var cabinFilterMilesRemaining: Int
    var wiperMilesRemaining: Int
    var speedLimitMPH: Int?
    var isOnline: Bool?
    var updatedAt: String?
}

// MARK: - Alerts and work orders

enum AlertSeverity: Int, Comparable {
    case info = 0, warning, critical
    static func < (a: AlertSeverity, b: AlertSeverity) -> Bool { a.rawValue < b.rawValue }
}

struct WorkOrderDraft: Equatable {
    var summary: String
    var details: String
    var priority: Int = 3          // Maximo: 1 = highest
    var workType: String = "CM"
    var assetNum: String? = nil

    static let blank = WorkOrderDraft(summary: "", details: "Created from Mission Control HUD")
}

struct HUDAlert: Identifiable, Equatable {
    let id: String
    let severity: AlertSeverity
    let title: String
    let detail: String
    let draft: WorkOrderDraft?
    let askPrompt: String
}

enum AlertEngine {
    static let cabinFilterThreshold = 1000   // miles remaining
    static let wiperThreshold = 1500         // miles remaining

    static func evaluate(_ h: VehicleHealth, lowTirePSI: Double) -> [HUDAlert] {
        var out: [HUDAlert] = []

        let tires: [(String, Double)] = [
            ("Front left", h.tirePSI.frontLeft),
            ("Front right", h.tirePSI.frontRight),
            ("Rear left", h.tirePSI.rearLeft),
            ("Rear right", h.tirePSI.rearRight)
        ]
        for (name, psi) in tires where psi < lowTirePSI {
            let sev: AlertSeverity = psi < lowTirePSI - 4 ? .critical : .warning
            out.append(HUDAlert(
                id: "tire-\(name)",
                severity: sev,
                title: "\(name) tire pressure low",
                detail: String(format: "%.1f PSI – inflate or service soon", psi),
                draft: WorkOrderDraft(
                    summary: "Low tire pressure – \(name.lowercased())",
                    details: String(format: "%@ tire reads %.1f PSI (alert threshold %.1f). Inspect for leak and inflate.", name, psi, lowTirePSI),
                    priority: sev == .critical ? 1 : 2),
                askPrompt: "Why is my \(name.lowercased()) tire pressure low?"))
        }

        if h.cabinFilterMilesRemaining <= cabinFilterThreshold {
            out.append(HUDAlert(
                id: "cabin-filter",
                severity: .warning,
                title: "Cabin air filter due",
                detail: "About \(h.cabinFilterMilesRemaining) mi remaining",
                draft: WorkOrderDraft(
                    summary: "Replace cabin air filter",
                    details: "Cabin air filter has ~\(h.cabinFilterMilesRemaining) miles of life remaining.",
                    priority: 3),
                askPrompt: "When should I replace my cabin air filter?"))
        }

        if h.wiperMilesRemaining <= wiperThreshold {
            out.append(HUDAlert(
                id: "wipers",
                severity: .warning,
                title: "Wiper blades worn",
                detail: "About \(h.wiperMilesRemaining) mi remaining",
                draft: WorkOrderDraft(
                    summary: "Replace windshield wiper blades",
                    details: "Wiper blades show wear with ~\(h.wiperMilesRemaining) miles remaining.",
                    priority: 3),
                askPrompt: "Do my wiper blades need replacing?"))
        }

        if h.healthScore < 70 {
            out.append(HUDAlert(
                id: "health-score",
                severity: h.healthScore < 50 ? .critical : .warning,
                title: "Vehicle health score \(h.healthScore)",
                detail: "Service recommended",
                draft: WorkOrderDraft(
                    summary: "Vehicle health inspection",
                    details: "Health score dropped to \(h.healthScore)/100. Full diagnostic inspection requested.",
                    priority: 2),
                askPrompt: "Why is my vehicle health score \(h.healthScore)?"))
        }

        return out.sorted { $0.severity > $1.severity }
    }
}

// MARK: - Units

struct Units {
    let metric: Bool

    func speed(_ metersPerSecond: Double) -> Int {
        Int((metric ? metersPerSecond * 3.6 : metersPerSecond * 2.23694).rounded())
    }
    var speedUnit: String { metric ? "KM/H" : "MPH" }

    func limit(_ mph: Int) -> Int { metric ? Int((Double(mph) * 1.609344).rounded()) : mph }

    func distance(_ meters: Double) -> String {
        let m = max(0, meters)
        if metric {
            return m < 1000 ? "\(Int((m / 10).rounded() * 10)) m" : String(format: "%.1f km", m / 1000)
        }
        let feet = m * 3.28084
        if feet < 1000 { return "\(Int((feet / 50).rounded() * 50)) ft" }
        return String(format: "%.1f mi", m / 1609.344)
    }
}

// MARK: - Demo data (so the HUD works before any backend is configured)

enum DemoData {
    static let health = VehicleHealth(
        vehicleName: "My Tesla",
        vin: nil,
        assetNum: nil,
        healthScore: 92,
        batteryPercent: 78,
        rangeMiles: 248,
        tirePSI: TirePressures(frontLeft: 37, frontRight: 36.5, rearLeft: 37, rearRight: 34),
        cabinFilterMilesRemaining: 500,
        wiperMilesRemaining: 1200,
        speedLimitMPH: 70,
        isOnline: true,
        updatedAt: nil)
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }

    /// SF Symbol for a MapKit instruction string.
    var maneuverSymbol: String {
        let s = lowercased()
        if s.contains("arrive") || s.contains("destination") { return "mappin.circle.fill" }
        if s.contains("u-turn") { return "arrow.uturn.left" }
        if s.contains("roundabout") { return "arrow.triangle.turn.up.right.circle" }
        if s.contains("left") { return "arrow.turn.up.left" }
        if s.contains("right") { return "arrow.turn.up.right" }
        return "arrow.up"
    }
}
