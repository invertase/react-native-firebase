---
type: Reference
title: 'Change authoring: implementation pass'
description: 'Host rule, implementation inner loop, platform SDK bridge contracts, e2e diagnosis escalation, and harness narrowing per tier.'
tags: [testing, workflow, implementation]
timestamp: 2026-12-02T00:00:00Z
---

# Change authoring: implementation pass

Part of [Change authoring workflow](../change-authoring-workflow.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Host rule

On a shared dev host during change authoring:

- One unslotted `:test-cover` at a time — never overlap **unit-focused**-tier and **area-focused**-tier runs. Slotted cross-platform concurrency (distinct worktrees/ports/devices): [running e2e § parallel topology](../e2e/environment.md#parallel-e2e-topology).
- Every run starts from [running e2e § pre-flight](../e2e/preflight.md#pre-flight-is-the-host-clear-to-start) (host-clear probes, services ready, **[checkout ownership](../e2e/preflight.md#services-checkout-ownership-blocking)**, harness tier).
- Use only [canonical e2e commands](../e2e/rules.md#rules). Startup-fail markers → [startup fail-fast poll](../e2e/startup-fail-fast.md#startup-fail-fast-poll) (do not wait the full `launchApp` timeout). Stalled runs → [stalled run detection](../e2e/recovery.md#stalled-run-detection).

## `implementation` inner loop

```mermaid
flowchart TD
  P0[Pre-flight: host clear, services, harness tier]
  P1[Edit product code + tests]
  P2[Jest — package or scoped paths]
  P3{Native touched?}
  P3 -->|no| P4[macOS e2e when TS/runtime path]
  P3 -->|yes| P5["native rebuild + platform e2e"]
  P4 --> P6{Green?}
  P5 --> P6
  P6 -->|no| P1
  P6 -->|yes| STATIC[Static analysis — validation checklist § lint]
  STATIC --> DONE([Close implementation gate])
  P0 --> P1
```

**Host rule:** one `:test-cover` at a time; never overlap **unit-focused** and **area-focused** tiers on one host ([§ host rule](#host-rule)).

**Static analysis before handoff:** Before closing the **`implementation`** gate, run the [validation checklist § lint and formatting](../validation/lint.md#lint-and-formatting) rows that match the diff. Fix violations in product code — do not hand off with lint failures. Commands live only in that section.

Step detail: [running e2e § unit-focused iteration loop](../e2e/gates.md#unit-focused-tier-iteration-loop).

<a id="platform-sdk-bridge-contracts"></a>

### Platform SDK bridge contracts (blocking)

Before changing native bridge code that calls a **platform SDK** (Firebase Android/iOS, OS APIs, vendor SDKs, etc.):

1. **Read each platform's official API signature and docs independently** — do not assume Android, iOS, and Web behave the same because the RNFB bridge presents a unified JavaScript surface.
2. **Verify null vs empty string** — many SDKs treat absent values (`null`/`nil`) and empty strings (`""`) differently; map bridge fields to the SDK parameter the docs specify for "absent" values.
3. **Do not apply defensive parity** — fixing platform A does not justify the same change on platform B without checking B's contract (e.g. `@Nullable` vs `nonnull`, optional vs required).
4. **Record evidence** — link or cite the reference URL / header signature in the work queue note or triage report when the fix is native-only on one platform.

<a id="e2e-diagnosis-escalation"></a>

### E2e diagnosis escalation

When **`unit-focused`** e2e fails and product cause is unclear:

1. Confirm [pre-flight](../e2e/preflight.md#pre-flight-is-the-host-clear-to-start) was complete ([prepare completion gate](../e2e/preflight.md#prepare-completion-gate-blocking) when `lib/**` changed, host-clear probes, services, harness overrides, **`RNFBDebug: true`** via overrides).
2. If the **same failure repeats** on back-to-back runs with no assertion progress and the host is known clean → **sub-suite narrow** ([running e2e § fail-fast](../e2e/narrowing.md#fail-fast-rnfbdebug-and-sub-suite-narrowing)): one spec file or `describe.only` on the failing band (e.g. aggregate `count()` / `average()` / `sum()` only). Still **unit-focused**; never commit narrowing.
3. If sub-suite runs still fail without actionable assertion text → add **temporary native instrumentation** (NSLog, `adb logcat` tags, etc.) on the code path under test; use [running e2e § diagnosing hangs](../e2e/recovery.md#diagnosing-hangs) for log commands. **Remove instrumentation before `commit`** and before **`area-focused`** gate closure on a frozen tree.
4. Do not treat Jet WS disconnect / orchestration timeout alone as product failure — [stalled run detection](../e2e/recovery.md#stalled-run-detection) and pre-flight recovery first.

This escalation is general change authoring. Work queues record outcomes; they do not restate this loop.

## Harness narrowing

**Before the first `:test-cover` at `unit-focused` or `area-focused` tier:** create local [`tests/harness.overrides.js`](../../../tests/harness.overrides.example.js) even when the branch commit has full harness — [running e2e § local harness overrides](../e2e/narrowing.md#local-harness-overrides-harnessoverridesjs). Set `modules` to the package area and **`RNFBDebug: true`**. Full app load is **`full`** tier only (delete overrides file).

| Kind | `implementation` (**unit-focused**) | `independent-review` (**area-focused**) | `pre-merge-validation` (**full**) | `commit` |
| --- | --- | --- | --- | --- |
| **Area narrowing** | Required before `:test-cover` (overrides file) | Required before `:test-cover` | Delete overrides — all modules | Never commit overrides |
| **`RNFBDebug: true`** | Required in overrides before `:test-cover` | Required in overrides before `:test-cover` | Delete overrides / `false` | Never |
| **Single-test** (`.only`) | Allowed (diagnosis) | Revert | Revert | Never |
| **Single-suite** (`describe.only` / one spec file) | Allowed (diagnosis only — [escalation](#e2e-diagnosis-escalation)) | Revert | Revert | Never |

Package workflows define **which module/spec** to load (e.g. Firestore → [pipeline implementation workflow § narrowing](../../packages/firestore/pipeline-implementation-workflow.md#pipeline-area-harness)).

**Sanity check:** pass counts must match loaded scope — not full-app totals ([running e2e § gate](../e2e/gates.md#harness-narrowing-gate-blocking)).
