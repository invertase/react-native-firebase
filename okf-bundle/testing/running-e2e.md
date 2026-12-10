---
type: Reference
title: Running e2e tests
description: The canonical, minimal command set for running React Native Firebase e2e tests on every platform.
tags: [testing, e2e, detox, jet, ios, android, macos, coverage]
timestamp: 2026-12-02T00:00:00Z
---

# Running e2e tests

Canonical local e2e commands. Use **only** these commands. `-ci` variants are CI-only. Avoid `:test-cover-reuse`, `:test-cover-and-process`, `:test-reuse` (stale native risk). If another doc disagrees, this wins.

> All e2e how-to lives here and in the `e2e/` files listed below; other docs link here — they do **not** define alternate entrypoints or commands.

## Agent rule (read first)

<a id="agent-rule-read-first"></a>

**Never invoke the test runner (Jet), Detox, Metro, or emulators directly.** Use **only** the repo-root `yarn tests:*` commands defined in this runbook (this file and the `e2e/` files below; for example `yarn tests:packager:jet`, `yarn tests:emulator:start`, `yarn tests:<platform>:test-cover`). Do not run `jet`, `npx jet`, `yarn jet`, `detox test`, `cd tests && …`, or ad-hoc Metro/emulator start commands. When another doc mentions e2e, Jet, Detox, or pre-flight, follow the link to this runbook — do not infer commands from log output or implementation details.

