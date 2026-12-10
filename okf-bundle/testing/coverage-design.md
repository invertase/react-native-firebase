---
type: Reference
title: Coverage design
description: Goals and implementation details for unit and e2e test coverage across platforms.
tags: [testing, coverage, codecov, e2e, jest]
timestamp: 2026-12-02T00:00:00Z
---

# Coverage design

## Files

Content moved from this file into the files below. Headings and anchors keep their names in the new file; each old anchor sits on the line under its new home, so old `#links` still land here and point on.

- [Coverage: goals and expectations (policy)](code-coverage/policy.md): Coverage goals, expectations, completion signal, coverage evidence package, anti-patterns, and platform parity.
  <a id="coverage-evidence-package"></a><a id="anti-patterns-not-coverage-evidence"></a><a id="goals"></a><a id="coverage-expectations-policy"></a><a id="coverage-as-completion-signal"></a><a id="subagent-return-fields-native--lib-bridge-touched"></a><a id="platform-parity-pipeline-and-bridge-code"></a>
- [Coverage: reading coverage locally](code-coverage/local.md): Reading per-file coverage, iOS Ruby SimpleCov, stale coverage data, and the local iteration loop.
  <a id="ios-ruby-simplecov"></a><a id="reading-per-file-coverage-locally"></a><a id="stale-coverage-data"></a><a id="local-iteration"></a>
- [Coverage: unit and TS e2e pipelines](code-coverage/pipelines.md): End-to-end coverage overview, unit coverage per platform, and Jet + NYC TypeScript e2e coverage.
  <a id="ios-xctest-unit-lcov"></a><a id="end-to-end-overview"></a><a id="unit-coverage-android-jvm"></a><a id="unit-coverage-ios-xctest"></a><a id="unit-coverage-jest"></a><a id="e2e-typescript-coverage-jet--nyc"></a><a id="ts-e2e-coverage-troubleshooting"></a>
- [Coverage: native e2e (Jacoco and LLVM)](code-coverage/native.md): Android Jacoco unit + e2e merge and iOS LLVM native e2e coverage.
  <a id="e2e-ios-native-llvm"></a><a id="android-native-jacoco--unit--e2e-merged"></a><a id="accepted-clang-line-counter-gaps"></a><a id="spm--dynamic-frameworks"></a>
- [Coverage: Codecov uploads (CI)](code-coverage/codecov-ci.md): Codecov flags, native gates, and CI steps before upload.
  <a id="codecov-uploads-ci"></a><a id="flags"></a><a id="native-gates"></a><a id="ci-steps-before-upload"></a>
- [Coverage: test-app native modules and react-native-coverage](code-coverage/test-app-modules.md): Test-app native modules vs coverage flush, config-driven native coverage, and react-native-coverage.
  <a id="test-native-modules"></a><a id="react-native-coverage"></a><a id="test-app-native-modules-vs-coverage-flush"></a><a id="config-driven-native-coverage-pattern-c"></a><a id="react-native-coverage-tests-app-only"></a>
- [Coverage: migration rollback](code-coverage/migration-rollback.md): What migrated means, when and how to roll back the coverage migration, and post-rollback verification.
  <a id="coverage-migration-rollback"></a><a id="what-migrated-means"></a><a id="when-to-rollback"></a><a id="rollback-steps-high-level"></a><a id="what-not-to-rollback"></a><a id="post-rollback-verification"></a>
- [Coverage: invariants and troubleshooting](code-coverage/invariants-and-troubleshooting.md): Critical coverage invariants, troubleshooting table, and future cleanups.
  <a id="critical-invariants"></a><a id="troubleshooting"></a><a id="future-cleanups"></a>

# Citations

[1] [OKF spec](https://github.com/GoogleCloudPlatform/knowledge-catalog/blob/main/okf/SPEC.md) · [2] [Codecov CLI](https://docs.codecov.com/docs/the-codecov-cli)
