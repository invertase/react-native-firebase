---
type: Reference
title: 'Change authoring: loop, work types, tiers'
description: 'Primary change authoring loop, work type table, validation tier summary, and package extensions.'
tags: [testing, workflow, work-types]
timestamp: 2026-12-02T00:00:00Z
---

# Change authoring: loop, work types, tiers

Part of [Change authoring workflow](../change-authoring-workflow.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Primary loop

```mermaid
flowchart TD
  START([Pick change scope]) --> GA{Need feasibility /<br/>semantics check?}
  GA -->|yes| GAP["gap-analysis<br/>tier: none"]
  GA -->|no| BC{Need before snapshot<br/>or area-focused e2e baseline?}
  GAP --> BC

  BC -->|yes| BASE["baseline-capture<br/>tier: area-focused"]
  BC -->|no| IMPL
  BASE --> IMPL

  IMPL["implementation<br/>tier: unit-focused<br/>Jest + narrow e2e loop"]
  IMPL --> IG{implementation gate<br/>green?}
  IG -->|no| IMPL
  IG -->|yes| DOC

  DOC{User-facing or<br/>OKF durable updates?}
  DOC -->|yes| DOCS["documentation<br/>tier: none"]
  DOC -->|no| REV
  DOCS --> REV

  REV["independent-review<br/>tier: area-focused<br/>frozen tree"]
  REV --> RG{all findings<br/>resolved?}
  RG -->|product / tests / lint| IMPL
  RG -->|OKF / AGENTS / CONTRIBUTING only| DOCS
  RG -->|yes| COMMIT

  COMMIT["commit<br/>tier: none"]
  COMMIT --> PM{Branch ready<br/>to merge?}
  PM -->|yes| FULL["pre-merge-validation<br/>tier: full"]
  PM -->|no| END([Hand off / next item])
  FULL --> END
```

## Work types

| Work type | When | Validation tier | Product edits | Commit |
| --- | --- | --- | --- | --- |
| `gap-analysis` | Unclear feasibility, export shape, platform support | none | read-only | no |
| `baseline-capture` | Need before metrics or area-focused e2e on the item | `area-focused` | harness narrow OK locally | no |
| `implementation` | Author fix/feature + tests | `unit-focused` | yes | no |
| `documentation` | Promote user docs + durable OKF + `AGENTS.md` + `CONTRIBUTING.md` on the **same change set**, **before** `independent-review`. Does **not** run the OKF scan. When `docs/**` is in the change set, record [lint:docs-links](../validation/docs-lint.md#docs-page-link-check) evidence **here** (with markdown/spellcheck) — missing that row is a **serious** review finding | none | those files only | no |
| `independent-review` | Verify frozen diff. When the frozen tree includes `okf-bundle/` reference docs, `AGENTS.md`, or `CONTRIBUTING.md`, this pass **is** the [OKF bundle scan](../validation/okf-review.md#okf-bundle-review). When `docs/**` is in the frozen tree, confirm [lint:docs-links](../validation/docs-lint.md#docs-page-link-check) exit **0** is in evidence — absence is **serious** | `area-focused` | no — [frozen tree](review-and-commit.md#frozen-tree) except revert `.only` | no |
| `commit` | Gates closed for the item; **staging only** | none | staging only | yes |
| `pre-merge-validation` | Branch merge gate | `full` | revert narrowing first | no |

**Commands per work type:** [validation checklist](../validation-checklist.md) — link only; do not duplicate here.

## Validation tiers

Tier id strings: [iteration vocabulary § validation tier identifiers](../iteration-vocabulary.md#validation-tier-identifiers).

```mermaid
flowchart LR
  subgraph unitFocused ["unit-focused — implementation"]
    F1[Area harness narrowing required]
    F2[Jest + package-scoped tests]
    F3[".only OK locally"]
    F4[Fast e2e subset]
    F5[Never commit narrowing or .only]
  end

  subgraph areaFocused ["area-focused — baseline-capture / independent-review"]
    A1[Area harness narrowing required]
    A2[Full loaded package spec]
    A3[No .only]
    A4[Frozen tree for review]
  end

  subgraph full ["full — pre-merge-validation"]
    P1[Revert all narrowing]
    P2[All modules / full app]
    P3[Once per branch before merge]
  end
```

E2e scope, pre-flight, and harness gate: [running e2e § agent rule](../running-e2e.md#agent-rule-read-first) (canonical commands only), [validation tiers](../e2e/gates.md#e2e-validation-tiers-unit-focused--area-focused--full), [harness narrowing gate](../e2e/gates.md#harness-narrowing-gate-blocking).

**Command rule:** Agents run **only** [agent command policy](../agent-command-policy.md) allowlisted commands for install, prepare, and validation — no improvised `yarn workspace … prepare`, `yarn jet`, or package-scoped build probes.

## Package extensions

| Package / area | Adds to this loop |
| --- | --- |
| Firestore Pipelines | Compare-types gap pick, serialization matrix, `Pipeline.e2e.js` setup, coverage snapshots — [pipeline implementation workflow](../../packages/firestore/pipeline-implementation-workflow.md) |
| TurboModules | Durable decisions — [New Architecture ADR](../../new-architecture/architecture-decisions.md) / [index](../../new-architecture/index.md). Codegen commands: [agent command policy](../commands/native.md#turbomodule-codegen) |
| Other packages | `okf-bundle/packages/<pkg>/` index when a workflow exists |

Ephemeral coordination (gate rows, `next_work_type`, `commit_subject`) lives in **work queues only** — do not paste gate rows into this file. How to stage those fields: [§ commit](review-and-commit.md#commit).
