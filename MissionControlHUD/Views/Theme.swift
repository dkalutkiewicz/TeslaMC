import SwiftUI

// MARK: - Automotive Theme & Design System

enum Theme {
    /// Electric Lime accent: #A6FF00
    static let lime = Color(red: 166 / 255.0, green: 255 / 255.0, blue: 0 / 255.0)
    static let electricLime = lime
    static let accent = lime

    /// Navigation blue
    static let navBlue = Color(red: 10 / 255.0, green: 132 / 255.0, blue: 255 / 255.0)

    /// Status tints
    static let good = Color(red: 166 / 255.0, green: 255 / 255.0, blue: 0 / 255.0)
    static let safeGreen = Color(red: 48 / 255.0, green: 209 / 255.0, blue: 88 / 255.0)
    static let warn = Color(red: 255 / 255.0, green: 214 / 255.0, blue: 10 / 255.0)
    static let bad = Color(red: 255 / 255.0, green: 69 / 255.0, blue: 58 / 255.0)

    /// Dark surfaces
    static let background = Color.black
    static let surface = Color(red: 18 / 255.0, green: 20 / 255.0, blue: 24 / 255.0)
    static let surfaceElevated = Color(red: 28 / 255.0, green: 30 / 255.0, blue: 36 / 255.0)
    static let panel = Color.white.opacity(0.07)
    static let border = Color.white.opacity(0.12)
    static let subtleText = Color(white: 0.65)

    static func color(for severity: AlertSeverity) -> Color {
        switch severity {
        case .info: return navBlue
        case .warning: return warn
        case .critical: return bad
        }
    }
}

// MARK: - Reusable UI Components

struct Panel<Content: View>: View {
    var cornerRadius: CGFloat = 18
    var strokeColor: Color = Theme.border
    let content: Content

    init(cornerRadius: CGFloat = 18, strokeColor: Color = Theme.border, @ViewBuilder content: () -> Content) {
        self.cornerRadius = cornerRadius
        self.strokeColor = strokeColor
        self.content = content()
    }

    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(strokeColor, lineWidth: 1)
            )
    }
}

struct GlowCircleButton: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let action: () -> Void

    @State private var isPulsing = false

    var body: some View {
        Button(action: action) {
            ZStack {
                // Outer glow ring
                Circle()
                    .stroke(Theme.lime.opacity(0.35), lineWidth: 4)
                    .frame(width: 172, height: 172)
                    .scaleEffect(isPulsing ? 1.06 : 0.98)
                    .opacity(isPulsing ? 0.7 : 0.3)

                // Glowing border
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [Theme.lime, Theme.lime.opacity(0.7)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 4
                    )
                    .frame(width: 154, height: 154)
                    .shadow(color: Theme.lime.opacity(0.6), radius: 14)

                // Inner dark disc
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(white: 0.12), Color.black],
                            center: .center,
                            startRadius: 20,
                            endRadius: 75
                        )
                    )
                    .frame(width: 146, height: 146)

                // Content
                VStack(spacing: 6) {
                    Image(systemName: systemImage)
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(Theme.lime)

                    Text(title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text(subtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.7))
                }
            }
        }
        .buttonStyle(.plain)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }
}

// MARK: - Quick Status Card (for Landing page)

struct QuickStatusCard: View {
    let icon: String
    let title: String
    let status: String
    var tintColor: Color = Theme.lime
    var action: (() -> Void)? = nil

