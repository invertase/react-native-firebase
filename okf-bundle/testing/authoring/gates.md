---
type: Reference
title: 'Change authoring: gates and evidence'
description: 'Gate close conditions, blocking validation evidence per gate, and forbidden shortcuts.'
tags: [testing, workflow, gates, evidence]
timestamp: 2026-12-02T00:00:00Z
---

# Change authoring: gates and evidence

Part of [Change authoring workflow](../change-authoring-workflow.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Gates

| Gate | Closes when |
| --- | --- |
| `implementation` | `implementation` work type complete — code plus **unit-focused**-tier checks green on **every required platform** when native bridge, **committed `**/generated/**`**, podspec/spec/codegen wiring, macOS TS/runtime path, **or** `packages/*/e2e/**` changed ([platform coverage gate](../e2e/gates.md#platform-coverage-gate-blocking); [running e2e § Rules #3](../e2e/rules.md#rules)); [static analysis](../validation/lint.md#lint-and-formatting) green on the diff |
| `coverage_evidence` | [Coverage evidence package](../code-coverage/policy.md#coverage-evidence-package) attached with verdict line — **required** when frozen diff touches `packages/*/lib/**`, native bridge (`packages/*/{android,ios}/**`), **or** `packages/app/**/*.rb`; otherwise `n/a` |
| `review` | `independent-review` complete — **area-focused**-tier checks green on frozen tree; applicable [validation checklist](../validation-checklist.md) rows green (including static analysis); **`coverage_evidence` gate closed** when required; **OKF bundle scan** when `okf-bundle/` reference docs, `AGENTS.md`, or `CONTRIBUTING.md` are in the frozen tree ([§ OKF bundle review](../validation/okf-review.md#okf-bundle-review)); **every review finding resolved** ([§ quality standards](quality-standards.md#quality-standards)) |
| `commit` | Durable commit exists for the item **after** `implementation`, `coverage_evidence` (when required), and `review` gates closed with [recorded evidence](#validation-evidence-blocking). When those OKF/`AGENTS.md`/`CONTRIBUTING.md` files changed, close only after the frozen scan. **Fix** OKF contract violations before **`git commit`** — the frozen scan reports only |

**Trust rule:** Code on disk or in git with `review` still **open** is unverified until `independent-review` closes the gate.

Follow-up **splits by what failed** ([§ frozen tree](review-and-commit.md#frozen-tree), [§ quality standards](quality-standards.md#quality-standards)): product/tests/lint → **`implementation`**; `okf-bundle/` / `AGENTS.md` / `CONTRIBUTING.md` → **`documentation`** then another frozen `independent-review`. Do not send every finding to `documentation`.

<a id="validation-evidence-blocking"></a>

### Validation evidence (blocking)

Gates close **only** when **recorded evidence** shows the required validation tier ran and passed. Assumed green, summaries without exit codes, or "tests passed earlier" without a log path **do not** close a gate.

| Gate | Minimum evidence (record in work-queue notes or review handoff) |
| --- | --- |
| **`implementation`** | Prepare/tsc/jest **exit codes**; when `packages/app/**/*.rb` or `packages/app/__tests__/*_test.rb` touched: **`yarn tests:ios:ruby` exit 0** + `coverage/ios-ruby/lcov.info` ([validation checklist § iOS Ruby](../validation/native-unit.md#ios-ruby-unit-tests)); when native bridge, **`packages/*/ios/generated/**` / `packages/*/android/**/generated/**`**, podspec/spec/codegen wiring, macOS runtime, **or** `packages/*/e2e/**` touched: **e2e pass count per required platform** + log path (e.g. `/tmp/rnfb-e2e-*.log`) — package e2e specs require the same [platform coverage](../e2e/gates.md#platform-coverage-gate-blocking) matrix even with no native hunk for that OS; **`yarn codegen:verify` alone does not close this**; [lint and formatting](../validation/lint.md#lint-and-formatting) evidence (by-tree scripts; exit 0) |
| **`coverage_evidence`** | When lib/native bridge **or** `packages/app/**/*.rb` touched: full [coverage evidence package](../code-coverage/policy.md#coverage-evidence-package) at `.agents/reports/<item>/coverage-evidence.md` (or work-queue notes) including **verdict line**; post-process native artifacts after fresh e2e ([coverage design § reading per-file](../code-coverage/local.md#reading-per-file-coverage-locally)); Ruby: [§ iOS Ruby SimpleCov](../code-coverage/local.md#ios-ruby-simplecov) |
| **`review`** | Frozen-tree re-run of area-focused checklist; [lint and formatting](../validation/lint.md#lint-and-formatting) evidence (check-only by-tree); **`coverage_evidence` gate closed** when required (native, **`**/generated/**`**, `packages/*/lib/**` bridge code, **or** `packages/app/**/*.rb`); **OKF bundle scan report** when `okf-bundle/` reference docs, `AGENTS.md`, or `CONTRIBUTING.md` in the frozen tree ([§ OKF bundle review](../validation/okf-review.md#okf-bundle-review)); compare:types row for touched registered package; e2e evidence must include [services checkout ownership](../e2e/preflight.md#services-checkout-ownership-blocking) when platforms ran |
| **`commit`** | Prior gates closed **with evidence**; no `.only` / harness overrides staged; OKF contract violations **fixed before `git commit`** when those files changed (frozen scan was report-only) |
| **Publication** (`git push`, force-push, PR refresh) | **`review` gate closed on the exact commits being published**; evidence still valid (no product edits since last area-focused run) |

**Investigate before close:** Any coverage plateau, parity asymmetry, or review finding gets **root-cause analysis** — add tests, delete dead code, or record an [acceptable exception](quality-standards.md#acceptable-exceptions) with evidence. Do not label gaps "informational" or "defensive" without wire/runtime proof.

<a id="forbidden-shortcuts"></a>

### Forbidden shortcuts

- **`git commit`** while the current work type's validation tier is incomplete or evidence is missing — including **`coverage_evidence` gate open** when lib/native bridge touched.
- **Jet NYC `text-summary` after narrowed e2e** as coverage proof for native or `packages/*/lib/**` changes — it measures remapped TS only; use Jacoco/lcov on **changed files** ([coverage design § anti-patterns](../code-coverage/policy.md#anti-patterns-not-coverage-evidence)).
- **`git push` / force-push / PR update** claiming remediation or review-green **without** fresh area-focused evidence after the last product edit on the published commits.
- **History rewrite** (rebase, amend stack) **without** re-running validation for the rewritten scope — prior green results are **invalid**.
- **Self-accepted** parity or coverage gaps — only [acceptable exceptions](quality-standards.md#acceptable-exceptions) with user confirmation or intractability evidence in durable OKF (e.g. parity registry row).
- **`yarn codegen:verify` (or scripts/OKF-only static checks) instead of platform e2e** when committed `packages/*/ios/generated/**`, `packages/*/android/**/generated/**`, native shells, podspecs, or TurboModule specs changed — [running e2e § Rules #3](../e2e/rules.md#rules) / [platform coverage](../e2e/gates.md#platform-coverage-gate-blocking).
- **Pre-flight that only checks ports/HTTP** while Metro or Firebase emulators belong to another worktree — [services checkout ownership](../e2e/preflight.md#services-checkout-ownership-blocking).

Publication is not a separate work type; it follows the same evidence bar as `review` + `commit`.
