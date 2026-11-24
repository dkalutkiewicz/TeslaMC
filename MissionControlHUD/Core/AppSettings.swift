import Foundation
import Security

// MARK: - Navigation provider

enum NavProvider: String, CaseIterable, Identifiable {
    case hud, google, waze
    var id: String { rawValue }
    var title: String {
        switch self {
        case .hud: return "HUD (Apple Maps)"
        case .google: return "Google Maps"
        case .waze: return "Waze"
        }
    }
}

// MARK: - Keychain (all secrets live here, never in UserDefaults)

enum SecretKey: String {
    case vaultToken, vaultSecretID, maximoAPIKey, orchestrateAPIKey, bobAPIKey, missionControlToken
}

enum KeychainStore {
    private static let service = "com.kalutix.MissionControlHUD"

    static func set(_ value: String, for key: SecretKey) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue
        ]
        SecItemDelete(base as CFDictionary)
        guard !value.isEmpty else { return }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    static func get(_ key: SecretKey) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var out: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

// MARK: - Settings (non-secret values)

final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let d = UserDefaults.standard

    // HUD behavior
    @Published var demoMode: Bool { didSet { d.set(demoMode, forKey: "demoMode") } }
    @Published var mirrorHUD: Bool { didSet { d.set(mirrorHUD, forKey: "mirrorHUD") } }
    @Published var useMetric: Bool { didSet { d.set(useMetric, forKey: "useMetric") } }
    @Published var passengerMode: Bool { didSet { d.set(passengerMode, forKey: "passengerMode") } }
    @Published var speakReplies: Bool { didSet { d.set(speakReplies, forKey: "speakReplies") } }
    @Published var preferredNav: NavProvider { didSet { d.set(preferredNav.rawValue, forKey: "preferredNav") } }
    @Published var lowTirePSI: Double { didSet { d.set(lowTirePSI, forKey: "lowTirePSI") } }

    // Mission Control backend
    @Published var missionControlURL: String { didSet { d.set(missionControlURL, forKey: "missionControlURL") } }

    // Maximo
    @Published var maximoURL: String { didSet { d.set(maximoURL, forKey: "maximoURL") } }
    @Published var maximoSite: String { didSet { d.set(maximoSite, forKey: "maximoSite") } }
    @Published var maximoOrg: String { didSet { d.set(maximoOrg, forKey: "maximoOrg") } }
    @Published var assetNum: String { didSet { d.set(assetNum, forKey: "assetNum") } }

    // Vault
    @Published var vaultURL: String { didSet { d.set(vaultURL, forKey: "vaultURL") } }
    @Published var vaultMount: String { didSet { d.set(vaultMount, forKey: "vaultMount") } }
    @Published var vaultSecretPath: String { didSet { d.set(vaultSecretPath, forKey: "vaultSecretPath") } }
    @Published var vaultRoleID: String { didSet { d.set(vaultRoleID, forKey: "vaultRoleID") } }

    // Assistants
    @Published var orchestrateURL: String { didSet { d.set(orchestrateURL, forKey: "orchestrateURL") } }
    @Published var bobURL: String { didSet { d.set(bobURL, forKey: "bobURL") } }

    private init() {
        let d = UserDefaults.standard
        demoMode = d.object(forKey: "demoMode") as? Bool ?? true
        mirrorHUD = d.bool(forKey: "mirrorHUD")
        useMetric = d.bool(forKey: "useMetric")
        passengerMode = d.bool(forKey: "passengerMode")
        speakReplies = d.object(forKey: "speakReplies") as? Bool ?? true
        preferredNav = NavProvider(rawValue: d.string(forKey: "preferredNav") ?? "") ?? .hud
        lowTirePSI = d.object(forKey: "lowTirePSI") as? Double ?? 36.0
        missionControlURL = d.string(forKey: "missionControlURL") ?? ""
        maximoURL = d.string(forKey: "maximoURL") ?? ""
        maximoSite = d.string(forKey: "maximoSite") ?? "BEDFORD"
        maximoOrg = d.string(forKey: "maximoOrg") ?? "EAGLENA"
        assetNum = d.string(forKey: "assetNum") ?? ""
        vaultURL = d.string(forKey: "vaultURL") ?? ""
        vaultMount = d.string(forKey: "vaultMount") ?? "secret"
        vaultSecretPath = d.string(forKey: "vaultSecretPath") ?? "missioncontrol/hud"
        vaultRoleID = d.string(forKey: "vaultRoleID") ?? ""
        orchestrateURL = d.string(forKey: "orchestrateURL") ?? ""
        bobURL = d.string(forKey: "bobURL") ?? ""
    }
}
