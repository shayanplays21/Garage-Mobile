# Garage Mobile for iOS

Unofficial iOS host for the original Save Garage web interface.

Based on Save Garage by NotHGM (https://github.com/NotHGM/save-garage). This modified project retains the upstream GPL-3.0 license and NOTICE.

## iOS engine architecture

The iOS app embeds BeeWare's Python 3.13 iOS framework and bundles the upstream `engine/`, `vendor/`, and `ui/` folders during CI. It starts the engine in-process with upstream's `SAVEGARAGE_INPROC=1` mode; iOS does not allow launching a Python child executable. The original UI is served locally to WKWebView at `127.0.0.1:7283`.

The iOS interface keeps the original Save Garage sections and tools available, with the Guns and ammo editor excluded.

## Build

GitHub Actions downloads the pinned BeeWare Python 3.13 iOS support package, prepares the upstream runtime, builds the Xcode project, and uploads an unsigned IPA artifact. The IPA must be signed with a valid Apple development/distribution identity before installation.

Pairing, importing/exporting saves, and console transfers still require physical-device validation.

## Upstream notices

Keep the full upstream `LICENSE`, `NOTICE`, and `CREDITS.md` when redistributing the project.
