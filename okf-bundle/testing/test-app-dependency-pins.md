---
type: Reference
title: Test app dependency pins
description: Intentional version locks for the mobile (tests/) and macOS (tests-macos/) e2e apps plus the Expo example / iOS link closer and RN CLI compile fixture; codegen resolves from tests/.
tags: [testing, dependencies, react-native-macos, cli, pins, dependabot]
timestamp: 2026-12-04T00:00:00Z
---

# Test app dependency pins

Canonical owner for **intentional** version locks on the e2e apps (`tests/` mobile, `tests-macos/` macOS), the Expo example / documented-path iOS link closer (`test-expo/`), the RN CLI compile fixture (`test-rn-bare/`), and how the RN/codegen toolchain is selected. Do not “helpfully” bump these via Dependabot merges or drive-by upgrades without coordinating the affected app (and codegen when mobile moves).

Codegen determinism: [NewArch-AD-20](../new-architecture/decisions/codegen-and-toolchain.md#newarch-ad-20--pin-the-rncodegen-toolchain-rn-bumps-are-coordinated-breaking-changes--accepted).

**Apple CI / local e2e alignment:** dedicated iOS jobs require **Xcode 27** (stable) and default simulator runtime **`iOS 27.0`** ([iOS CI workflows § Apple CI toolchain](../ci-workflows/ios.md#apple-ci-toolchain-xcode-27)); local hosts should match [running e2e § Apple host toolchain](e2e/prerequisites.md#apple-host-toolchain-local). These pins are **test-fixture only** — do not raise RNFB consumer deployment or Xcode floors in product metadata when documenting them.

<a id="dual-app-model"></a>

## Workspace e2e apps, Expo example, and fixtures

| App | Role | RN pin |
|-----|------|--------|
| **`tests/`** | iOS + Android Detox e2e; **codegen / `codegen:verify` toolchain** | **Owns** the mobile line: `tests/package.json` (`react-native` + CLI / `@react-native/*`) |
| **`tests-macos/`** | macOS Jet e2e (firebase-js-sdk harness; shared JS under `tests/`) | Independent: `tests-macos/package.json` (`react-native` + `react-native-macos`) |
| **`test-expo/`** | User-facing Expo example (Expo Router, one route per included inventory package) **and** Expo CNG iOS **link** closer (not Detox). Closer: `yarn test-expo:ios:link` (build-only; does not launch). Native `RNFB*` discovery: [iOS SPM § Expo precompiled linkage repair](../ios-spm-native-imports.md#expo-precompiled-module-linkage-repair) | Tracks the **mobile** line (`test-expo/package.json`; same `react-native` / `react`) |
| **`test-rn-bare/`** | Vanilla RN CLI JS+iOS **compile** fixture (not Detox, not an example app). GitHub #8883 closer: `yarn test-rn-bare:ios:build` | Tracks the **mobile** line (`test-rn-bare/package.json`; same RN / CLI / `@react-native/*` as `tests/`) |

**macOS no longer forces the mobile RN line.** `react-native-macos` only constrains `tests-macos/`. Mobile may advance independently once that workspace is bumped (see [When pins may move](#when-pins-may-move)). `test-expo/` and `test-rn-bare/` are **not** a third RN line.

Root `package.json` must **not** use blanket `resolutions` for `react-native`, `@react-native/codegen`, or `@react-native-community/cli` — `tests/` and `tests-macos/` pin independently. Codegen scripts resolve the mobile toolchain from **`tests/`** via [`scripts/codegen-package.mjs`](../../scripts/codegen-package.mjs).

## Current pins

| Package | Pin | Where |
|---------|-----|--------|
| `react-native` (mobile) | **`0.88.0-rc.3`** | `tests/package.json`, `test-expo/package.json`, `test-rn-bare/package.json` |
| `react` (mobile) | **`19.3.0`** | `tests/package.json`, `test-expo/package.json`, `test-rn-bare/package.json` |
| `engines.node` (mobile fixtures) | **`^22.13.0`** | `tests/package.json`, `test-expo/package.json`, `test-rn-bare/package.json` |
| `@react-native-community/cli` (+ platform packages) | **`20.2.0`** | `tests/package.json`, `test-rn-bare/package.json` (and root `devDependencies` for tooling convenience) |
| `@react-native/babel-preset` / `@react-native/metro-config` | **`0.88.0-rc.3`** | `tests/package.json`, `test-rn-bare/package.json` |
| `@react-native/jest-preset` | **`0.88.0-rc.3`** | `tests/package.json` (and root `devDependencies` for Jest / toolchain lockstep with mobile RN) |
| `@react-native/codegen` | **`0.88.0-rc.3`** | Resolved with mobile `react-native` from `tests/` (no root resolution) |
| `expo` | **`58.0.0`** | `test-expo/package.json` |
| `expo-build-properties` / `expo-constants` / `expo-dev-client` / `expo-linking` | **`~58.0.9`** | `test-expo/package.json` |
| `expo-router` | **`~58.0.10`** | `test-expo/package.json` |
| `babel-preset-expo` | **`~58.0.6`** | `test-expo/package.json` |
| `react-native-gesture-handler` | **`~3.2.1`** | `test-expo/package.json` |
| `react-native-reanimated` / `react-native-worklets` | **`~4.7.0`** / **`0.13.0`** | `test-expo/package.json` (expo-router 58 peers) |
| `react-native-safe-area-context` | **`~5.9.1`** | `test-expo/package.json` |
| `react-native-screens` | **`~4.28.0`** | `test-expo/package.json` |
| `react-native` (macOS shell) | **`0.78.3`** | `tests-macos/package.json` |
| `react-native-macos` | **`0.78.6`** | `tests-macos/package.json` |
| macOS CLI band | **`15.1.3`** | `tests-macos/package.json` |
| `@react-native-async-storage/async-storage` (mobile) | **`^3.1.1`** | `tests/package.json` (iOS pod `AsyncStorage` 3.x; Android autolink) |
| `@react-native-async-storage/async-storage` (macOS) | **`^2.0.2`** | `tests-macos/package.json` |
| `@react-native-firebase/*` (e2e apps + `test-expo` + `test-rn-bare`) | **must match current lerna / package version** | `tests/package.json`, `tests-macos/package.json`, `test-expo/package.json`, and `test-rn-bare/package.json` — see [RNFB workspace pins](#rnfb-workspace-pins) |
| `@react-native-firebase/app-types` | **`6.7.2`** | both apps (legacy types package; not a workspace) |

**CLI rationale:** mobile CLI **`20.2.0`** matches the React Native **0.88.0-rc.3** community template (`@react-native-community/template@0.88.0-rc.3-ada64d0`; the bare `0.88.0-rc.3` tag is not that template). macOS keeps the **0.78** CLI band with `react-native-macos@0.78.6`. Never add a global resolution that would pull `tests-macos` onto the mobile line.

**fmt / Apple Clang:** RN **0.88.0-rc.3** ships fmt **12.1.0** upstream (no mobile `patch-package` fmt bump). macOS **0.78.3** still applies [`tests-macos/patches/react-native+0.78.3.patch`](../../tests-macos/patches/react-native+0.78.3.patch). Always verify via [install / patch / fmt gate](commands/native-build-gate.md#install-patch-fmt-gate-blocking).

**macOS deployment target (Xcode 27):** Xcode 27 rejects `MACOSX_DEPLOYMENT_TARGET` below **12.0**. `react-native-macos` **0.78.6** podspecs still declare macOS **11.0**, and `react_native_post_install` only clamps to that floor, so a Podfile `platform` bump alone is insufficient. [`tests-macos/macos/Podfile`](../../tests-macos/macos/Podfile) therefore sets `platform :macos, '12.0'` and, in `post_install` after `react_native_post_install`, raises every pod target (including `*_privacy` resource bundles and aggregate targets) whose `MACOSX_DEPLOYMENT_TARGET` is unset or below 12.0 to **12.0**. The app project already targets **12.0**. Test fixture only — RNFB consumer React Native, Xcode, and deployment floors are unchanged. Remove the override only when `react-native-macos` moves to a line whose podspecs declare ≥ **12.0**.

**iOS pods (mobile):** RN 0.88.0-rc.3 defaults `RCT_USE_PREBUILT_RNCORE` / `RCT_USE_RN_DEP` to **1** inside `use_react_native!` (unchanged from 0.86: on unless the env var is `0`). The e2e app sets both to **`0`** in [`tests/ios/Podfile`](../../tests/ios/Podfile) before requiring `react_native_pods` so third-party dynamic pods (`react-native-device-info`, `@invertase/react-native-apple-authentication`) link against source RNCore (`RCTEventEmitter`) under SPM-dynamic Firebase. That pin is **Issue 2** and stays on `tests/`. Vanilla RN CLI consumer compile (GitHub #8883) is `test-rn-bare/` plus `yarn test-rn-bare:ios:build` ([agent command policy](agent-command-policy.md)). Do **not** “fix” `test-rn-bare/` by flipping `tests/ios/Podfile`. RNFB podspec Clang / xcconfig order is **Issue 1** ([iOS RNCore podspec invariants](../ios-rncore-podspec.md)). Do not re-enable prebuilt RNCore for the e2e app without re-validating those third-party pods.

**Agent / Dependabot rule:** leave these pins alone unless the change is an intentional mobile-line (e2e + Expo example + RN CLI fixture) or macOS upgrade. Reject RN / codegen / CLI bumps that only “look green” for one app while breaking the other, a tracking fixture, or codegen verify.

## Dependabot ignore rules

[`.github/dependabot.yml`](../../.github/dependabot.yml) ignores the pins above so Dependabot stops opening PRs that can't merge on their own. The npm entry uses `allow: dependency-type: production`, so devDependencies (`@react-native/*`, `babel-preset-expo`) get no version updates and need no rule. Each rule moves with the coordinated bump in [When pins may move](#when-pins-may-move).

| Package | Ignored | Why |
|---------|---------|-----|
| `react-native`, `react-native-macos` | all | RN line moves with codegen regen (mobile) or as the `react-native` / `react-native-macos` pair plus patches (macOS). |
| `@react-native-community/cli*` | major, minor | CLI version matches the RN community template for that RN line. |
| `react` | all | Must equal the `react-native-renderer` bundled in `react-native`. On RN 0.88.0-rc.3, react 19.3.1 built but the `test-rn-bare` iOS launch smoke failed (`app window never became key`). |
| `expo`, `expo-*` | major, minor | Expo SDK line for `test-expo`. Patches inside the SDK are fine. |
| `react-native-worklets` | all | Exact expo-router peer. 0.13.1 failed `test-expo` on Android and iOS. |
| `react-native-reanimated`, `-gesture-handler`, `-safe-area-context`, `-screens` | major, minor | expo-router peer set. |
| `@react-native-async-storage/async-storage` | major | Dual pin, see [AsyncStorage](#asyncstorage-dual-pin--metro-singleton). |
| `json` (bundler) | major | json 3 drops `quirks_mode`, which CocoaPods still passes, so Pod Install fails. See the root `Gemfile`. |

## RNFB workspace pins

`tests/`, `tests-macos/`, `test-expo/`, and `test-rn-bare/` must declare every `@react-native-firebase/*` dependency (except `app-types`) at the **current lerna / package version** so Yarn **workspace-links** them (`workspace:packages/<pkg>`) instead of fetching published npm tarballs. `test-expo` and `test-rn-bare` use exact version strings, not `workspace:` protocol.

A stale pin (for example `26.3.0` while packages are `26.3.2`) resolves as `npm:26.3.0` and a fresh `yarn` downloads published tarballs. Metro may still remap JS to `packages/*`, so CI can look green while the lockfile is wrong. Hardened Yarn Install then fails YN0028.

The root `version` lifecycle runs [`scripts/version.js`](../../scripts/version.js) during `lerna version`. It deterministically updates `tests/package.json`, `tests-macos/package.json`, `test-expo/package.json`, and `test-rn-bare/package.json`, including each app's private `"version"` and every `@react-native-firebase/*` dependency except `app-types`. Keep that automation intact; `@react-native-firebase/app-types` remains independently pinned at `6.7.2` on the e2e apps.

## AsyncStorage (dual pin + Metro singleton)

Mobile `tests/` is on async-storage **3.x** (TurboModule `RNAsyncStorage`). macOS `tests-macos/` stays on **2.x** (`RNCAsyncStorage`). Dual pin is **app-level only**: `packages/app` does not declare async-storage. Package e2e (`packages/app/e2e/asyncStorage.e2e.js`) imports it; each test app Metro `extraNodeModules` supplies that app's pin.

**Risk on mobile:** a nested **2.x** copy under `packages/*/node_modules/` would let Metro hierarchical lookup load **2.x** JS against **3.x** native when bundling `packages/*/e2e`. Runtime symptom: `[@RNC/AsyncStorage]: NativeModule: AsyncStorage is null`. Pod / lockfile bumps in `tests/` alone do not fix that.

**Mitigation:** [`tests/metro.config.js`](../../tests/metro.config.js) force-resolves async-storage to the `tests/` **3.x** install and blocklists `packages/*/node_modules/@react-native-async-storage/**`. Keep that singleton even though `packages/app` no longer nests 2.x. Do not remove without re-validating mobile e2e from package e2e entrypoints.

## When pins may move

**Mobile (`tests/`) line** (`test-expo/` and `test-rn-bare/` track this; macOS stays on its pair):

1. Bump `tests/` `react-native` and matching `@react-native/*` / CLI band
2. Bump `test-rn-bare/package.json` to the same RN / CLI / `@react-native/*` in the **same change**
3. Bump `test-expo/package.json` `react-native` / `react` in the **same change** (Expo SDK is separate)
4. Regenerate codegen / rebuild native per [NewArch-AD-20](../new-architecture/decisions/codegen-and-toolchain.md#newarch-ad-20--pin-the-rncodegen-toolchain-rn-bumps-are-coordinated-breaking-changes--accepted) (`yarn codegen:all` → `scripts/codegen-package.mjs`). Codegen still resolves from **`tests/`** only.
5. Keep `tests-macos/` on the `react-native-macos`-compatible pair until that stack can move

**macOS (`tests-macos/`)**:

1. Move `react-native-macos` to a newer supported line
2. Update `tests-macos/` `react-native` (and patches) to match
3. Does **not** require a mobile RN bump

**Both** still follow CONTRIBUTING.md **Updating React Native** for any change that regenerates `packages/**/generated/**`.

## Related

- [Running e2e § Apple host toolchain](e2e/prerequisites.md#apple-host-toolchain-local) — local Xcode 27 + iOS 27.0 + Device Hub
- [iOS CI workflows § Apple CI toolchain](../ci-workflows/ios.md#apple-ci-toolchain-xcode-27) — GHA `xcode-27` gate
- [NewArch-AD-20](../new-architecture/decisions/codegen-and-toolchain.md#newarch-ad-20--pin-the-rncodegen-toolchain-rn-bumps-are-coordinated-breaking-changes--accepted) — codegen reproducibility / no floating toolchain
- [NewArch-AD-21](../new-architecture/decisions/codegen-and-toolchain.md#newarch-ad-21--interim-ios-resultt-alias-without-full-codegen-regen--superseded-exit-complete) — ResultT inject **retired** on mobile 0.86 (upstream emits `ResultT`)
- [Other CI — macOS e2e](../ci-workflows/other.md) — macOS pipeline (`tests-macos/`)
- [Agent command policy](agent-command-policy.md) — install / patch / fmt gate
- [`tests/package.json`](../../tests/package.json) / [`tests-macos/package.json`](../../tests-macos/package.json) / [`test-expo/package.json`](../../test-expo/package.json) / [`test-rn-bare/package.json`](../../test-rn-bare/package.json) — declared pins
- [`tests/metro.config.js`](../../tests/metro.config.js) — mobile async-storage singleton + nested blocklist
- [Local Tart lab](local-ios-e2e-reproduction.md) — suspended; not an alternate pin source
