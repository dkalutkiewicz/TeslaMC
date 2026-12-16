import SwiftUI

/// Settings > Connected Devices: approve a Tesla / browser sign-in with Face ID, and revoke trusted browsers.
struct ConnectedDevicesView: View {
    @StateObject private var vm = ConnectedDevicesViewModel()
    @EnvironmentObject private var settings: AppSettings

    @State private var email = ""
    @State private var password = ""
    @State private var teslaEmail = ""

    var body: some View {
        Form {
            if !vm.isSignedIn {
                signInSection
            } else {
                teslaSection
                if let req = vm.pending { pendingSection(req) } else { codeSection }
                devicesSection
                accountSection
            }
            if !vm.message.isEmpty {
                Section { Text(vm.message).font(.footnote).foregroundStyle(vm.isError ? .red : .secondary) }
            }
        }
        .navigationTitle("Connected Devices")
        .navigationBarTitleDisplayMode(.inline)
        .task { await vm.refresh() }
        .refreshable { await vm.refresh() }
        .disabled(vm.busy)
        // After .disabled so the sheet's Cancel button stays enabled while the connection is in progress.
        .sheet(item: $vm.teslaRequest, onDismiss: { vm.teslaSheetFinished(nil) }) { req in
            TeslaSignInSheet(request: req) { vm.teslaSheetFinished($0) }
        }
    }

    // MARK: Sign in once

    private var signInSection: some View {
        Section {
            TextField("Mission Control e-mail", text: $email)
                .keyboardType(.emailAddress).textContentType(.username)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            SecureField("Password", text: $password).textContentType(.password)
            Button("Sign in this iPhone") {
                let pw = password
                password = ""                      // never kept in view state
                Task { await vm.signIn(email: email, password: pw) }
            }
            .disabled(email.isEmpty || password.isEmpty || settings.missionControlURL.isEmpty)
        } header: { Text("Sign in") } footer: {
            Text("Used once to enroll this iPhone. The password is not stored; the app keeps only revocable credentials in the Keychain, and approving needs Face ID. Set the Mission Control URL (https) first.")
        }
    }

    // MARK: Tesla account

    private var teslaSection: some View {
        Section {
            ForEach(vm.teslaEmails, id: \.self) { e in
                Label(e, systemImage: "checkmark.seal.fill").foregroundStyle(.green)
            }
            TextField("Tesla account e-mail", text: $teslaEmail)
                .keyboardType(.emailAddress).textContentType(.emailAddress)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Button(vm.teslaEmails.isEmpty ? "Connect Tesla" : "Reconnect Tesla") {
                Task { await vm.connectTesla(email: teslaEmail) }
            }
            .disabled(!teslaEmail.contains("@") || teslaEmail.count < 5)
        } header: { Text("Tesla") } footer: {
            Text("Opens Tesla's own sign-in page. Type your Tesla password and verification code there: the app does not read or store them and Mission Control never receives them. Mission Control then links the car to your account and sets up its Maximo asset.")
        }
    }

    // MARK: Pending request

    private var codeSection: some View {
        Section {
            TextField("Code shown on the Tesla (ABCD-EFGH)", text: $vm.code)
                .textInputAutocapitalization(.characters).autocorrectionDisabled()
                .font(.system(.body, design: .monospaced))
            Button("Find request") { Task { await vm.findRequest() } }
                .disabled(vm.code.trimmingCharacters(in: .whitespaces).count < 8)
        } header: { Text("Authenticate Mission Control") } footer: {
            Text("On the Tesla open ibmev.kalutix.com and tap “Sign in with iPhone”, then enter the code it shows.")
        }
    }

    private func pendingSection(_ req: PendingBrowserRequest) -> some View {
        Section {
            Text("Mission Control is requesting authentication").font(.headline)
            LabeledContent("Device", value: req.label)
            LabeledContent("Domain", value: req.domain ?? "—")
            if let ip = req.ip, !ip.isEmpty { LabeledContent("Network", value: ip) }
            Button { Task { await vm.approve() } } label: { Label("Approve with Face ID", systemImage: "faceid") }
            Button("Deny", role: .destructive) { Task { await vm.deny() } }
        } header: { Text("Pending") } footer: {
            Text("Only approve if you just started this on your own car.")
        }
    }

    // MARK: Authorized browsers

    private var devicesSection: some View {
        Section {
            if vm.sessions.isEmpty {
                Text("No connected devices.").foregroundStyle(.secondary)
            }
            ForEach(vm.sessions) { s in
                VStack(alignment: .leading, spacing: 4) {
                    Text(s.label).font(.headline)
                    Text("Status: Authorized").font(.subheadline)
                    Text("Last active: \(lastActive(s.lastSeenAt))").font(.footnote).foregroundStyle(.secondary)
                    if let host = s.host { Text(host).font(.footnote).foregroundStyle(.secondary) }
                    Button("Revoke Access", role: .destructive) { Task { await vm.revoke(s) } }
                        .buttonStyle(.borderless)
                }
                .padding(.vertical, 2)
            }
        } header: { Text("Connected Devices") }
    }

    private func lastActive(_ iso: String) -> String {
        guard let d = ISODate.parse(iso) else { return iso }
        return d.formatted(date: .abbreviated, time: .shortened)
    }

    // MARK: Account

    private var accountSection: some View {
        Section {
            if let e = vm.signedInEmail { LabeledContent("Signed in as", value: e) }
            Button("Sign this iPhone out", role: .destructive) { Task { await vm.signOut() } }
        } footer: {
            Text("Signing out removes this iPhone's credentials. Browsers you already approved stay signed in until you revoke them.")
        }
    }
}