Install, prepare, validation, the workspace Expo example / documented-path iOS **link** closer (`yarn test-expo:ios:link`), and the RN CLI prebuilt RNCore iOS **build** fixture (`yarn test-rn-bare:ios:build`) are **not** in this doc — they live in [agent command policy](agent-command-policy.md). Those commands are **not** Detox e2e. E2e stays exclusively `yarn tests:*`. **Before any native `:build`:** [install / patch / fmt gate](commands/native-build-gate.md#install-patch-fmt-gate-blocking) (root `yarn` exit 0 + fmt **≥ 12.1.0**).

## Files

Content moved from this file into the files below. Headings and anchors keep their names in the new file; each old anchor sits on the line under its new home, so old `#links` still land here and point on.

- [E2e: prerequisites and Apple host toolchain](e2e/prerequisites.md): Once-per-checkout e2e prerequisites, Apple host toolchain expectations, and physical device signing.
  <a id="apple-host-toolchain-local"></a><a id="ios-physical-device-signing"></a><a id="prerequisites-once-per-checkout"></a>
- [E2e: rules](e2e/rules.md): Canonical e2e command rules (packager, emulators, rebuild, coverage), test-app native modules, infrastructure change bar, and what not to do.
  <a id="backgrounding-long-running-services"></a><a id="test-app-native-modules"></a><a id="e2e-infrastructure-change-bar"></a><a id="rules"></a><a id="test-app-native-modules-do-not-conflate"></a><a id="what-not-to-do"></a>
- [E2e: running one iteration](e2e/run-loop.md): Serialized e2e loops, how a platform run is structured, test-runner host orchestration log triage, and running one iteration.
  <a id="jet-host-orchestration-ports-and-launch-gate"></a><a id="test-runner-host-orchestration-log-triage-only"></a><a id="serialized-e2e-loops-shared-dev-host"></a><a id="how-a-platform-run-is-structured-androidios"></a><a id="ci-ios-instrumentation-not-local"></a><a id="running-one-iteration"></a>
- [E2e: startup fail-fast poll](e2e/startup-fail-fast.md): Startup fail-fast markers, poll cadence, and hard-infra vs latency classification.
  <a id="startup-fail-fast-poll"></a><a id="startup-fail-fast-markers"></a>
- [E2e: pre-flight](e2e/preflight.md): Pre-flight steps before every :test-cover: prepare complete, services ready, checkout ownership, and harness tier. Host-clear detail is a separate file.
  <a id="prepare-completion-gate-blocking"></a><a id="pre-flight-is-the-host-clear-to-start"></a><a id="0-prepare-complete-when-packageslib-changed"></a><a id="services-checkout-ownership-blocking"></a><a id="2-services-ready"></a><a id="3-harness-matches-validation-tier"></a>
- [E2e: pre-flight step 1, host clear](e2e/preflight-host-clear.md): Host-clear table, Android app reset, host-clear probes, run record, and manual machine wipe.
  <a id="android-app-reset-blocking"></a><a id="host-clear-probes"></a><a id="run-record"></a><a id="manual-machine-wipe"></a><a id="1-host-clear"></a>
- [E2e: recovery and diagnosis](e2e/recovery.md): Pre-flight recovery, packager start and reset-cache, stalled run detection, interrupted runs, and diagnosing hangs.
  <a id="pre-flight-recovery"></a><a id="packager-start"></a><a id="packager-reset-cache-eaddrinuse"></a><a id="stalled-run-detection"></a><a id="macos-done-but-tee-pipe-still-blocked"></a><a id="interrupted-run-abort-killed-terminal-eaddrinuse-on-8090"></a><a id="macos-done-footer-green-but-teeshell-never-returns"></a><a id="diagnosing-hangs"></a>
- [E2e: gates and validation tiers](e2e/gates.md): Harness narrowing gate, platform coverage gate, unit-focused loop, one :test-cover at a time, e2e validation tiers, and before-merge.
  <a id="e2e-validation-tiers-unit-focused-area-focused-full"></a><a id="platform-coverage-gate-blocking"></a><a id="one-test-cover-at-a-time"></a><a id="harness-narrowing-gate-blocking"></a><a id="platform-coverage-gate-blocking--no-shortcuts"></a><a id="unit-focused-tier-iteration-loop"></a><a id="e2e-validation-tiers-unit-focused--area-focused--full"></a><a id="before-merge-pr-handoff"></a>
- [E2e: typical loop and test narrowing](e2e/narrowing.md): Typical loop, local harness overrides, spec loading, sanity counts, and RNFBDebug fail-fast / sub-suite narrowing.
  <a id="local-harness-overrides-harnessoverridesjs"></a><a id="macos-app-check-helper-secret"></a><a id="fail-fast-rnfbdebug-and-sub-suite-narrowing"></a><a id="typical-loop"></a><a id="fast-iteration-test-narrowing"></a><a id="setup"></a><a id="how-it-works"></a><a id="spec-loading-optional-second-narrowing"></a><a id="revert-before-full-tier-or-commit"></a><a id="sanity-check-by-platform"></a>
- [E2e: environment and slot topology](e2e/environment.md): Devices and stale-process environment notes, configurable e2e environment, parallel topology, slot lifecycle, and slot index.
  <a id="configurable-e2e-environment"></a><a id="parallel-e2e-topology"></a><a id="slot-lifecycle"></a><a id="e2e-slot-index"></a><a id="environment"></a>
- [E2e: full suite orchestrator](e2e/full-suite.md): yarn test:full flags, deterministic release, overlapping verify / Jest, and scratch paths.
  <a id="run-full-tests"></a><a id="overlapping-verify-jest"></a><a id="e2e-scratch-paths"></a><a id="full-suite-orchestrator-yarn-testfull"></a>
- [E2e: slotted parallel operation](e2e/slotted-parallel.md): Slotted mode readiness, first use of a slot, carry-in, check/release, waves, overlapping pods, and global device scoping.
  <a id="global-device-scoping"></a>
- [E2e: slot environment variables](e2e/slot-env-variables.md): Reference table of every RNFB e2e port, device, and timeout environment variable.
- [E2e: iOS slot simulators and macOS process identity](e2e/slot-devices.md): Exact neutral iOS slot simulator contract, legacy migration (human operator only), and macOS process identity.
  <a id="ios-slot-simulators"></a><a id="ios-slot-simulator-migration"></a><a id="macos-process-identity-concurrency"></a><a id="ios-slot-simulators-exact-neutral-base-or-fail"></a><a id="migrating-a-host-off-legacy-rnfb-e2e-ios-slot-n-human-operator-only"></a>
- [E2e: platform troubleshooting](e2e/platform-troubleshooting.md): Android emulator gray screen, Detox launch ANR / ABI mismatch, iOS Detox framework cache, and TurboModule stale toolchain.
  <a id="android-emulator-gray-screen--quick-boot-blocking"></a><a id="android-detox-launch-anr-abi-mismatch"></a><a id="turbomodule-stale-toolchain-blocking"></a><a id="turbomodule-full-toolchain-refresh"></a><a id="android-detox-launch-anr--abi-mismatch"></a><a id="ios-detox-framework-cache"></a><a id="turbomodule-migration--stale-jsnative-toolchain-blocking"></a>

## Notes

- Stale native build after native edits → rebuild first.
- All three platforms required; macOS exercises the JS SDK path.
