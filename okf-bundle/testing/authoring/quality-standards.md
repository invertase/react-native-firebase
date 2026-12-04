---
type: Reference
title: 'Change authoring: quality standards'
description: 'Acceptable exceptions, review findings resolution bar, and language port observable contracts.'
tags: [testing, workflow, review, quality]
timestamp: 2026-12-02T00:00:00Z
---

# Change authoring: quality standards

Part of [Change authoring workflow](../change-authoring-workflow.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Quality standards

Two exception-gated authoring standards apply to every item — [acceptable exceptions](#acceptable-exceptions) and [review findings](#review-findings--resolve-do-not-defer). Both share the same narrow exception set (the only things that may be documented and tracked instead of fixed). [Language port observable contracts](#language-port-observable-contracts) is an additional domain application rule for port work, not a third exception gate.

<a id="acceptable-exceptions-intractable-limitation-bar"></a>

### Acceptable exceptions

Only two things may be documented and tracked instead of fixed. **Both require the user's explicit acceptance and confirmation plus a recorded rationale** — neither exception may be granted without that, and the item stays tracked until resolved.

1. **Intractable-limitation bar.** The gap or firebase-js-sdk divergence is caused by an intractable technical limitation of the language, platform SDK, compiler, or toolchain, shown with evidence — e.g. a compiler/codegen-expanded branch that is provably unreachable, or a native SDK that does not expose the capability, cited by version.
2. **User-accepted deferral.** The gap is addressable, but the user explicitly defers it with a documented rationale — e.g. it needs architectural design or human review not available now, or the compute cost is not currently justified.

Anything else is drift or a defect, never a self-justifying exception:

- **If code can be authored, a test that exercises it can be authored** — otherwise it is dead code; delete it, do not document it.
- **A divergence with no accepted exception is drift** — align to firebase-js-sdk and remove any config entry.
- Convenience, time pressure, "harmless", "low-value", or "low-risk" carry weight **only** through an explicit user-accepted deferral (2), never on an agent's own authority.

<a id="review-findings--resolve-do-not-defer"></a>

### Review findings — resolve, do not defer

`independent-review` classifies findings **critical / serious / minor / nit**. The **`review` gate closes only when every finding — including minor and nit — is resolved by a fix**, unless the finding is covered by one of the two [acceptable exceptions](#acceptable-exceptions). Do **not** defer a finding without that exception: "green with minors" is not green, and parity, quality, and coverage gaps are cheapest to fix while the diff is fresh.

A finding covered by an accepted exception is recorded — with evidence or the user's rationale — and tracked, not silently dropped. A finding that is neither fixed nor covered by an accepted exception follows [§ frozen tree](review-and-commit.md#frozen-tree): product/tests/lint → **`implementation`**; `okf-bundle/` / `AGENTS.md` / `CONTRIBUTING.md` → **`documentation`** then another frozen `independent-review`.

Domain applications reference this section rather than restating it:

- **Coverage completion:** [coverage design § expectations](../code-coverage/policy.md#coverage-expectations-policy).
- **Type parity / API drift:** [compare-types justification bar](../../../.github/scripts/compare-types/README.md#justification-bar).

<a id="language-port-observable-contracts"></a>

### Language port observable contracts

When porting ObjC/C++/Java to Swift/Kotlin, or writing unit tests for such a port, assert **pre-port observable product contracts** — the behavior callers already relied on — not incidental Foundation/JDK return shapes or host-specific quirks.

- Prefer key-absence and documented API/bridge behavior over platform return-shape details (for example nil vs empty dictionary) when the pre-port code never asserted that shape.
- Do not promote host XCTest/JUnit or Simulator/JVM environment quirks into product requirements.
