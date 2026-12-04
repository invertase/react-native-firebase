---
type: Reference
title: 'Route: e2e run or e2e spec change'
description: 'Files to load per step for any yarn tests:* e2e run, and for diffs under packages/*/e2e/**.'
tags: [routes, testing, e2e, detox, jet]
timestamp: 2026-12-02T00:00:00Z
---

# Route: e2e run or e2e spec change

**Use when:** the diff touches `packages/*/e2e/**` or the e2e test app under `tests/**` or `tests-macos/**` (with [native](native.md) too for `tests/{ios,android}/**`), or another route sends you here to run `:test-cover`. An `e2e/**` diff needs area-narrowed `:test-cover` on **every** platform where that module loads, even with no native hunk for that OS ([platform coverage gate](../testing/e2e/gates.md#platform-coverage-gate-blocking)). Commands are only `yarn tests:*` ([agent rule](../testing/running-e2e.md#agent-rule-read-first)).

**Tiers:** `unit-focused` while implementing, `area-focused` for baseline and frozen review, `full` once before merge ([e2e validation tiers](../testing/e2e/gates.md#e2e-validation-tiers-unit-focused--area-focused--full)). One unslotted `:test-cover` at a time per host ([host rule](../testing/authoring/implementation.md#host-rule)).

Load one step at a time. Token counts include this file and `AGENTS.md`.

| Step | Load | About |
| --- | --- | --- |
| 1. Once per checkout | [prerequisites](../testing/e2e/prerequisites.md); before any native `:build`, [install / patch / fmt gate](../testing/commands/native-build-gate.md#install-patch-fmt-gate-blocking) | 5,000 |
| 2. Rules and gates | [rules](../testing/e2e/rules.md) (packager, emulators, when to rebuild, always `:test-cover`, what not to do), [gates and tiers](../testing/e2e/gates.md) (harness narrowing, platform matrix, one run at a time) | 8,500 |
| 3. Narrow the harness | [narrowing](../testing/e2e/narrowing.md): gitignored `tests/harness.overrides.js` with `modules` and `RNFBDebug: true`; never commit it | 4,000 |
| 4. Pre-flight, before every run | [pre-flight](../testing/e2e/preflight.md) (prepare complete, services ready, checkout ownership, harness tier) and [host clear](../testing/e2e/preflight-host-clear.md) | 8,000 |
| 5. Run and watch | [running one iteration](../testing/e2e/run-loop.md), [startup fail-fast poll](../testing/e2e/startup-fail-fast.md) | 5,000 |
| 6. On failure or stall | [recovery and diagnosis](../testing/e2e/recovery.md), [platform troubleshooting](../testing/e2e/platform-troubleshooting.md), [e2e diagnosis escalation](../testing/authoring/implementation.md#e2e-diagnosis-escalation) | 8,000 |
| 7. Evidence | Platform matrix (platform, exit code, pass/fail/pending, log path) and harness statement ([harness narrowing gate](../testing/e2e/gates.md#harness-narrowing-gate-blocking)); [validation evidence package](../testing/validation/evidence-and-handoff.md#validation-evidence-package); coverage post-process when lib/native changed ([native coverage](../testing/code-coverage/native.md)) | 5,500 |

## Only when needed

- Slotted parallel runs: [environment and slot topology](../testing/e2e/environment.md), [slotted parallel](../testing/e2e/slotted-parallel.md), [iOS slot simulators](../testing/e2e/slot-devices.md), [slot env variables](../testing/e2e/slot-env-variables.md) (reference table).
- Full tier before merge: [before merge](../testing/e2e/gates.md#before-merge-pr-handoff) (delete overrides, all platforms) or [`yarn test:full`](../testing/e2e/full-suite.md).
- macOS App Check custom-provider specs: [helper secret recipe](../testing/commands/e2e.md#app-check-e2e-helper-secret) (capture and merge only).
- Cloud-backed suites and helper callables: [Firebase testing project](../testing/firebase-testing-project.md).
