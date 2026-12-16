import SwiftUI
import StoreKit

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
    @EnvironmentObject private var entitlement: EntitlementManager
    @Environment(\.dismiss) private var dismiss

    @State private var mcStatus = ""
    @State private var vaultStatus = ""
    @State private var accessCodeInput = ""
    @State private var accessCodeMessage: String?
    @State private var isAccessCodeError = false

    var body: some View {
        NavigationStack {
            Form {
                subscriptionSection
                hudSection
                teslaAccountSection
                missionControlSection
                maximoSection
                vaultSection
                assistantsSection
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Theme.lime)
                }
            }
        }
    }

    // MARK: - Subscription & Monetization (StoreKit 2)

    private var subscriptionSection: some View {
        Section {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Current Plan")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(entitlement.currentTier.rawValue)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                }
                Spacer()
                Text(entitlement.currentTier.badgeText)
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(entitlement.currentTier.badgeColor, in: Capsule())
            }

            if entitlement.currentTier == .free {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Premium — Coming Soon")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.secondary)
                    Text("Advanced battery degradation trends, charging analytics, and diagnostic intelligence. Paid plans are not available yet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 10) {
                        Button {
                            if let p = entitlement.products.first(where: { $0.id == EntitlementManager.monthlyProductID }) {
                                Task { await entitlement.purchase(p) }
                            }
                        } label: {
                            Text("Monthly")
                                .font(.footnote.weight(.bold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.gray)
                        .disabled(!EntitlementManager.purchasesEnabled)

                        Button {
                            if let p = entitlement.products.first(where: { $0.id == EntitlementManager.lifetimeProductID }) {
                                Task { await entitlement.purchase(p) }
                            }
                        } label: {
                            Text("Lifetime")
                                .font(.footnote.weight(.bold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.gray)
                        .disabled(!EntitlementManager.purchasesEnabled)
                    }
                    .padding(.top, 4)
                }
                .padding(.vertical, 4)

                if EntitlementManager.purchasesEnabled {
                    Button("Restore Purchases") {
                        Task { await entitlement.restorePurchases() }
                    }
                    .font(.footnote)
                }
            }

            // Access / Promo Code Redemption
            VStack(alignment: .leading, spacing: 8) {
                Text("Redeem Access Code")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                if entitlement.isPromoActive {
                    HStack {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(Theme.lime)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Active Code: \(entitlement.promoCode)")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(.white)
                            Text("Premium content unlocked via code.")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Remove") {
                            entitlement.clearPromoCode()
                            accessCodeInput = ""
                            accessCodeMessage = nil
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.warn)
                    }
                    .padding(8)
                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                } else {
                    HStack(spacing: 8) {
                        TextField("Enter access code", text: $accessCodeInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.footnote)
                            .padding(8)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                            .onSubmit { applyAccessCode() }

                        Button("Apply") {
                            applyAccessCode()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.lime)
                        .font(.footnote.weight(.bold))
                        .disabled(accessCodeInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    if let msg = accessCodeMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(isAccessCodeError ? Theme.warn : Theme.lime)
                    }
                }
            }
            .padding(.vertical, 4)

            if let err = entitlement.purchaseError {
                Text(err).font(.caption).foregroundStyle(Theme.warn)
            }
        } header: {
            Text("Subscription & Entitlements")
        } footer: {
            Text("Basic HUD and authorized Maximo connectivity remain completely free for individual owners.")
        }
    }

    private func applyAccessCode() {
        if entitlement.redeemPromoCode(accessCodeInput) {
            accessCodeMessage = "Code applied! Premium content unlocked."
            isAccessCodeError = false
            accessCodeInput = ""
        } else {
            accessCodeMessage = "Invalid code. Please try again."
            isAccessCodeError = true
        }
    }

    // MARK: - HUD Configuration

    private var hudSection: some View {
        Section {
            Toggle("Demo mode (simulated telemetry)", isOn: $settings.demoMode)
                .onChange(of: settings.demoMode) { _, _ in hud.restartData() }
            Toggle("Mirror HUD (windshield reflection)", isOn: $settings.mirrorHUD)
            Toggle("Metric units (km/h, km, °C)", isOn: $settings.useMetric)
            Toggle("Passenger mode (allow typing while moving)", isOn: $settings.passengerMode)
            Toggle("Read assistant replies aloud", isOn: $settings.speakReplies)
            Picker("Navigation Provider", selection: $settings.preferredNav) {
                ForEach(NavProvider.allCases) { Text($0.title).tag($0) }
            }
            Stepper(value: $settings.lowTirePSI, in: 25...45, step: 0.5) {
                Text("Low tire alert below \(settings.lowTirePSI, specifier: "%.1f") PSI")
            }
        } header: { Text("HUD Customization") }
    }

    // MARK: - Tesla Account

    private var teslaAccountSection: some View {
        Section {
            NavigationLink("Tesla Authorization & Connected Devices") {
                ConnectedDevicesView()
            }
        } header: { Text("Tesla Account") } footer: {
            Text("Connect your Tesla account securely via OAuth web sign-in or approve vehicle browser sessions with Face ID.")
        }
    }

    // MARK: - Mission Control

    private var missionControlSection: some View {
        Section {
            urlField("https://missioncontrol.kalutix.com", text: $settings.missionControlURL)
            SecretField(title: "Shared access token (optional)", key: .missionControlToken).id(hud.secretsRevision)
            Button("Test Connection") {
                Task {
                    mcStatus = "Testing…"
                    await hud.refreshHealth()
                    mcStatus = hud.dataStatus == "Live" ? "Connected – vehicle data received." : "Status: \(hud.dataStatus)"
                }
            }
            if !mcStatus.isEmpty { Text(mcStatus).font(.footnote).foregroundStyle(.secondary) }
        } header: { Text("Mission Control") } footer: {
            Text("Enter your backend URL, then sign in with your account. Vehicle, Maximo site and org populate automatically.")
        }
    }

    // MARK: - Maximo

    private var maximoSection: some View {
        Section {
            TextField("Site ID", text: $settings.maximoSite).textInputAutocapitalization(.characters)
            TextField("Org ID", text: $settings.maximoOrg).textInputAutocapitalization(.characters)
            TextField("Vehicle asset number", text: $settings.assetNum).textInputAutocapitalization(.characters)
        } header: { Text("IBM Maximo Configuration") } footer: {
            Text("Maximo connectivity is free. Work orders are submitted via server-side secure tokens without exposing API keys to the device.")
        }
    }

    // MARK: - Vault

    private var vaultSection: some View {
        Section {
            urlField("https://vault.example.com", text: $settings.vaultURL)
            TextField("KV v2 mount", text: $settings.vaultMount).textInputAutocapitalization(.never)
            TextField("Secret path", text: $settings.vaultSecretPath).textInputAutocapitalization(.never)
            SecretField(title: "Vault token", key: .vaultToken).id(hud.secretsRevision)
            TextField("AppRole Role ID (optional)", text: $settings.vaultRoleID)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            SecretField(title: "AppRole Secret ID (optional)", key: .vaultSecretID)

            Button("Check Vault Status") { Task { vaultStatus = await hud.vaultHealth() } }
            Button("Login with AppRole") { Task { vaultStatus = await hud.vaultAppRoleLogin() } }
            Button("Sync Secrets from Vault") { Task { vaultStatus = await hud.syncFromVault() } }
            if !vaultStatus.isEmpty { Text(vaultStatus).font(.footnote).foregroundStyle(.secondary) }
        } header: { Text("HashiCorp Vault") } footer: {
            Text("Syncs API keys directly into the iOS Keychain.")
        }
    }

    // MARK: - Assistants

    private var assistantsSection: some View {
        Section {
            urlField("Bob endpoint (POST)", text: $settings.bobURL)
            SecretField(title: "Bob API key", key: .bobAPIKey).id(hud.secretsRevision)
            urlField("Orchestrate endpoint (POST)", text: $settings.orchestrateURL)
            SecretField(title: "Orchestrate API key", key: .orchestrateAPIKey).id(hud.secretsRevision)
        } header: { Text("AI In-Car Assistants") } footer: {
            Text("Ask Bob and watsonx Orchestrate endpoints.")
        }
    }

    private func urlField(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }
}
