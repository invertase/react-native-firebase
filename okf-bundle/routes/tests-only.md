---
type: Reference
title: 'Route: tests-only change'
description: 'Files and commands for a diff that only adds or edits Jest tests under packages/*/__tests__/**.'
tags: [routes, testing, jest]
timestamp: 2026-12-02T00:00:00Z
---

# Route: tests-only change

**Diff:** only Jest tests under `packages/*/__tests__/**` (no `lib/**`, native, `e2e/**`, plugin or docs). Ruby tests (`packages/app/__tests__/*_test.rb`) are not Jest: take the [native route § Ruby helpers](native.md#ruby-helpers). Anything else in the diff: [mixed diffs](index.md#mixed-diffs).

**Work type:** `implementation`, tier `unit-focused` ([work types](../testing/authoring/loop.md#work-types)).

## Load

1. [Jest](../testing/validation/jest.md): commands, focused coverage flag order, unhandled rejection pattern, host-dependent darwin test.
2. [Lint and formatting](../testing/validation/lint.md): run only the scripts whose tree is in the diff.
3. When you close the gate: [validation evidence (blocking)](../testing/authoring/gates.md#validation-evidence-blocking) and the [evidence template](../testing/validation/evidence-and-handoff.md#validation-evidence-package).

About 4,000 tokens with this file and `AGENTS.md`.

## Commands

| Step | Command | Owner |
| --- | --- | --- |
| Iterate | `yarn tests:jest --watchman=false <test paths>` | [Jest](../testing/validation/jest.md#jest) |
| Lint (`packages/**` JS/TS tree) | `yarn lint:js` (`--fix` allowed in `implementation`) | [lint by tree](../testing/validation/lint.md#lint-by-tree--by-diff) |
| Typecheck | `yarn tsc:compile` | [compile](../testing/validation/compile-and-types.md#prepare-and-compile) |
| Gate evidence | Jest and tsc exit codes plus lint evidence (the row asks for prepare too; prepare only runs after `lib/**` edits) | [`implementation` evidence row](../testing/authoring/gates.md#validation-evidence-blocking) |

`.only` is fine while iterating and must never be committed ([commit](../testing/authoring/review-and-commit.md#commit)).

## Not triggered by this diff

| Not needed | Why (owner) |
| --- | --- |
| e2e / `:test-cover` | The [platform coverage gate](../testing/e2e/gates.md#platform-coverage-gate-blocking) triggers on native, committed `generated/**`, `lib/**` or `packages/*/e2e/**` only |
| Full `yarn lint` | A JS-only diff does not require it ([lint](../testing/validation/lint.md#lint-by-tree--by-diff)) |
| `yarn lint:deps` | `packages/*/lib/**` only |
| `yarn lerna:prepare` | Only after `packages/*/lib/**` edits ([handoff checklist](../testing/validation/evidence-and-handoff.md#handoff-checklist)) |
| Coverage evidence package | `coverage_evidence` is `n/a` unless lib, native bridge or `packages/app/**/*.rb` is touched ([gates](../testing/authoring/gates.md#gates)) |
| Native unit, Ruby, attw, test-expo typecheck | Their rows are conditional on trees this diff does not touch |

## Review and handoff

For the reviewer pass: [independent-review](../testing/authoring/review-and-commit.md#independent-review) on a frozen tree, check-only lint. The [handoff checklist](../testing/validation/evidence-and-handoff.md#handoff-checklist) also lists full `yarn tests:jest`, `yarn tsc:compile`, `yarn tsc:compile:consumer`, `yarn reference:api` and `yarn compare:types` with no trigger condition; `independent-review` runs the rows that apply (step 3 there scopes `reference:api` to public-surface changes and `compare:types` to the touched registered package).
