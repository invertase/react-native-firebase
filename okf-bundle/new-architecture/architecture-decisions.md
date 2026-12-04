---
type: Reference
title: New Architecture decisions (ADR)
description: Canonical owner of durable architectural decisions for the React Native Firebase TurboModule migration — the "what we decided and why". Other new-architecture docs reference this; they do not restate decisions.
tags: [new-architecture, turbomodule, architecture, decisions, adr]
timestamp: 2026-12-04T00:00:00Z
---

# New Architecture decisions (ADR)

**Canonical owner of durable architectural decisions** for React Native Firebase TurboModules. Each entry is a decision plus a brief rationale. Product how-to lives in [change authoring](../testing/change-authoring-workflow.md), [running e2e](../testing/running-e2e.md), and [agent command policy](../testing/agent-command-policy.md).

**Policy:** [OKF documentation and commit policy](../documentation-policy.md). Durable decisions belong here.

## Decision ID convention

All decisions in this document use the **`NewArch-AD-<n>`** prefix (e.g. `NewArch-AD-7`, `NewArch-AD-14a`, `NewArch-AD-17.1`) so TurboModule migration ADRs are unambiguous from other architectural decision records elsewhere in the monorepo. Use this prefix in durable code comments and docs that cite these decisions — not bare `AD-<n>`.

## Status legend

| Status | Meaning |
|--------|---------|
| **Accepted** | Decided; implement to this. |
| **Proposed** | Recommended, awaiting maintainer sign-off; safe to plan around. |
| **Open** | Under analysis; do not lock in code until resolved. |

## Decision index

