---
type: Reference
title: Change authoring workflow
description: Canonical cross-package loop for verified product changes — baseline, unit-focused implementation, documentation, area-focused review, commit, and pre-merge validation.
tags: [testing, validation, workflow, implementation, review]
timestamp: 2026-12-02T00:00:00Z
---

# Change authoring workflow

Single source for **how to author and verify a product change** in RNFB (bug fix, feature, parity, coverage). Package workflows add artifacts; work queues add ephemeral gate state. Queue home is a Linear project document ([documentation policy](../documentation-policy.md#work-queue-documents)); existing repo `*work-queue.md` files stay until next pickup. Neither restates this loop.

**Policy:** [OKF documentation and commit policy](../documentation-policy.md) — public vs ephemeral vs private; [Efficiency](../documentation-policy.md#efficiency). **Terms:** [iteration vocabulary](iteration-vocabulary.md).

## Files

Content moved from this file into the files below. Headings and anchors keep their names in the new file; each old anchor sits on the line under its new home, so old `#links` still land here and point on.

- [Change authoring: loop, work types, tiers](authoring/loop.md): Primary change authoring loop, work type table, validation tier summary, and package extensions.
  <a id="primary-loop"></a><a id="work-types"></a><a id="validation-tiers"></a><a id="package-extensions"></a>
- [Change authoring: gates and evidence](authoring/gates.md): Gate close conditions, blocking validation evidence per gate, and forbidden shortcuts.
  <a id="validation-evidence-blocking"></a><a id="forbidden-shortcuts"></a><a id="gates"></a>
- [Change authoring: quality standards](authoring/quality-standards.md): Acceptable exceptions, review findings resolution bar, and language port observable contracts.
  <a id="acceptable-exceptions-intractable-limitation-bar"></a><a id="review-findings--resolve-do-not-defer"></a><a id="language-port-observable-contracts"></a><a id="quality-standards"></a><a id="acceptable-exceptions"></a>
- [Change authoring: frozen review and commit](authoring/review-and-commit.md): Frozen tree rules, independent-review steps, and the commit pass.
  <a id="frozen-tree"></a><a id="independent-review"></a><a id="commit"></a>
- [Change authoring: implementation pass](authoring/implementation.md): Host rule, implementation inner loop, platform SDK bridge contracts, e2e diagnosis escalation, and harness narrowing per tier.
  <a id="host-rule"></a><a id="platform-sdk-bridge-contracts"></a><a id="e2e-diagnosis-escalation"></a><a id="implementation-inner-loop"></a><a id="platform-sdk-bridge-contracts-blocking"></a><a id="harness-narrowing"></a>

## Related docs

| Topic | Document |
| --- | --- |
| Term ids and queue field schema | [iteration-vocabulary.md](iteration-vocabulary.md) |
| E2e commands | [running-e2e.md](running-e2e.md) |
| Validation commands | [validation-checklist.md](validation-checklist.md) |
| Coverage policy | [coverage-design.md](coverage-design.md) |
| Android JVM unit ADR | [AndroidTest-AD-1](android-architecture-decisions.md#androidtest-ad-1) |
