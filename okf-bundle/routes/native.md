---
type: Reference
title: 'Route: native change'
description: 'Files and commands, step by step, for iOS / Android bridge code, podspecs, committed generated code, TurboModule specs, and iOS Ruby helpers.'
tags: [routes, testing, ios, android, ruby, coverage, e2e]
timestamp: 2026-12-02T00:00:00Z
---

# Route: native change

**Diff:** `packages/*/ios/**`, `packages/*/android/**`, podspecs, committed `packages/*/ios/generated/**` or `packages/*/android/**/generated/**`, TurboModule specs (`packages/*/specs/*.ts`) / codegen wiring, or iOS Ruby helpers (`packages/app/**/*.rb`, `packages/app/__tests__/*_test.rb`). Test-app native under `tests/{ios,android}/**` takes this route as well as [e2e](e2e.md). Committed generated code and codegen wiring count as native ([rules § 3](../testing/e2e/rules.md#rules)). Other trees too: [mixed diffs](index.md#mixed-diffs).

**Work types:** `implementation` (`unit-focused`), `documentation?`, frozen `independent-review` (`area-focused`), `commit`. `coverage_evidence` is **required** ([gates](../testing/authoring/gates.md#gates)).

Load one step at a time; each step is about 4,000 to 7,000 tokens with this file and `AGENTS.md`.

## Step 1: before editing

Load [implementation pass](../testing/authoring/implementation.md): read each platform SDK's own signature and docs, null vs empty string, no defensive parity, record the reference ([platform SDK bridge contracts](../testing/authoring/implementation.md#platform-sdk-bridge-contracts)). TurboModules: [new-architecture index](../new-architecture/index.md) and [codegen commands](../testing/commands/native.md#turbomodule-codegen).

## Step 2: native unit tests and format

Load [native unit tests](../testing/validation/native-unit.md), [agent commands: native](../testing/commands/native.md), [lint and formatting](../testing/validation/lint.md).

| Tree | Command | Note |
| --- | --- | --- |
| Android Java bridge / `src/test/java` | `yarn tests:android:unit` | [AndroidTest-AD-1](../testing/android-architecture-decisions.md#androidtest-ad-1) |
| iOS ObjC/C++ bridge, `*UnitTests.xcodeproj` | `yarn tests:ios:unit` | [IosTest-AD-1](../testing/ios-architecture-decisions.md#iostest-ad-1) |
| Java format | `yarn lint:android` | `implementation` only, mutates, needs JDK 21+ ([Java format](../testing/commands/native.md#android-java-format)) |
| Kotlin format | repo-root `./gradlew ktlintFormat -PinternalKtlintGitFilter=...` | `implementation` only ([Kotlin format](../testing/commands/native.md#android-kotlin-format)) |
| iOS `.h` / `.m` / `.mm` / `.cpp` | `yarn lint:ios:check` (`yarn lint:ios:fix` in `implementation`) | [lint by tree](../testing/validation/lint.md#lint-by-tree--by-diff) |
| Codegen specs | `yarn codegen:verify` | Never a substitute for platform e2e ([forbidden shortcuts](../testing/authoring/gates.md#forbidden-shortcuts)) |

JVM and XCTest unit runs never replace platform e2e.

<a id="ruby-helpers"></a>

### Ruby helpers

`packages/app/**/*.rb` or `packages/app/__tests__/*_test.rb`: `yarn tests:ios:ruby` exit 0 plus `coverage/ios-ruby/lcov.info` is **blocking** ([iOS Ruby unit tests](../testing/validation/native-unit.md#ios-ruby-unit-tests); host Ruby, Bundler and vendor traps: [iOS Ruby](../testing/commands/native.md#ios-ruby-spm-helpers)). Coverage: [iOS Ruby SimpleCov](../testing/code-coverage/local.md#ios-ruby-simplecov); touched production Ruby lines need support in the coverage evidence package.

## Step 3: build and e2e on every required platform

Before any native `:build`: the [install / patch / fmt gate](../testing/commands/native-build-gate.md#install-patch-fmt-gate-blocking) (root `yarn` exit 0, fmt at least 12.1.0, `yarn tests:ios:pod:install` before an iOS build on a clean checkout). Then `yarn tests:<platform>:build` and area-narrowed `:test-cover` on every platform where the module loads ([platform coverage gate](../testing/e2e/gates.md#platform-coverage-gate-blocking)). Follow the [e2e route](e2e.md).

## Step 4: coverage and evidence

Load [coverage policy](../testing/code-coverage/policy.md) and [native e2e coverage](../testing/code-coverage/native.md). Post-process after fresh e2e: Android `yarn tests:android:post-e2e-coverage` (merged `jacocoTestReport`), iOS `yarn tests:ios:test:process-coverage`. Close `coverage_evidence` with the [coverage evidence package](../testing/code-coverage/policy.md#coverage-evidence-package); record the [validation evidence package](../testing/validation/evidence-and-handoff.md#validation-evidence-package).

## Step 5: review and handoff (reviewer pass)

[Frozen review](../testing/authoring/review-and-commit.md#independent-review): area-focused e2e per platform, check-only lint (no `yarn lint:android`, `ktlintFormat` or full `yarn lint` on a frozen tree, [frozen review](../testing/validation/lint.md#frozen-independent-review-check-only)), coverage package closed, [handoff checklist](../testing/validation/evidence-and-handoff.md#handoff-checklist).
