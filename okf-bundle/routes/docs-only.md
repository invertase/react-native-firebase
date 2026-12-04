---
type: Reference
title: 'Route: docs-only change'
description: 'Files and commands for a diff that only touches the user docs tree docs/** (or the docs tooling scripts).'
tags: [routes, docs, lint]
timestamp: 2026-12-02T00:00:00Z
---

# Route: docs-only change

**Diff:** only `docs/**` (pages, `docs.json`), or the docs tooling files (`scripts/docs-snippets-tsc.mjs`, `scripts/docs-member-check.mjs`, `scripts/lib/mdx-fences.mjs`, `eslint.docs-snippets.config.mjs`). OKF, `AGENTS.md` or `CONTRIBUTING.md` edits: [okf-docs](okf-docs.md). Anything else: [mixed diffs](index.md#mixed-diffs).

**Work type:** `documentation`, tier none, then a frozen `independent-review` and `commit` ([work types](../testing/authoring/loop.md#work-types)).

## Load

1. [Docs lint](../testing/validation/docs-lint.md): what each docs command checks, its gotchas, and the `lint:docs-links` bar (fix every `error`; only bot-gate `warn` lines on external links may stay).
2. [Agent commands: docs](../testing/commands/docs.md): the allowlisted invocations and what never to use instead.
3. Only when `docs.json`, TypeDoc config or redirects change: [documentation site maintenance](../documentation-site-maintenance.md).
4. When you record evidence: [evidence template](../testing/validation/evidence-and-handoff.md#validation-evidence-package) (docs rows).

About 4,500 tokens with this file and `AGENTS.md` (steps 1 and 2).

## Commands

Run in this order from the repo root ([lint by tree](../testing/validation/lint.md#lint-by-tree--by-diff), docs row):

| Step | Command |
| --- | --- |
| Markdown, snippet ESLint, Prettier | `yarn lint:markdown` (`yarn lint:markdown:fix` applies Prettier) |
| Spelling | `yarn lint:spellcheck` |
| Snippet type-check | `yarn docs:tsc:check` (`DOCS_TSC_ALL=1` prints every failing fence) |
| Docs vs compare-types and `test-expo` screens | `yarn docs:member:check` |
| Link check (blocking, exit 0) | `yarn lint:docs-links` |

**Evidence:** record the `lint:docs-links` exit 0 during `documentation`, with the markdown and spellcheck rows; a missing row is a **serious** review finding ([work types](../testing/authoring/loop.md#work-types), [docs.page link check](../testing/validation/docs-lint.md#docs-page-link-check)).

## Not triggered by this diff

| Not needed | Why (owner) |
| --- | --- |
| Full `yarn lint`, `yarn lint:js` | A docs-only diff does not require full lint; `lint:js` covers `packages/*` and `test-expo/` ([lint](../testing/validation/lint.md#lint-by-tree--by-diff)) |
| e2e, native unit, coverage evidence | Triggered by `lib/**`, native, `e2e/**` or Ruby helpers only ([gates](../testing/authoring/gates.md#gates)) |
| OKF bundle scan | Only when `okf-bundle/`, `AGENTS.md` or `CONTRIBUTING.md` are in the frozen tree ([OKF bundle review](../testing/validation/okf-review.md#okf-bundle-review)) |

## Review and handoff

For the reviewer pass: [independent-review](../testing/authoring/review-and-commit.md#independent-review) re-confirms `yarn lint:docs-links` exit 0 on the frozen tree and runs the docs rows check-only ([frozen review](../testing/validation/lint.md#frozen-independent-review-check-only)). The [handoff checklist](../testing/validation/evidence-and-handoff.md#handoff-checklist) also lists `yarn tsc:compile`, `yarn tsc:compile:consumer`, `yarn reference:api`, `yarn tests:jest` and `yarn compare:types` with no trigger condition; `independent-review` runs the rows that apply.
