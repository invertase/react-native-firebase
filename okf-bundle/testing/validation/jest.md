---
type: Reference
title: 'Validation: Jest'
description: 'Jest commands, focused coverage flags, unhandled rejection pattern, and the host-dependent darwin test exemption.'
tags: [testing, validation, jest]
timestamp: 2026-12-02T00:00:00Z
---

# Validation: Jest

Part of [Validation checklist](../validation-checklist.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Jest

```bash
yarn tests:jest                       # full suite at handoff
```

Focused example:

```bash
yarn tests:jest --watchman=false packages/firestore/__tests__/pipelines.test.ts
```

Optional: `yarn tests:jest-coverage`.

<a id="jest-collect-coverage-from-order"></a>
**Focused coverage:** `--collectCoverageFrom` is an array option, so test paths placed after it are swallowed as globs and Jest runs every suite; put the test paths first and pass one brace glob (`yarn tests:jest --watchman=false packages/analytics/plugin packages/auth/plugin --coverage --coverageReporters=text '--collectCoverageFrom=packages/{analytics,auth}/plugin/src/**/*.ts'`).

<a id="jest-unhandled-rejections"></a>
**Unhandled rejections:** on Node 24 an unhandled promise rejection crashes the Jest process (`triggerUncaughtException`), aborting the file so other tests report nothing; a `process.on('unhandledRejection')` listener in a test cannot reliably observe it (Jest sandboxes `process`). Assert the handler is attached instead: spy the method returning the promise, wrap the returned promise's `then` to capture the derived promise, and assert that resolves (pattern: `packages/app-check/__tests__/initializeAppCheck.test.ts`). When proving such tests fail on old code, run them one at a time (`-t`) so each failure is reported.

<a id="jest-ios-slot-1-host-dependency"></a>

**Host-dependent test (darwin).** `packages/app/__tests__/iosSimulatorHelpers.test.js` › "resolves slot-1 UDID on pinned runtime when present" runs live `simctl` on macOS and fails unless an **`RN E2E iOS slot-1`** simulator exists on `RNFB_IOS_SIM_RUNTIME` (default `iOS 27.0`); on Linux it only static-checks the helper. On a Mac without that device the full suite exits 1 whatever the diff is. To provision it: `yarn tests:e2e:setup-ios-sims 2` (creates slot-0 and slot-1; create/reuse-only — [setup count](../e2e/environment.md#e2e-slot-index), [iOS slot simulators](../e2e/slot-devices.md#ios-slot-simulators)). When a reviewer cannot provision it, rerun that file alone (`yarn tests:jest --watchman=false packages/app/__tests__/iosSimulatorHelpers.test.js`) to show only that test fails, and record the `jest` row with the real exit and evidence such as `N-1/N suites; 1 host-dependent failure (no slot-1 sim), unrelated to diff`. This exemption does not apply when the diff touches `scripts/e2e/lib/ios-simulator-helpers.sh`, `scripts/e2e/create-ios-simulators.sh`, or that test file.
