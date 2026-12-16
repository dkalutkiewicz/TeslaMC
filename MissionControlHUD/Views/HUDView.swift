import SwiftUI

/// PRIMARY SCREEN – Heads-Up Display (Inspired by Screen Shot 2026-12-16 at 3.18.31 PM)
struct HUDView: View {
    @EnvironmentObject private var hud: HUDViewModel
    @EnvironmentObject private var settings: AppSettings
    var onCloseToHub: (() -> Void)? = nil

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            GeometryReader { geo in
                let landscape = geo.size.width > geo.size.height

                VStack(spacing: 8) {
                    HUDTopBar(onCloseToHub: onCloseToHub)

                    HUDMainContent(landscape: landscape, size: geo.size)
                        .scaleEffect(x: settings.mirrorHUD ? -1 : 1, y: 1)

                    if !hud.minimal {
                        HUDBottomBar()
                    }

                    HUDControlBar()
                }
                .padding(.horizontal, 14)
                .padding(.top, 4)
                .padding(.bottom, 6)
            }
        }
        .onAppear { hud.start() }
        .sheet(item: $hud.sheet) { sheet in
            switch sheet {
            case .settings: SettingsView()
            case .assistant: AssistantView(session: hud.assistant)
            case .destination: DestinationSearchView()
            case .workOrder(let draft): WorkOrderView(draft: draft)
            case .conditionWorkOrder(let wonum): ConditionWorkOrderView(wonum: wonum).environmentObject(hud)
            }
        }
    }
}

// MARK: - Top Bar

struct HUDTopBar: View {
    @EnvironmentObject private var hud: HUDViewModel
    @EnvironmentObject private var settings: AppSettings
    var onCloseToHub: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            // Close / Hub back button
            if let onClose = onCloseToHub {
                Button(action: onClose) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .bold))
                        Text("Hub")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Theme.surface, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            // Connection indicator
            let isConnected = hud.dataStatus == "Live" || settings.demoMode
            HStack(spacing: 6) {
                Circle()
                    .fill(isConnected ? Theme.lime : Theme.warn)
                    .frame(width: 8, height: 8)
                    .shadow(color: isConnected ? Theme.lime.opacity(0.7) : Theme.warn.opacity(0.7), radius: 4)

                Text(isConnected ? "Connected" : hud.dataStatus)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Theme.surface, in: Capsule())

            Spacer()

            // GPS indicator
            HStack(spacing: 4) {
                Image(systemName: "location.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(hud.gpsStatus == "GPS" || hud.gpsStatus == "DEMO" ? Theme.navBlue : Theme.warn)
                Text(hud.gpsStatus)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Theme.surface, in: Capsule())

            // Battery Status Top Pill
            if let h = hud.health {
                HStack(spacing: 5) {
                    Image(systemName: "car.side.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.lime)
                    Text("\(h.batteryPercent)%")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Theme.surface, in: Capsule())
            }
        }
    }
}

// MARK: - Main Content Layout

struct HUDMainContent: View {
    let landscape: Bool
    let size: CGSize
    @EnvironmentObject private var hud: HUDViewModel

    var body: some View {
        if landscape {
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 10) {
                    SpeedAndTurnBlock(size: size, landscape: true)
                    ConditionBanner()
                    AlertBanner()
                }
                if !hud.minimal {
                    HUDMapView()
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(Theme.border, lineWidth: 1)
                        )
                }
            }
        } else {
            VStack(spacing: 8) {
                SpeedAndTurnBlock(size: size, landscape: false)

                if !hud.minimal {
                    HUDMapView()
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .frame(minHeight: 140)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(Theme.border, lineWidth: 1)
                        )
                } else {
                    Spacer(minLength: 0)
                }

                ConditionBanner()
                AlertBanner()
            }
        }
    }
}

// MARK: - Center Speed & Next Turn Block

struct SpeedAndTurnBlock: View {
    @EnvironmentObject private var hud: HUDViewModel
    @EnvironmentObject private var settings: AppSettings
    let size: CGSize
    let landscape: Bool

    private var speedColor: Color {
        guard let limit = hud.health?.speedLimitMPH else { return .white }
        let mph = hud.speedMPS * 2.23694
        if mph > Double(limit + 10) { return Theme.bad }
        if mph > Double(limit + 3) { return Theme.warn }
        return .white
    }

    var body: some View {
        let u = Units(metric: settings.useMetric)
        let fontSize = min(size.width, size.height) * (landscape ? 0.38 : 0.32)

        VStack(spacing: 8) {
            // Speedometer & Speed Limit Row
            HStack(alignment: .center, spacing: 18) {
                VStack(spacing: -6) {
                    Text("\(u.speed(hud.speedMPS))")
                        .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.4)
                        .lineLimit(1)
                        .foregroundStyle(speedColor)

                    Text(u.speedUnit)
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(.secondary)
                        .tracking(1.0)
                }
                .frame(maxWidth: .infinity)

                if let limit = hud.health?.speedLimitMPH {
                    SpeedLimitSign(value: u.limit(limit))
                }
            }
            .onTapGesture {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    hud.minimal.toggle()
                }
            }

