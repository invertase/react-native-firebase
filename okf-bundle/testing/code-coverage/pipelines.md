---
type: Reference
title: 'Coverage: unit and TS e2e pipelines'
description: 'End-to-end coverage overview, unit coverage per platform, and Jet + NYC TypeScript e2e coverage.'
tags: [testing, coverage, e2e, jest]
timestamp: 2026-12-02T00:00:00Z
---

# Coverage: unit and TS e2e pipelines

Part of [Coverage design](../coverage-design.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

# End-to-end overview

```mermaid
flowchart LR
  subgraph unit [Unit Jest]
    J1[jest --coverage] --> J2[coverage/lcov.info]
  end
  subgraph ios_unit [Unit iOS XCTest]
    U2[yarn tests:ios:unit] --> UNITLCOV["coverage/ios-unit/lcov.info"]
  end
  subgraph ts_e2e [E2e TypeScript]
    M[Metro + inline source maps] --> A[App bundle]
    A --> J[Jet --coverage]
    J --> N[NYC remap]
    N --> T2[coverage/lcov.info]
  end
  subgraph android_native [Android native Jacoco]
    D1[Detox e2e] --> FLA["react-native-coverage.flush"]
    FLA --> EC[coverage.ec in app filesDir]
    EC --> P1[pull-native-coverage.js]
    EXEC --> P1
    P1 --> JTR[jacocoTestReport]
    JTR --> AX[jacocoTestReport.xml]
  end
  subgraph ios_native [iOS native LCOV]
    D2[Detox e2e] --> FLI["react-native-coverage.flush"]
    FLI --> PR[coverage.profraw in Documents]
    PR --> P2[pull-native-coverage.js]
    P2 --> LLVM[rn-coverage-ios-export.js]
    UNITLCOV --> LLVM
    LLVM --> I2[coverage/ios-native/lcov.info]
  end
  J2 --> C[Codecov]
  T2 --> C
  AX --> C
  I2 --> C
```

# Unit coverage (Android JVM)

```bash
yarn tests:android:unit
```

- Runner choice and `@Config` / `sdk` policy under `packages/*/android/src/test/java` — [AndroidTest-AD-1](../android-architecture-decisions.md#androidtest-ad-1).
- Gradle entry: `tests/android` `./gradlew rnfbDebugUnitTests` (all RNFB library `:testDebugUnitTest` tasks).
- Output: Jacoco `*.exec` under each module `build/` (and app build tree as configured).
- **Counts toward** the 100% touched-line bar when allowlisted unit tests exercise those lines.
- Not a substitute for e2e on platforms where the module loads ([platform coverage gate](../e2e/gates.md#platform-coverage-gate-blocking)).

<a id="ios-xctest-unit-lcov"></a>

# Unit coverage (iOS XCTest)

```bash
yarn tests:ios:unit
```

- Host/macOS-first in-package xcodeproj — [IosTest-AD-1](../ios-architecture-decisions.md#iostest-ad-1).
- Discovers `packages/*/ios/*UnitTests/*.xcodeproj`; LLVM export → `coverage/ios-unit/lcov.info`.
- Discovery finds one project per package that ships one. Stub-header projects ([IosTest-AD-1](../ios-architecture-decisions.md#iostest-ad-1-stub-headers)) report hits on the real production files they compile.
- **Merges into** `coverage/ios-native/lcov.info` (create or max-hits merge per `SF:`/`DA:`). After e2e, `rn-coverage-ios-export.js` merges the same unit file so e2e export does not drop XCTest hits.
- **Counts toward** the 100% touched-line bar when allowlisted unit tests exercise those lines.
- Not a substitute for e2e on platforms where the module loads ([platform coverage gate](../e2e/gates.md#platform-coverage-gate-blocking)).

# Unit coverage (Jest)

```bash
yarn tests:jest-coverage
```

- Jest + `coverageProvider: "babel"` (Istanbul), **not** NYC.
- Scope: `packages/**/__tests__/**` (`jest.config.js`).
- Output: `coverage/lcov.info` at repo root.
- Instruments `packages/*/lib/**` directly — no source-map remap.

# E2e TypeScript coverage (Jet + NYC)

**Run e2e:** [running e2e § Rules](../e2e/rules.md#rules) — canonical `:test-cover` commands only; do not duplicate them here.

| Platform | Entry (repo root) | Notes |
| --- | --- | --- |
| macOS | `tests:macos:test-cover` | See runbook |
| iOS | `tests:ios:test-cover` | See runbook |
| Android | `tests:android:test-cover` | See runbook |

Jet self-wraps under NYC with `--coverage`.

**Tooling:**

- Metro bundles `packages/*/dist/module/**` with inline source maps (`tests/.babelrc` and `tests-macos/.babelrc`: `useInlineSourceMaps: true`).
- NYC (`tests/nyc.config.js` and `tests-macos/nyc.config.js`) remaps to `packages/*/lib/**` → **`coverage/lcov.info`** (`cwd: '..'`).
- Jet re-invokes under the test-app `nyc` (checks `NYC_CONFIG`) — `tests/` for iOS/Android, `tests-macos/` for macOS. Detox/macOS need no extra `nyc` prefix; start Jet only via [running e2e](../running-e2e.md) packager commands.
- iOS/Android Jet-close also uses package `rn-coverage js pull`; their native post-processing
  entrypoints run `rn-coverage js report` into `coverage/js/<platform>/lcov.info`, using
  `tests/nyc.config.js` for source-map remap. This supplements rather than replaces the RNFB
  Jet/NYC transport and its `coverage/lcov.info` artifact.
- **Transfer:** patched test-runner/mocha-remote WS only (`coverage-ready` → `pull-coverage` → `coverage-data` → `coverage-ack`); HTTP POST `/coverage` deleted (`attachHttpServer` removed). Host launch/orchestrate control uses a **separate** HTTP server on **8091** (not the 8090 WS stack) — see [test-runner orchestration (log triage)](../e2e/run-loop.md#test-runner-host-orchestration-log-triage-only). Patches: `.yarn/patches/` (`jet`, `mocha-remote-client`, `mocha-remote-server`). See [iOS issues 6–6b](../../ci-workflows/ios/orchestration-jet.md#6-jet-websocket-disconnect-1006--1001), [issue 8](../../ci-workflows/ios/orchestration-jet.md#8-coverage-teardown-handshake-failure-tests-pass-nyc-00), [jet patch workflow](../../ci-workflows/detox-patches.md#updating-the-jet-patch-headless).

**NYC settings:**

```javascript
include: ['packages/*/lib/**/*.{js,ts,tsx}', 'packages/*/dist/**/*.js'],
sourceMap: true, 'exclude-after-remap': true, instrument: false,
reporter: ['lcov', 'html', 'text-summary'],
```

**Verify:** `coverage-ready` → `WS received N file(s)` (N > 0) → non-zero NYC; `coverage/lcov.info` has `SF:packages/...`, not only `dist/`. If `merged 0 file(s)`, see [troubleshooting](#ts-e2e-coverage-troubleshooting).

### TS e2e coverage troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| `[jet-coverage] merged 0 file(s)` | Stale Metro bundle or missing test-runner patch | `yarn install`; macOS: restart packager per [running e2e § Rules #1](../e2e/rules.md#rules) |
| macOS bundle still has `'/coverage'` fetch | Metro resolves Jet via `"react-native": "src/index"` — patch must touch `jet/src/index.tsx`, not only `lib/` | Re-run after patch; `--reset-cache` |
| iOS/Android merged 0, macOS OK | Prebuilt app bundle predates Istanbul fix | Re-run [running e2e § Rules](../e2e/rules.md#rules) (`:build` then `:test-cover`) |
| Metro 500 on bundle | Missing babel plugins in `tests/` | `yarn install`; confirm `tests/node_modules/babel-plugin-istanbul` exists |
