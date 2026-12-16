import Foundation
import LocalAuthentication
import Security

/// Keychain storage for the iPhone's Mission Control device credentials.
///
/// Two random credentials are issued by the backend when this phone signs in once with the account password
/// (the password itself is never stored):
///   • access token     – lets the app list/deny/revoke. Normal Keychain item, this device only.
///   • approval secret  – required to APPROVE a browser. Stored with `.userPresence`, so the OS only releases it
///                        after Face ID / Touch ID / device passcode. Approving is therefore impossible without
///                        local authentication, not merely hidden behind a button.
enum DeviceAuthKeychain {
    private static let service = "com.kalutix.MissionControlHUD.deviceauth"
    private static let tokenAccount = "accessToken"
    private static let approvalAccount = "approvalSecret"
    private static let profileAccount = "profile"

    enum Failure: LocalizedError {
        case passcodeNotSet
        case cancelled
        case missing
        case keychain(OSStatus)

        var errorDescription: String? {
            switch self {
            case .passcodeNotSet: return "Set a passcode on this iPhone to use Face ID approval."
            case .cancelled: return "Authentication was cancelled."
            case .missing: return "This iPhone is not signed in to Mission Control."
            case .keychain(let s): return "Keychain error (\(s))."
            }
        }
    }

    // MARK: Access token + profile (no biometric prompt)

    static var accessToken: String? { read(account: tokenAccount) }
    static var email: String? { read(account: profileAccount) }

    static func saveSession(accessToken: String, email: String) {
        write(accessToken, account: tokenAccount)
        write(email, account: profileAccount)
    }

    // MARK: Approval secret (Face ID / Touch ID / passcode on every read)

    static func saveApprovalSecret(_ secret: String) throws {
        var error: Unmanaged<CFError>?
        guard let access = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, .userPresence, &error
        ) else { throw Failure.passcodeNotSet }

        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: approvalAccount
        ]
        SecItemDelete(base as CFDictionary)
        var add = base
        add[kSecValueData as String] = Data(secret.utf8)
        add[kSecAttrAccessControl as String] = access
        let status = SecItemAdd(add as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw status == errSecParam || status == errSecNotAvailable ? Failure.passcodeNotSet : Failure.keychain(status)
        }
    }

    /// Prompts for Face ID / Touch ID / passcode, then returns the approval secret. Runs off the main thread.
    static func readApprovalSecret(reason: String) async throws -> String {
        try await Task.detached(priority: .userInitiated) {
            let context = LAContext()
            context.localizedReason = reason
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: approvalAccount,
                kSecReturnData as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne,
                kSecUseAuthenticationContext as String: context
            ]
            var out: AnyObject?
            let status = SecItemCopyMatching(query as CFDictionary, &out)
            switch status {
            case errSecSuccess:
                guard let data = out as? Data, let s = String(data: data, encoding: .utf8) else { throw Failure.missing }
                return s
            case errSecUserCanceled, errSecAuthFailed: throw Failure.cancelled
            case errSecItemNotFound: throw Failure.missing
            default: throw Failure.keychain(status)
            }
        }.value
    }

    static func clear() {
        for account in [tokenAccount, approvalAccount, profileAccount] {
            SecItemDelete([
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: account
            ] as CFDictionary)
        }
    }

    // MARK: Plain items

    private static func write(_ value: String, account: String) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(base as CFDictionary)
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }

    private static func read(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var out: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
