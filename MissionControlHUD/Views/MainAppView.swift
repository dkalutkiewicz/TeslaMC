import SwiftUI

// MARK: - Primary Navigation Tabs

enum MainTab: String, CaseIterable, Identifiable {
    case drive = "Drive"
    case health = "Health"
    case connect = "Connect"
    case settings = "Settings"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .drive: return "DRIVE"
        case .health: return "HEALTH"
        case .connect: return "CONNECT"
        case .settings: return "SETTINGS"
        }
    }

    var icon: String {
        switch self {
        case .drive: return "steeringwheel"
        case .health: return "heart.pulse"
        case .connect: return "wifi"
        case .settings: return "gearshape"
        }
    }
}

// MARK: - Main Application Root View

struct MainAppView: View {
    @EnvironmentObject private var hud: HUDViewModel
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var entitlement: EntitlementManager

    @State private var selectedTab: MainTab = .drive
    @State private var isInActiveDrivingHUD = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.background.ignoresSafeArea()

            // Tab Content
            Group {
                switch selectedTab {
                case .drive:
                    if isInActiveDrivingHUD {
                        HUDView(onCloseToHub: {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                isInActiveDrivingHUD = false
                            }
                        })
                    } else {
                        LandingHubView(selectedTab: $selectedTab) {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                isInActiveDrivingHUD = true
                            }
                        }
                    }
                case .health:
                    VehicleHealthView()
                case .connect:
                    ConnectView()
                case .settings:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Custom Automotive Bottom Tab Bar (as shown in Grok Image 2026-12-16 at 3.51.26 PM)
            if !isInActiveDrivingHUD || !hud.minimal {
                CustomAutomotiveTabBar(selectedTab: $selectedTab, onDriveTapped: {
                    if selectedTab == .drive {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            isInActiveDrivingHUD.toggle()
                        }
                    } else {
                        selectedTab = .drive
                    }
                })
                .padding(.horizontal, 16)
                .padding(.bottom, 6)
            }
        }
        .onAppear {
            hud.start()
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Custom Automotive Tab Bar

struct CustomAutomotiveTabBar: View {
    @Binding var selectedTab: MainTab
    let onDriveTapped: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(MainTab.allCases) { tab in
                let isSelected = selectedTab == tab

                Button {
                    if tab == .drive {
                        onDriveTapped()
                    } else {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedTab = tab
                        }
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 22, weight: isSelected ? .bold : .medium))
                            .foregroundStyle(isSelected ? Theme.lime : Color(white: 0.45))

                        Text(tab.title)
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(isSelected ? Theme.lime : Color(white: 0.45))

                        // Active Indicator Underline Bar
                        if isSelected {
                            Capsule()
                                .fill(Theme.lime)
                                .frame(width: 28, height: 3)
                                .shadow(color: Theme.lime.opacity(0.8), radius: 4)
                        } else {
                            Capsule()
                                .fill(Color.clear)
                                .frame(width: 28, height: 3)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(Color(red: 18 / 255.0, green: 20 / 255.0, blue: 24 / 255.0).opacity(0.92))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.5), radius: 12, y: 4)
    }
}
