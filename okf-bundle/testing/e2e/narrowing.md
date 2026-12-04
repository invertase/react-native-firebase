---
type: Reference
title: 'E2e: typical loop and test narrowing'
description: 'Typical loop, local harness overrides, spec loading, sanity counts, and RNFBDebug fail-fast / sub-suite narrowing.'
tags: [testing, e2e, narrowing]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: typical loop and test narrowing

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Typical loop

iOS is one order. On a shared host, slot env is loaded before the packager or emulator. `yarn tests:ios:pod:install` is a separate prior step. `yarn tests:ios:build` compiles only and does not install pods. `yarn tests:ios:test-cover` does not build. The agent emulator command is `yarn tests:emulator:start` (`yarn tests:emulator:start-ci` is CI-only). The agent test command is `yarn tests:ios:test-cover` (`yarn tests:ios:test` is a different script). After the packager starts, its status body contains `packager-status:running`, then [services ready](preflight.md#2-services-ready) repeats that check after the build.

```bash
# iOS
yarn tests:ios:pod:install
yarn tests:ios:build
yarn tests:e2e:check --platform=ios          # host-clear
yarn tests:emulator:start                    # long-running
yarn tests:packager:jet                      # long-running; status body contains packager-status:running
# services-ready, then:
yarn tests:ios:test-cover

# Android / macOS. Apple :build compiles only — pod:install is a separate prior step (skip for Android).
yarn tests:emulator:start
yarn tests:packager:jet
# yarn tests:macos:packager:jet              # when running macOS Jet instead
yarn tests:android:build && yarn tests:android:test-cover
yarn tests:macos:pod:install
yarn tests:macos:build && yarn tests:macos:test-cover
```

## Fast iteration: test narrowing

Full e2e loads every package. Narrow locally; **never commit** narrowing.

| Kind | Mechanism | Scope |
| --- | --- | --- |
| **Area narrowing** | [`tests/harness.overrides.js`](#local-harness-overrides-harnessoverridesjs) | Which modules load (filter `platformSupportedModules` on all platforms) |
| **Sub-suite narrowing** | Temporary edit to `tests/app.js` (`require` one spec instead of `require.context`) | Which spec files load within a module — **unit-focused diagnosis only** |
| **Single-test narrowing** | `it.only(...)` | One case in a loaded file |
| **Single-suite narrowing** | `describe.only(...)` | One block in a loaded file |

**Area narrowing** = overrides file for modules + `RNFBDebug`; not test-runner `--grep` or packager `--target`.

<a id="local-harness-overrides-harnessoverridesjs"></a>

### Local harness overrides (`harness.overrides.js`)

**Canonical owner** for module narrowing and fail-fast debug. Package workflows name **which module/spec**; this section defines **how** to focus the harness without editing committed files.

#### Setup

```bash
cp tests/harness.overrides.example.js tests/harness.overrides.js
```

Edit `tests/harness.overrides.js` (gitignored — never commit). Shape:

| Field | Purpose |
| --- | --- |
| `modules?: string[]` | After each platform block builds its list, filter to only these module names (works on macOS **and** iOS/Android — no dual-block edits) |
| `RNFBDebug?: boolean` | `true` = verbose RNFB logging + disabled test retries ([§ fail-fast](#fail-fast-rnfbdebug-and-sub-suite-narrowing)) |
| `e2eHelperSecret?: string` | Shared secret for live `fetchAppCheckTokenV2` ([§ macOS App Check helper secret](#macos-app-check-helper-secret)) |

**Example — app package only, debug on:**

```javascript
module.exports = {
  RNFBDebug: true,
  modules: ['app'],
};
```

Omit a field or export `{}` to keep committed defaults for that field.

<a id="macos-app-check-helper-secret"></a>

#### macOS App Check helper secret

macOS ("other") App Check **custom-provider** e2e calls live `fetchAppCheckTokenV2`, which requires `data.secret` matching Secret Manager `E2E_HELPER_SECRET`. Tests read `harnessOverrides.e2eHelperSecret` via `FirebaseHelpers.hasAppCheckHelperSecret()` / `fetchAppCheckToken()` in `tests/globals.js` and `this.skip()` when it is absent (same as fork CI without the GitHub secret).

- **Local install:** fetch + merge commands — [agent command policy § App Check e2e helper secret](../commands/e2e.md#app-check-e2e-helper-secret) (merge preserves `modules` / `RNFBDebug`; never commit `harness.overrides.js`).
- **Secret Manager set / deploy / CI GitHub secret:** [firebase-testing-project § e2e cloud helper callables](../firebase-testing-project.md#e2e-cloud-helper-callables).
- **iOS / Android** App Check e2e use **debug tokens** and do **not** need `e2eHelperSecret`.

#### How it works

Committed [`tests/app.js`](../../../tests/app.js) still builds full `platformSupportedModules` per platform block. If `harness.overrides.js` exists, [`tests/globals.js`](../../../tests/globals.js) reads `RNFBDebug` and `tests/app.js` filters the module list **after** the platform block runs — so one overrides file applies on every platform.

#### Spec loading (optional second narrowing)

Module specs load in `loadTests()` via `platformSupportedModules.includes('<module>')` — usually `require.context('../packages/<module>/e2e', …)`.

| Goal | Change |
| --- | --- |
| Full package area | Overrides `modules` only — leave `require.context` as-is |
| Single spec file | **Temporarily** replace `require.context` for that module with `require('../packages/<module>/e2e/<Spec>.e2e.js')` in `tests/app.js` — **never commit** ([sub-suite](#fail-fast-rnfbdebug-and-sub-suite-narrowing); unit-focused diagnosis only unless package workflow says otherwise) |

#### Revert before `full` tier or commit

1. Delete `tests/harness.overrides.js` or set `module.exports = {}`.
2. Revert any temporary `require.context` → single `require` edits in `tests/app.js`.
3. Remove all `.only` and native instrumentation.

Do **not** revert durable product wiring in committed `tests/globals.js` (e.g. `NativeRNFBTurbo*` proxy routing — [NewArch-AD-13](../../new-architecture/decisions/events-tests-process.md#newarch-ad-13--test-harness-committed-defaults--gitignored-local-overrides--accepted)).

#### Sanity check by platform

| Platform | Narrowed firestore-only (full `packages/firestore/e2e`) | Pipeline-only (`Pipeline.e2e.js`) |
| --- | --- | --- |
| macOS | ~**700** passing | ~**100** passing |
| iOS / Android | Same order of magnitude as macOS for the same spec scope | ~**100** passing |

Pass counts in the **thousands** or unrelated suites (`database`, `crashlytics`, …) in the log → confirm overrides file exists with correct `modules` and re-run.

**Area example:** `modules: ['app', 'firestore']` + full firestore specs via existing `require.context`.

Package-specific spec names: [Firestore pipeline harness](../../packages/firestore/pipeline-implementation-workflow.md#pipeline-area-harness). Area narrowing otherwise: [§ local harness overrides](#local-harness-overrides-harnessoverridesjs).

<a id="fail-fast-rnfbdebug-and-sub-suite-narrowing"></a>

### Fail-fast (`RNFBDebug`) and sub-suite narrowing

**`RNFBDebug`:** for **`unit-focused`** and **`area-focused`** tiers, set **`RNFBDebug: true`** in `tests/harness.overrides.js` **before the first `:test-cover`** — not optional. It prints per-case start/finish and **disables Mocha retry/backoff**, so failures surface immediately instead of burning time on retries. Committed `tests/globals.js` default stays `false`. Remove overrides (or set `RNFBDebug: false`) before **`full`** tier or commit ([§ before merge](gates.md#before-merge-pr-handoff)).

| Kind | Mechanism | When |
| --- | --- | --- |
| **Sub-suite narrowing** | `describe.only` / `require` one e2e file (e.g. `Aggregate/count.e2e.js` only) | **Unit-focused diagnosis only** — after [pre-flight](preflight.md#pre-flight-is-the-host-clear-to-start) is clean and the **same failure repeats** on back-to-back runs without assertion progress. Never for **`area-focused`** gate closure (no `.only`). Never commit. |
| **Single-test narrowing** | `it.only(...)` | Same as sub-suite — unit-focused diagnosis only |

Package workflows may name default area specs (e.g. [Firestore pipeline harness](../../packages/firestore/pipeline-implementation-workflow.md#pipeline-area-harness)); sub-suite narrowing is **tighter** than area narrowing for iteration speed.

**E2e diagnosis escalation** (cross-package): [change authoring § implementation inner loop](../authoring/implementation.md#e2e-diagnosis-escalation).

Package workflows may further restrict narrowing per [validation tier](gates.md#e2e-validation-tiers-unit-focused--area-focused--full).
