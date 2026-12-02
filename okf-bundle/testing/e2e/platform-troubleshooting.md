---
type: Reference
title: 'E2e: platform troubleshooting'
description: 'Android emulator gray screen, Detox launch ANR / ABI mismatch, iOS Detox framework cache, and TurboModule stale toolchain.'
tags: [testing, e2e, android, ios, troubleshooting]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: platform troubleshooting

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

<a id="android-emulator-gray-screen--quick-boot-blocking"></a>

### Android emulator gray screen / Quick Boot (blocking)

Detox's default emulator launch **restores the AVD Quick Boot snapshot** unless told otherwise. On `TestingAVD` that can leave the device **`offline` on a gray screen** — `adb devices` shows `emulator-XXXX offline` and Detox hangs on `wait-for-device`.

**Root cause:** warm boot paths — Quick Boot snapshot restore on Detox launch, and (pre-fix) `adb reboot` on Jet retry — skip a full cold boot.

**Fix (committed):** [`tests/.detoxrc.js`](../../../tests/.detoxrc.js) sets `bootArgs: '-no-snapshot-load -no-snapshot-save'` on the `TestingAVD` device. Jet retry in [`tests/e2e/firebase.test.js`](../../../tests/e2e/firebase.test.js) cold-restarts the same emulator (kill + relaunch with the same args) instead of `adb reboot`.

**Detect:**

```bash
adb devices -l   # emulator-XXXX offline
pgrep -fl "$(node -e "console.log(require('./tests/e2e/androidAdbRange').qemuAvdPgrepPattern('TestingAVD'))")"
rg 'SPAWN_CMD.*@TestingAVD' /tmp/rnfb-e2e-android.log   # no -no-snapshot-load → stale runbook / config
```

**Recovery before `:test-cover`:**

```bash
# Frees the emulator this checkout's run recorded (or one a recorded process spawned):
# adb -s <serial> emu kill once emu avd name matches, plus a signal to that exact qemu
# pid. Never a kill by AVD name; never restarts the shared adb server.
yarn tests:e2e:release --platform=android --devices
yarn tests:e2e:check --platform=android   # must exit 0
# If gray screen persists after cold-boot config, wipe Quick Boot snapshots:
# rm -rf ~/.android/avd/TestingAVD.avd/snapshots
```

`adb kill-server` disconnects every owner's emulators; run it only at explicit user direction ([manual machine wipe](preflight-host-clear.md#manual-machine-wipe)).

