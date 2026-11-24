import SwiftUI
import MapKit

struct DestinationSearchView: View {
    @EnvironmentObject private var hud: HUDViewModel
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var results: [MKMapItem] = []
    @State private var searching = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Navigate with", selection: $settings.preferredNav) {
                        ForEach(NavProvider.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text("HUD keeps turn-by-turn on this screen. Google Maps and Waze open their own app for guidance.")
                }

                Section("Search") {
                    TextField(hud.inputLocked ? "Typing locked while driving" : "Where to?", text: $query)
                        .disabled(hud.inputLocked)
                        .submitLabel(.search)
                        .onSubmit { run(query) }
                    Button("Tesla Supercharger") { run("Tesla Supercharger") }
                    Button("Tesla Service Center") { run("Tesla Service Center") }
                }

                if searching {
                    Section { ProgressView() }
                }

                if !results.isEmpty {
                    Section("Results") {
                        ForEach(results, id: \.self) { item in
                            Button { go(item) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name ?? "Unknown").foregroundStyle(.primary)
                                    Text(item.placemark.title ?? "").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                if let err = hud.nav.errorMessage {
                    Section { Text(err).foregroundStyle(Theme.warn) }
                }
            }
            .navigationTitle("Navigate")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
    }

    private func run(_ text: String) {
        let q = text.trimmed
        guard !q.isEmpty else { return }
        searching = true
        Task {
            results = await hud.nav.search(q, near: hud.location.location)
            searching = false
        }
    }

    private func go(_ item: MKMapItem) {
        switch settings.preferredNav {
        case .hud:
            Task {
                await hud.nav.start(to: item)
                if hud.nav.route != nil { dismiss() }
            }
        case .google, .waze:
            ExternalNavigation.open(settings.preferredNav, to: item.placemark.coordinate)
            dismiss()
        }
    }
}