    var body: some View {
        Button {
            action?()
        } label: {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(tintColor)

                VStack(spacing: 2) {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(status)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(tintColor == Theme.lime ? Color(white: 0.75) : tintColor)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 6)
            .background(Theme.surface.opacity(0.9))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Theme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Circular Health Score Gauge

struct CircularHealthGauge: View {
    let score: Int
    var size: CGFloat = 130
    var lineWidth: CGFloat = 10

    private var progress: Double {
        Double(max(0, min(100, score))) / 100.0
    }

    private var gaugeColor: Color {
        if score >= 85 { return Theme.lime }
        if score >= 65 { return Theme.warn }
        return Theme.bad
    }

    var body: some View {
        ZStack {
            // Background track
            Circle()
                .stroke(Color.white.opacity(0.1), lineWidth: lineWidth)
                .frame(width: size, height: size)

            // Progress stroke
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        colors: [gaugeColor.opacity(0.7), gaugeColor],
                        center: .center,
                        startAngle: .degrees(-90),
                        endAngle: .degrees(-90 + progress * 360)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: size, height: size)
                .shadow(color: gaugeColor.opacity(0.5), radius: 6)

            // Inner Text
            VStack(spacing: 2) {
                Text("\(score)")
                    .font(.system(size: size * 0.32, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)

                Text("Overall Health")
                    .font(.system(size: size * 0.09, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Telemetry Waveform View (Battery Trend)

struct TelemetryWaveformView: View {
    var samples: [Double] = [98, 97.5, 98, 98.2, 97.8, 98.0, 98.1, 98.0]
    var lineColor: Color = Theme.lime

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let minVal = (samples.min() ?? 90) - 2
            let maxVal = (samples.max() ?? 100) + 2
            let range = max(0.1, maxVal - minVal)

            Path { path in
                guard samples.count > 1 else { return }
                let stepX = w / CGFloat(samples.count - 1)

                for (idx, val) in samples.enumerated() {
                    let normalizedY = 1.0 - CGFloat((val - minVal) / range)
                    let pt = CGPoint(x: CGFloat(idx) * stepX, y: normalizedY * h)
                    if idx == 0 {
                        path.move(to: pt)
                    } else {
                        let prevY = 1.0 - CGFloat((samples[idx - 1] - minVal) / range)
                        let prevPt = CGPoint(x: CGFloat(idx - 1) * stepX, y: prevY * h)
                        let midX = (prevPt.x + pt.x) / 2
                        path.addCurve(to: pt, control1: CGPoint(x: midX, y: prevPt.y), control2: CGPoint(x: midX, y: pt.y))
                    }
                }
            }
            .stroke(lineColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            .shadow(color: lineColor.opacity(0.5), radius: 4)
        }
        .frame(height: 38)
    }
}

// MARK: - Charging History Bar Chart

struct ChargingHistoryBarChart: View {
    var sessions: [(day: String, kwh: Double)] = [
        ("M", 28), ("T", 45), ("W", 30), ("T", 52), ("F", 18), ("S", 64), ("S", 42)
    ]
    var accentColor: Color = Theme.lime

    var body: some View {
        let maxKwh = max(1, sessions.map(\.kwh).max() ?? 60)

        HStack(alignment: .bottom, spacing: 8) {
            ForEach(Array(sessions.enumerated()), id: \.offset) { idx, session in
                VStack(spacing: 4) {
                    let isLast = idx == sessions.count - 1
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isLast ? accentColor : Color.white.opacity(0.2))
                        .frame(height: max(6, CGFloat(session.kwh / maxKwh) * 44))
                        .overlay(
                            isLast ? RoundedRectangle(cornerRadius: 4).stroke(accentColor, lineWidth: 1).shadow(color: accentColor.opacity(0.6), radius: 4) : nil
                        )

                    Text(session.day)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(isLast ? accentColor : Color.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 60)
    }
}

// MARK: - Tire Pressure Car Graphic

struct TirePressureCarGraphicView: View {
    let tires: TirePressures
    let lowThreshold: Double

    private func psiColor(_ psi: Double) -> Color {
        if psi < lowThreshold - 3 { return Theme.bad }
        if psi < lowThreshold { return Theme.warn }
        return .white
    }

    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            // Left tires
            VStack(spacing: 28) {
                tireCell(label: "FL", psi: tires.frontLeft)
                tireCell(label: "RL", psi: tires.rearLeft)
            }

            // Tesla Vehicle Silhouette
            ZStack {
                RoundedRectangle(cornerRadius: 18)
                    .fill(Color(white: 0.12))
                    .frame(width: 62, height: 110)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1.5)
                    )

                VStack(spacing: 8) {
                    // Windshield
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 44, height: 22)

                    // Roof / Glass
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 38, height: 28)

                    // Rear Window
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 40, height: 14)
                }

                // Front & Rear headlamps
                VStack {
                    HStack {
                        Capsule().fill(Theme.lime).frame(width: 8, height: 3)
                        Spacer()
                        Capsule().fill(Theme.lime).frame(width: 8, height: 3)
                    }
                    .padding(.horizontal, 8)
                    Spacer()
                    HStack {
                        Capsule().fill(Theme.bad).frame(width: 8, height: 2)
                        Spacer()
                        Capsule().fill(Theme.bad).frame(width: 8, height: 2)
                    }
                    .padding(.horizontal, 8)
                }
                .padding(.vertical, 6)
                .frame(width: 62, height: 110)
            }

            // Right tires
            VStack(spacing: 28) {
                tireCell(label: "FR", psi: tires.frontRight)
                tireCell(label: "RR", psi: tires.rearRight)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private func tireCell(label: String, psi: Double) -> some View {
        VStack(spacing: 2) {
            Text(String(format: "%.0f psi", psi))
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(psiColor(psi))

            Text("(\(label))")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 58)
    }
}
