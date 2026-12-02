---
type: Reference
title: 'Validation: native unit tests'
description: 'Android JVM unit, iOS XCTest unit, and iOS Ruby unit test rows with their triggers.'
tags: [testing, validation, android, ios, ruby]
timestamp: 2026-12-02T00:00:00Z
---

# Validation: native unit tests

Part of [Validation checklist](../validation-checklist.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Android JVM unit tests

When `packages/*/android/**` Java bridge/state-machine logic changed (or added under `src/test/java`):

```bash
yarn tests:android:unit               # JUnit-first — [AndroidTest-AD-1](../android-architecture-decisions.md#androidtest-ad-1)
```

Produces Jacoco `*.exec` that **counts** toward native touched-line coverage when merged. After Android e2e:

```bash
yarn tests:android:post-e2e-coverage  # pull .ec → jacocoTestReport (unit + e2e merge)
# optional explicit merge:
yarn tests:android:test:jacoco-report
```

Merged Codecov path: `jacocoTestReport.xml` — [coverage design](../coverage-design.md). JVM unit does **not** replace [platform coverage gate](../e2e/gates.md#platform-coverage-gate-blocking) e2e.

<a id="ios-xctest-unit-tests"></a>

## iOS XCTest unit tests

When `packages/*/ios/**` Objective-C/C++ bridge logic changed (or an in-package `*UnitTests.xcodeproj` was added):

```bash
yarn tests:ios:unit                   # macOS/host-first — [IosTest-AD-1](../ios-architecture-decisions.md#iostest-ad-1)
```

Produces `coverage/ios-unit/lcov.info` and **merges into** `coverage/ios-native/lcov.info`. After iOS e2e, `yarn tests:ios:test:process-coverage` merges unit LCOV again so e2e export does not drop XCTest hits — [coverage design](../coverage-design.md) (non-zero exit from the trailing NYC JS report can leave `coverage/ios-native/lcov.info` already written and usable). In-package XCTest does **not** replace [platform coverage gate](../e2e/gates.md#platform-coverage-gate-blocking) e2e.

<a id="ios-ruby-unit-tests"></a>

## iOS Ruby unit tests (SPM / CocoaPods helpers)

**Blocking for `implementation_gate` / `review_gate` / handoff** when the diff touches any of:

- `packages/app/**/*.rb` (production helpers such as `firebase_spm.rb`, `firebase_json.rb`)
- `packages/app/__tests__/*_test.rb`

```bash
yarn ruby:install                                         # root Gemfile; included in root yarn via postinstallDev; skips exit 0 when bundle not on PATH, ruby < 3.3.1, or bundle cannot run
yarn tests:ios:ruby                                       # yarn lint:ruby (RuboCop) then all *_test.rb + SimpleCov → coverage/ios-ruby/lcov.info
yarn lint:ruby                                          # RuboCop only (same Gemfile; not part of root yarn lint)
```

Do not `bundle install --gemfile=packages/app/__tests__/Gemfile`. That vendors under `packages/app/__tests__/vendor/` and `yarn lint:js` then fails on vendor. [JS lint / Bundler vendor](../commands/core.md#js-lint-bundler-vendor).

Host Ruby must be **>= 3.3.1** (not 3.3.0); do not downgrade lockfile `simplecov` — [agent command policy § iOS Ruby](../commands/native.md#ios-ruby-spm-helpers).

Opt-in shape/embed suites skip cleanly when cocoapods/xcodeproj are absent; exit **0** when only skips occur alongside a green unit suite. Coverage artifact and Codecov flag **`ios-ruby`**: [coverage design § iOS Ruby](../code-coverage/local.md#ios-ruby-simplecov). Touched production Ruby lines need test support in the [coverage evidence package](../code-coverage/policy.md#coverage-evidence-package) before `review_gate` closes — same spirit as JS/native touched-line bar. Canonical command only ([agent command policy](../agent-command-policy.md)); do **not** use ad-hoc `ruby packages/app/__tests__/…_test.rb` as the gate.
