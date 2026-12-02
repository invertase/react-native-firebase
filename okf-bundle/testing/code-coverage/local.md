---
type: Reference
title: 'Coverage: reading coverage locally'
description: 'Reading per-file coverage, iOS Ruby SimpleCov, stale coverage data, and the local iteration loop.'
tags: [testing, coverage, local]
timestamp: 2026-12-02T00:00:00Z
---

# Coverage: reading coverage locally

Part of [Coverage design](../coverage-design.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Reading per-file coverage locally

After `tests:<platform>:test-cover`:

* **JS:** `yarn tests:jest --watchman=false <paths> --coverage --coverageReporters=text '--collectCoverageFrom=packages/{<pkg>,<pkg2>}/lib/**/*.ts'` — paths before the glob ([validation checklist § focused coverage](../validation/jest.md#jest-collect-coverage-from-order))
* **iOS Ruby:** `yarn tests:ios:ruby` → `coverage/ios-ruby/lcov.info` (`SF:` / `DA:` lines); HTML under `coverage/ios-ruby/` — [§ iOS Ruby SimpleCov](#ios-ruby-simplecov)
* **iOS native:** `yarn tests:ios:unit` → `coverage/ios-unit/lcov.info` (merged into `coverage/ios-native/lcov.info`). After e2e: `yarn tests:ios:test:process-coverage` → e2e LLVM export **then merge unit LCOV** → `coverage/ios-native/lcov.info` (`DA:` lines). **Deletes processed `.profraw`** — re-run e2e before re-processing. Non-zero exit from the trailing NYC JS report does not mean native LCOV is missing — [§ E2e iOS native](native.md#e2e-ios-native-llvm).
* **Android native:** `yarn tests:android:unit` (produces module `*.exec`) then e2e + `yarn tests:android:post-e2e-coverage` → merged **`jacocoTestReport`** XML per `sourcefile`. **Deletes processed `emulator_coverage.ec`** after a successful report — re-run e2e before re-processing. Unit-only: `yarn tests:android:test:jacoco-report` (same merged task; needs fresh `*.exec` and any available `*.ec`).
* macOS e2e overwrites `coverage/lcov.info`; process iOS/Android native before a macOS run if you need both.

**Baseline stability (repeatability):** after two full Law `:test-cover` (+ process) cycles, record metrics with `yarn tests:coverage:capture-baseline` → `tests/coverage-artifacts/coverage-baseline.json`. Dual-run variance and `--finalize` threshold live in `tests/coverage-artifacts/README.md` (not restated here).

<a id="ios-ruby-simplecov"></a>

## iOS Ruby SimpleCov

Minitest suites under `packages/app/__tests__/*_test.rb` cover production Ruby helpers (`packages/app/**/*.rb`, excluding `__tests__`).

| Item | Value |
| --- | --- |
| **Command** | `yarn tests:ios:ruby` (after `yarn ruby:install` or root `yarn`; CI uses `BUNDLE_FROZEN=true bundle install`) |
| **Runner** | `packages/app/__tests__/run_with_coverage.rb` — SimpleCov starts before any production `.rb` / suite load; glob-discovers all `*_test.rb`; each suite runs in an **isolated subprocess** (mock unit vs real cocoapods/xcodeproj cannot share a process); Coverage counters are peek-merged across production `load` resets |
| **LCOV** | `coverage/ios-ruby/lcov.info` (repo-relative `SF:…/packages/app/…`) |
| **HTML** | `coverage/ios-ruby/index.html` (optional local browse) |
| **Codecov flag** | `ios-ruby` — dedicated upload from `tests_e2e_ios.yml` debug+spm cell (same regime as `jest`: flag upload, **no** `flag_management` hard gate; local OKF review gate owns the touched-line bar) |
| **CI** | `tests_e2e_ios.yml` (debug + spm): `BUNDLE_FROZEN=true bundle install` → yarn → `yarn tests:ios:ruby` → Codecov `flags: ios-ruby`. Not run on Jest or `tests_e2e_other.yml` — iOS job guarantees clang/ar/file for embed suites |
| **Gems** | Committed root `Gemfile`/`Gemfile.lock` (+ `CHECKSUMS`); Dependabot `bundler` at `/` (cooldown in dependabot.yml — not Gemfile `cooldown:`, which needs Bundler 4+) |

**Review gate:** when the frozen diff touches `packages/app/**/*.rb` or `packages/app/__tests__/*_test.rb`, `review_gate` **cannot close** without `yarn tests:ios:ruby` exit 0 and coverage evidence that touched production Ruby lines have test support ([validation checklist § iOS Ruby](../validation/native-unit.md#ios-ruby-unit-tests)).

## Stale coverage data

Native artifacts (`.profraw`, `.ec`, Jacoco XML) are trustworthy only with the fresh e2e run that produced them. Re-processing leftovers can create valid-looking stale reports.

If numbers look wrong, run the clean cycle before debugging generators — e2e steps: [running e2e § Rules](../e2e/rules.md#rules) and [typical loop](../e2e/narrowing.md#typical-loop); then post-process below (this doc owns post-e2e coverage export only). Android merge needs fresh unit `*.exec` as well — [Local iteration](#local-iteration):

```bash
yarn tests:ios:test:process-coverage
yarn tests:ios:unit                    # fresh coverage/ios-unit/lcov.info merged into ios-native
yarn tests:android:unit                # fresh module *.exec when Android native touched
yarn tests:android:post-e2e-coverage
```

Post-process deletes raw iOS `.profraw` / Android `.ec`; missing raw file means "no fresh coverage." Do not use reuse variants for native deltas ([runbook](../running-e2e.md)).

# Local iteration

E2e per [runbook](../running-e2e.md), Android JVM unit + native post-processing:

```bash
yarn tests:android:unit
yarn tests:ios:unit
yarn tests:ios:test:process-coverage
yarn tests:android:post-e2e-coverage   # pulls .ec then jacocoTestReport (merged)
# optional explicit merge report without pull:
yarn tests:android:test:jacoco-report
```

Optional Codecov CLI:

```bash
.codecov-venv/bin/codecovcli upload-process \
  -t "$CODECOV_TOKEN" -r invertase/react-native-firebase \
  --git-service github -C "$(git rev-parse HEAD)" -B "$(git branch --show-current)" \
  -f coverage/ios-native/lcov.info -n local-ios-native --disable-search
```

No `:test-cover-reuse` / `:test-reuse` — stale native risk ([runbook](../running-e2e.md)).
