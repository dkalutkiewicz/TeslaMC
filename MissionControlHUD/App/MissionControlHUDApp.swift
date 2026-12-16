import SwiftUI

@main
struct MissionControlHUDApp: App {
    @StateObject private var settings = AppSettings.shared
    @StateObject private var hud = HUDViewModel()
    @StateObject private var entitlement = EntitlementManager.shared

    var body: some Scene {
        WindowGroup {
            MainAppView()
                .environmentObject(settings)
                .environmentObject(hud)
                .environmentObject(entitlement)
                .preferredColorScheme(.dark)
        }
    }
}
