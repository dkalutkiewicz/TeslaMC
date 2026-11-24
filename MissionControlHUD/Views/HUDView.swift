import SwiftUI

/// PRIMARY SCREEN – the heads-up display.
/// Mirror mode flips the HUD content horizontally so it reads correctly when the phone
/// lies flat on the dash and reflects off the windshield.
struct HUDView: View {
    @EnvironmentObject private var hud: HUDViewModel
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { geo in
                let landscape = geo.size.width > geo.size.height
                VStack(spacing: 10) {
                    HUDContent(landscape: landscape, size: geo.size)
                        .scaleEffect(x: settings.mirrorHUD ? -1 : 1, y: 1)
                    ControlBar()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
        }
        .onAppear { hud.start() }
        .sheet(item: $hud.sheet) { sheet in
            switch sheet {
            case .settings: SettingsView()
            case .assistant: AssistantView(session: hud.assistant)
            case .destination: DestinationSearchView()
            case .workOrder(let draft): WorkOrderView(draft: draft)
            }
        }
    }
}

// MARK: - HUD content

struct HUDContent: View {
    let landscape: Bool
    let size: CGSize
    @EnvironmentObject private var hud: HUDViewModel

    var body: some View {
        if landscape {
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 10) {
                    StatusRow()
                    SpeedBlock(size: size, landscape: true)
                    NavCard()
                    AlertBanner()
                }
                if !hud.minimal {
                    VStack(spacing: 10) {
                        HUDMapView()
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                        HealthStrip()
                    }
                }
            }
        } else {
            VStack(spacing: 10) {
                StatusRow()
                SpeedBlock(size: size, landscape: false)
                NavCard()
                if !hud.minimal {
                    HUDMapView()
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                        .frame(minHeight: 120)
                    HealthStrip()
                } else {
                    Spacer(minLength: 0)
                }
                AlertBanner()
            }
        }
    }
}

// MARK: - Status row

struct StatusRow: View {
    @EnvironmentObject private var hud: HUDViewModel

    var body: some View {
        HStack(spacing: 8) {
            pill(hud.dataStatus, color: hud.dataStatus == "Live" || hud.dataStatus == "Demo data" ? Theme.good : Theme.warn)
            pill(hud.gpsStatus, color: hud.gpsStatus == "GPS" || hud.gpsStatus == "DEMO" ? Theme.good : Theme.warn)
            Spacer()
            if let name = hud.health?.vehicleName {
                Text(name).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            }
        }
    }

    private func pill(_ text: String, color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text.uppercased()).font(.caption2.weight(.bold))
        }
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background(Theme.panel, in: Capsule())
    }
}

// MARK: - Speed

struct SpeedBlock: View {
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
        let fontSize = min(size.width, size.height) * (landscape ? 0.42 : 0.40)

        HStack(alignment: .center, spacing: 12) {
            VStack(spacing: -4) {
                Text("\(u.speed(hud.speedMPS))")
                    .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .foregroundStyle(speedColor)
                Text(u.speedUnit)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)

            if let limit = hud.health?.speedLimitMPH {
                SpeedLimitSign(value: u.limit(limit))
            }
        }
        .onTapGesture { hud.minimal.toggle() }
    }
}

struct SpeedLimitSign: View {
    let value: Int
    var body: some View {
        VStack(spacing: 0) {
            Text("SPEED").font(.system(size: 11, weight: .bold))
            Text("LIMIT").font(.system(size: 11, weight: .bold))
            Text("\(value)").font(.system(size: 34, weight: .heavy, design: .rounded))
        }
        .foregroundStyle(.black)
        .frame(width: 66, height: 86)
        .background(.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.black, lineWidth: 3).padding(3))
    }
}

// MARK: - Navigation card

struct NavCard: View {
    @EnvironmentObject private var hud: HUDViewModel

