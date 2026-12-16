import SwiftUI

// MARK: - Vehicle Health View (Exact match to Grok Image 2026-12-16 at 4.03.58 PM)

struct VehicleHealthView: View {
    @EnvironmentObject private var hud: HUDViewModel
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var entitlement: EntitlementManager

    @State private var isRefreshing = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    // Top Bar (Hamburger Menu & Bell Notification)
                    topNavBar
                        .padding(.horizontal, 20)
                        .padding(.top, 10)

                    // Title & Subtitle (Serif Font as shown)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Vehicle Health")
                            .font(.system(size: 34, weight: .bold, design: .serif))
                            .foregroundStyle(.white)

                        Text("Real-time overview of your vehicle's condition")
                            .font(.system(size: 14, weight: .regular))
                            .foregroundStyle(Color(white: 0.6))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.top, 2)

                    // Hero Vehicle Graphic with Glowing Health Ring Overlay
                    HeroHealthGaugeView(score: hud.health?.healthScore ?? 100)
                        .padding(.horizontal, 16)
                        .padding(.top, -6)

                    // 2-Column Grid Cards
                    // Row 1: Battery & Tire Pressure
                    HStack(alignment: .top, spacing: 10) {
                        batteryCard
                        tirePressureCard
                    }
                    .padding(.horizontal, 16)

                    // Row 2: Diagnostics & Software
                    HStack(alignment: .top, spacing: 10) {
                        diagnosticsCard
                        softwareCard
                    }
                    .padding(.horizontal, 16)

                    // Row 3: Charging & Energy + Maintenance
                    HStack(alignment: .top, spacing: 10) {
                        chargingAndEnergyCard
                        maintenanceCard
                    }
                    .padding(.horizontal, 16)

                    // Bottom Vehicle State Strip
                    vehicleStateStrip
                        .padding(.horizontal, 16)
                        .padding(.top, 2)
                        .padding(.bottom, 90) // Space for bottom tab bar
                }
            }
        }
    }

    // MARK: - Top Nav Bar

    private var topNavBar: some View {
        HStack {
            // Hamburger Menu Icon
            Button {
                hud.sheet = .settings
            } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)

            Spacer()

            // Notification Bell with Green Badge Dot
            Button {
                if let alert = hud.alerts.first {
                    hud.askAbout(alert)
                }
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "bell")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.white)

                    Circle()
                        .fill(Theme.lime)
                        .frame(width: 8, height: 8)
                        .offset(x: 2, y: -2)
                        .shadow(color: Theme.lime, radius: 3)
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Battery Card

    private var batteryCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("BATTERY")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(Color(white: 0.65))

                Spacer()

                Text("PRO")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.lime)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .stroke(Theme.lime.opacity(0.8), lineWidth: 1)
                    )
            }

            VStack(alignment: .leading, spacing: 0) {
                Text("98%")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)

                Text("Health")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
            }

            let batteryPercent = hud.health?.batteryPercent ?? 80
            let rangeMiles = Int(hud.health?.rangeMiles ?? 220)
            Text("\(batteryPercent)% Charged · \(rangeMiles) mi")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.lime)
                .padding(.top, 2)

            // Progress Bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(white: 0.16))
                        .frame(height: 6)

                    Capsule()
                        .fill(Theme.lime)
                        .frame(width: geo.size.width * CGFloat(Double(batteryPercent) / 100.0), height: 6)
                        .shadow(color: Theme.lime.opacity(0.8), radius: 4)
                }
            }
            .frame(height: 6)
            .padding(.vertical, 4)

            // Degradation Status
            HStack(spacing: 5) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.lime)

                VStack(alignment: .leading, spacing: 0) {
                    Text("Degradation")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(Color(white: 0.6))
                    Text("Nominal")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.lime)
                }
            }
            .padding(.top, 2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 195)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(red: 20 / 255.0, green: 22 / 255.0, blue: 26 / 255.0).opacity(0.85))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    // MARK: - Tire Pressure Card

    private var tirePressureCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("TIRE PRESSURE")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(Color(white: 0.65))

            // 4 Tire Readouts flanking Tesla Top-Down View
            let tires = hud.health?.tirePSI ?? TirePressures(frontLeft: 43, frontRight: 43, rearLeft: 44, rearRight: 42)

            HStack(spacing: 4) {
                // Left Tires
                VStack(alignment: .leading, spacing: 30) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("FL \(Int(tires.frontLeft))")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                        Text("psi")
                            .font(.system(size: 10))
                            .foregroundStyle(Color(white: 0.6))
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        Text("RL \(Int(tires.rearLeft))")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                        Text("psi")
                            .font(.system(size: 10))
                            .foregroundStyle(Color(white: 0.6))
                    }
                }
                .frame(width: 44)

                Spacer(minLength: 0)

                // Top-Down Tesla Graphic with 4 Glowing Green Tires
                TeslaTopDownCarWithGlowingTires()
                    .frame(width: 48, height: 95)

                Spacer(minLength: 0)

                // Right Tires
                VStack(alignment: .trailing, spacing: 30) {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("FR \(Int(tires.frontRight))")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                        Text("psi")
                            .font(.system(size: 10))
                            .foregroundStyle(Color(white: 0.6))
                    }

                    VStack(alignment: .trailing, spacing: 0) {
                        Text("RR \(Int(tires.rearRight))")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                        Text("psi")
                            .font(.system(size: 10))
                            .foregroundStyle(Color(white: 0.6))
                    }
                }
                .frame(width: 44)
            }
            .padding(.top, 2)

            Spacer(minLength: 0)

            // Target Pressure Footer
            HStack(spacing: 4) {
                Spacer()
                Text("Target 42 psi")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color(white: 0.7))
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.lime)
                Spacer()
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 195)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(red: 20 / 255.0, green: 22 / 255.0, blue: 26 / 255.0).opacity(0.85))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    // MARK: - Diagnostics Card

    private var diagnosticsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DIAGNOSTICS")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(Color(white: 0.65))

            HStack(spacing: 12) {
                // Glowing Checkmark Circle Icon
                ZStack {
                    Circle()
                        .stroke(Theme.lime, lineWidth: 2.5)
                        .frame(width: 42, height: 42)
                        .shadow(color: Theme.lime.opacity(0.8), radius: 6)

                    Image(systemName: "checkmark")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Theme.lime)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(hud.alerts.isEmpty ? "No Active Faults" : "\(hud.alerts.count) Fault(s)")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)

                    Text("All systems operational")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(Color(white: 0.6))
                }
            }
            .padding(.top, 4)

            Spacer(minLength: 0)

            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.lime)
                Text("Systems OK")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.lime)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 140)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(red: 20 / 255.0, green: 22 / 255.0, blue: 26 / 255.0).opacity(0.85))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    // MARK: - Software Card

    private var softwareCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("SOFTWARE")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(Color(white: 0.65))

                Spacer()

                HStack(spacing: 4) {
                    Circle()
                        .fill(Theme.lime)
                        .frame(width: 6, height: 6)
                        .shadow(color: Theme.lime, radius: 2)
                    Text("Up to date")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.lime)
                }
            }

            Text("2024.45.3")
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 2) {
                Text("Up to date")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color(white: 0.7))
                Text("All features current")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(Color(white: 0.5))
            }

            Spacer(minLength: 0)

            HStack {
                Spacer()
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.lime)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 140)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(red: 20 / 255.0, green: 22 / 255.0, blue: 26 / 255.0).opacity(0.85))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    // MARK: - Charging & Energy Card

    private var chargingAndEnergyCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("CHARGING & ENERGY")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(Color(white: 0.65))

            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Last Level 2")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Color(white: 0.6))
                    Text("+52 kWh")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.lime)
                }

                Spacer()

                VStack(alignment: .leading, spacing: 1) {
                    Text("Lifetime Efficiency")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Color(white: 0.6))
                    Text("2.8 mi/kWh")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.lime)
                }
            }

            // Energy Telemetry Curve
            EnergyTelemetryWaveform()
                .frame(height: 38)
                .padding(.vertical, 2)

            // Time Labels
            HStack {
                Text("-24h").font(.system(size: 9)).foregroundStyle(Color(white: 0.5))
                Spacer()
                Text("-18h").font(.system(size: 9)).foregroundStyle(Color(white: 0.5))
                Spacer()
                Text("-12h").font(.system(size: 9)).foregroundStyle(Color(white: 0.5))
                Spacer()
                Text("-6h").font(.system(size: 9)).foregroundStyle(Color(white: 0.5))
                Spacer()
                Text("Now").font(.system(size: 9)).foregroundStyle(Color(white: 0.5))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 155)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(red: 20 / 255.0, green: 22 / 255.0, blue: 26 / 255.0).opacity(0.85))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    // MARK: - Maintenance Card

    private var maintenanceCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("MAINTENANCE")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(Color(white: 0.65))

            VStack(spacing: 10) {
                maintenanceRow(icon: "air.filter", name: "Cabin Filter", miles: "4,300 mi")
                maintenanceRow(icon: "windshield.front.and.wiper", name: "Wipers", miles: "6,200 mi")
                maintenanceRow(icon: "drop.fill", name: "Brake Fluid", miles: "12,500 mi")
            }
            .padding(.top, 4)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 155)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(red: 20 / 255.0, green: 22 / 255.0, blue: 26 / 255.0).opacity(0.85))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }

    private func maintenanceRow(icon: String, name: String, miles: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundStyle(Color(white: 0.7))
                .frame(width: 18)

            Text(name)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white)

            Spacer()

            Text(miles)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color(white: 0.6))
        }
    }

    // MARK: - Vehicle State Strip

    private var vehicleStateStrip: some View {
        HStack {
            Text("VEHICLE STATE")
                .font(.system(size: 11, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(.white)

            Spacer()

            HStack(spacing: 5) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(white: 0.7))
                Text("Locked")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(white: 0.85))
            }

            Rectangle()
                .fill(Color.white.opacity(0.15))
                .frame(width: 1, height: 14)
                .padding(.horizontal, 10)

            HStack(spacing: 5) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.lime)
                Text("Sentry On")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.lime)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(red: 20 / 255.0, green: 22 / 255.0, blue: 26 / 255.0).opacity(0.85))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
}

