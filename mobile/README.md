# Garage Mobile (experimental)

This folder is the native-mobile port workspace for the modified GPL-3.0 project. The original desktop application is a Python HTTP server plus a browser UI; it is not a static website that can simply be placed inside a WebView.

## Current status

- Android: native WebView shell foundation; the Python engine still needs to be packaged and started in-process before the editor can work.
- iOS: architecture notes only; an iOS app also needs an embedded Python runtime and an Xcode/macOS signing build.
- No APK or IPA from this branch should be described as a working editor yet.

## Engine integration requirements

The upstream engine already has mobile switches covered by `tests/test_mobile_engine.py`:

- `SAVEGARAGE_DATA`: app-private writable data directory.
- `SAVEGARAGE_NETIFS=1`: discover interface addresses without psutil.
- `SAVEGARAGE_HTTP=python`: use the Python HTTP shim rather than requiring curl.
- `SAVEGARAGE_INPROC=1`: run helper tools in-process rather than creating child processes.
- `SAVEGARAGE_DT_PORT`, `SAVEGARAGE_DT_DATA_PORT`, `SAVEGARAGE_DT_DISCOVERY_PORT`: mobile-safe Data Transfer ports.

The Android bridge in `ui/android-shell.js` expects a JavaScript interface named `SaveGarageAndroid` with `saveBase64(name, mime, base64)`, `download(path, name)`, and `saveFailed(name)`.

The next implementation milestone is to package `engine/`, `vendor/`, `ui/`, and the Python dependencies into the Android app, start `engine.main` in the app process with the mobile environment above, wait for the local HTTP server to become ready, and then load `http://127.0.0.1:7283`. Do not load a public hosted copy: save editing and console transfer need the engine running on the same device/network.

## iOS

The iOS implementation should use WKWebView with an equivalent message-handler bridge and an embedded Python runtime. Build/signing requires macOS with Xcode. A Windows or Linux GitHub Actions runner cannot produce a signed iOS IPA.

## Scope

This mobile port is for vehicle/garage editing and general save management. It does not add or expose weapon-related editing features.

## License and attribution

This is a modified version of the GPL-3.0 project. Keep the complete upstream `LICENSE`, `NOTICE`, and `CREDITS.md`. The app name and logo must remain distinct from the upstream project, and the required attribution from `NOTICE` must be displayed in the app's legal/about screen.
