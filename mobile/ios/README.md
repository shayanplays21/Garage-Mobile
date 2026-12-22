# Garage Mobile for iOS

An independent, unofficial iOS vehicle-share manager based on Save Garage by NotHGM.

**Based on Save Garage by NotHGM (https://github.com/NotHGM/save-garage)**

Garage Mobile is a modified version and is not the official Save Garage app. NotHGM does not make, check, or support this version. It is distributed under GPL-3.0; retain the repository's `LICENSE` and `NOTICE` files with every distribution.

## What works

- Import a Save Garage `.sgvehicle.json` vehicle-share file.
- Validate the file format, version, size, vehicle count, hashes, and vehicle-row structure before accepting it.
- View the imported vehicles and their model, plate, preset, part-word count, and part-row count.
- Add descriptive labels and notes, remove vehicles, and persist the garage locally.
- Export a compatible `.sgvehicle.json` file and share it with Save Garage.
- Preserve the imported vehicle part data unchanged when editing labels or notes.

The share-file format is documented upstream in [docs/vehicle-share.md](https://github.com/NotHGM/save-garage/blob/main/docs/vehicle-share.md).

## Important limitation

This iOS app edits **vehicle-share files**, not raw GTA VI console saves. It does not decrypt PS5/Xbox saves, connect to PS5 Data Transfer, or write a modified console save. Those workflows require the upstream engine's platform-specific save pipeline and have not been ported to iOS yet. Do not treat an exported share file as a modified game save.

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