// MARK: - Hero Vehicle Graphic with Glowing Health Ring Overlay

struct HeroHealthGaugeView: View {
    let score: Int

    var body: some View {
        ZStack {
            // Background photorealistic Denver skyline & Tesla side/rear angle
            Image("HealthHero")
                .resizable()
                .scaledToFill()
                .frame(height: 200)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
                .overlay(
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.15),
                            Color.clear,
                            Color.black.opacity(0.6)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                )

            // Centered Circular Glowing Ring
            ZStack {
                // Outer Ambient Green Glow
                Circle()
                    .fill(Theme.lime.opacity(0.2))
                    .frame(width: 155, height: 155)
                    .blur(radius: 12)

                // Neon Green Ring with top gap
                Circle()
                    .trim(from: 0.08, to: 0.92)
                    .stroke(
                        LinearGradient(
                            colors: [Theme.lime, Theme.lime.opacity(0.8)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 136, height: 136)
                    .shadow(color: Theme.lime, radius: 10)

                // Ring Inner Disc
                Circle()
                    .fill(Color.black.opacity(0.88))
                    .frame(width: 124, height: 124)

                // Inside Texts: 100, Overall Health, Excellent (checkmark)
                VStack(spacing: 3) {
                    Text("\(score)")
                        .font(.system(size: 40, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Overall Health")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.lime)

                    HStack(spacing: 3) {
                        Text("Excellent")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.lime)
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Theme.lime)
                    }
                }
            }
        }
        .frame(height: 200)
    }
}

// MARK: - Tesla Top-Down Graphic with 4 Glowing Green Tires

struct TeslaTopDownCarWithGlowingTires: View {
    var body: some View {
        ZStack {
            // Vehicle Body Silhouette
            RoundedRectangle(cornerRadius: 14)
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.22), Color(white: 0.1)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 38, height: 72)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                )

