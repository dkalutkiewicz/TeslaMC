import SwiftUI

// MARK: - Landing Hub View (Exact match to Grok Image 2026-12-16 at 3.51.26 PM)

struct LandingHubView: View {
    @EnvironmentObject private var hud: HUDViewModel
    @EnvironmentObject private var settings: AppSettings
    @Binding var selectedTab: MainTab
    let onOpenHUD: () -> Void

    var body: some View {
        ZStack {
            // Matte black background
            Color.black.ignoresSafeArea()

            // Photorealistic Denver Skyline & Tesla Night Highway Background
            HighwayNightTeslaBackground()
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Top Header Bar
                topHeaderBar
                    .padding(.horizontal, 20)
                    .padding(.top, 10)

                // "READY TO DRIVE" Title & Subtitle
                VStack(alignment: .leading, spacing: 6) {
                    Text("READY TO DRIVE")
                        .font(.system(size: 32, weight: .heavy, design: .default))
                        .foregroundStyle(.white)
                        .shadow(color: Color.white.opacity(0.4), radius: 8, x: 0, y: 0)

                    Text("Your Tesla. Smarter.")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color(white: 0.7))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 24)

                Spacer(minLength: 10)

                // Big Round Glowing Glass "OPEN HUD" Button
                OpenHUDGlassButton(action: onOpenHUD)
                    .padding(.bottom, 24)

                Spacer(minLength: 10)

                // 3 Status Glass Cards
                statusCardsRow
                    .padding(.horizontal, 16)
                    .padding(.bottom, 80) // Leave space for bottom tab bar
            }
        }
    }

    // MARK: - Top Header Bar

    private var topHeaderBar: some View {
        HStack(alignment: .center) {
            // Lightning Bolt + Tesla MC
            HStack(spacing: 8) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundStyle(Theme.lime)

                HStack(spacing: 4) {
                    Text("Tesla")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(.white)
                    Text("MC")
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundStyle(Theme.lime)
                }
            }

            Spacer()

            // Hamburger Menu Button
            Button {
                selectedTab = .settings
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: 42, height: 38)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(Color(white: 0.12).opacity(0.8))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.white.opacity(0.18), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 3 Status Glass Cards Row

    private var statusCardsRow: some View {
        HStack(spacing: 10) {
            // 1. Vehicle Health
            let healthScore = hud.health?.healthScore ?? 100
            LandingStatusGlassCard(
                iconName: "heart.pulse",
                customIcon: nil,
                label: "VEHICLE HEALTH",
                value: "\(healthScore)%",
                statusText: "Optimal",
                tintColor: Theme.lime
            ) {
                selectedTab = .health
            }

            // 2. MissionControl
            let isConnected = hud.dataStatus == "Live" || settings.demoMode
            LandingStatusGlassCard(
                iconName: "cloud",
                customIcon: nil,
                label: "MISSIONCONTROL",
                value: isConnected ? "Connected" : "Offline",
                statusText: isConnected ? "Real-time" : "Standby",
                tintColor: isConnected ? Theme.lime : Color.gray
            ) {
                selectedTab = .connect
            }

            // 3. Maximo
            let isMaximoReady = !settings.assetNum.isEmpty || settings.demoMode
            LandingStatusGlassCard(
                iconName: "square.grid.3x3.fill",
                customIcon: nil,
                label: "MAXIMO",
                value: isMaximoReady ? "Available" : "Not Set",
                statusText: isMaximoReady ? "Ready" : "Offline",
                tintColor: isMaximoReady ? Theme.lime : Color.gray
            ) {
                selectedTab = .connect
            }
        }
    }
}

// MARK: - Center Glowing Glass "OPEN HUD" Button

struct OpenHUDGlassButton: View {
    let action: () -> Void

    @State private var isPulsing = false

    var body: some View {
        Button(action: action) {
            ZStack {
                // Ambient green outer blur
                Circle()
                    .fill(Theme.lime.opacity(0.22))
                    .frame(width: 175, height: 175)
                    .blur(radius: isPulsing ? 18 : 12)

                // Outer Glowing Ring
                Circle()
                    .stroke(Theme.lime, lineWidth: 3.5)
                    .frame(width: 160, height: 160)
                    .shadow(color: Theme.lime, radius: isPulsing ? 14 : 9)

                // Translucent Glossy Glass Dome
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color(red: 20 / 255.0, green: 55 / 255.0, blue: 20 / 255.0).opacity(0.75),
                                Color(red: 8 / 255.0, green: 22 / 255.0, blue: 10 / 255.0).opacity(0.92),
                                Color.black.opacity(0.95)
                            ],
                            center: .center,
                            startRadius: 10,
                            endRadius: 80
                        )
                    )
                    .frame(width: 153, height: 153)

                // Glossy Top Highlight Arc
                Path { path in
                    path.addArc(
                        center: CGPoint(x: 76.5, y: 76.5),
                        radius: 72,
                        startAngle: .degrees(190),
                        endAngle: .degrees(350),
                        clockwise: false
                    )
                }
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.45), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 2
                )
                .frame(width: 153, height: 153)

                // Content (Arrow, OPEN HUD, Tap to Start)
                VStack(spacing: 5) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(Theme.lime)

                    Text("OPEN HUD")
                        .font(.system(size: 15, weight: .heavy, design: .default))
                        .tracking(1.4)
                        .foregroundStyle(.white)

                    Text("Tap to Start")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.lime)
                }
            }
        }
        .buttonStyle(.plain)
        .onAppear {
            withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }
}

// MARK: - Landing Status Glass Card

struct LandingStatusGlassCard: View {
    let iconName: String
    let customIcon: Image?
    let label: String
    let value: String
    let statusText: String
    var tintColor: Color = Theme.lime
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                // Icon
                if let custom = customIcon {
                    custom
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 26, height: 26)
                        .foregroundStyle(tintColor)
                } else {
                    Image(systemName: iconName)
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(tintColor)
                }

                Spacer(minLength: 2)

                // Label
                Text(label)
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(Color(white: 0.6))
                    .lineLimit(1)

                // Value (e.g. 100%, Connected, Available)
                Text(value)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                // Status Dot + Sub-status (e.g. • Optimal)
                HStack(spacing: 5) {
                    Circle()
                        .fill(tintColor)
                        .frame(width: 6, height: 6)
                        .shadow(color: tintColor.opacity(0.8), radius: 3)

                    Text(statusText)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(tintColor)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 14)
            .frame(height: 126)
            .background(
                RoundedRectangle(cornerRadius: 18)
                    .fill(Color(red: 22 / 255.0, green: 24 / 255.0, blue: 28 / 255.0).opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Photorealistic Denver Skyline & Night Highway Background

struct HighwayNightTeslaBackground: View {
    var body: some View {
        ZStack {
            Image("LandingHero")
                .resizable()
                .scaledToFill()
                .overlay(
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.35),
                            Color.clear,
                            Color.black.opacity(0.8)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
    }
}
