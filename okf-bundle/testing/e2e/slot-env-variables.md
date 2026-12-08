---
type: Reference
title: 'E2e: slot environment variables'
description: 'Reference table of every RNFB e2e port, device, and timeout environment variable.'
tags: [testing, e2e, slots, environment]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: slot environment variables

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

| Variable | Purpose |
| --- | --- |
| `RCT_METRO_PORT`, `RNFB_METRO_PORT` | Metro bundler **listen** port for this process. Slotted: matches the **active** platform×slot (`export-slot-env`), e.g. ios slot 0 = **12107**, android slot 0 = **12007** — never reuse android’s port for iOS |
| `RNFB_{ANDROID,IOS,MACOS}_METRO_PORT` | Per-platform Metro port (in-app / host selection via self-detection). Formula + slot-0 worked example: [e2e parallel design § Metro](../e2e-parallel-design.md#metro-per-worktree-and-per-slot) |
| `JET_REMOTE_PORT`, `JET_METRO_PORT` | Process-local Jet / Metro hints (global fallback) |
| `RNFB_{ANDROID,IOS,MACOS}_JET_PORT` | Per-platform Jet WebSocket port |
| `RNFB_{ANDROID,IOS,MACOS}_JET_CONTROL_PORT` | Per-platform Jet HTTP control (preferred); `RNFB_JET_CONTROL_PORT` remains a process-local fallback |
| `RNFB_JET_CONTROL_PORT` | Process-local Jet HTTP control plane fallback (default `JET_REMOTE_PORT + 1`) |
| `RNFB_{ANDROID,IOS,MACOS}_EMULATOR_{FIRESTORE,AUTH,DATABASE,FUNCTIONS,STORAGE,HUB,LOGGING}_PORT` | Per-platform Firebase emulator suite (in-app + host). `yarn tests:emulator:start` also derives Firestore `websocketPort` / Eventarc / Tasks from the firestore port |
| `RNFB_DETOX_ANDROID_CONFIG`, `RNFB_DETOX_IOS_CONFIG` | Detox configuration name (e.g. `android.emu.debug.slot0`, `ios.sim.debug.slot1`). Honoured on **slotted** runs only: serial `yarn tests:*` (no `RNFB_E2E_SLOT` / `RNFB_E2E_HOST_SLOT`) unsets these and the device overrides via `e2e_sanitize_serial_env`, so e.g. `RNFB_DETOX_ANDROID_CONFIG=android.att.debug` is silently ignored and serial always targets `TestingAVD` / `iPhone 17` |
| `RNFB_DETOX_STATUS_QUERY_TIMEOUT_MS`, `RNFB_DETOX_LOGIN_TIMEOUT_MS`, `RNFB_DETOX_DEBUG_SYNCHRONIZATION_MS`, `RNFB_LAUNCH_APP_TIMEOUT_MS`, `RNFB_LAUNCH_APP_RELEASE_TIMEOUT_MS`, `RNFB_LAUNCH_APP_MAX_ATTEMPTS` | Load-latency knobs. **Defaults live in** [`tests/e2e/detoxLatencyPolicy.js`](../../../tests/e2e/detoxLatencyPolicy.js). Detox Login / CurrentStatus floors also require the yarn patch ([detox-patches](../../ci-workflows/detox-patches.md)). Do not copy timeout numbers elsewhere |
| `RNFB_ANDROID_ADB_INSTALL_TIMEOUT_MS` | Android Detox `pm install` spawn timeout (policy default **300000ms**). **Defaults live in** [`tests/e2e/detoxLatencyPolicy.js`](../../../tests/e2e/detoxLatencyPolicy.js). Detox `ADB.js` patch hardcodes the same value at yarn apply time — env override does not reach Detox without patch regen ([detox-patches](../../ci-workflows/detox-patches.md)) |
| `RNFB_JET_AWAIT_EXIT_STALL_MS` | After `launch-ready`, abort if Jet has not exited within this window (policy default **1200000ms**). Stall sets `retryableAtJetLevel` so Jet **attempt 2** (+ iOS sim reboot) runs once. Log state `stall-kill-jet`. **Defaults live in** [`tests/e2e/detoxLatencyPolicy.js`](../../../tests/e2e/detoxLatencyPolicy.js) |
| `RNFB_JET_FIRST_PROGRESS_MS` | iOS only (off on Android and macOS). After `launch-ready`, abort if Jet output has no test progress (`Jet tests on ios` title or a numbered failure) within this window (policy default **300000ms**; healthy cells print the title within seconds). Same retryable stall as `RNFB_JET_AWAIT_EXIT_STALL_MS`. **Defaults live in** [`tests/e2e/detoxLatencyPolicy.js`](../../../tests/e2e/detoxLatencyPolicy.js) |
| `RNFB_E2E_SLOT` | Slot index for orchestration / AVD / sim naming. Set by `export-slot-env` — [slot index](environment.md#e2e-slot-index) |
| `GRADLE_USER_HOME` | Optional host setup only. Leave unset for the Gradle default (`~/.gradle`); slotted `export-slot-env` does not set or isolate it. If the host does not default to `$HOME/.gradle`, you may set `GRADLE_USER_HOME=$HOME/.gradle` — not a per-slot override |
| `RNFB_E2E_PLATFORM` | Optional orchestration label only — **not** used for port selection (prefer unset in slotted multi-platform launches) |
| `RNFB_ANDROID_AVD`, `RNFB_IOS_SIMULATOR`, `RNFB_ANDROID_EMULATOR_BOOT_ARGS` | Device selection overrides. Slotted helpers set `TestingAVD-{n}` / exact `RN E2E iOS slot-{n}` (including `n=0`; patched Detox reuses that iOS base or fails when registry-taken, see [iOS slot simulators](slot-devices.md#ios-slot-simulators)); serial defaults stay `TestingAVD` / `iPhone 17`. `RNFB_ANDROID_EMULATOR_BOOT_ARGS` is snapshot flags only — never include `-port` |
| `RNFB_ANDROID_CONSOLE_PORT`, `ANDROID_SERIAL` | Android qemu console port and adb serial. **Serial** `e2e_sanitize_serial_env` pins `5554` / `emulator-5554` (`TestingAVD`). **Slotted** helpers pin `5556+2×slot` / `emulator-${port}` (adb-safe **[5554, 5584]**, skipping 5554 so unslotted `emulator-5554` can coexist). Detox patch uses this instead of FreePortFinder 10000–20000 |
| `RNFB_MACOS_PRODUCT_NAME` | macOS `PRODUCT_NAME` / process name (default `io.invertase.testing`). Required distinct per concurrent macOS slot. Slotted helpers set `io.invertase.testing.s<slot>`; override via `RNFB_MACOS_PRODUCT_NAME_OVERRIDE` |
| `RNFB_MACOS_BUNDLE_IDENTIFIER` | macOS `CFBundleIdentifier` (default derived from product name). Metro `app=` follows this. Slotted override: `RNFB_MACOS_BUNDLE_IDENTIFIER_OVERRIDE` |
| `ORG_GRADLE_PROJECT_reactNativeDevServerPort` | Android Gradle Metro port baked into the APK's `react_native_dev_server_port` resource at build time. **Set automatically** by `yarn tests:android:build` (`RNFB_ANDROID_METRO_PORT` → `RCT_METRO_PORT` → `RNFB_METRO_PORT` → `JET_METRO_PORT` → `8081`) — only export it yourself when building Android outside that script (e.g. `detox build` invoked directly). Detox's `reversePorts` (`tests/.detoxrc.js`) already forwards the same slotted Metro port; this var makes the APK actually _ask_ for that port. `yarn tests:android:test-cover` asserts that baked integer matches the active Metro port after `e2e_sanitize_serial_env` (serial **8081**, slotted `RNFB_ANDROID_METRO_PORT`). A slot-baked **12007** APK plus serial host wait/reverse **8081** is APP_STATUS `currentStatus` / `isReady` hang — host Metro prefetch of `:8081` still succeeds. Re-`:build` in the same env; do not skip `:build` after a slotted APK in this worktree. |
| `SIMCTL_CHILD_RCT_METRO_PORT` | iOS simulator child Metro port |
| `RNFB_E2E_DEBUG` | Verbose `[rnfb-e2e]` port resolution logging in app helpers |
| `RNFB_MELLIFERA` | Mellifera-only. Must **not** change RNFB `yarn tests:e2e:check` / `release` behavior. Mellifera maps a reservation to `RNFB_*` env, then calls those yarn targets |

See [host-clear probes](preflight-host-clear.md#host-clear-probes) (`yarn tests:e2e:check` / `yarn tests:e2e:release`).
