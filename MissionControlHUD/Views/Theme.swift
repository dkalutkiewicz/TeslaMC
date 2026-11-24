import SwiftUI

enum Theme {
    static let accent = Color(red: 0.06, green: 0.38, blue: 1.0)   // IBM blue
    static let good = Color(red: 0.25, green: 0.90, blue: 0.55)
    static let warn = Color(red: 1.00, green: 0.75, blue: 0.10)
    static let bad = Color(red: 1.00, green: 0.30, blue: 0.30)
    static let panel = Color.white.opacity(0.08)

    static func color(for severity: AlertSeverity) -> Color {
        switch severity {
        case .info: return accent
        case .warning: return warn
        case .critical: return bad
        }
    }
}

struct Panel<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        content
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 18))
    }
}