            // Next Turn Navigation Bar
            if let n = hud.navDisplay {
                HStack(spacing: 14) {
                    Image(systemName: n.symbol)
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(Theme.navBlue)
                        .frame(width: 42)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(n.distance)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        Text(n.instruction)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.8))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)

                    if let eta = n.eta {
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(eta)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(Theme.lime)
                            Text("ETA")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Theme.surface.opacity(0.9), in: RoundedRectangle(cornerRadius: 16))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Theme.border, lineWidth: 1)
                )
            } else {
                Button {
                    hud.sheet = .destination
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "location.magnifyingglass")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Theme.navBlue)

                        Text("Set Destination")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Theme.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Speed Limit Sign

struct SpeedLimitSign: View {
    let value: Int

    var body: some View {
        VStack(spacing: 1) {
            Text("SPEED").font(.system(size: 10, weight: .bold))
            Text("LIMIT").font(.system(size: 10, weight: .bold))
            Text("\(value)").font(.system(size: 32, weight: .heavy, design: .rounded))
        }
        .foregroundStyle(.black)
        .frame(width: 62, height: 82)
        .background(.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(.black, lineWidth: 3)
                .padding(2)
        )
        .shadow(color: .black.opacity(0.3), radius: 6)
    }
}

// MARK: - Bottom Vehicle Stats Bar (Battery, Range, Temp)

struct HUDBottomBar: View {
    @EnvironmentObject private var hud: HUDViewModel
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        if let h = hud.health {
            HStack(spacing: 10) {
                // Battery
                hudStatCard(
                    icon: "battery.75",
                    label: "\(h.batteryPercent)%",
                    sublabel: "\(Int(h.rangeMiles)) mi",
                    tint: Theme.lime
                )

                // Range
                hudStatCard(
                    icon: "point.topleft.down.to.point.bottomright.curvepath",
                    label: "RANGE",
                    sublabel: settings.useMetric ? "\(Int(h.rangeMiles * 1.609)) km" : "\(Int(h.rangeMiles)) mi",
                    tint: .white
                )

                // Temp (Outside temperature)
                hudStatCard(
                    icon: "thermometer.medium",
                    label: "TEMP",
                    sublabel: settings.useMetric ? "22°C" : "72°F",
                    tint: .white
                )
            }
        }
    }

    private func hudStatCard(icon: String, label: String, sublabel: String, tint: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(tint)

            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(tint)
                Text(sublabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Theme.border, lineWidth: 1)
        )
    }
}

// MARK: - Alert Banner

struct AlertBanner: View {
    @EnvironmentObject private var hud: HUDViewModel

    var body: some View {
        if let alert = hud.alerts.first {
            let color = Theme.color(for: alert.severity)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(color)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(alert.title).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                        Text(alert.detail).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if hud.alerts.count > 1 {
                        Text("+\(hud.alerts.count - 1) more").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 8) {
                    Button { hud.askAbout(alert) } label: {
                        Label("Ask Bob", systemImage: "bubble.left.and.text.bubble.right.fill")
                            .font(.footnote.weight(.bold)).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).tint(Theme.navBlue)

                    if let draft = alert.draft {
                        Button { hud.sheet = .workOrder(draft) } label: {
                            Label("Maximo Work Order", systemImage: "wrench.and.screwdriver.fill")
                                .font(.footnote.weight(.bold)).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent).tint(Theme.lime)
                    }
                }
            }
            .padding(12)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(color.opacity(0.6), lineWidth: 1))
        }
    }
}

// MARK: - Control Bar

struct HUDControlBar: View {
    @EnvironmentObject private var hud: HUDViewModel

    var body: some View {
        HStack {
            if hud.nav.isNavigating || hud.nav.arrived {
                hudBarButton("xmark.circle.fill", "End Route", tint: Theme.bad) { hud.nav.stop() }
            } else {
                hudBarButton("location.magnifyingglass", "Navigate") { hud.sheet = .destination }
            }
            hudBarButton("bubble.left.and.text.bubble.right.fill", "Bob") {
                hud.assistant.kind = .bob
                hud.sheet = .assistant
            }
            hudBarButton("sparkles", "Orchestrate") {
                hud.assistant.kind = .orchestrate
                hud.sheet = .assistant
            }
            hudBarButton("wrench.and.screwdriver.fill", "Work Order") { hud.sheet = .workOrder(.blank) }
            hudBarButton(hud.minimal ? "rectangle.expand.vertical" : "rectangle.compress.vertical",
                         hud.minimal ? "Full" : "Minimal") {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                    hud.minimal.toggle()
                }
            }
        }
    }

    private func hudBarButton(_ icon: String, _ title: String, tint: Color = .white, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 9, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }
}
