import SwiftUI

struct WorkOrderView: View {
    @EnvironmentObject private var hud: HUDViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var draft: WorkOrderDraft
    @State private var submitting = false
    @State private var resultText: String?
    @State private var resultIsError = false
    @State private var recent: [WorkOrderSummary] = []

    init(draft: WorkOrderDraft) {
        _draft = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Work order") {
                    TextField("Summary", text: $draft.summary)
                    TextField("Details", text: $draft.details, axis: .vertical)
                        .lineLimit(2...5)
                    Picker("Priority", selection: $draft.priority) {
                        Text("1 – Urgent").tag(1)
                        Text("2 – High").tag(2)
                        Text("3 – Normal").tag(3)
                        Text("4 – Low").tag(4)
                    }
                }
                .disabled(hud.inputLocked)

                Section {
                    Button {
                        submit()
                    } label: {
                        HStack {
                            Spacer()
                            if submitting { ProgressView() } else {
                                Label("Create Work Order in Maximo", systemImage: "wrench.and.screwdriver.fill")
                                    .font(.headline)
                            }
                            Spacer()
                        }
                    }
                    .disabled(submitting || draft.summary.trimmed.isEmpty)

                    if let text = resultText {
                        Text(text).foregroundStyle(resultIsError ? Theme.bad : Theme.good)
                    }
                } footer: {
                    if hud.inputLocked { Text("Editing is locked while driving. You can still submit as-is.") }
                }

                if !recent.isEmpty {
                    Section("Recent HUD work orders") {
                        ForEach(recent) { wo in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(wo.wonum) · \(wo.status)").font(.subheadline.weight(.semibold))
                                Text(wo.description).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Maximo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .task { recent = await hud.recentWorkOrders() }
        }
    }

    private func submit() {
        submitting = true
        resultText = nil
        Task {
            do {
                let wonum = try await hud.createWorkOrder(draft)
                resultText = "Work order \(wonum) created."
                resultIsError = false
                recent = await hud.recentWorkOrders()
            } catch {
                resultText = error.localizedDescription
                resultIsError = true
            }
            submitting = false
        }
    }
}
