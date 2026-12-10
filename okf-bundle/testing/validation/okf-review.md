---
type: Reference
title: 'Validation: OKF bundle review'
description: 'When independent-review is the OKF bundle scan and what it checks.'
tags: [testing, validation, okf]
timestamp: 2026-12-02T00:00:00Z
---

# Validation: OKF bundle review

Part of [Validation checklist](../validation-checklist.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## OKF bundle review

When the frozen tree includes `okf-bundle/` reference docs, `AGENTS.md`, or `CONTRIBUTING.md`, **`independent-review` is this scan**. Confirm every [OKF update contract](../../documentation-policy.md#okf-update-contract) row: Canonical location, DRY, [Efficiency](../../documentation-policy.md#efficiency), link hygiene, Durability. **Report only** — do not edit the frozen tree. The `documentation` work type promotes durable text; it does not run this scan. Close `commit` only after this scan when those files changed. Do not add OKF after a frozen review without another `independent-review`.

Goal: each iteration improves OKF and removes conflicting guidance. Check meanings live in the contract; do not treat this list as a thinner substitute.
