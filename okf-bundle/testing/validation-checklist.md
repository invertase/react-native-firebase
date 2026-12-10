---
type: Reference
title: Validation checklist
description: Canonical command sequence for validating RNFB TS/JS changes, e2e, and handoff.
tags: [testing, validation, jest, compare-types, lint, coverage]
timestamp: 2026-12-02T00:00:00Z
---

# Validation checklist

Validation commands for development/handoff. Other docs/skills link here; do not restate.

Coverage acceptance: [expectations](code-coverage/policy.md#coverage-expectations-policy) + [completion signal](code-coverage/policy.md#coverage-as-completion-signal) on every touched file.

## Files

Content moved from this file into the files below. Headings and anchors keep their names in the new file; each old anchor sits on the line under its new home, so old `#links` still land here and point on.

- [Validation: when to run what](validation/work-types.md): Validation scope and allowed shortcuts per work type.
  <a id="work-types"></a><a id="when-to-run-what"></a>
- [Validation: prepare, compile, API reference, type parity](validation/compile-and-types.md): Prepare and tsc commands, reference:api, compare:types review-gate bar, and the TypeDoc redirect audit trigger.
  <a id="prepare-and-compile"></a><a id="api-reference-and-type-parity"></a>
- [Validation: Jest](validation/jest.md): Jest commands, focused coverage flags, unhandled rejection pattern, and the host-dependent darwin test exemption.
  <a id="jest-collect-coverage-from-order"></a><a id="jest-unhandled-rejections"></a><a id="jest-ios-slot-1-host-dependency"></a><a id="jest"></a>
- [Validation: native unit tests](validation/native-unit.md): Android JVM unit, iOS XCTest unit, and iOS Ruby unit test rows with their triggers.
  <a id="android-jvm-unit-tests"></a><a id="ios-xctest-unit-tests"></a><a id="ios-ruby-unit-tests"></a><a id="ios-ruby-unit-tests-spm--cocoapods-helpers"></a>
- [Validation: lint and formatting](validation/lint.md): Lint-by-tree script table (blocking), what full yarn lint covers, and frozen-review check-only rules.
  <a id="lint-and-formatting"></a><a id="lint-by-tree--by-diff"></a><a id="frozen-independent-review-check-only"></a>
- [Validation: docs lint](validation/docs-lint.md): Docs lint gotchas (lint:markdown, spellcheck, docs:tsc:check, docs:member:check) and the lint:docs-links bar.
  <a id="docs-lint-gotchas"></a><a id="docs-page-link-check"></a><a id="yarn-lintdocs-links--fix-failures-bot-gate-warnings-only"></a>
- [Validation: Expo, RN CLI fixtures and e2e](validation/fixtures-and-e2e.md): Expo example link, RN CLI prebuilt RNCore compile, and e2e-with-coverage validation rows.
  <a id="expo-example-and-documented-path-ios-link-not-e2e"></a><a id="rn-cli-prebuilt-rncore-ios-compile-not-e2e"></a><a id="e2e-with-coverage"></a>
- [Validation: OKF bundle review](validation/okf-review.md): When independent-review is the OKF bundle scan and what it checks.
  <a id="okf-bundle-review"></a>
- [Validation: evidence package and handoff checklist](validation/evidence-and-handoff.md): Validation evidence template (blocking) and the handoff checklist.
  <a id="validation-evidence-package"></a><a id="handoff-checklist"></a>
