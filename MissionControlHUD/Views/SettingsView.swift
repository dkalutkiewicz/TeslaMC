import SwiftUI

/// Keychain-backed secure field.
struct SecretField: View {
    let title: String
    let key: SecretKey
    @State private var value = ""

    var body: some View {
        SecureField(title, text: $value)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .onAppear { value = KeychainStore.get(key) ?? "" }
            .onChange(of: value) { _, new in KeychainStore.set(new, for: key) }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var hud: HUDViewModel
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    @State private var mcStatus = ""
    @State private var maximoStatus = ""
    @State private var vaultStatus = ""

    var body: some View {
        NavigationStack {
            Form {
                hudSection
                missionControlSection
                maximoSection
                vaultSection
                assistantsSection
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
    }

    // MARK: HUD

    private var hudSection: some View {
        Section {
            Toggle("Demo mode (simulated data)", isOn: $settings.demoMode)
                .onChange(of: settings.demoMode) { _, _ in hud.restartData() }
            Toggle("Mirror HUD (windshield reflection)", isOn: $settings.mirrorHUD)
            Toggle("Metric units", isOn: $settings.useMetric)
            Toggle("Passenger mode (allow typing while moving)", isOn: $settings.passengerMode)
            Toggle("Read assistant replies aloud", isOn: $settings.speakReplies)
            Picker("Navigation", selection: $settings.preferredNav) {
                ForEach(NavProvider.allCases) { Text($0.title).tag($0) }
            }
            Stepper(value: $settings.lowTirePSI, in: 25...45, step: 0.5) {
                Text("Low tire alert below \(settings.lowTirePSI, specifier: "%.1f") PSI")
            }
        } header: { Text("HUD") }
    }

    // MARK: Mission Control

    private var missionControlSection: some View {
        Section {
            urlField("https://missioncontrol.kalutix.com", text: $settings.missionControlURL)
            SecretField(title: "Access token", key: .missionControlToken).id(hud.secretsRevision)
            Button("Test connection") {
                Task {
                    mcStatus = "Testing…"
                    await hud.refreshHealth()
                    mcStatus = hud.dataStatus == "Live" ? "Connected – vehicle data received." : "Failed: \(hud.dataStatus)"
                }
            }
            if !mcStatus.isEmpty { Text(mcStatus).font(.footnote).foregroundStyle(.secondary) }
        } header: { Text("Mission Control") } footer: {
            Text("Turn off Demo mode to use live data from GET /api/vehicle/health.")
        }
    }

    // MARK: Maximo

    private var maximoSection: some View {
        Section {
            urlField("https://main.manage.<domain>", text: $settings.maximoURL)
            TextField("Site ID", text: $settings.maximoSite).textInputAutocapitalization(.characters)
            TextField("Org ID", text: $settings.maximoOrg).textInputAutocapitalization(.characters)
            TextField("Vehicle asset number", text: $settings.assetNum).textInputAutocapitalization(.characters)
            SecretField(title: "API key", key: .maximoAPIKey).id(hud.secretsRevision)
            Button("Test connection") {
                Task {
                    maximoStatus = "Testing…"
                    guard let key = KeychainStore.get(.maximoAPIKey), !key.isEmpty, !settings.maximoURL.trimmed.isEmpty else {
                        maximoStatus = "Enter URL and API key first."
                        return
                    }
                    do {
                        let c = MaximoClient(baseURL: settings.maximoURL, apiKey: key,
                                             siteID: settings.maximoSite, orgID: settings.maximoOrg)
                        _ = try await c.recentHUDWorkOrders()
                        maximoStatus = "Connected to Maximo."
                    } catch {
                        maximoStatus = "Failed: \(error.localizedDescription)"
                    }
                }
            }
            if !maximoStatus.isEmpty { Text(maximoStatus).font(.footnote).foregroundStyle(.secondary) }
        } header: { Text("Maximo") }
    }

    // MARK: Vault

    private var vaultSection: some View {
        Section {
            urlField("https://vault.example.com", text: $settings.vaultURL)
            TextField("KV v2 mount", text: $settings.vaultMount).textInputAutocapitalization(.never)
            TextField("Secret path", text: $settings.vaultSecretPath).textInputAutocapitalization(.never)
            SecretField(title: "Vault token", key: .vaultToken).id(hud.secretsRevision)
            TextField("AppRole Role ID (optional)", text: $settings.vaultRoleID)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            SecretField(title: "AppRole Secret ID (optional)", key: .vaultSecretID)

            Button("Check Vault status") { Task { vaultStatus = await hud.vaultHealth() } }
            Button("Login with AppRole") { Task { vaultStatus = await hud.vaultAppRoleLogin() } }
            Button("Sync secrets from Vault") { Task { vaultStatus = await hud.syncFromVault() } }
            if !vaultStatus.isEmpty { Text(vaultStatus).font(.footnote).foregroundStyle(.secondary) }
        } header: { Text("Vault") } footer: {
            Text("Reads maximo_apikey, orchestrate_apikey, bob_apikey and missioncontrol_token from the KV v2 secret and caches them in the iOS Keychain.")
        }
    }

    // MARK: Assistants

    private var assistantsSection: some View {
        Section {
            urlField("Bob endpoint (POST)", text: $settings.bobURL)
            SecretField(title: "Bob API key", key: .bobAPIKey).id(hud.secretsRevision)
            urlField("Orchestrate endpoint (POST)", text: $settings.orchestrateURL)
            SecretField(title: "Orchestrate API key", key: .orchestrateAPIKey).id(hud.secretsRevision)
        } header: { Text("Ask Bob / Orchestrate") } footer: {
            Text("Endpoints accept { messages: [{role, content}] } and return OpenAI-style or { response } JSON.")
        }
    }

    private func urlField(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }
}