| ID | Decision | Status |
| --- | --- | --- |
| [NewArch-AD-1](decisions/codegen-and-toolchain.md#newarch-ad-1--new-architecture-only--accepted) | New Architecture only | Accepted |
| [NewArch-AD-2](decisions/codegen-and-toolchain.md#newarch-ad-2--naming-nativernfbturbo--accepted) | Naming: `NativeRNFBTurbo*` | Accepted |
| [NewArch-AD-3](decisions/codegen-and-toolchain.md#newarch-ad-3--strong-codegen-typing--accepted) | Strong Codegen typing | Accepted |
| [NewArch-AD-4](decisions/events-tests-process.md#newarch-ad-4--events-deferred-to-phase-c--accepted) | Events deferred to Phase C | Accepted |
| [NewArch-AD-5](decisions/codegen-and-toolchain.md#newarch-ad-5--commit-generated-code--accepted) | Commit generated code | Accepted |
| [NewArch-AD-6](decisions/js-runtime.md#newarch-ad-6--unified-native-module-resolver--accepted) | Unified native module resolver | Accepted |
| [NewArch-AD-7](decisions/codegen-and-toolchain.md#newarch-ad-7--codegenconfigname--aggregate-library-name-one-codegenconfig-per-package--accepted) | `codegenConfig.name` = aggregate library name; one `codegenConfig` per package | Accepted |
| [NewArch-AD-8](decisions/js-runtime.md#newarch-ad-8--turbomodule-js-enumeration-forin--objectcreate--accepted) | TurboModule JS enumeration: `for...in` + `Object.create` | Accepted |
| [NewArch-AD-9](decisions/js-runtime.md#newarch-ad-9--requiresmainqueuesetup-returns-no--accepted) | `requiresMainQueueSetup` returns `NO` | Accepted |
| [NewArch-AD-10](decisions/js-runtime.md#newarch-ad-10--cross-package-native-state-is-centralized-in-app-with-testable-apis--accepted) | Cross-package native state is centralized in `app`, with testable APIs | Accepted |
| [NewArch-AD-11](decisions/js-runtime.md#newarch-ad-11--multi-module-method-names-are-merged-uniqueness-enforced-by-test--accepted) | Multi-module method names are merged; uniqueness enforced by test | Accepted |
| [NewArch-AD-12](decisions/events-tests-process.md#newarch-ad-12--one-commit-per-package--accepted) | One commit per package | Accepted |
| [NewArch-AD-13](decisions/events-tests-process.md#newarch-ad-13--test-harness-committed-defaults--gitignored-local-overrides--accepted) | Test harness: committed defaults + gitignored local overrides | Accepted |
| [NewArch-AD-13a](decisions/events-tests-process.md#newarch-ad-13a--optional-overrides-need-a-resolver-stub-metro-dependency-map-integrity--accepted) | Optional overrides need a resolver stub (Metro dependency-map integrity) | Accepted |
| [NewArch-AD-14](decisions/js-runtime.md#newarch-ad-14--native-module-wrapper-memoizing-lazy-proxy--accepted) | Native-module wrapper: memoizing lazy `Proxy` | Accepted |
| [NewArch-AD-14a](decisions/js-runtime.md#newarch-ad-14a--multi-host-merge-routing-composite-proxy-required-for-multi-module) | Multi-host merge: routing composite Proxy (required for multi-module) |  |
| [NewArch-AD-15](decisions/js-runtime.md#newarch-ad-15--constant-memoization-scope-static-only--accepted) | Constant memoization scope: static only | Accepted |
| [NewArch-AD-16](decisions/events-tests-process.md#newarch-ad-16--phase-s-asyncsync-conversion--open) | Phase S (async→sync conversion) | Open |
| [NewArch-AD-17](decisions/events-tests-process.md#newarch-ad-17--spec-contract--parity-tests--accepted) | Spec contract + parity tests | Accepted |
| [NewArch-AD-17.1](decisions/events-tests-process.md#newarch-ad-171--jest-turbomodule-contract-test--accepted) | Jest TurboModule contract test | Accepted |
| [NewArch-AD-17.2](decisions/events-tests-process.md#newarch-ad-172--specnative-parity-test--accepted) | Spec↔native parity test | Accepted |
| [NewArch-AD-17.3](decisions/events-tests-process.md#newarch-ad-173--codegen-verify-ci--accepted) | Codegen verify CI | Accepted |
| [NewArch-AD-18](decisions/js-runtime.md#newarch-ad-18--raw-vs-wrapped-resolver-policy--accepted) | Raw vs wrapped resolver policy | Accepted |
| [NewArch-AD-19](decisions/js-runtime.md#newarch-ad-19--turbomodule-methodqueue-policy--accepted) | TurboModule `methodQueue` policy | Accepted |
| [NewArch-AD-20](decisions/codegen-and-toolchain.md#newarch-ad-20--pin-the-rncodegen-toolchain-rn-bumps-are-coordinated-breaking-changes--accepted) | Pin the RN/Codegen toolchain; RN bumps are coordinated breaking changes | Accepted |
| [NewArch-AD-21](decisions/codegen-and-toolchain.md#newarch-ad-21--interim-ios-resultt-alias-without-full-codegen-regen--superseded-exit-complete) | Interim iOS `ResultT` alias without full codegen regen | Superseded (exit complete) |
| [NewArch-AD-22](decisions/codegen-and-toolchain.md#newarch-ad-22--codegen-is-wipe-then-regen-on-the-configured-outputpath--accepted) | Codegen is wipe-then-regen on the configured outputPath | Accepted |
| [NewArch-AD-23](decisions/codegen-and-toolchain.md#newarch-ad-23--stock-upstream-turbomodules-no-alternate-native-framework--accepted) | Stock upstream TurboModules; no alternate native framework | Accepted |
| [NewArch-AD-24](decisions/codegen-and-toolchain.md#newarch-ad-24--jni-deprecation-cmake-patch-until-min-rn--089--accepted) | JNI deprecation CMake patch until min RN ≥ 0.89 | Accepted |

## Files

Content moved from this file into the files below. Headings and anchors keep their names in the new file; each old anchor sits on the line under its new home, so old `#links` still land here and point on.

- [NewArch ADRs: Codegen, naming and toolchain](decisions/codegen-and-toolchain.md): NewArch-AD-1, 2, 3, 5, 7, 20 to 24: New Architecture only, naming, typing, committed generated code, codegenConfig, RN/Codegen pins, wipe-then-regen, stock TurboModules, JNI CMake patch.
  <a id="newarch-ad-1--new-architecture-only--accepted"></a><a id="newarch-ad-2--naming-nativernfbturbo--accepted"></a><a id="newarch-ad-3--strong-codegen-typing--accepted"></a><a id="newarch-ad-5--commit-generated-code--accepted"></a><a id="newarch-ad-7--codegenconfigname--aggregate-library-name-one-codegenconfig-per-package--accepted"></a><a id="newarch-ad-20--pin-the-rncodegen-toolchain-rn-bumps-are-coordinated-breaking-changes--accepted"></a><a id="newarch-ad-21--interim-ios-resultt-alias-without-full-codegen-regen--superseded-exit-complete"></a><a id="newarch-ad-22--codegen-is-wipe-then-regen-on-the-configured-outputpath--accepted"></a><a id="newarch-ad-23--stock-upstream-turbomodules-no-alternate-native-framework--accepted"></a><a id="newarch-ad-24--jni-deprecation-cmake-patch-until-min-rn--089--accepted"></a>
- [NewArch ADRs: native module resolver and JS wrapper](decisions/js-runtime.md): NewArch-AD-6, 8 to 11, 14, 15, 18, 19: unified resolver, enumeration, main queue setup, centralized native state, merged method names, memoizing Proxy, constant scope, raw vs wrapped resolver, methodQueue.
  <a id="newarch-ad-6--unified-native-module-resolver--accepted"></a><a id="newarch-ad-8--turbomodule-js-enumeration-forin--objectcreate--accepted"></a><a id="newarch-ad-9--requiresmainqueuesetup-returns-no--accepted"></a><a id="newarch-ad-10--cross-package-native-state-is-centralized-in-app-with-testable-apis--accepted"></a><a id="newarch-ad-11--multi-module-method-names-are-merged-uniqueness-enforced-by-test--accepted"></a><a id="newarch-ad-14--native-module-wrapper-memoizing-lazy-proxy--accepted"></a><a id="newarch-ad-14a--multi-host-merge-routing-composite-proxy-required-for-multi-module"></a><a id="newarch-ad-15--constant-memoization-scope-static-only--accepted"></a><a id="newarch-ad-18--raw-vs-wrapped-resolver-policy--accepted"></a><a id="canonical-exception-table"></a><a id="newarch-ad-19--turbomodule-methodqueue-policy--accepted"></a>
- [NewArch ADRs: events, test harness and process](decisions/events-tests-process.md): NewArch-AD-4, 12, 13, 16, 17: events deferred to Phase C, one commit per package, harness defaults and local overrides, Phase S, spec contract and parity tests.
  <a id="newarch-ad-4--events-deferred-to-phase-c--accepted"></a><a id="messaging--eventemitter-stays-on-the-legacy-proxy"></a><a id="newarch-ad-12--one-commit-per-package--accepted"></a><a id="newarch-ad-13--test-harness-committed-defaults--gitignored-local-overrides--accepted"></a><a id="newarch-ad-13a--optional-overrides-need-a-resolver-stub-metro-dependency-map-integrity--accepted"></a><a id="newarch-ad-16--phase-s-asyncsync-conversion--open"></a><a id="newarch-ad-17--spec-contract--parity-tests--accepted"></a><a id="newarch-ad-171--jest-turbomodule-contract-test--accepted"></a><a id="newarch-ad-172--spec-native-parity-test--accepted"></a><a id="newarch-ad-172--specnative-parity-test--accepted"></a><a id="newarch-ad-173--codegen-verify-ci--accepted"></a>

## Related docs

| Topic | Document |
|-------|----------|
| Index | [index.md](index.md) |
| Change loop, gates, tiers | [change-authoring-workflow.md](../testing/change-authoring-workflow.md) |
| E2e / codegen commands | [running-e2e.md](../testing/running-e2e.md); [agent command policy § TurboModule codegen](../testing/commands/native.md#turbomodule-codegen) |
| Doc/commit policy | [documentation-policy.md](../documentation-policy.md) |
