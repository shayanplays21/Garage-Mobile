import SwiftUI
import WebKit

private enum GarageServer {
    static let url = URL(string: "http://127.0.0.1:7283/")!
}

struct ContentView: View {
    @State private var reloadID = UUID()
    @State private var connectionState = "Waiting for the Save Garage engine…"

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "car.garage.fill")
                    .font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Garage Mobile").font(.headline)
                    Text(connectionState)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Button {
                    connectionState = "Reconnecting…"
                    reloadID = UUID()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.headline)
                        .padding(8)
                }
                .accessibilityLabel("Reload Save Garage")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)

            Divider()

            SaveGarageWebView(
                url: GarageServer.url,
                reloadID: reloadID,
                onStateChange: { state in connectionState = state }
            )
            .id(reloadID)
        }
        .background(Color(uiColor: .systemBackground))
        .preferredColorScheme(.dark)
    }
}

private struct SaveGarageWebView: UIViewRepresentable {
    let url: URL
    let reloadID: UUID
    let onStateChange: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onStateChange: onStateChange)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        if #available(iOS 16.4, *) { webView.isInspectable = true }
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15))
        context.coordinator.webView = webView
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onStateChange = onStateChange
        if webView.url == nil {
            webView.load(URLRequest(url: url, timeoutInterval: 15))
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        weak var webView: WKWebView?
        var onStateChange: (String) -> Void

        init(onStateChange: @escaping (String) -> Void) {
            self.onStateChange = onStateChange
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            onStateChange("Connecting to the local engine…")
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onStateChange("Save Garage connected")
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            showConnectionError(error)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            showConnectionError(error)
        }

        private func showConnectionError(_ error: Error) {
            let nsError = error as NSError
            if nsError.code == NSURLErrorCancelled { return }
            onStateChange("Engine not running — start the bundled Save Garage engine")
            webView?.loadHTMLString(
                """
                <!doctype html><html><head><meta name="viewport" content="width=device-width, initial-scale=1">
                <meta name="color-scheme" content="dark"></head>
                <body style="margin:0;padding:28px;background:#0a0a0e;color:#f4f1ed;font:16px -apple-system">
                <h2>Save Garage engine isn't running</h2>
                <p>The iOS app is designed to display the original Save Garage web interface from its local engine.</p>
                <p>The engine must be bundled and started inside this app before the editor can load. A web-only screen cannot edit or transfer console saves by itself.</p>
                <p style="color:#aaa">Connection: (error.localizedDescription)</p>
                </body></html>
                """,
                baseURL: nil
            )
        }
    }
}
