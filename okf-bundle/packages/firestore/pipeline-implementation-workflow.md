---
type: Reference
title: Firestore Pipelines implementation workflow
description: Pipeline-specific artifacts for compare-types exports, serialization, coverage snapshots, and area harness setup — extends the cross-package change authoring workflow.
tags: [firestore, pipelines, compare-types, workflow, coverage]
timestamp: 2026-06-26T00:00:00Z
---

# Firestore Pipelines implementation workflow

Pipeline-specific requirements for one `.github/scripts/compare-types/configs/firestore-pipelines.ts` export (or equivalent parity item). **Shared loop:** [change authoring workflow](../../testing/change-authoring-workflow.md).

**Policy:** [OKF documentation and commit policy](../../documentation-policy.md).

## Read first

| Topic | Document |
|-------|----------|
| **Change authoring loop** | [change-authoring-workflow.md](../../testing/change-authoring-workflow.md) |
| Bridge design, subqueries, coercion | [pipelines.md](pipelines.md) |
| Live gate snapshots | Linear project work-queue document ([work-queue documents](../../documentation-policy.md#work-queue-documents)) |
| Work types, tiers, gates | [change-authoring-workflow.md](../../testing/change-authoring-workflow.md); term ids: [iteration-vocabulary.md](../../testing/iteration-vocabulary.md) |
| E2e commands | [running-e2e.md](../../testing/running-e2e.md) |
| Coverage policy | [coverage-design.md](../../testing/coverage-design.md) |
| Validation commands | [validation-checklist.md](../../testing/validation-checklist.md) |
| Serialization tests per export | [serialization-testing.md](serialization-testing.md) |
| Compare-types machinery | `.github/scripts/compare-types/README.md` |

## Pipeline hard gates

In addition to [change authoring gates](../../testing/authoring/gates.md#gates):

| Gate | Requirement |
|------|-------------|
| Gap analysis | Export confirmed against firebase-js-sdk; platform support verified; semantic dependencies identified |
| Baseline coverage | `snapshot-pipeline-coverage.sh before-<export>` stdout recorded |
| Implementation | Public API, lowering, Jest, [serialization-testing.md](serialization-testing.md), consumer type-test, **unit-focused** e2e |
| Review coverage | `after-<export>` snapshot; [coverage completion signal](../../testing/code-coverage/policy.md#coverage-as-completion-signal) |
| Review e2e | Full `Pipeline.e2e.js` on macOS, iOS, Android — **area-focused** tier; no `.only` |
| Compare-types | Remove `missingInRN` entry when RNFB shape matches firebase-js-sdk |

### Coverage snapshots

After full 3-platform e2e:

```bash
bash scripts/snapshot-pipeline-coverage.sh before-<export-name>
bash scripts/snapshot-pipeline-coverage.sh after-<export-name>
```

## Compare-types gap analysis

Primary backlog: **`missingInRN`** in `.github/scripts/compare-types/configs/firestore-pipelines.ts`.

1. Read the config in **file order**.
2. Select first still-relevant `missingInRN` entry unless a semantic companion must ship first.
3. Confirm shape from installed SDK:
   - `node_modules/firebase/package.json` → `exports["./firestore/pipelines"]`
   - `node_modules/@firebase/firestore/pipelines/pipelines.d.ts`
   - `node_modules/@firebase/firestore/dist/pipelines.esm.js`
4. Check feasibility via [pipelines.md](pipelines.md). If any required platform blocked, **stop**.
5. Run `yarn compare:types` to confirm the entry is still undocumented drift (not stale).
6. Note ordering dependencies; do not skip ahead without user approval.

`compare-types` config is backlog, not permission.

### Shape differences: `differentShape` / `extraInRN`

Every documented difference must clear the [compare-types justification bar](../../../.github/scripts/compare-types/README.md#justification-bar). Avoidable drift is aligned to firebase-js-sdk and the entry removed; do not introduce new `differentShape` / `extraInRN` drift when implementing a `missingInRN` export.

## Pipeline `implementation`

- Follow [pipelines.md](pipelines.md) patterns only; no one-export abstraction.
- **Serialization blocking:** [serialization-testing.md](serialization-testing.md) all four checks.
- Trace patterns in `packages/firestore/lib/pipelines/`, `internal.ts`, native parsers, web bridge.
- Implement public API matching firebase-js-sdk **exactly** (including lowercase string unions — native may normalize internally).
- Add Jest, consumer `type-test.ts`, serialization matrix, e2e cases.
- **Unit-focused** tier per [change authoring § implementation inner loop](../../testing/authoring/implementation.md#implementation-inner-loop) and [pipeline area harness](#pipeline-area-harness) below.

## Pipeline `independent-review`

On a **frozen tree** — full [change authoring § independent-review](../../testing/authoring/review-and-commit.md#independent-review), plus:

- Full `Pipeline.e2e.js` e2e + coverage on all platforms; `after-<export>` snapshot.
- Compare coverage to baseline; touched-file coverage must rise until intractable limits or plateau → refactor.

## Pipeline area harness

Extends [change authoring § harness narrowing](../../testing/authoring/implementation.md#harness-narrowing). **How:** [running e2e § local harness overrides](../../testing/e2e/narrowing.md#local-harness-overrides-harnessoverridesjs). Do **not** edit committed `tests/app.js` / `tests/globals.js` for module narrowing. Frozen `independent-review` is [report-only except revert `.only`](../../testing/authoring/review-and-commit.md#frozen-tree).

**Override values** (required for `unit-focused` and `area-focused` before `:test-cover`):

```javascript
module.exports = {
  RNFBDebug: true,
  modules: ['app', 'firestore'],
};
```

**Area spec:** `packages/firestore/e2e/Pipeline.e2e.js` (committed firestore `require.context` loads it). **Area-focused** / frozen review: overrides only; no `.only`; do not replace `require.context`. **Unit-focused** may optionally narrow to that spec via [running e2e § spec loading](../../testing/e2e/narrowing.md#local-harness-overrides-harnessoverridesjs) — **never commit**; **never** on frozen `independent-review`.

**Sanity check:** [running e2e § sanity check by platform](../../testing/e2e/narrowing.md#local-harness-overrides-harnessoverridesjs) — ~**700** firestore-only via overrides; ~**100** only if unit-focused Pipeline spec narrowing. Pass counts in the **thousands** mean full app load — stop ([running-e2e § gate](../../testing/e2e/gates.md#harness-narrowing-gate-blocking)).

## Pipeline `documentation`

On the same change set **before** `independent-review` — [change authoring § primary loop](../../testing/authoring/loop.md#primary-loop). This work type promotes durable text; the OKF scan is the frozen review ([§ OKF bundle review](../../testing/validation/okf-review.md#okf-bundle-review)).

**User docs**

- Page or section under `docs/firestore/pipelines/`
- Parity table row on pipelines overview
- `docs.json` sidebar entry for new pages
- [Validation checklist § lint and formatting](../../testing/validation/lint.md#lint-and-formatting)

**OKF bundle maintenance**

- Update `pipelines.md`, `serialization-testing.md`, or this file for changed bridge behavior/gotchas/rules.
- Cross-cutting testing/coverage learnings go in `okf-bundle/testing/`.
- Record non-obvious choices in OKF, not only commit messages.

## Pipeline `commit`

```text
feat(firestore): expose pipeline <export-name>
```

**Never stage:** `tests/harness.overrides.js`, any `.only` — [change authoring § commit](../../testing/authoring/review-and-commit.md#commit).

Before `git commit`: [validation evidence package](../../testing/validation/evidence-and-handoff.md#validation-evidence-package) recorded; [coverage evidence package](../../testing/code-coverage/policy.md#coverage-evidence-package) when lib/native bridge touched ([change authoring § commit](../../testing/authoring/review-and-commit.md#commit)).

## Gotchas

- **macOS is first-class** — web SDK interop; parity bugs often appear there first.
- **Serialization ≠ types** — `compare:types` and `type-test.ts` do not validate `.serialize()` output.
- **Never add zero-argument helpers** to `EXPRESSION_METHOD_NAMES` (invalid fluent chains).
- **Two native expression builders per platform** — edit the live path; use coverage to disambiguate ([pipelines.md § Cross-platform e2e](pipelines.md#two-expression-builders-per-platform--edit-the-live-one)).
- iOS profraw pull can flake — retry once before treating as environment failure.

Live probe status is ephemeral and lives in the work item's Linear work-queue document.
