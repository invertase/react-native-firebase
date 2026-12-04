---
type: Reference
title: 'Change authoring: frozen review and commit'
description: 'Frozen tree rules, independent-review steps, and the commit pass.'
tags: [testing, workflow, review, commit]
timestamp: 2026-12-02T00:00:00Z
---

# Change authoring: frozen review and commit

Part of [Change authoring workflow](../change-authoring-workflow.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Frozen tree

Required for **`independent-review`** and for any `:test-cover` run that closes the **`review`** gate:

- **Report/check-only** except reverting `.only`.
- No edits to `packages/**`, `tests/**` (except reverting `.only`), `okf-bundle/` **reference** docs, `AGENTS.md`, or `CONTRIBUTING.md` during the run.
- Wait for or cancel in-flight runs before editing again.

Keep **`implementation`**, **`documentation`**, and **`independent-review`** in separate passes. Do **not** add OKF / `AGENTS.md` / `CONTRIBUTING.md` after a frozen review without another `independent-review`. E2e enforcement during runs: [running e2e § rules](../e2e/rules.md#rules).

Follow-up **splits by what failed**:

| Failed in | Next work type |
| --- | --- |
| Product, tests, or lint | `implementation` (then `documentation?`, then frozen scan) |
| `okf-bundle/` reference docs, `AGENTS.md`, or `CONTRIBUTING.md` | `documentation` then another frozen `independent-review` |

Do not send every finding to `documentation`.

## `independent-review`

On a **frozen tree**:

1. Revert all `.only`.
2. Keep area narrowing; run **area-focused**-tier e2e for loaded package spec(s) on [**every required platform**](../e2e/gates.md#platform-coverage-gate-blocking) (serial; pre-flight each run).
3. Run applicable [validation checklist](../validation-checklist.md) rows — **blocking:** [static analysis § lint and formatting](../validation/lint.md#lint-and-formatting) (frozen: check-only by-tree); `yarn reference:api` when public surface changed. For packages registered in `compare:types`, `yarn compare:types` is a **blocking review gate**: the touched package must have zero undocumented or stale differences before `review_gate` closes. If the global command fails on unrelated registered packages, record/fix that drift in the work queue; do not treat an unrelated failure as permission to skip the touched package's type-parity check.
4. **Coverage evidence package** — **blocking** when `packages/*/lib/**` or native bridge sources in the frozen diff: after fresh area-focused e2e, run native post-process ([coverage design § reading per-file](../code-coverage/local.md#reading-per-file-coverage-locally)); produce package per [coverage design § evidence package](../code-coverage/policy.md#coverage-evidence-package); close **`coverage_evidence` gate** with verdict line; investigate every non-100% reachable line. **Missing or stale package = serious finding** — same bar as missing e2e counts.
5. When the frozen tree includes `okf-bundle/` reference docs, `AGENTS.md`, or `CONTRIBUTING.md`, run the [OKF bundle scan](../validation/okf-review.md#okf-bundle-review) — **report only**.
6. Outcome closes **`review` gate** (only after **`coverage_evidence` gate** when required) or follows [§ frozen tree](#frozen-tree) split (not every finding → `documentation`).

Keep **`implementation`**, **`documentation`**, and **`independent-review`** in separate passes ([§ frozen tree](#frozen-tree)). Do not add OKF after this pass without another `independent-review`.

## `commit`

- One focused commit per item when gates close.
- When `okf-bundle/` reference docs, `AGENTS.md`, or `CONTRIBUTING.md` changed, **`commit` closes only after** the frozen [OKF bundle scan](../validation/okf-review.md#okf-bundle-review) is clean. Contract findings belong in **`documentation?`** then another frozen `independent-review` — not edits on the `commit` pass.
- **Evidence required:** [§ validation evidence](gates.md#validation-evidence-blocking) must be recorded before `commit_gate` closes; summaries without exit codes, e2e counts, and coverage tables do not substitute.
- **Never stage:** `tests/harness.overrides.js`, any `.only`, temporary sub-suite edits in `tests/app.js`, or native instrumentation ([running e2e § before merge](../e2e/gates.md#before-merge-pr-handoff), [platform coverage gate](../e2e/gates.md#platform-coverage-gate-blocking)).
- **Work queue:** before `git commit`, set the row's `commit_subject` on the Linear queue document to the commit's subject line and close `commit_gate`. Do not stage a queue file. Do not record SHAs. After commit, the git subject and the queue `commit_subject` must match character-for-character. Single-commit PR titles: [documentation-policy § pull requests](../../documentation-policy.md#pull-requests). Queues are ephemeral ([documentation policy § work-queue documents](../../documentation-policy.md#work-queue-documents)); do not copy policy here.

```bash
git status
git diff --stat
rg '\.only\(' packages/
```
