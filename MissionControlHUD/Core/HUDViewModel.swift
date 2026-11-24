import SwiftUI
import Combine
import CoreLocation
import UIKit

enum HUDSheet: Identifiable {
    case settings, assistant, destination
    case workOrder(WorkOrderDraft)

    var id: String {
        switch self {
        case .settings: return "settings"
        case .assistant: return "assistant"
        case .destination: return "destination"
        case .workOrder(let d): return "wo-\(d.summary)"
        }
    }
}

struct NavDisplay {
    let symbol: String
    let distance: String
    let instruction: String
    let eta: String?
    let remaining: String?
}

@MainActor
final class HUDViewModel: ObservableObject {
    let settings = AppSettings.shared
    let location = LocationService()
    let nav = NavigationService()
    let assistant = AssistantSession()

    @Published var health: VehicleHealth?
    @Published var alerts: [HUDAlert] = []
    @Published var dataStatus = "Starting…"
    @Published var minimal = false
    @Published var sheet: HUDSheet?
    @Published var secretsRevision = 0
    @Published var demoSpeedMPS: Double = 28.7

    private var bag = Set<AnyCancellable>()
    private var pollTask: Task<Void, Never>?
    private var demoTimer: Timer?
    private var demoTick = 0.0
    private var started = false

    init() {
        location.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        nav.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        assistant.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        settings.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        location.$location.compactMap { $0 }.sink { [weak self] loc in
            self?.nav.update(with: loc)
        }.store(in: &bag)
        // Re-evaluate alerts if the tire threshold changes.
        settings.$lowTirePSI.dropFirst().sink { [weak self] _ in
            DispatchQueue.main.async { self?.recomputeAlerts() }
        }.store(in: &bag)
    }

    // MARK: Derived HUD values

    var speedMPS: Double { settings.demoMode ? demoSpeedMPS : location.speedMPS }

    /// Text entry is locked while moving (unless Passenger Mode is on).
    var inputLocked: Bool { speedMPS * 2.23694 > 5 && !settings.passengerMode }

    var gpsStatus: String {
        if settings.demoMode { return "DEMO" }
        switch location.authorization {
        case .denied, .restricted: return "GPS OFF"
        case .notDetermined: return "GPS…"
        default: return location.location == nil ? "GPS…" : "GPS"
        }
    }

    var navDisplay: NavDisplay? {
        let u = Units(metric: settings.useMetric)
        let time: (Date) -> String = { $0.formatted(date: .omitted, time: .shortened) }

        if nav.arrived {
            return NavDisplay(symbol: "mappin.circle.fill", distance: "Arrived",
                              instruction: nav.destination?.name ?? "You have arrived",
                              eta: nil, remaining: nil)
        }
        if nav.isNavigating, let ins = nav.instruction {
            return NavDisplay(symbol: ins.maneuverSymbol,
                              distance: u.distance(nav.distanceToManeuver),
                              instruction: ins,
                              eta: nav.eta.map(time),
                              remaining: u.distance(nav.remainingMeters))
        }
        if settings.demoMode {
            return NavDisplay(symbol: "arrow.turn.up.right",
                              distance: u.distance(1931),
                              instruction: "Turn right onto US-183 N",
                              eta: time(Date().addingTimeInterval(18 * 60)),
                              remaining: u.distance(19312))
        }
        return nil
    }

    var assistantContext: String {
        var s = "You are the in-car assistant for a Tesla in IBM Mission Control. The driver is driving: answer in at most three short sentences."
        if let h = health {
            s += " Vehicle health \(h.healthScore)/100, battery \(h.batteryPercent)%, range \(Int(h.rangeMiles)) mi."
            s += String(format: " Tires PSI FL %.1f FR %.1f RL %.1f RR %.1f.",
                        h.tirePSI.frontLeft, h.tirePSI.frontRight, h.tirePSI.rearLeft, h.tirePSI.rearRight)
            s += " Cabin filter \(h.cabinFilterMilesRemaining) mi left, wipers \(h.wiperMilesRemaining) mi left."
        }
        if !alerts.isEmpty {
            s += " Active alerts: " + alerts.map(\.title).joined(separator: "; ") + "."
        }
        return s
    }

    // MARK: Lifecycle

    func start() {
        guard !started else { return }
        started = true
        UIApplication.shared.isIdleTimerDisabled = true
        location.start()
        restartData()
    }

