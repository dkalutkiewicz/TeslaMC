import SwiftUI
import WebKit

/// One Tesla sign-in: Tesla's own page plus the callback URLs Mission Control will accept for it.
struct TeslaSignInRequest: Identifiable {
    let id = UUID()
    let url: URL
    let callbacks: [String]
}

/// Tesla's sign-in page in a sheet. Tesla's sign-in ends on a redirect (`tesla://auth/callback?...` or the
/// `https://auth.tesla.com/void/callback?...` "Page Not Found" page). The web view intercepts that navigation before it
/// loads and hands the URL back; the app never reads page content, never injects scripts, and keeps no cookies.
struct TeslaSignInSheet: View {
    let request: TeslaSignInRequest
    let onFinish: (URL?) -> Void

    var body: some View {
        NavigationStack {
            TeslaWebView(request: request, onFinish: onFinish)
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("Tesla sign-in")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { onFinish(nil) } }
                }
        }
    }
}

private struct TeslaWebView: UIViewRepresentable {
    let request: TeslaSignInRequest
    let onFinish: (URL?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(callbacks: request.callbacks, onFinish: onFinish) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()          // nothing is kept once the sheet closes
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.load(URLRequest(url: request.url))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        private struct Callback: Equatable { let scheme: String, host: String, path: String }

        private let callbacks: [Callback]
        private let onFinish: (URL?) -> Void
        private var finished = false

        init(callbacks: [String], onFinish: @escaping (URL?) -> Void) {
            self.callbacks = callbacks.compactMap { URL(string: $0) }.map {
                Callback(scheme: $0.scheme?.lowercased() ?? "", host: $0.host?.lowercased() ?? "", path: $0.path)
            }
            self.onFinish = onFinish
        }

        private func isCallback(_ url: URL) -> Bool {
            callbacks.contains(Callback(scheme: url.scheme?.lowercased() ?? "", host: url.host?.lowercased() ?? "", path: url.path))
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else { return decisionHandler(.cancel) }
            if isCallback(url) {
                decisionHandler(.cancel)                    // never load the callback page
                if !finished { finished = true; onFinish(url) }
                return
            }
            // Tesla's pages (and their captcha) are https; anything else is not part of the sign-in.
            decisionHandler(url.scheme == "https" || url.scheme == "about" ? .allow : .cancel)
        }
    }
}
