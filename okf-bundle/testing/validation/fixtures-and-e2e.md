---
type: Reference
title: 'Validation: Expo, RN CLI fixtures and e2e'
description: 'Expo example link, RN CLI prebuilt RNCore compile, and e2e-with-coverage validation rows.'
tags: [testing, validation, expo, e2e]
timestamp: 2026-12-02T00:00:00Z
---

# Validation: Expo, RN CLI fixtures and e2e

Part of [Validation checklist](../validation-checklist.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Expo example and documented-path iOS link (not e2e)

`test-expo/` is a user-facing Expo example **and** the documented-path iOS link closer. Closer: **`yarn test-expo:ios:link`** only (build-only; does not launch) — [agent command policy](../agent-command-policy.md). Typecheck: **`yarn tsc:compile:test-expo`**. JS lint: **`yarn lint:js`** (already includes `test-expo/`; do not invent a second lint entrypoint). Not Detox; do not add `yarn tests:ios:*` or ad-hoc `expo prebuild` / `xcodebuild` / `cd test-expo && …` as those gates. App package: [packages/app](../../packages/app/index.md).

## RN CLI prebuilt RNCore iOS compile (not e2e)

Workspace fixture `test-rn-bare/`: **`yarn test-rn-bare:ios:build`** then **`yarn test-rn-bare:ios:launch-smoke`** (iOS 27 UIScene gate; CI runs both, and again for the dynamic Firebase probe with facade-reference, framework-load, and configure assertions — [probe launch smoke](../commands/fixtures.md#dynamic-firebase-probe-launch-smoke)) — [agent command policy](../agent-command-policy.md). Not Detox; not the Expo link/launch closers; do not add `yarn tests:ios:*` or ad-hoc `pod` / `xcodebuild` / `simctl` as those closers. App package: [packages/app](../../packages/app/index.md).

## E2e with coverage

[Pre-flight](../e2e/preflight.md#pre-flight-is-the-host-clear-to-start) (host-clear probes + services + **[checkout ownership](../e2e/preflight.md#services-checkout-ownership-blocking)** + harness tier) before every run — [agent command policy](../agent-command-policy.md) and [e2e agent rule](../running-e2e.md#agent-rule-read-first): use **only** `yarn tests:*` commands from [running e2e](../running-e2e.md). Match harness to work type — **unit-focused**/**area-focused** never use full app load ([running e2e § harness](../e2e/preflight.md#3-harness-matches-validation-tier)).

Commands: [Running e2e tests](../running-e2e.md). Post-process: [Coverage design](../coverage-design.md) (iOS `tests:ios:test:process-coverage`, Android `tests:android:unit` + `tests:android:post-e2e-coverage` → merged `jacocoTestReport`).

Some suites hit **cloud APIs**, e.g. Firestore Pipelines → `pipelines-e2e` Enterprise DB ([pipelines.md](../../packages/firestore/pipelines.md#backend-cloud-enterprise-not-the-local-emulator)).
