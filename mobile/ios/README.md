# iOS native shell plan

The iOS app is not implemented yet. The correct port is a WKWebView backed by an embedded Python runtime running the existing engine in-process, not a WebView pointed at a remote website.

Required work:
1. Add an Xcode project and embed a supported iOS Python runtime.
2. Bundle `engine/`, `vendor/`, `ui/`, and compatible dependencies.
3. Set app-private `SAVEGARAGE_DATA`, `SAVEGARAGE_NETIFS=1`, `SAVEGARAGE_HTTP=python`, and `SAVEGARAGE_INPROC=1`.
4. Start the local service on loopback and wait for readiness before loading it in WKWebView.
5. Implement WKScriptMessageHandler equivalents for downloads and file export.
6. Test save import/export and console transfer on real hardware.

A signed IPA requires macOS/Xcode and the developer's signing configuration. This repository currently contains no iOS app target.
