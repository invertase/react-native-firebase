---
type: Reference
title: 'E2e: rules'
description: 'Canonical e2e command rules (packager, emulators, rebuild, coverage), test-app native modules, infrastructure change bar, and what not to do.'
tags: [testing, e2e, rules]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: rules

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Rules

1. **Packager** (background):

```bash
# iOS / Android
yarn tests:packager:jet

# macOS (Metro from tests-macos/, shared JS harness under tests/)
yarn tests:macos:packager:jet
```

Do **not** use the mobile packager for macOS Jet (or vice versa): each app has its own Metro project root after the `tests-macos/` split.

<a id="backgrounding-long-running-services"></a>

**Backgrounding (agents):** a trailing `&` inside a single shell call does **not** survive that call returning — the command prints a PID and the process is gone (observed twice with `yarn tests:macos:packager:jet`: one `watchman watch-del` line in the log, nothing listening on `:8081`). Start the packager as a properly backgrounded long-running job instead. The packager script **exits 0 after daemonizing Metro**, so a *completed* job is the success case, not a crash — confirm with the `/status` check in [services ready](preflight.md#2-services-ready) rather than restarting it.

2. **Emulators** (background, always):

```bash
yarn tests:emulator:start
```

3. **Rebuild when needed**
   - **Before any native `:build`:** [install / patch / fmt gate](../commands/native-build-gate.md#install-patch-fmt-gate-blocking) — root `yarn` exit 0 + fmt podspec **≥ 12.1.0**. Missing this gate → Apple Clang 21 consteval failures on unpatched fmt **11.0.2**.
   - Native changed → `yarn tests:ios:build` / `yarn tests:android:build` before e2e. macOS uses firebase-js-sdk only — no native rebuild.
   - **Apple `:build` compiles only.** `yarn tests:ios:build` / `yarn tests:macos:build` do not run CocoaPods. Full e2e / test process **requires** `yarn tests:ios:pod:install` or `yarn tests:macos:pod:install` as a **separate prior step** before the matching `:build` (after codegen / podspec / native Apple changes, and in [slot lifecycle](environment.md#slot-lifecycle) / `run-full-tests.sh` / CI). A bare `:build` without pod install is allowed when pods are already installed and you only need a compile.
   - **Committed codegen / generated native artifacts count as native** — any change under `packages/*/ios/generated/**` or `packages/*/android/**/generated/**` (including wipe-then-regen orphan deletions), or TurboModule **codegen / spec / podspec / native shell**, is a native change: rebuild + [platform coverage](gates.md#platform-coverage-gate-blocking) e2e on iOS and Android. **`yarn codegen:verify` is not a substitute** for `:test-cover` ([change authoring § forbidden shortcuts](../authoring/gates.md#forbidden-shortcuts)).
   - `packages/*/lib/**` changed → **`yarn lerna:prepare` must run to completion (exit 0) before anything else** — Metro serves `dist/module/**`, not `lib/**`. See [prepare completion gate](preflight.md#prepare-completion-gate-blocking) and [agent command policy § prepare must finish first](../commands/core.md#prepare-must-finish-first). After prepare finishes, restart the **matching** packager when Metro was already running ([packager reset-cache](recovery.md#packager-reset-cache-eaddrinuse)).
   - TurboModule **codegen / spec / podspec / native shell** changed → same as native changed, plus regen codegen ([agent command policy § TurboModule codegen](../commands/native.md#turbomodule-codegen); wipe-then-regen [NewArch-AD-22](../../new-architecture/decisions/codegen-and-toolchain.md#newarch-ad-22--codegen-is-wipe-then-regen-on-the-configured-outputpath--accepted)) when specs changed; if app loads with Metro redbox `Requiring unknown module "undefined"`, see [TurboModule stale toolchain](platform-troubleshooting.md#turbomodule-stale-toolchain-blocking).
   - **JS bundle (debug):** all platforms (iOS, Android, macOS) load JS from Metro; only **release** builds pre-bundle/embed JS. `lib/**` edits alone do not require `:build` — use the [prepare completion gate](preflight.md#prepare-completion-gate-blocking) and Metro restart above.
   - **TS coverage:** run `:build` before `:test-cover` on iOS/Android so Istanbul + patched test-runner coverage instrumentation is in the debug native app (bundle still from Metro). After test-runner patch changes, restart the packager with `yarn tests:packager:jet-reset-cache` ([packager reset-cache](recovery.md#packager-reset-cache-eaddrinuse)).

4. **Always run with coverage:**

```bash
yarn tests:ios:test-cover
yarn tests:android:test-cover
yarn tests:macos:test-cover
```

Clean `:build` + `:test-cover` each time — not reuse variants.

5. **Report locations** — [Coverage design](../coverage-design.md). Android CI also runs `yarn tests:android:unit` (JVM) before Detox; post-e2e produces merged **`jacocoTestReport`** (unit + e2e) — details there, not duplicated here.

6. **One e2e at a time (default)** — never overlap `:test-cover` runs on one host unless each run uses a distinct port/device slot via [configurable e2e environment](environment.md#configurable-e2e-environment). Serial runs share Metro `:8081` and the test-runner WebSocket port (default **8090**); parallel runs race on coverage/device/emulator state without slotted env. Every run starts after [clean pre-flight](preflight.md#pre-flight-is-the-host-clear-to-start). Log triage for port/orchestration markers: [test-runner host orchestration](run-loop.md#test-runner-host-orchestration-log-triage-only).

7. **No source edits during e2e** — wait/cancel cleanly before editing `packages/**`, `tests/**`, or bundle-affecting OKF docs. Saves can hot reload/rebundle and invalidate tests/coverage.

<a id="test-app-native-modules"></a>

## Test-app native modules (do not conflate)

Coverage flush is **package-owned**. Test-app modules are **integration probes only** — do not call them for flush.

| Module | Kind | Purpose | Owner |
| --- | --- | --- | --- |
| `Coverage` (`react-native-coverage`) | Package TurboModule | `flush()` from Jet `after` only | [coverage design § react-native-coverage](../code-coverage/test-app-modules.md#react-native-coverage) |
| `NativeRNFBTesting` | Test-app TurboModule | E2e probes (e.g. `completesNonFCMRemoteNotification`) | **this section** |
| `RNFBTestingMessaging` | Test-app `RCTBridgeModule` | iOS messaging delegate probe (`messagingPreservesExistingDelegate`) | **this section** |

**`NativeRNFBTesting` (this section)**

- **Spec:** `tests/specs/NativeRNFBTesting.ts`
- **iOS:** `tests/ios/testing/RNFBTestingTurboModule.{h,mm}`
- **Android:** `tests/android/app/src/main/java/com/invertase/testing/NativeRNFBTesting.kt` — unsupported methods **resolve `false`**
- **JS:** `getRNFBTesting()` in `packages/app/e2e/helpers.js` via `TurboModuleRegistry.get('NativeRNFBTesting')`
- **Probes:** `completesNonFCMRemoteNotification` (iOS); `serializeMessagingUserInfo` (iOS — `RNFBMessagingSerializer`); `messagingStoreSupportsDisabledStorage` (Android). Cross-platform methods resolve `false` / empty map on the unsupported platform. iOS `messagingPreservesExistingDelegate` lives on `RNFBTestingMessaging` (below), not this TurboModule.
- Production packages must **not** ship this TurboModule (test-app only).

**`RNFBTestingMessaging` (this section)**

- **iOS:** `tests/ios/testing/RNFBTestingMessagingModule.m` — `NativeModules.RNFBTestingMessaging.messagingPreservesExistingDelegate()`
- Standalone so the coverage TurboModule stays product-neutral ([coverage design § react-native-coverage](../code-coverage/test-app-modules.md#react-native-coverage)).

**Probe hits in native coverage:** Messaging e2e `getRNFBTesting().completesNonFCMRemoteNotification()`, `getRNFBTesting().serializeMessagingUserInfo(...)`, and `NativeModules.RNFBTestingMessaging.messagingPreservesExistingDelegate()` exercise product sources (for example `RNFBMessaging+AppDelegate.m` non-FCM `completionHandler`, `RNFBMessagingSerializer.m`). Android e2e `getRNFBTesting().messagingStoreSupportsDisabledStorage()` exercises `ReactNativeFirebaseMessagingStoreImpl` disabled-storage paths. After iOS `:test-cover` and `yarn tests:ios:test:process-coverage`, iOS probe lines appear as hits in `coverage/ios-native/lcov.info` (Android probe hits land in Jacoco). Record them in the [coverage evidence package](../code-coverage/policy.md#coverage-evidence-package); passing probes are not a substitute for that artifact. Test-app vs library codegen (not committed; wipe derived `tests/ios/build/generated/ios`; gitignore `tests/ios/Package.swift` and sibling app dumps): [NewArch-AD-5](../../new-architecture/decisions/codegen-and-toolchain.md#newarch-ad-5--commit-generated-code--accepted).

<a id="e2e-infrastructure-change-bar"></a>

## E2e infrastructure change bar

Permanent e2e-harness / runbook / host-script changes need **reproduced causation**, not a guessed flag.

| Term | Meaning |
| --- | --- |
| **Negative test** | With the change **absent**, the failure mode **reproduces reliably** (same command, same log signature). |
| **Positive test** | With the change **present**, that failure is gone (or gated). |
| **Non-slot test** | Unslotted serial defaults still work (`:8081` / `:8090` / `:8080`…, `TestingAVD`, `iPhone 17`, `io.invertase.testing`). |

Also required: **one owner** — behavior lives in the canonical `yarn tests:*` command in this doc, not a parallel helper lifecycle.

Unproven “maybe flake” ideas go on the **ephemeral work queue** only. Do not land them in product until they pass this bar. Do not change native **build settings** (for example Swift explicit modules) to paper over host races — e2e `:build` must stay representative of a real app build.

### What not to do

- Do not invoke the test runner (Jet), Detox, Metro, or emulators except through repo-root `yarn tests:*` commands in this doc — see [agent rule](../running-e2e.md#agent-rule-read-first).
- Do not run `:test-cover`, `:build`, Metro restart, or pre-flight while **`yarn` / `yarn lerna:prepare` is still in progress** — wait for exit 0 first ([prepare completion gate](preflight.md#prepare-completion-gate-blocking)).
- Do not run native `:build` until [install / patch / fmt gate](../commands/native-build-gate.md#install-patch-fmt-gate-blocking) is satisfied (fmt **≥ 12.1.0**).
- Do not background `:test-cover` and poll `pgrep`, `detox`, or process names for **completion**. Do poll the **tee log** for [startup-fail markers](startup-fail-fast.md#startup-fail-fast-poll) (immediately, then ~5s for ~60s). Do not wait the full `launchApp` timeout after a marker.
- Do not use `:test-cover-reuse`, `:test-cover-and-process`, or `:test-reuse` when measuring coverage or closing review gates.
- Do not use `:8090` listening as “e2e still running” without the platform active signal above.
- Do not start unslotted iOS/Android/macOS `:test-cover` concurrently on one host (same Metro/Jet/emulator defaults). Slotted cross-platform concurrency only per [parallel e2e topology](environment.md#parallel-e2e-topology).
- Do not edit source while a tee'd run is still in progress.
- Do not passively tail tee output when progress markers stop — follow [stalled run detection](recovery.md#stalled-run-detection).
- Do not run **full** harness (`require.context`, all modules) for **unit-focused**/**area-focused** tier — match [harness to tier](preflight.md#3-harness-matches-validation-tier).
- Do not run `.github/workflows/scripts/boot-simulator.sh`, `simctl shutdown all`, or `kill -9` on `:8090` or Metro `:8081` as prep. `boot-simulator.sh` is CI-only or internal to iOS test-runner retry.
- Do not wait out Android `:test-cover` FAIL + Jest `did not exit` — kill hung PIDs ([Android Detox launch ANR](platform-troubleshooting.md#android-detox-launch-anr-abi-mismatch)). Do not treat that ANR/ABI log as an AsyncStorage product failure.
