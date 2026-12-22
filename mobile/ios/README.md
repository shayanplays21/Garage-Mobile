# Garage Mobile for iOS

This is an independent, unofficial iOS companion project based on Save Garage by NotHGM.

**Based on Save Garage by NotHGM (https://github.com/NotHGM/save-garage)**

Garage Mobile is a modified version and is not the official Save Garage app. NotHGM does not make, check, or support this version. It is distributed under GPL-3.0; retain the repository's `LICENSE` and `NOTICE` files with every distribution.

## Current iOS scope

The first native iOS target provides a local vehicle list (names and notes), imports files into the app's Documents directory, and shares copies back out. It does not decode or modify GTA save files. It is a native foundation, not yet a functional GTA VI save editor.

## Build

Open this directory on macOS with Xcode 16 or later and install XcodeGen:

```sh
brew install xcodegen
cd mobile/ios
xcodegen generate
xcodebuild -project GarageMobile.xcodeproj -scheme GarageMobile -sdk iphoneos -configuration Release -archivePath build/GarageMobile.xcarchive CODE_SIGNING_ALLOWED=NO archive
mkdir -p build/Payload
cp -R build/GarageMobile.xcarchive/Products/Applications/GarageMobile.app build/Payload/
(cd build && zip -r GarageMobile-unsigned.ipa Payload)
```

The CI artifact is an **unsigned development IPA**. It must be signed with an Apple Developer provisioning profile before normal installation on an iPhone or iPad.
