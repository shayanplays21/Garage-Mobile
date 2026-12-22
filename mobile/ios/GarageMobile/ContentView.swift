import SwiftUI
import WebKit

private enum GarageServer {
    static let url = URL(string: "http://127.0.0.1:7283/")!
}

struct ContentView: View {
    @State private var reloadID = UUID()
    @State private var connectionState = "Starting Save Garage engine…"

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "car.garage.fill").font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Garage Mobile").font(.headline)
                    Text(connectionState).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Button {
                    connectionState = "Reconnecting…"
                    reloadID = UUID()
                } label: {
                    Image(systemName: "arrow.clockwise").font(.headline).padding(8)
                }
                .accessibilityLabel("Reload Save Garage")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            Divider()
            SaveGarageWebView(url: GarageServer.url, reloadID: reloadID) { state in
                connectionState = state
            }
            .id(reloadID)
        }
        .background(Color(uiColor: .systemBackground))
        .preferredColorScheme(.dark)
        .task { PythonEngine.start() }
    }
}

private struct SaveGarageWebView: UIViewRepresentable {
    let url: URL
    let reloadID: UUID
    let onStateChange: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onStateChange: onStateChange) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        if #available(iOS 16.4, *) { webView.isInspectable = true }
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        context.coordinator.webView = webView
        context.coordinator.loadWhenReady(webView, url: url)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.onStateChange = onStateChange
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        weak var webView: WKWebView?
        var onStateChange: (String) -> Void
        private var attempts = 0
        private var timer: DispatchSourceTimer?

        init(onStateChange: @escaping (String) -> Void) {
            self.onStateChange = onStateChange
        }

        func loadWhenReady(_ webView: WKWebView, url: URL) {
            onStateChange("Waiting for local engine…")
            let timer = DispatchSource.makeTimerSource(queue: .main)
            self.timer = timer
            timer.schedule(deadline: .now(), repeating: .milliseconds(500))
            timer.setEventHandler { [weak self, weak webView] in
                guard let self, let webView else { return }
                self.attempts += 1
                URLSession.shared.dataTask(with: URLRequest(url: url, timeoutInterval: 2)) { _, response, _ in
                    guard let response = response as? HTTPURLResponse, response.statusCode == 200 else {
                        if self.attempts >= 40 {
                            DispatchQueue.main.async { self.onStateChange("Engine failed to start") }
                        }
                        return
                    }
                    DispatchQueue.main.async {
                        self.timer?.cancel()
                        self.timer = nil
                        webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15))
                    }
                }.resume()
                if self.attempts >= 40 {
                    self.timer?.cancel()
                    self.timer = nil
                }
            }
            timer.resume()
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            onStateChange("Loading Save Garage…")
        }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onStateChange("Save Garage connected")
        }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            onStateChange("Connection error: \(error.localizedDescription)")
        }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            onStateChange("Page error: \(error.localizedDescription)")
        }
    }
}
