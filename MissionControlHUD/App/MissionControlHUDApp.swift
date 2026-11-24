import SwiftUI

@main
struct MissionControlHUDApp: App {
    @StateObject private var settings = AppSettings.shared
    @StateObject private var hud = HUDViewModel()

    var body: some Scene {
        WindowGroup {
            HUDView()
                .environmentObject(settings)
                .environmentObject(hud)
                .preferredColorScheme(.dark)
        }
    }
}