            // Windshield and Roof Glass
            VStack(spacing: 3) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.25))
                    .frame(width: 26, height: 14)

                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 22, height: 20)

                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.white.opacity(0.2))
                    .frame(width: 24, height: 10)
            }

            // 4 Glowing Electric Lime Tires
            Capsule()
                .fill(Theme.lime)
                .frame(width: 6, height: 18)
                .shadow(color: Theme.lime, radius: 4)
                .offset(x: -22, y: -20)

            Capsule()
                .fill(Theme.lime)
                .frame(width: 6, height: 18)
                .shadow(color: Theme.lime, radius: 4)
                .offset(x: 22, y: -20)

            Capsule()
                .fill(Theme.lime)
                .frame(width: 6, height: 18)
                .shadow(color: Theme.lime, radius: 4)
                .offset(x: -22, y: 20)

            Capsule()
                .fill(Theme.lime)
                .frame(width: 6, height: 18)
                .shadow(color: Theme.lime, radius: 4)
                .offset(x: 22, y: 20)
        }
    }
}

// MARK: - Energy Telemetry Waveform

struct EnergyTelemetryWaveform: View {
    private let points: [Double] = [15, 22, 18, 25, 20, 28, 32, 28, 34, 30, 26, 32, 36, 40]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let maxP = points.max() ?? 40
            let stepX = w / CGFloat(points.count - 1)

            Path { path in
                for (idx, p) in points.enumerated() {
                    let y = h - (CGFloat(p / maxP) * h * 0.85)
                    let pt = CGPoint(x: CGFloat(idx) * stepX, y: y)
                    if idx == 0 {
                        path.move(to: pt)
                    } else {
                        let prevY = h - (CGFloat(points[idx - 1] / maxP) * h * 0.85)
                        let prevPt = CGPoint(x: CGFloat(idx - 1) * stepX, y: prevY)
                        let midX = (prevPt.x + pt.x) / 2
                        path.addCurve(to: pt, control1: CGPoint(x: midX, y: prevY), control2: CGPoint(x: midX, y: y))
                    }
                }
            }
            .stroke(Theme.lime, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .shadow(color: Theme.lime.opacity(0.8), radius: 4)
        }
    }
}
