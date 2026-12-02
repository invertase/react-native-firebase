---
type: Reference
title: 'Validation: when to run what'
description: 'Validation scope and allowed shortcuts per work type.'
tags: [testing, validation, work-types]
timestamp: 2026-12-02T00:00:00Z
---

# Validation: when to run what

Part of [Validation checklist](../validation-checklist.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## When to run what

<a id="work-types"></a>

Work types and tiers: [change authoring workflow](../authoring/loop.md#work-types). Term ids: [iteration vocabulary](../iteration-vocabulary.md).

| Work type | Scope | Shortcuts |
| --- | --- | --- |
| `gap-analysis` | `compare:types`, config read, SDK declarations | n/a |
| `baseline-capture` | Full loaded spec(s) + e2e on [**every required platform**](../e2e/gates.md#platform-coverage-gate-blocking) | **area-focused** tier; [area narrowing required](../e2e/gates.md#harness-narrowing-gate-blocking); no `.only`, no `:test-cover-reuse`; **no platform shortcuts** |
| `implementation` | Unit-focused Jest + e2e on **every required platform** when native bridge, **committed `**/generated/**`**, podspec/spec/codegen wiring, or macOS TS/runtime path changed — **Jest-only / `yarn codegen:verify` do not close `implementation_gate`**; `lib/**` edits need `yarn lerna:prepare` + Metro restart, not platform `:build` for JS alone ([running e2e § Rules #3](../e2e/rules.md#rules)) | **unit-focused** tier; [harness overrides + RNFBDebug](../e2e/narrowing.md#local-harness-overrides-harnessoverridesjs) before `:test-cover`; optional `.only` / sub-suite for diagnosis; [platform coverage gate](../e2e/gates.md#platform-coverage-gate-blocking) — no platform shortcuts |
| `documentation` | Promote user docs + durable OKF + `AGENTS.md` + `CONTRIBUTING.md` on the same change set **before** `independent-review` | none — does **not** run the [OKF bundle scan](okf-review.md#okf-bundle-review); loop: [change authoring § work types](../authoring/loop.md#work-types) |
| `independent-review` | Full checklist; e2e on **every required platform** (macOS / iOS / Android per harness); **this pass is the OKF scan** when `okf-bundle/` reference docs, `AGENTS.md`, or `CONTRIBUTING.md` are in the frozen tree | **area-focused** tier; [platform coverage gate](../e2e/gates.md#platform-coverage-gate-blocking) — **no shortcuts**; [frozen tree](../authoring/review-and-commit.md#frozen-tree) (report-only except revert `.only`); never commit overrides, sub-suite `.only`, or temporary `tests/app.js` edits ([fail-fast §](../e2e/narrowing.md#fail-fast-rnfbdebug-and-sub-suite-narrowing)) |
| `commit` | Stage after gates closed | [change authoring § commit](../authoring/review-and-commit.md#commit) — staging only; OKF contract findings → `documentation?` then re-scan |
| `pre-merge-validation` | Full unfocused suite | **full** tier — [running-e2e § merge](../e2e/gates.md#before-merge-pr-handoff); entire PR branch, once |
