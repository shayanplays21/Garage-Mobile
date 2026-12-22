# Garage Mobile for iOS

Unofficial iOS host for the original Save Garage web interface.

**Based on Save Garage by NotHGM (https://github.com/NotHGM/save-garage)**

This is a modified GPL-3.0 project. Keep the complete upstream `LICENSE`, `NOTICE`, and `CREDITS.md`. Garage Mobile is unofficial; NotHGM does not make, check, or support it.

## Intended iOS architecture

The iOS app hosts the original web UI in `WKWebView`. It connects only to the local Save Garage service at `http://127.0.0.1:7283/`. The service is responsible for the real editor and its API; loading a hosted website in a WebView would not provide the local save engine or console-transfer functions.

## Current implementation status

- The SwiftUI app now hosts the Save Garage web interface in WKWebView and shows connection state.
- The WebView expects the local engine at `127.0.0.1:7283`.
- **The Python engine is not yet embedded or launched by this iOS target.** Until that integration is completed, the app displays an engine-not-running message rather than pretending the editor works.
- PS5 Data Transfer, document import/export, and actual save editing have not been validated on iOS.

## Required next integration

Bundle the upstream `engine/`, `vendor/`, and `ui/` trees plus a compatible iOS Python 3.13 runtime and dependencies. Start `engine.main` in-process with the mobile settings described in `tests/test_mobile_engine.py`, use the app's Documents directory for `SAVEGARAGE_DATA`, and wait for the local HTTP service to become ready before navigating the WebView. Then implement the iOS document/download bridge and test the console networking workflows on a physical device.

## Build

On macOS with Xcode and XcodeGen:

```sh
brew install xcodegen
cd mobile/ios
xcodegen generate
xcodebuild -project GarageMobile.xcodeproj -scheme GarageMobile -sdk iphoneos -configuration Release -archivePath build/GarageMobile.xcarchive CODE_SIGNING_ALLOWED=NO archive
mkdir -p build/Payload
cp -R build/GarageMobile.xcarchive/Products/Applications/GarageMobile.app build/Payload/
(cd build && zip -r Garage-Mobile-iOS-unsigned.ipa Payload)
```

An unsigned IPA requires signing and provisioning before normal installation.

