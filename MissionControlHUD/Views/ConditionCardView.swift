import SwiftUI

/// Actionable Maximo conditions on the HUD: severity, tire/location, current vs recommended vs Maximo threshold,
/// then Create Work Order / Dismiss, and the WO number once one exists.
struct ConditionBanner: View {
    @EnvironmentObject private var hud: HUDViewModel

    var body: some View {
        let items = hud.activeConditions
        if !items.isEmpty || hud.conditionError != nil {
            VStack(spacing: 10) {
                ForEach(items) { ConditionCardView(condition: $0) }
                if let message = hud.conditionMessage {
                    Text(message).font(.caption.weight(.semibold)).foregroundStyle(Theme.good)
                }
                if let error = hud.conditionError {
                    Text(error).font(.caption).foregroundStyle(Theme.warn)
                }
            }
        }
    }
}

struct ConditionCardView: View {
    @EnvironmentObject private var hud: HUDViewModel
    let condition: VehicleCondition

    private var wo: ConditionWorkOrder? { condition.workOrder }
    private var tint: Color { wo == nil ? Theme.bad : Theme.accent }
    private var busy: Bool { hud.conditionBusy == condition.id }
    private var single: ConditionPoint? { condition.actionable.count == 1 ? condition.actionable.first : nil }

    private var title: String {
        if let p = single { return "\(p.direction == "high" ? "HIGH" : "LOW") \(p.measure)".uppercased() }
        return condition.headline
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle().fill(tint).frame(width: 9, height: 9).shadow(color: tint, radius: 4)
                Text(wo == nil ? "ACTION REQUIRED" : "WORK ORDER OPEN")
                    .font(.system(size: 11, weight: .heavy)).tracking(1.4).foregroundStyle(tint)
                Spacer()
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title3.weight(.bold)).tracking(0.8)
                if let p = single { Text(p.label).font(.subheadline).foregroundStyle(.secondary) }
            }

            if let p = single {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(ConditionFormat.value(p.reading, unit: nil))
                        .font(.system(size: 46, weight: .light, design: .rounded)).monospacedDigit()
                        .foregroundStyle(Theme.bad)
                    Text(condition.unit ?? "").font(.callout.weight(.semibold)).foregroundStyle(.secondary)
                }
            } else {
                tireGrid
            }

            HStack {
                fact("RECOMMENDED", ConditionFormat.value(condition.recommended, unit: condition.unit))
                Spacer()
                fact("ACTION THRESHOLD", ConditionFormat.value(condition.threshold, unit: condition.unit))
            }

            if let wo {
                VStack(alignment: .leading, spacing: 2) {
                    Text("WO \(wo.wonum)").font(.headline)
                    Text("Status: \(wo.statusText)\(wo.jpnum.map { " · \($0)" } ?? "")")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.good.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            } else {
                Text(condition.summary).font(.caption).foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                if let wo {
                    Button { hud.sheet = .conditionWorkOrder(wo.wonum) } label: {
                        Label("View Work Order", systemImage: "doc.text.magnifyingglass")
                            .font(.footnote.weight(.bold)).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(Theme.accent)
                } else {
                    Button { Task { await hud.createConditionWorkOrder(condition) } } label: {
                        Label(busy ? "Creating…" : "Create Work Order", systemImage: "wrench.and.screwdriver.fill")
                            .font(.footnote.weight(.bold)).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(Theme.accent)
                    .disabled(busy || !condition.canCreate)
                }
                Button { Task { await hud.dismissCondition(condition) } } label: {
                    Text("Dismiss").font(.footnote.weight(.bold))
                }
                .buttonStyle(.bordered).tint(.secondary).disabled(busy)
            }
        }
        .padding(14)
        .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(tint.opacity(0.6), lineWidth: 1))
        .accessibilityElement(children: .contain)
    }

    private var tireGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
            ForEach(condition.points) { p in
                HStack {
                    Text(p.code).font(.caption.weight(.heavy)).foregroundStyle(.secondary)
                    Spacer()
                    Text(ConditionFormat.value(p.reading, unit: nil)).font(.headline).monospacedDigit()
                        .foregroundStyle(p.isActionable ? Theme.bad : (p.state == "warning" ? Theme.warn : .white))
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(Theme.panel, in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
            Text(value).font(.subheadline.weight(.semibold)).monospacedDigit()
        }
    }
}

/// Work-order details for a condition's WO (loaded from the shared backend, which reads Maximo).
struct ConditionWorkOrderView: View {
    let wonum: String
    @EnvironmentObject private var hud: HUDViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var order: ConditionWorkOrder?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                if let o = order {
                    Section("Maximo work order") {
                        row("Work order", o.wonum)
                        row("Status", o.statusText)
                        row("Asset", o.assetnum)
                        row("Description", o.description ?? "—")
                        row("PM", o.pmnum ?? "—")
                        row("Job plan", o.jpnum ?? "—")
                        row("Created", o.createdAt.flatMap(Self.formatted) ?? "—")
                    }
                    if let tasks = o.tasks, !tasks.isEmpty {
                        Section("Tasks") {
                            ForEach(Array(tasks.enumerated()), id: \.offset) { _, t in Text(t.description ?? "—") }
                        }
                    }
                } else if let error {
                    Text(error).foregroundStyle(.secondary)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("WO \(wonum)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .task {
            do { order = try await hud.loadConditionWorkOrder(wonum) } catch { self.error = error.localizedDescription }
        }
    }

    private func row(_ k: String, _ v: String) -> some View {
        HStack { Text(k).foregroundStyle(.secondary); Spacer(); Text(v).multilineTextAlignment(.trailing) }
    }

    private static func formatted(_ iso: String) -> String? {
        ISO8601DateFormatter().date(from: iso).map { $0.formatted(date: .abbreviated, time: .shortened) }
    }
}