    /// Call after changing Demo Mode or the Mission Control URL.
    func restartData() {
        pollTask?.cancel()
        demoTimer?.invalidate()
        demoTimer = nil

        if settings.demoMode {
            health = DemoData.health
            recomputeAlerts()
            dataStatus = "Demo data"
            demoTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.demoTick += 0.15
                    self.demoSpeedMPS = 28.7 + 2.0 * sin(self.demoTick)
                }
            }
        } else {
            pollTask = Task { [weak self] in
                while !Task.isCancelled {
                    await self?.refreshHealth()
                    try? await Task.sleep(nanoseconds: 30_000_000_000)
                }
            }
        }
    }

    func refreshHealth() async {
        let url = settings.missionControlURL.trimmed
        guard !url.isEmpty else {
            dataStatus = "Set Mission Control URL"
            return
        }
        do {
            let h = try await MissionControlClient(baseURL: url,
                                                   token: KeychainStore.get(.missionControlToken)).fetchHealth()
            health = h
            recomputeAlerts()
            dataStatus = "Live"
        } catch {
            dataStatus = "Offline"
        }
    }

    private func recomputeAlerts() {
        guard let h = health else { alerts = []; return }
        let new = AlertEngine.evaluate(h, lowTirePSI: settings.lowTirePSI)
        let fresh = Set(new.map(\.id)).subtracting(alerts.map(\.id))
        if new.contains(where: { fresh.contains($0.id) && $0.severity >= .warning }) {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
        alerts = new
    }

    // MARK: Actions

    func askAbout(_ alert: HUDAlert) {
        assistant.kind = .bob
        assistant.draft = alert.askPrompt
        sheet = .assistant
    }

    func ask() async {
        await assistant.send(context: assistantContext)
    }

    func createWorkOrder(_ draft: WorkOrderDraft) async throws -> String {
        let s = settings
        if s.maximoURL.trimmed.isEmpty {
            if s.demoMode {
                try? await Task.sleep(nanoseconds: 700_000_000)
                return "DEMO-\(Int.random(in: 1000...9999))"
            }
            throw APIError("Maximo isn't configured. Open Settings → Maximo.")
        }
        guard let key = KeychainStore.get(.maximoAPIKey), !key.isEmpty else {
            throw APIError("No Maximo API key. Add it in Settings or sync from Vault.")
        }
        var d = draft
        if (d.assetNum ?? "").isEmpty {
            d.assetNum = health?.assetNum ?? (s.assetNum.isEmpty ? nil : s.assetNum)
        }
        let client = MaximoClient(baseURL: s.maximoURL, apiKey: key, siteID: s.maximoSite, orgID: s.maximoOrg)
        let created = try await client.createWorkOrder(d)
        return created.wonum ?? "created"
    }

    func recentWorkOrders() async -> [WorkOrderSummary] {
        let s = settings
        guard !s.maximoURL.trimmed.isEmpty,
              let key = KeychainStore.get(.maximoAPIKey), !key.isEmpty else { return [] }
        let client = MaximoClient(baseURL: s.maximoURL, apiKey: key, siteID: s.maximoSite, orgID: s.maximoOrg)
        return (try? await client.recentHUDWorkOrders()) ?? []
    }

    // MARK: Vault

    func vaultHealth() async -> String {
        guard !settings.vaultURL.trimmed.isEmpty else { return "Enter the Vault URL first." }
        do {
            return try await VaultClient(baseURL: settings.vaultURL, token: "").healthSummary()
        } catch {
            return "Vault error: \(error.localizedDescription)"
        }
    }

    func vaultAppRoleLogin() async -> String {
        guard !settings.vaultURL.trimmed.isEmpty else { return "Enter the Vault URL first." }
        guard !settings.vaultRoleID.trimmed.isEmpty,
              let secretID = KeychainStore.get(.vaultSecretID), !secretID.isEmpty else {
            return "Enter Role ID and Secret ID first."
        }
        do {
            let token = try await VaultClient.loginAppRole(baseURL: settings.vaultURL,
                                                           roleID: settings.vaultRoleID,
                                                           secretID: secretID)
            KeychainStore.set(token, for: .vaultToken)
            secretsRevision += 1
            return "AppRole login OK – token stored."
        } catch {
            return "AppRole error: \(error.localizedDescription)"
        }
    }

    /// Reads KV v2 fields: maximo_apikey, orchestrate_apikey, bob_apikey, missioncontrol_token
    func syncFromVault() async -> String {
        let s = settings
        guard !s.vaultURL.trimmed.isEmpty else { return "Enter the Vault URL first." }
        guard let token = KeychainStore.get(.vaultToken), !token.isEmpty else { return "Enter a Vault token first." }
        do {
            let secrets = try await VaultClient(baseURL: s.vaultURL, token: token)
                .readKV2(mount: s.vaultMount, path: s.vaultSecretPath)
            let map: [(String, SecretKey)] = [
                ("maximo_apikey", .maximoAPIKey),
                ("orchestrate_apikey", .orchestrateAPIKey),
                ("bob_apikey", .bobAPIKey),
                ("missioncontrol_token", .missionControlToken)
            ]
            var count = 0
            for (field, key) in map {
                if let v = secrets[field], !v.isEmpty {
                    KeychainStore.set(v, for: key)
                    count += 1
                }
            }
            secretsRevision += 1
            return "Synced \(count) secret(s) from Vault."
        } catch {
            return "Vault error: \(error.localizedDescription)"
        }
    }
}
