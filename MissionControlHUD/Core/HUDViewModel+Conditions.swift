import SwiftUI
import UIKit

extension HUDViewModel {
    /// Conditions to show: not dismissed, or already covered by a work order (so the WO number stays visible).
    var activeConditions: [VehicleCondition] {
        conditions.filter { !$0.dismissed || $0.workOrder != nil }
    }

    /// True when Maximo reports something that needs attention (drives the alert indicator on vehicle health).
    var hasConditionAlert: Bool { !conditions.isEmpty }

    private func conditionsClient() -> MissionControlClient? {
        let url = settings.missionControlURL.trimmed
        guard !url.isEmpty else { return nil }
        return MissionControlClient.current(baseURL: url)
    }

    func refreshConditions() async {
        guard !settings.demoMode, let client = conditionsClient() else {
            conditions = []
            return
        }
        do {
            let snapshot = try await client.fetchConditions()
            let fresh = Set(snapshot.conditions.map(\.id)).subtracting(conditions.map(\.id))
            if !fresh.isEmpty { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
            conditions = snapshot.conditions
            conditionError = nil
        } catch {
            conditionError = "Vehicle health could not be checked."
        }
    }

    /// The user approved: ask the shared backend to create (or find) the Maximo work order.
    func createConditionWorkOrder(_ condition: VehicleCondition) async {
        guard let client = conditionsClient() else { return }
        conditionBusy = condition.id
        conditionError = nil
        defer { conditionBusy = nil }
        do {
            let result = try await client.createConditionWorkOrder(conditionID: condition.id)
            conditionMessage = result.created
                ? "Work order \(result.workOrder.wonum) created"
                : "Work Order Already Exists — WO \(result.workOrder.wonum)"
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            conditionError = error.localizedDescription
        }
        await refreshConditions()
    }

    func dismissCondition(_ condition: VehicleCondition) async {
        guard let client = conditionsClient() else { return }
        conditionBusy = condition.id
        defer { conditionBusy = nil }
        do {
            conditions = try await client.dismissCondition(conditionID: condition.id).conditions
        } catch {
            conditionError = error.localizedDescription
        }
    }

    func loadConditionWorkOrder(_ wonum: String) async throws -> ConditionWorkOrder {
        guard let client = conditionsClient() else { throw APIError("Set the Mission Control URL in Settings.") }
        return try await client.fetchConditionWorkOrder(wonum: wonum)
    }
}