Then rerun [pre-flight](preflight.md#pre-flight-is-the-host-clear-to-start) and `yarn tests:android:test-cover`. Cold boot adds ~30–60s to the first Android launch vs Quick Boot — expected.

**Local settle/load stays skipped** (not CI). Serial local runs log `android-ready: skipping settle/load (not CI)` then `launchApp complete`. Forcing local settle/load without that bar can fail in ~3s with Fabric `ReactContext is null!` while Metro prefetch succeeds.

**Android `detoxEnableSynchronization` must be `0`.** Detox native `LaunchArgs.shouldDisableSynchronization()` is `enableSynchronization.equals("0")`. Passing `'NO'` still registers Fabric idling resources (`FabricDetoxIdlingResourceFactoryStrategy` → `getCurrentReactContextSafe`). Negative: `am instrument … -e detoxEnableSynchronization NO` then `ReactContext is null!` at that factory. Positive: launch args `'0'` so idling is not installed before RN has a context. `ReactContext is null` is also retryable at launch/Jet level. After FAIL, Detox Jest `forceExit: true` plus killing the yarn/jet process tree so `:test-cover` cannot hang on open handles.

If Detox launches then ANRs (~6s) with logcat ABI mismatch, that is **not** this path — [Android Detox launch ANR](#android-detox-launch-anr-abi-mismatch).

<a id="android-detox-launch-anr-abi-mismatch"></a>

### Android Detox launch ANR / ABI mismatch

Sibling of [gray screen / Quick Boot](#android-emulator-gray-screen--quick-boot-blocking) — different failure. Offline-emulator / Quick Boot snapshot recovery does **not** cover this path. Do **not** treat this as an AsyncStorage product failure (`NativeModule: AsyncStorage is null` is a Metro singleton issue — [pins § AsyncStorage](../test-app-dependency-pins.md#asyncstorage-dual-pin--metro-singleton)).

**Detect:** `yarn tests:android:test-cover` Detox `am instrument` starts `com.invertase.testing`; ActivityManager **ANR ~6s**; instrumentation crashes. Logcat: `Package uses different ABI(s) than its instrumentation` (app `arm64-v8a`, test apk `null`). After FAIL, Jest prints `did not exit` and `:test-cover` **hangs until killed**. Metro Android bundle may still be HTTP 200.

**Recovery:**

1. Stop this run's hung `:test-cover` — the run will **not** self-exit. Stop the Shell that started it (or `kill` its exact pid). Do not `pkill -f` by command line: that matches other worktrees' runs.

2. Then the same scoped teardown as gray-screen (emulator kill only — **not** snapshot wipe):

```bash
yarn tests:e2e:release --platform=android --devices
yarn tests:e2e:check --platform=android   # must exit 0
```

3. Re-run [pre-flight](preflight.md#pre-flight-is-the-host-clear-to-start) and `yarn tests:android:test-cover`.

### iOS Detox framework cache

Detox injects a prebuilt **`Detox.framework`** and XCUITest runner from a versioned cache under **`~/Library/Detox/ios/`** (hashed by Xcode version). iOS `:test-cover` / `:build` **fail before any test runs** if that cache is missing or stale (common after Xcode upgrade, first checkout, or a failed Detox postinstall).

**Detect (from a failed iOS run log):**

```bash
rg 'Detox\.framework could not be found' /tmp/rnfb-e2e-ios.log
```

Typical error (Detox prints the fix inline):

```text
DetoxRuntimeError: .../Library/Detox/ios/framework/<hash>/Detox.framework could not be found,
this means either you changed a version of Xcode or Detox postinstall script was unsuccessful.
To attempt a fix try running 'detox clean-framework-cache && detox build-framework-cache'
```

**Detect (proactive, before `:test-cover`):**

```bash
test -d ~/Library/Detox/ios/framework/*/Detox.framework && echo "Detox framework cache: OK" || echo "Detox framework cache: MISSING"
```

**Fix (canonical — repo root):**

```bash
yarn tests:ios:detox-framework-cache:rebuild
```

This runs Detox's `rebuild-framework-cache` (clean + build of both the injected Detox library and the XCUITest runner) from the `tests/` workspace. Expect ~10–30s on a warm machine; first build after Xcode change may take longer.

**Verify cache present after rebuild:**

```bash
ls ~/Library/Detox/ios/framework/*/Detox.framework
ls ~/Library/Detox/ios/xcuitest-runner/*/
```

Then resume the iOS order in [Typical loop](narrowing.md#typical-loop).

CI restores the same tree from `~/Library/Detox/ios` keyed by Xcode version ([iOS workflow § Detox Framework Cache Restore](../../ci-workflows/ios.md)). Local developers must rebuild when the cache is missing — it is not committed to git.

<a id="turbomodule-stale-toolchain-blocking"></a>

### TurboModule migration — stale JS/native toolchain (blocking)

During TurboModule work, three different **`undefined`** / load failures are easy to confuse:

| Symptom | Likely cause | Fix (escalate in order) |
| --- | --- | --- |
| `this.native.isFoo` is **`undefined`** in JS | Spec/native **constants** chain incomplete (`getConstants`, `getTypedExportedConstants`, iOS typed constants) | [NewArch-AD-15](../../new-architecture/architecture-decisions.md#newarch-ad-15--constant-memoization-scope-static-only--accepted); spec must declare `getConstants` when JS reads native constants |
| Android `Proxy target must be an Object` | JNI not linked / **stale autolinking cache** | Delete `tests/android/build/generated/autolinking/autolinking.json` + `*.sha`, `:build` |
| Metro redbox **`Requiring unknown module "undefined"`** at app load | **Stale Metro and/or partial native refresh** after codegen / `lib/**` / podspec changes | Steps below; then [full refresh](#turbomodule-full-toolchain-refresh) if needed |

**Detect:** app redbox before `Jet client connected`; `curl` of `index.bundle` may still return 200 — that does **not** rule out staleness.

**Routine fix** (try first after codegen, podspec, or `packages/*/lib/**` edits):

1. [Prepare completion gate](preflight.md#prepare-completion-gate-blocking) — `yarn lerna:prepare` exit 0.
2. Regenerate codegen if specs changed — [agent command policy § TurboModule codegen](../commands/native.md#turbomodule-codegen) (wipe configured `outputPath`, then package `android:codegen` / `ios:codegen`).
3. **`yarn tests:<platform>:build`** — iOS and macOS **compile only**. Full e2e / test process **requires** `yarn tests:ios:pod:install` / `yarn tests:macos:pod:install` as a **separate prior step** before the matching `:build` (after codegen / podspec / native Apple changes). A bare `:build` without pod install is allowed when pods are already installed and you only need a compile. Android `:build` does not use CocoaPods.
4. Matching packager reset-cache (Metro was running during the edits) — [packager reset-cache](recovery.md#packager-reset-cache-eaddrinuse).
5. [Pre-flight](preflight.md#pre-flight-is-the-host-clear-to-start) → **`yarn tests:<platform>:test-cover`**.

<a id="turbomodule-full-toolchain-refresh"></a>

**Full toolchain refresh** — when the routine fix still shows `Requiring unknown module "undefined"` or you wiped `node_modules` mid-migration:

1. [Pre-flight recovery](recovery.md#pre-flight-recovery) — stop Metro, Jet, Detox; scoped sim/AVD release via `yarn tests:e2e:release --devices` when needed.
2. Remove **all** `node_modules` (repo root, `tests/`, and under `packages/*` if present).
3. **`yarn`** at repo root (wait for exit 0 — includes `lerna:prepare`, root Gemfile gems via `yarn ruby:install`, and patches).
4. Confirm [install / patch / fmt gate](../commands/native-build-gate.md#install-patch-fmt-gate-blocking) (fmt **≥ 12.1.0**) before any native `:build`.
5. Regenerate **all** touched packages' codegen from `tests/` ([agent command policy § TurboModule codegen](../commands/native.md#turbomodule-codegen)).
6. **iOS/macOS:** `yarn tests:<platform>:pod:install` then `yarn tests:<platform>:build` as two commands (`:build` compiles only). Required after codegen / podspec / native Apple changes. A bare `:build` is allowed when pods are already installed. Android skips `pod:install`.
7. Matching packager reset-cache ([packager reset-cache](recovery.md#packager-reset-cache-eaddrinuse)) → pre-flight → `:test-cover`.

Do **not** treat this redbox as a missing TurboModule registration until the refresh sequence has been run once on a clean tree.
