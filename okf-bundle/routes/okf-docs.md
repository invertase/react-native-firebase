---
type: Reference
title: 'Route: OKF, AGENTS.md or CONTRIBUTING.md change'
description: 'Files and rules for edits to okf-bundle/**, the root AGENTS.md, or CONTRIBUTING.md.'
tags: [routes, okf, documentation, policy]
timestamp: 2026-12-02T00:00:00Z
---

# Route: OKF, AGENTS.md or CONTRIBUTING.md change

**Diff:** `okf-bundle/**` reference docs, the root `AGENTS.md`, or `CONTRIBUTING.md`. User docs under `docs/**`: [docs-only](docs-only.md).

**Work types:** `documentation` (tier none) promotes the text on the same change set **before** review; the frozen `independent-review` **is** the OKF bundle scan, report only; contract findings go back to `documentation`, then another frozen `independent-review`; `commit` closes only after a clean scan ([OKF update contract](../documentation-policy.md#okf-update-contract), [commit](../testing/authoring/review-and-commit.md#commit)).

## Load

1. [Documentation and commit policy](../documentation-policy.md): public vs ephemeral vs private (no Linear issue ids, no queue state), OKF update contract, Efficiency, work-queue documents (never create a new `*work-queue.md`).
2. [OKF bundle review](../testing/validation/okf-review.md): what the frozen scan checks.
3. [Bundle structure](../CONTEXT.md): where a fact belongs, the frontmatter fields, routes, anchor maps, and how to keep old `#anchors` working when you move text.

About 4,500 tokens with this file and `AGENTS.md`.

## Commands

None are required. OKF-only diffs skip the docs lint rows ([lint by tree](../testing/validation/lint.md#lint-by-tree--by-diff)). Do not add OKF, `AGENTS.md` or `CONTRIBUTING.md` text after a frozen review without another `independent-review` ([frozen tree](../testing/authoring/review-and-commit.md#frozen-tree)).

## Checks the scan applies

Canonical location (one owning doc per topic; indexes link file and section), DRY, Efficiency (completeness beats brevity; never drop a rule, case or inbound heading id), link hygiene, and Durability ([contract table](../documentation-policy.md#okf-update-contract)). A heading rename that breaks a `#fragment` fails the scan ([Efficiency](../documentation-policy.md#efficiency)).
