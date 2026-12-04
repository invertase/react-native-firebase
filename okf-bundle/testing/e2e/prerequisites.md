---
type: Reference
title: 'E2e: prerequisites and Apple host toolchain'
description: 'Once-per-checkout e2e prerequisites, Apple host toolchain expectations, and physical device signing.'
tags: [testing, e2e, ios, setup]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: prerequisites and Apple host toolchain

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Prerequisites (once per checkout)

```bash
yarn   # repo root — exit 0 required. Applies .yarn/patches (jet, mocha-remote-*, detox) and tests/tests-macos patch-package (incl. tests/patches/detox+20.51.0.patch) — [install / patch / fmt gate](../commands/native-build-gate.md#install-patch-fmt-gate-blocking)
```

**Ruby `>= 3.3.1` with Bundler on `PATH`** for iOS and macOS work (CocoaPods and `yarn tests:ios:ruby`). macOS's system Ruby 2.6 is too old; root `yarn` then skips the gems with one `ruby:install:` line and still exits 0. Setup: [CONTRIBUTING § Ruby for iOS and macOS work](../../../CONTRIBUTING.md#ruby-for-ios-and-macos-work).

**Before `yarn tests:ios:build` / `yarn tests:android:build`:** [install / patch / fmt gate](../commands/native-build-gate.md#install-patch-fmt-gate-blocking) (root `yarn` exit 0 + fmt **≥ 12.1.0**).

**Keep host toolchains current.** Android Studio / emulator and Xcode / CocoaPods are expected to track upstream, not be pinned indefinitely. A stale Android Emulator (e.g. 36.2.12.0) can lack CLI flags newer Detox patches rely on (`-crash-report-mode`, requires **≥ 37**, see [detox-patches.md](../../ci-workflows/detox-patches.md)) and fail at spawn rather than at test time. When a patch or e2e step breaks only on your host, update the toolchain first — don't reach for a runtime capability probe as the default fix.

**JDK 21+ on `PATH`** for `yarn tests:emulator:start`: `firebase-tools` refuses older Java (`firebase-tools no longer supports Java version before 21`). Same host fix as [`yarn lint:android` § needs JDK 21+](../commands/native.md#android-java-format).

<a id="apple-host-toolchain-local"></a>

### Apple host toolchain (local)

Align the Mac with [iOS CI workflows § Apple CI toolchain](../../ci-workflows/ios.md#apple-ci-toolchain-xcode-27) and [test app dependency pins](../test-app-dependency-pins.md#current-pins):

| Expectation | Local default |
| --- | --- |
| **Xcode** | **27** stable (beta fails CI gate; match `xcodebuild -version` major to CI) |
| **iOS Simulator runtime** | **`iOS 27.0`** — export `RNFB_IOS_SIM_RUNTIME` if your install uses a different label; `yarn tests:e2e:setup-ios-sims` creates devices on that runtime |
| **Simulator device type** | **`iPhone 17`** (serial device and slot base). If the runtime does not support it (`simctl create` fails `Incompatible device`), export `RNFB_IOS_BASE_SIMULATOR` to a device type that runtime lists as supported, for setup and the Detox run alike |
| **`xcbeautify`** | Required on `PATH`: Detox iOS `build` pipes `xcodebuild` through it (`xcbeautify: command not found` otherwise). CI version/install: [iOS CI § pinned Homebrew utilities](../../ci-workflows/ios/release-and-tooling.md#pinned-homebrew-utilities) |
| **Simulator UI** | **Device Hub** from the selected Xcode bundle (`…/Applications/DeviceHub.app`). Do not use `open -a Simulator` / `open -a Device Hub` for CI-parity boot paths — see [iOS CI § simulator reliability](../../ci-workflows/ios.md#simulator-reliability) |
| **Mobile e2e fixtures** | **RN 0.88.0-rc.3**, **Expo 58** (`test-expo/`), same RN line in `tests/` / `test-rn-bare/` — test-fixture pins only; do not document higher consumer Xcode/RN floors than product metadata |

**iOS 26.5** simulators or hosts are **runtime-differential context only** (e.g. Metro hostname quirks in [iOS CI § issue 5](../../ci-workflows/ios/orchestration-launch.md#5-metro-unresponsive-at-launch--waitforactive-hang-active-app)). They do **not** replace **iOS 27** for UIScene launch-smoke gates or Xcode 27 closure — [local Tart lab § not proof](../local-ios-e2e-reproduction.md#ios-26-5-not-proof).

<a id="ios-physical-device-signing"></a>

**Physical iOS device builds need the Invertase Apple team.** `tests/ios/testing.xcodeproj` uses automatic signing with `DEVELOPMENT_TEAM = YYX2P3XVJ7` and paid-team entitlements (push, Sign in with Apple, associated domains, keychain group), so a device build on a host without that team fails with `No Account for Team "YYX2P3XVJ7"` / `No profiles for 'io.invertase.testing' were found`. Simulators are unaffected. Options: add an Apple ID that belongs to team `YYX2P3XVJ7` in Xcode → Settings → Accounts, or apply a local-only, never-committed bundle-id/team override (needs a matching `GoogleService-Info.plist` and stripped entitlements). Physical-device runs: [agent command policy § physical-device runs](../commands/core.md#physical-device-runs).

**Tart VM lab** (`scripts/tart/`) is [temporarily suspended](../local-ios-e2e-reproduction.md#status-suspended); use this runbook, not `run-ephemeral.sh`, for contributor e2e.
