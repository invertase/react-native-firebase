---
type: Reference
title: 'Coverage: native e2e (Jacoco and LLVM)'
description: 'Android Jacoco unit + e2e merge and iOS LLVM native e2e coverage.'
tags: [testing, coverage, android, ios]
timestamp: 2026-12-02T00:00:00Z
---

# Coverage: native e2e (Jacoco and LLVM)

Part of [Coverage design](../coverage-design.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

# Android native (Jacoco — unit + e2e merged)

1. Package `rn-coverage.gradle` on RNFB modules (applied from `tests/android/build.gradle`): `enableAndroidTestCoverage = true` (e2e `*.ec`); `enableUnitTestCoverage = false` (parity with package helper — AGP library unit probes are empty; JVM unit `*.exec` comes from the separate unit path).
2. **JVM unit:** `yarn tests:android:unit` before or independent of Detox — produces module `*.exec`.
3. Jet `after` in `tests/app.js` → `react-native-coverage.flush()` in **app** process → `coverage.ec` in `filesDir` **before** Detox SIGINT.
4. After Detox: `yarn tests:android:post-e2e-coverage` (or `pull-native-coverage --android-post-e2e`) → `emulator_coverage.ec` → **`jacocoTestReport`** (merged unit `*.exec` + e2e `*.ec`) → **delete local `.ec`** → **presence assert** (invertase package LINE hits must be non-empty; exit **2** when strict). Missing `.ec` in strict mode (default): **exit 2** — silent empty e2e coverage must fail CI. Soft local: `--no-strict` / `RNFB_COVERAGE_STRICT=0`. Codecov upload may still use `continue-on-error`; the post-e2e yarn step itself is the blocking guard.
5. XML uploaded to Codecov: `tests/android/app/build/reports/jacoco/jacocoTestReport/jacocoTestReport.xml`

**Why app-process flush:** Detox SIGINT kills instrumentation after Jet; post-`Detox.runTests()` dump in `DetoxTest.java` never runs.

**Jacoco notes:**

- AGP 8 classes: `build/intermediates/javac/debug/compileDebugJavaWithJavac/classes`
- Sources: include `src/reactnative/java`
- Modules: `rootProject.ext.firebaseModulePaths` (`tests/android/build.gradle`)
- Tasks in `tests/android/app/jacoco.gradle`:
  - **`jacocoTestReport`** — merged unit + e2e (`**/*.exec` + `**/*.ec`); **CI / Codecov `android-native` uses this**
  - `jacocoUnitTestReport` — unit only (`**/*.exec`)
  - `jacocoAndroidTestReport` — e2e only (`**/*.ec`); local diagnostic, **not** the Codecov upload path
- Yarn: `tests:android:post-e2e-coverage` and `tests:android:test:jacoco-report` both drive `jacocoTestReport`

<a id="e2e-ios-native-llvm"></a>

# E2e iOS native (LLVM)

1. **Build:** LLVM flags in **`tests/ios/Podfile` `post_install`** (`pod install` after checkout):
   - **`testing` target:** compile + link profile flags + Swift toolchain search paths (Firebase static pods on CI)
   - **`RNFB*` pods:** compile-only flags — **no** `-fprofile-instr-generate` on pod `OTHER_LDFLAGS` (breaks `swiftCompatibility56` on CI)
   - **Coverage pod:** `ReactNativeCoverage.apply_post_install!` (writes `CoverageConfig.h` with `RNFB` prefixes)
2. **Runtime:** `react-native-coverage` constructor + TurboModule flush → `Documents/coverage-%m.profraw` (`LLVM_PROFILE_FILE`). Jet `after` → `flush()` (tracked RNFB frameworks, then app). **No custom URL scheme** (iOS "Open in 'testing'?" dialog blocks Detox).
3. **Pull:** Jet exit 0 → `pull-native-coverage.js` → `simulator_coverage.profraw`. **Fails if missing.** Pull on Jet `close`, not `afterAll` (before Detox teardown).
4. **Export:** `yarn tests:ios:test:process-coverage` / `rn-coverage-ios-export.js`:
   - delegates to `rn-coverage ios export` (llvm-cov + `SF:` rewrite + presence assert)
   - **merge** `coverage/ios-unit/lcov.info` when present (`tests/scripts/ios-native-lcov.js`) so XCTest counts for 100%
   - **delete processed `.profraw`** (package CLI; missing file next run = no fresh coverage)
   - then `reportJsCoverage('ios')` (NYC JS report in `pull-native-coverage.js`)

**Gotcha:** native LCOV (`coverage/ios-native/lcov.info`) is written and merged **before** the trailing NYC JS report. That report can exit non-zero (e.g. NYC `concurrency` got `0`), so the node process exits 1 even though the native file is already usable. Read `coverage/ios-native/lcov.info`; do not treat the process exit as "no native coverage."

ObjC + Swift share this. Raw export is mostly Pods/SDK; healthy full run includes ~50–60 `packages/*/ios/**` files among ~2000 entries.

### Accepted Clang line-counter gaps

**2026-09-29:** In `packages/app/ios/RNFBApp/RNFBAppModule.mm` `initializeApp`, a format-stable single-line `[self completeInitializeApp:…]` call (clang-format off/on) still leaves LCOV `DA:212,0` on that call and `DA:214,0` on the `});` closing `RCTUnsafeExecuteOnMainQueueSync`, while `initializeApp` / block invoke / the preceding line / method `}` and `completeInitializeApp:` body all hit. User-accepted [intractable limitation](../authoring/quality-standards.md#acceptable-exceptions); do not reshape the call to chase those two counters.

### SPM + dynamic frameworks

**Tests Podfile default (dynamic):** RNFB pods stay separate `RNFB*.framework` images. Compile-only instrumentation is not enough — those frameworks must **link** the profile runtime (`link_profile: true` for `RNFB*` when `linkage == dynamic`, including `-Wl,-u,___llvm_profile_set_filename` so set_filename is not dead-stripped), flush must dump **each** loaded RNFB image, and `rn-coverage ios export` must pass every `RNFB*.framework` binary as an extra `llvm-cov -object` (`ios.frameworkNamePrefixes: ['RNFB']`). App-only export → **`packagesHits=0`**.

**Why per-image flush (not atexit alone):** each dynamic image links its own `clang_rt.profile` copy; `__llvm_profile_write_file` in the app only dumps the app image. `LLVM_PROFILE_FILE=…/coverage-%m.profraw` (set via `setenv` in the package constructor) makes atexit dumps unique per image, but Jet pulls `Documents/*.profraw` on Jet **close** — before `terminateApp` — so atexit has not run yet. Detox SIGKILL can also skip atexit. `react-native-coverage` therefore discovers `RNFB*.framework` images at load via `_dyld_register_func_for_add_image`, resolves each image's local `___llvm_profile_write_file` through `__LINKEDIT`, flushes tracked images on Jet `after`, then writes the app image last (so flush-path counters land in the pulled app profraw). Static linkage still merges RNFB into the app binary (compile-only + app flush). Never put profile **link** flags on third-party/Firebase pods (`swiftCompatibility56`).
