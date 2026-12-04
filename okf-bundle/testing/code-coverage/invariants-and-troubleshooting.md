---
type: Reference
title: 'Coverage: invariants and troubleshooting'
description: 'Critical coverage invariants, troubleshooting table, and future cleanups.'
tags: [testing, coverage]
timestamp: 2026-12-02T00:00:00Z
---

# Coverage: invariants and troubleshooting

Part of [Coverage design](../coverage-design.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

# Critical invariants

| Invariant | Enforced |
| --- | --- |
| LLVM profile flags (iOS) | `Podfile` `post_install` + `ReactNativeCoverage.apply_post_install!` |
| Profile path at launch (iOS) | `react-native-coverage` constructor (`CoverageConfigureProfilePath`) |
| Jacoco instrumentation (Android) | package `rn-coverage.gradle` (`enableAndroidTestCoverage = true`, `enableUnitTestCoverage = false`) |
| Module name | `Coverage` / `react-native-coverage.flush()` |
| Flush after Mocha | Jet `after` in `tests/app.js` |
| Profraw pull before Detox teardown (iOS) | `pull-native-coverage.js` on Jet `close` in `firebase.test.js` |
| Android JVM unit before / with merge | `yarn tests:android:unit` → module `*.exec` |
| iOS XCTest unit merged into ios-native | `yarn tests:ios:unit` → `coverage/ios-unit/lcov.info` merged into `coverage/ios-native/lcov.info` |
| Android ec pull after Detox | `yarn tests:android:post-e2e-coverage` → **`jacocoTestReport`** (not e2e-only `jacocoAndroidTestReport`) |
| Codecov android-native file | `jacocoTestReport/jacocoTestReport.xml` |
| Fresh profraw processed (iOS) | `rn-coverage-ios-export.js` (package CLI) deletes after export |
| Fresh ec processed (Android) | `pull-native-coverage.js` deletes local `.ec` after successful Jacoco report |
| JVM unit ≠ e2e substitute | [AndroidTest-AD-1](../android-architecture-decisions.md#androidtest-ad-1); [platform coverage gate](../e2e/gates.md#platform-coverage-gate-blocking) still applies |
| iOS XCTest ≠ e2e substitute | [IosTest-AD-1](../ios-architecture-decisions.md#iostest-ad-1); unit LCOV still merges into ios-native |

# Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| "Open in 'testing'?" dialog | Custom URL scheme | Native module flush only |
| No profraw; test passes | Pull in `afterAll` after cleanup, wrong module name | Pull on Jet `close`; verify export name |
| Stale profraw uploaded | Re-process without re-e2e | Process deletes profraw; exit 1 if missing next time |
| Stale Android Jacoco / collapsed native % | Re-run `post-e2e-coverage` without fresh e2e (and/or without fresh unit `*.exec`) | Post-e2e deletes `.ec` after report; run `:build` → `tests:android:unit` → `:test-cover` → `:post-e2e-coverage` |
| Coverage numbers suspect (any platform) | Leftover raw artifacts or reuse shortcuts | Full clean cycle per platform; see [Stale coverage data](local.md#stale-coverage-data) |
| No `packages/` hits in iOS export | Dynamic/SPM multi-image path incomplete | [SPM + dynamic frameworks](native.md#spm--dynamic-frameworks); rebuild `tests:ios:build` → `:test-cover`; syslog `tracked profile image` / `flush tracked image` |
| Empty Jacoco XML (~235 B) | AGP 8 path, missing `src/reactnative/java`, no ec/exec | Check post-e2e logs; confirm `jacocoTestReport` not e2e-only task |
| Uploaded e2e-only Jacoco | Wrong report task / path | Codecov must use `jacocoTestReport.xml`, not `jacocoAndroidTestReport.xml` |
| Android ec missing after pass | SIGINT before flush | `[native-coverage] flushing android coverage` in log; `MainApplication` registration |
| Jet after: coverage not enabled | Release / non-instrumented build | Use `:test-cover` debug builds |
| `swiftCompatibility56` undefined | Profile link flags on all Pods | App target only for `OTHER_LDFLAGS` |
| No `[jet-coverage] WS received` | Patches missing | `yarn install`; `.yarn/patches/` |
| WS closed on `reconnect_recovered` | Handshake on dead socket | Client retry + server pull; `JET_COVERAGE_TEARDOWN_RE` — [iOS issue 8](../../ci-workflows/ios/orchestration-jet.md#8-coverage-teardown-handshake-failure-tests-pass-nyc-00) |
| Empty NYC / lcov | Environment or patch issue during `:test-cover` | Re-run per [running e2e](../running-e2e.md) — do not invoke the test runner directly |
| `tests:ios:test:process-coverage` exits 1; NYC `concurrency` got `0` | Trailing NYC JS report failed after native LCOV write | Read `coverage/ios-native/lcov.info` — still the artifact; exit ≠ missing native coverage ([§ E2e iOS native](native.md#e2e-ios-native-llvm)) |
| Codecov missing iOS native | Wrong path/name | `coverage/ios-native/lcov.info` |
| Upload **Unusable** | Bad `SF:` paths | package `sourcePathRewrite` + `ios-native-lcov.js` |
| `ios-native` / `android-native` fail | Upload missing → 0% | Uploads tab; process/post-e2e steps |

# Future cleanups

- Host `rn-coverage-ios-export.js` still merges XCTest `coverage/ios-unit/lcov.info` after
  package `ios export` — keep that until the package grows a unit-merge flag.
- `tests/android/app/jacoco.gradle` stays RNFB-specific (firebase module paths,
  `src/reactnative/java`). Do not replace it with the package Jacoco helper.