    var body: some View {
        if let n = hud.navDisplay {
            Panel {
                HStack(spacing: 14) {
                    Image(systemName: n.symbol)
                        .font(.system(size: 46, weight: .bold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(n.distance).font(.system(size: 32, weight: .bold, design: .rounded))
                        Text(n.instruction).font(.callout).foregroundStyle(.secondary).lineLimit(2)
                    }
                    Spacer(minLength: 0)
                    if let eta = n.eta {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(eta).font(.headline)
                            if let rem = n.remaining { Text(rem).font(.caption).foregroundStyle(.secondary) }
                            Text("ETA").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        } else {
            Button { hud.sheet = .destination } label: {
                Panel {
                    HStack {
                        Image(systemName: "location.magnifyingglass").foregroundStyle(Theme.accent)
                        Text("Set a destination").font(.headline)
                        Spacer()
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Vehicle health strip

struct HealthStrip: View {
    @EnvironmentObject private var hud: HUDViewModel
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        if let h = hud.health {
            let tireLow = h.tirePSI.minimum < settings.lowTirePSI
            HStack(spacing: 8) {
                StatChip(label: "HEALTH", value: "\(h.healthScore)",
                         tint: h.healthScore >= 80 ? Theme.good : (h.healthScore >= 60 ? Theme.warn : Theme.bad))
                StatChip(label: "RANGE", value: settings.useMetric
                         ? "\(Int(h.rangeMiles * 1.609)) km" : "\(Int(h.rangeMiles)) mi")
                StatChip(label: "BATTERY", value: "\(h.batteryPercent)%")
                StatChip(label: "TIRE MIN", value: String(format: "%.0f psi", h.tirePSI.minimum),
                         tint: tireLow ? Theme.warn : .white)
            }
        } else {
            Panel { Text("Waiting for vehicle data…").font(.callout).foregroundStyle(.secondary) }
        }
    }
}

struct StatChip: View {
    let label: String
    let value: String
    var tint: Color = .white

    var body: some View {
        VStack(spacing: 2) {
            Text(label).font(.system(size: 10, weight: .bold)).foregroundStyle(.secondary)
            Text(value).font(.headline.weight(.bold)).foregroundStyle(tint)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Alert banner

struct AlertBanner: View {
    @EnvironmentObject private var hud: HUDViewModel

    var body: some View {
        if let alert = hud.alerts.first {
            let color = Theme.color(for: alert.severity)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(color)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(alert.title).font(.subheadline.weight(.bold))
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
                    .buttonStyle(.bordered).tint(Theme.accent)

                    if let draft = alert.draft {
                        Button { hud.sheet = .workOrder(draft) } label: {
                            Label("Maximo Work Order", systemImage: "wrench.and.screwdriver.fill")
                                .font(.footnote.weight(.bold)).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent).tint(Theme.accent)
                    }
                }
            }
            .padding(12)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(color.opacity(0.6), lineWidth: 1))
        }
    }
}

// MARK: - Control bar (not mirrored)

struct ControlBar: View {
    @EnvironmentObject private var hud: HUDViewModel

    var body: some View {
        HStack {
            if hud.nav.isNavigating || hud.nav.arrived {
                barButton("xmark.circle", "End Route") { hud.nav.stop() }
            } else {
                barButton("location.magnifyingglass", "Navigate") { hud.sheet = .destination }
            }
            barButton("bubble.left.and.text.bubble.right", "Bob") {
                hud.assistant.kind = .bob
                hud.sheet = .assistant
            }
            barButton("sparkles", "Orchestrate") {
                hud.assistant.kind = .orchestrate
                hud.sheet = .assistant
            }
            barButton("wrench.and.screwdriver", "Work Order") { hud.sheet = .workOrder(.blank) }
            barButton(hud.minimal ? "rectangle.expand.vertical" : "rectangle.compress.vertical",
                      hud.minimal ? "Full" : "Minimal") { hud.minimal.toggle() }
            barButton("gearshape", "Settings") { hud.sheet = .settings }
        }
    }

    private func barButton(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 20, weight: .semibold))
                Text(title).font(.system(size: 9, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .foregroundStyle(.white.opacity(0.85))
        }
        .buttonStyle(.plain)
    }
}
