---
type: Reference
title: 'Coverage: test-app native modules and react-native-coverage'
description: 'Test-app native modules vs coverage flush, config-driven native coverage, and react-native-coverage.'
tags: [testing, coverage]
timestamp: 2026-12-02T00:00:00Z
---

# Coverage: test-app native modules and react-native-coverage

Part of [Coverage design](../coverage-design.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

<a id="test-native-modules"></a>

# Test-app native modules vs coverage flush

Do **not** conflate coverage flush with e2e probes.

| Module | Kind | Role |
| --- | --- | --- |
| **`Coverage` (`react-native-coverage`)** | Package TurboModule | Flush only — [§ react-native-coverage](#react-native-coverage). |
| **`NativeRNFBTesting`** | Test-app TurboModule | E2e probes — [running e2e § test-app native modules](../e2e/rules.md#test-app-native-modules). |
| **`RNFBTestingMessaging`** | Test-app `RCTBridgeModule` | iOS messaging delegate probe — [running e2e § test-app native modules](../e2e/rules.md#test-app-native-modules). |

Probe method names, product-line hits, and evidence recording: [running e2e § test-app native modules](../e2e/rules.md#test-app-native-modules) → [coverage evidence package](policy.md#coverage-evidence-package).

# Config-driven native coverage (Pattern C)

Native coverage knobs for the dedicated test app live in `tests/react-native-coverage.config.js`
(package-aligned shape). Node scripts load that file; Gradle copies are generated via
`yarn tests:coverage:generate-native-config` (`tests/android/coverage.properties`). LLVM
profile path and TurboModule flush come from **`react-native-coverage`**. Jacoco merge
(unit `*.exec` + e2e `*.ec`, `src/reactnative/java`) stays in `tests/android/app/jacoco.gradle`.

<a id="react-native-coverage"></a>

# react-native-coverage (tests app only)

Pattern C: only the **tests** workspace depends on published `react-native-coverage`:

```json
"react-native-coverage": "0.2.0"
```

in `tests/package.json`. Host yarn scripts call package `rn-coverage` (`tests/scripts/rn-coverage-*.js`,
`pull-native-coverage.js`). Runtime flush uses the package TurboModule (`Coverage` / `flush()`).
Test-app probe modules (`NativeRNFBTesting`, `RNFBTestingMessaging`) are **not** flush — [running e2e § test-app native modules](../e2e/rules.md#test-app-native-modules).
Rollback if the cutover regresses: [§ coverage migration rollback](migration-rollback.md#coverage-migration-rollback).
