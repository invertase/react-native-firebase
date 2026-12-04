---
type: Reference
title: 'E2e: gates and validation tiers'
description: 'Harness narrowing gate, platform coverage gate, unit-focused loop, one :test-cover at a time, e2e validation tiers, and before-merge.'
tags: [testing, e2e, gates, tiers]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: gates and validation tiers

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

### Harness narrowing gate (blocking)

**Both `unit-focused` and `area-focused` tiers require area narrowing before the first `:test-cover`.** The only difference between those tiers is whether `.only` is allowed and whether the full package-area spec loads — not whether the harness stays at full app load.

**Primary mechanism:** create a local **`tests/harness.overrides.js`** (gitignored) from [`tests/harness.overrides.example.js`](../../../tests/harness.overrides.example.js). Committed `tests/app.js` and `tests/globals.js` stay at full harness — do **not** edit them for module narrowing or `RNFBDebug`. See [local harness overrides](narrowing.md#local-harness-overrides-harnessoverridesjs).

| Mistake | Symptom | Gate impact |
| --- | --- | --- |
| Run `:test-cover` with no overrides (full harness) during `implementation` or `independent-review` | macOS/iOS/Android pass counts in the **hundreds or thousands** (all modules via `require.context`) | Run is **invalid** — does not close `implementation_gate` or `review_gate` |
| Edit only one platform block in `tests/app.js` (legacy pattern) while the other still pushes full list | macOS ~700 firestore tests pass; iOS/Android logs show `database`, `crashlytics`, etc. | Run is **invalid** on iOS/Android — use [overrides file](narrowing.md#local-harness-overrides-harnessoverridesjs) instead |
| Correct area harness via overrides | Pass counts match loaded module/spec scope ([sanity table](narrowing.md#sanity-check-by-platform)) | Expected |

**Apply locally before every `:test-cover` at unit-focused or area-focused tier** — even when git shows the full push harness. **Remove** `tests/harness.overrides.js` (or export `{}`) after the run when the branch keeps full harness (typical until **full** / pre-merge). Never commit `harness.overrides.js`.

**Validation report must state:** harness narrowed (yes/no), override file used (yes/no), which module/spec loads, whether pass counts match area scope, and **which platforms ran** with exit codes. A green full-app run is not a substitute.

<a id="platform-coverage-gate-blocking"></a>

### Platform coverage gate (blocking — no shortcuts)

**Both `unit-focused` (implementation) and `area-focused` (baseline-capture, independent-review) require e2e on every platform where the changed module loads in the committed harness** — not a subset for convenience.

Determine required platforms from committed [`tests/app.js`](../../../tests/app.js) platform blocks (use **committed** lists when deciding macOS vs native requirement, not a narrowed local harness):

| Platform class | When required |
| --- | --- |
| **macOS** (`Platform.other`) | Module appears in the committed `if (Platform.other)` list (or overrides `modules` includes it) |
| **iOS** and **Android** | Module appears in the committed `if (!Platform.other)` list (or overrides `modules` includes it) |

**What in the frozen diff triggers this gate**

| Frozen-diff touch | Required platforms |
| --- | --- |
| Native bridge / podspec / TurboModule spec / **committed** `packages/*/ios/generated/**` or `…/android/**/generated/**` | Every platform where the module loads (table above); rebuild per [Rules §3](rules.md#rules) before `:test-cover` |
| `packages/*/lib/**` (JS/TS runtime of a module that loads on native or macOS) | Same platform matrix as above for that module |
| **`packages/*/e2e/**`** (Detox/Jet specs for a package module) | **Same platform matrix** — area-narrowed `:test-cover` on **every** platform where that module loads, **even when the frozen diff has no native hunk for that OS** |

E2e-only diffs still exercise the same host/native clients as product code. Skipping Android because “only iOS sources changed” (or the reverse) is an **invalid shortcut** when `packages/<module>/e2e/**` is in the frozen tree and the module is on that platform’s harness list. Authoring evidence note: [change authoring § validation evidence](../authoring/gates.md#validation-evidence-blocking).

**Area-focused (`baseline-capture`, `independent-review`) — closes `review_gate` / baseline only when:**

1. Full loaded package spec(s) with [area narrowing](#harness-narrowing-gate-blocking) (no `.only`).
2. **Serial** `:test-cover` on **each required platform** above — pre-flight before **every** run.
3. Native platforms: `yarn tests:<platform>:build` before first `:test-cover` when native changed ([Rules §3](rules.md#rules)).
4. Validation handoff includes a **platform matrix**: platform, exit code, pass/fail/pending counts, log path.

**Invalid shortcuts (do not close gates):**

- “macOS + iOS minimum”; skipping **Android** when the module loads on Android.
- “Skip Android if time tight” or “Android fallback only if iOS failures look env-related” without a fresh Android run.
- Skipping a platform because the frozen diff has **no native sources for that OS** while `packages/*/e2e/**` (or `lib/**`) for a module that loads there **is** in the frozen tree.
- Substituting a prior implementer log for `independent-review` on the frozen tree.
- Treating **`yarn codegen:verify`** (or scripts/OKF-only Jest) as enough when `packages/*/ios/generated/**`, `packages/*/android/**/generated/**`, native shells, podspecs, or specs changed — those still need iOS + Android `:test-cover` ([Rules §3](rules.md#rules)).
- Closing pre-flight on port/HTTP checks alone when Metro/emulators are owned by another worktree ([checkout ownership](preflight.md#services-checkout-ownership-blocking)).

**Module-specific skip:** only when the module is **absent** from that platform’s harness list (e.g. `messaging` is not on macOS). Record in the work-queue **Notes** — not an oral exception.

**Unit-focused (`implementation`) — native or package e2e touched:** macOS first when the path is TS/web-only; when the module loads on iOS **and** Android, run **both** before closing `implementation_gate` (same narrowing; `.only` OK locally; never commit). Package `e2e/**` edits follow the same matrix as native for that module.

See also: [coverage design § platform parity](../code-coverage/policy.md#coverage-expectations-policy), [validation checklist § handoff](../validation/evidence-and-handoff.md#handoff-checklist).

**Checklist (copy before first run):**

1. `tests/harness.overrides.js` exists with correct `modules` (almost always include `'app'`) and `RNFBDebug: true`.
2. Overrides `modules` lists only the package under change (e.g. `['app', 'firestore']`).
3. Spec load uses direct `require` of the area spec — not `require.context` for all packages — when sub-suite narrowing applies; otherwise full package `require.context` is OK when the module list is narrowed.
4. No `.only` when tier is **area-focused**; `.only` optional when tier is **unit-focused**.
5. Grep log: pass count consistent with area scope ([sanity table](narrowing.md#sanity-check-by-platform)), not a full-app load (hundreds or thousands of tests across unrelated modules).

### Unit-focused-tier iteration loop

For `implementation` work type — validation tier **unit-focused** ([change authoring workflow](../authoring/implementation.md#implementation-inner-loop)):

1. [Pre-flight](preflight.md#pre-flight-is-the-host-clear-to-start) — [prepare completion gate](preflight.md#prepare-completion-gate-blocking) when `lib/**` changed, [host-clear probes](preflight-host-clear.md#host-clear-probes), services ready, **harness overrides in place** (step 3), **`RNFBDebug: true`** via overrides; if probes fail, [pre-flight recovery](recovery.md#pre-flight-recovery) first.
2. Edit e2e/spec; add `.only` if needed; never commit overrides or `.only`.
3. macOS first when TS-only: `yarn tests:macos:test-cover 2>&1 | tee /tmp/rnfb-e2e-macos.log` — wait for exit code ([stalled run](recovery.md#stalled-run-detection) if markers stop).
4. If macOS green and native touched: `yarn tests:<platform>:build && yarn tests:<platform>:test-cover 2>&1 | tee /tmp/rnfb-e2e-<platform>.log`; one platform at a time.
5. Grep log tail → fix → repeat from step 1.
6. When `implementation_gate` closes, next work type is `documentation?` then `independent-review` at **area-focused** tier — [change authoring § primary loop](../authoring/loop.md#primary-loop); [frozen tree](../authoring/review-and-commit.md#frozen-tree); no `.only`; area narrowing per package workflow.

<a id="one-test-cover-at-a-time"></a>

### One `:test-cover` at a time

**Serial default** for gate closure and unslotted hosts — see [host rule](../authoring/implementation.md#host-rule). Slotted exception: [parallel e2e topology](environment.md#parallel-e2e-topology) + [configurable e2e environment](environment.md#configurable-e2e-environment).

| Rule | Requirement |
| --- | --- |
| **One unslotted e2e at a time** | Wait for prior shell exit code + short log summary (unless each run has distinct slotted ports/devices per [parallel e2e topology](environment.md#parallel-e2e-topology)) |
| **No overlapping tiers** | Never run unit-focused-tier and area-focused-tier `:test-cover` concurrently on one host |
| **Clean pre-flight every run** | [Pre-flight](preflight.md#pre-flight-is-the-host-clear-to-start) — [host-clear probes](preflight-host-clear.md#host-clear-probes), services, harness tier |
| **Firestore Pipelines e2e** | Same serial `:test-cover` rule. Authoring loop: [change authoring primary loop](../authoring/loop.md#primary-loop) (`documentation?` before frozen `independent-review`). Harness: [pipeline area harness](../../packages/firestore/pipeline-implementation-workflow.md#pipeline-area-harness) |

Tier scope table: [E2e validation tiers](#e2e-validation-tiers-unit-focused--area-focused--full).

Each run owns its blocking `:test-cover` and returns summaries only.

## E2e validation tiers (unit-focused / area-focused / full)

All tiers use [canonical commands](rules.md#rules), [host rule](../authoring/implementation.md#host-rule), and clean [pre-flight](preflight.md#pre-flight-is-the-host-clear-to-start). Tier names describe **scope** — see [iteration vocabulary](../iteration-vocabulary.md#validation-tier-identifiers). Public OKF owns the terms, gates, and commands.

| Validation tier | E2e scope | Narrowing allowed | Typical work type |
| --- | --- | --- | --- |
| **Unit-focused** | Fast loop while product code is changing | `harness.overrides.js` + optional `.only` / sub-suite `require` in `tests/app.js` — **never commit** | `implementation` |
| **Area-focused** | Full loaded spec(s) for the package/area under change | **`harness.overrides.js`** required; **no** `.only` | `baseline-capture`, `independent-review` |
| **Full** | Unfocused — all modules, all platforms | Delete overrides file — committed full harness only | `pre-merge-validation` |

**Universal rules:**

- **Serial default** for gate closure — one unslotted `:test-cover` at a time. Slotted cross-platform concurrency only per [parallel e2e topology](environment.md#parallel-e2e-topology) (still never two of the **same** platform from one worktree).
- Every run starts from **verified [pre-flight](preflight.md#pre-flight-is-the-host-clear-to-start)**; if probes fail, [pre-flight recovery](recovery.md#pre-flight-recovery) before another run.
- Use **only** canonical commands from this doc.
- Never overlap unit-focused-tier and area-focused-tier `:test-cover` on one host.

See also: [unit-focused-tier loop](#unit-focused-tier-iteration-loop), [one :test-cover at a time](#one-test-cover-at-a-time), [pre-merge](#before-merge-pr-handoff).

## Before merge (PR handoff)

Pre-merge applies once to the branch commit stream before merge/push intended for merge, not after every commit.

1. Remove all narrowing ([full tier](#e2e-validation-tiers-unit-focused--area-focused--full)): delete `tests/harness.overrides.js` (or `{}`), revert any temporary `require.context` → single `require` edits in `tests/app.js`, remove all `.only`, remove native instrumentation. Committed `tests/globals.js` / `tests/app.js` stay at full harness defaults — do not revert durable product wiring (e.g. `NativeRNFBTurbo*` proxy).
2. [Pre-flight](preflight.md#pre-flight-is-the-host-clear-to-start) — [host-clear probes](preflight-host-clear.md#host-clear-probes) pass before each platform run.
3. Rebuild when needed (`tests:<platform>:build`; `yarn lerna:prepare` for `lib/**`). After TurboModule codegen or native bridge edits, see [TurboModule stale toolchain](platform-troubleshooting.md#turbomodule-stale-toolchain-blocking).
4. Full unfocused suite with coverage on **iOS, Android, macOS** — one platform at a time, all green.
5. Record [validation evidence package](../validation/evidence-and-handoff.md#validation-evidence-package) and [coverage evidence package](../code-coverage/policy.md#coverage-evidence-package) when lib/native touched — required before merge or push ([change authoring § validation evidence](../authoring/gates.md#validation-evidence-blocking)).
