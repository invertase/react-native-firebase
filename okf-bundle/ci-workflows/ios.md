---
type: Reference
title: iOS CI workflows
description: iOS CI simulator reliability, instrumentation, Detox orchestration, failure triage, and pinned tooling guidance.
tags: [ci, ios, detox, simulator, e2e, troubleshooting]
timestamp: 2026-12-04T00:00:00Z
---

# iOS CI workflows

**Testing E2E iOS** workflow (`.github/workflows/tests_e2e_ios.yml`) and `.github/workflows/scripts/`.

<a id="metro-bundler-cache"></a>

**Metro bundler cache** (debug legs only) — restore key `${{ runner.os }}-ios-metro-v2-<hashFiles(…)>` (same content inputs as Android Metro; restore-keys prefix `…-ios-metro-v2-`). Save only when debug + `matrix.iteration == 0` + `main` + exact restore miss (`cache-hit != 'true'`). Shared policy: [CI workflows index](index.md#shared-e2e-dependencies).

<a id="xcode-ccache"></a>

**Xcode ccache** — `hendrikmuhs/ccache-action` with `append-timestamp: false` and content-hash keys (`yarn.lock`, podspecs, `packages/*/ios/**`, `tests/ios/Podfile.lock`). iOS e2e key includes `buildmode` only (`…-e2e-…-ios-v5-xcode27-…`; SPM-only matrix, no cocoapods leg); archive key is SPM-only (`…-e2e-archive-ios-v3-xcode27-…`); Expo iOS link probe (`test_expo_ios_link.yml`) uses a distinct `expo-link` key (`…-expo-link-ios-v4-xcode27-…` over `yarn.lock`, `test-expo/**`, app iOS/plugin inputs); Expo per-module duplicate-class fixtures (`test_expo_fixture_ios_dupes.yml`, one matrix leg per `--modules` combination) use one `expo-fixture-dupes` key per leg (`…-expo-fixture-dupes-ios-v1-xcode27-<slug>-…`, where `slug` is the leg's comma-free name such as `messaging-auth`, over the same `expo` hash inputs); RN CLI bare iOS probe (`test_rn_bare_ios_build.yml`) uses distinct `rn-bare` / `rn-bare-dynfb` keys (`…-rn-bare-ios-v1-xcode27-…` / `…-rn-bare-dynfb-ios-v1-xcode27-…` over `yarn.lock`, `test-rn-bare/**`, app iOS/plugin/ruby inputs; dynfb also hashes `packages/app/package.json`). ccache wrappers must be passed as xcodebuild build settings `CC=clang CPLUSPLUS=clang++` (job env `CC`/`CPLUSPLUS` alone is not imported by xcodebuild; keep job env only as documentation/fallback). Never set `LD`/`LDPLUSPLUS` (Xcode 27 trap). Save on `main` only; e2e also requires `matrix.iteration == 0`. Shared policy: [CI workflows index](index.md#shared-e2e-dependencies).

## Apple CI toolchain (Xcode 27)

Dedicated Apple jobs use the **`xcode-27`** runner label (macOS 27 image), `maxim-lobanov/setup-xcode` with **`latest-stable`**, then `.github/workflows/scripts/configure-apple-ci.sh` (D6):

| Check | Behavior |
|-------|----------|
| Xcode major | Must be **27** (stable); **beta** builds fail the step |
| iOS sim runtime | When `RNFB_CI_REQUIRE_IOS_SIM_RUNTIME=1` (default), resolve `RNFB_IOS_SIM_RUNTIME` (default **`iOS 27.0`**) via `scripts/e2e/lib/ios-simulator-helpers.sh` |
| simctl list | Always run once after selection (GHA simulator availability workaround) |

Archive-only and macOS-only jobs set `RNFB_CI_REQUIRE_IOS_SIM_RUNTIME=0` (Xcode major check only). Expo / bare fixture workflows run link/build plus **`yarn test-expo:ios:launch-smoke`** / **`yarn test-rn-bare:ios:launch-smoke`** on the pinned iOS 27 runtime.

**Local contributors** mirror the same Xcode / runtime / Device Hub expectations — [running e2e § Apple host toolchain](../testing/e2e/prerequisites.md#apple-host-toolchain-local). Mobile fixture versions (**RN 0.88.0-rc.3**, **Expo 58**) are in [test app dependency pins](../testing/test-app-dependency-pins.md#current-pins).

**iOS 26.5 sim runtime** (or an older Tart seed) is **not** a substitute for this ratchet: it may help explain **runtime-only** deltas (see [§ issue 5](ios/orchestration-launch.md#5-metro-unresponsive-at-launch--waitforactive-hang-active-app) `localhost` vs `127.0.0.1`), but it cannot satisfy the **Xcode 27** / **iOS 27** / UIScene launch-smoke gates. Details: [local Tart lab § iOS 26.5 not proof](../testing/local-ios-e2e-reproduction.md#ios-26-5-not-proof).

**Tart VM lab** — optional stress repro under `scripts/tart/` is [temporarily suspended](../testing/local-ios-e2e-reproduction.md#status-suspended); CI truth remains this workflow and `configure-apple-ci.sh`.

<a id="simulator-reliability"></a>

## Files

Content moved from this file into the files below. Headings and anchors keep their names in the new file; each old anchor sits on the line under its new home, so old `#links` still land here and point on.

- [iOS CI: simulator reliability and instrumentation](ios/simulator-reliability.md): Why iOS simulators flake on CI, what the workflow does about it, simulator logging and video, CI baseload policy, Detox configuration, and Codecov on the debug matrix.
  <a id="problem"></a><a id="what-we-do"></a><a id="simulator-logging-and-video-troubleshooting"></a><a id="ci-baseload-policy-instrumentation"></a><a id="detox-configuration"></a><a id="codecov-debug-matrix-only"></a>
- [iOS CI: e2e app orchestration, launch failures](ios/orchestration-launch.md): Detox + Jet orchestration in the test app and launch-phase failures 1 to 5 (early ready race, device registry lock, main-thread delay, waitForActive, Metro unresponsive), plus diagnosing from sim-app.log.
  <a id="e2e-test-app-orchestration-detox--jet"></a><a id="1-early-ready-race"></a><a id="2-device-registry-lock-ecompromised"></a><a id="3-main-thread-delay-before-websocket-handshake"></a><a id="4-waitforactive--scene-never-foreground-active"></a><a id="5-metro-unresponsive-at-launch--waitforactive-hang-active-app"></a><a id="diagnosing-from-sim-applog"></a>
- [iOS CI: Jet WebSocket, relaunch and coverage teardown failures](ios/orchestration-jet.md): Failures 6 to 8: Jet WebSocket disconnects, reconnect send race, release transformFailure masking, FrontBoard relaunch race, and coverage teardown handshake failure.
  <a id="6-jet-websocket-disconnect-1006--1001"></a><a id="6b-reconnect-send-race-under-extreme-host-load"></a><a id="6c-release-transformfailure-masks-real-errors-metro-symbolication"></a><a id="7-frontboard--launchservices-race-after-terminaterelaunch"></a><a id="8-coverage-teardown-handshake-failure-tests-pass-nyc-00"></a>
- [iOS CI: release archive, operations and pinned tools](ios/release-and-tooling.md): ios-release-archive job, operational notes, local stress iteration, and the pinned Homebrew utilities (applesimutils, xcbeautify) with how to update them.
  <a id="ios-release-archive-job--real-device-archive-validation"></a><a id="operational-notes"></a><a id="local-stress-iteration-optional"></a><a id="pinned-homebrew-utilities"></a><a id="when-to-update-a-pinned-formula"></a><a id="how-to-update-a-pinned-formula"></a><a id="local-dev-optional"></a>
