import Foundation

/// State for Settings > Connected Devices. All network calls use the phone's own credentials (Keychain);
/// approving additionally requires Face ID / Touch ID / passcode, enforced by the Keychain item itself.
@MainActor
final class ConnectedDevicesViewModel: ObservableObject {
    @Published var signedInEmail: String? = DeviceAuthKeychain.email
    @Published var teslaEmails: [String] = []
    @Published var sessions: [BrowserSession] = []
    @Published var pending: PendingBrowserRequest?
    @Published var code = ""
    @Published var busy = false
    @Published var message = ""
    @Published var isError = false

    private var client: DeviceAuthClient { DeviceAuthClient(baseURL: AppSettings.shared.missionControlURL) }
    @Published var teslaRequest: TeslaSignInRequest?
    private var teslaContinuation: CheckedContinuation<URL?, Never>?

    var isSignedIn: Bool { DeviceAuthKeychain.accessToken != nil }

    private func fail(_ error: Error) {
        isError = true
        message = error.localizedDescription
        if (error as? APIError)?.message.contains("signed out") == true { signOutLocally() }
    }

    private func info(_ text: String) { isError = false; message = text }

    // MARK: Sign-in (once)

    func signIn(email: String, password: String) async {
        busy = true; defer { busy = false }
        do {
            try await client.enroll(email: email.trimmingCharacters(in: .whitespaces), password: password,
                                    deviceName: "iPhone")
            signedInEmail = DeviceAuthKeychain.email
            info("Signed in. \(await applyConfig())")
            await refresh()
        } catch { fail(error) }
    }

    /// Fills in the vehicle, Maximo site and org from the backend so nothing has to be typed.
    /// Failure is not fatal: sign-in already succeeded and the fields stay editable in Settings.
    private func applyConfig() async -> String {
        let ready = "Ready."
        guard let token = DeviceAuthKeychain.accessToken,
              let cfg = try? await client.config(token: token) else { return ready }
        teslaEmails = cfg.tesla?.emails ?? []
        let s = AppSettings.shared
        var done: [String] = []
        if let v = cfg.vehicle, !v.assetNum.isEmpty { s.assetNum = v.assetNum; done.append("vehicle \(v.assetNum)") }
        if let site = cfg.maximo.siteId, !site.isEmpty { s.maximoSite = site; done.append("site \(site)") }
        if let org = cfg.maximo.orgId, !org.isEmpty { s.maximoOrg = org; done.append("org \(org)") }
        return done.isEmpty ? ready : "Set up automatically: \(done.joined(separator: ", "))."
    }

    // MARK: Tesla connection

    /// One flow: Mission Control prepares Tesla's sign-in, the secure web sheet runs it (Tesla password and MFA are
    /// entered there and never reach this app), and the captured callback goes back to Mission Control to finish.
    func connectTesla(email: String) async {
        guard let token = DeviceAuthKeychain.accessToken else { return }
        busy = true; defer { busy = false }
        do {
            let start = try await client.teslaStart(email: email.trimmingCharacters(in: .whitespaces).lowercased(), token: token)
            if start.status == "connected" {
                info(start.message ?? "Tesla account connected.")
                await reloadConfig()
                return
            }
            guard let sid = start.sessionId, let urlString = start.authUrl, let url = URL(string: urlString),
                  url.scheme == "https", let callbacks = start.callbacks, !callbacks.isEmpty else {
                throw APIError("Mission Control sent an unexpected Tesla sign-in. Try again.")
            }
            guard let callback = await captureTeslaCallback(TeslaSignInRequest(url: url, callbacks: callbacks)) else {
                info("Tesla sign-in cancelled. Nothing was changed.")
                return
            }
            let done = try await client.teslaComplete(sessionId: sid, redirectURL: callback.absoluteString, token: token)
            let car = done.vehicles?.first.map { " \($0.model)" } ?? ""
            info("Tesla connected.\(car) Mission Control is setting up the Maximo asset…")
            await reloadConfig(keeping: done.message)
        } catch { fail(error) }
    }

    /// Shows Tesla's sign-in sheet and waits for its callback URL (nil = the user cancelled).
    private func captureTeslaCallback(_ request: TeslaSignInRequest) async -> URL? {
        await withCheckedContinuation { continuation in
            teslaContinuation = continuation
            teslaRequest = request
        }
    }

    /// Called by the sheet with the captured callback, or nil on Cancel / swipe-down. Safe to call more than once.
    func teslaSheetFinished(_ url: URL?) {
        teslaRequest = nil
        teslaContinuation?.resume(returning: url)
        teslaContinuation = nil
    }

    /// Re-reads the backend's non-secret setup values (vehicle, site, org, connected Tesla).
    private func reloadConfig(keeping note: String? = nil) async {
        let text = await applyConfig()
        if !isError { info(note.map { "\($0) \(text)" } ?? text) }
    }

    func signOut() async {
        busy = true; defer { busy = false }
        if let token = DeviceAuthKeychain.accessToken { try? await client.unenroll(token: token) }
        signOutLocally()
        info("This iPhone was signed out of Mission Control.")
    }

    private func signOutLocally() {
        DeviceAuthKeychain.clear()
        signedInEmail = nil; teslaEmails = []; sessions = []; pending = nil
    }

    // MARK: Connected browsers

    func refresh() async {
        guard let token = DeviceAuthKeychain.accessToken else { return }
        do { sessions = try await client.sessions(token: token) } catch { fail(error) }
        if let cfg = try? await client.config(token: token) { teslaEmails = cfg.tesla?.emails ?? [] }
    }

    func revoke(_ session: BrowserSession) async {
        guard let token = DeviceAuthKeychain.accessToken else { return }
        busy = true; defer { busy = false }
        do {
            try await client.revoke(sessionId: session.id, token: token)
            info("\(session.label) can no longer access Mission Control.")
            await refresh()
        } catch { fail(error) }
    }

    // MARK: Pending request (code shown on the Tesla screen)

    func findRequest() async {
        guard let token = DeviceAuthKeychain.accessToken else { return }
        busy = true; defer { busy = false }
        do {
            pending = try await client.lookup(code: code, token: token)
            message = ""
        } catch { pending = nil; fail(error) }
    }

    func approve() async {
        guard let req = pending, let token = DeviceAuthKeychain.accessToken else { return }
        busy = true; defer { busy = false }
        do {
            // This is the Face ID / Touch ID / passcode prompt. No secret is released without it.
            let secret = try await DeviceAuthKeychain.readApprovalSecret(reason: "Approve Mission Control on \(req.label)")
            try await client.decide(requestId: req.requestId, approve: true, approvalSecret: secret, token: token)
            pending = nil; code = ""
            info("\(req.label) is signed in.")
            await refresh()
        } catch DeviceAuthKeychain.Failure.cancelled {
            info("Approval cancelled. Nothing was changed.")
        } catch { fail(error) }
    }

    func deny() async {
        guard let req = pending, let token = DeviceAuthKeychain.accessToken else { return }
        busy = true; defer { busy = false }
        do {
            try await client.decide(requestId: req.requestId, approve: false, approvalSecret: nil, token: token)
            pending = nil; code = ""
            info("Request denied.")
        } catch { fail(error) }
    }
}
