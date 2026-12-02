---
type: Reference
title: 'Coverage: goals and expectations (policy)'
description: 'Coverage goals, expectations, completion signal, coverage evidence package, anti-patterns, and platform parity.'
tags: [testing, coverage, policy, evidence]
timestamp: 2026-12-02T00:00:00Z
---

# Coverage: goals and expectations (policy)

Part of [Coverage design](../coverage-design.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

# Goals

Coverage shows exercised **TS library sources** (`packages/*/lib/**`), **native sources** (`packages/*/{android,ios}/**`), and **iOS Ruby helpers** (`packages/app/**/*.rb`, exclude `__tests__`).

| Layer | Proves | Consumers |
| --- | --- | --- |
| **Unit (Jest)** | Package logic with mocks | Fast feedback on `lib/**` |
| **Unit (iOS Ruby)** | CocoaPods/SPM helper logic (`firebase_spm.rb`, etc.) via Minitest + SimpleCov | Fast feedback on `packages/app/**/*.rb`; LCOV `coverage/ios-ruby/lcov.info` |
| **Unit (Android JVM)** | Java state-machine / bridge logic — [AndroidTest-AD-1](../android-architecture-decisions.md#androidtest-ad-1) | Fast feedback on `packages/*/android/**`; Jacoco `*.exec` |
| **Unit (iOS XCTest)** | Native logic on macOS: Foundation-only projects, or real `.m`/`.mm` files compiled against stub headers and test doubles for React/Firebase/UIKit — [IosTest-AD-1](../ios-architecture-decisions.md#iostest-ad-1) | Fast feedback on `packages/*/ios/**`; LCOV merged into `coverage/ios-native/lcov.info` |
| **E2e (Jet / Detox)** | Real app behaviour against Firebase emulators and cloud APIs | TS + native bridge integration |

Codecov merges CI uploads. Project-level % can be noise; **file-level changed-source coverage** is signal. macOS e2e uses firebase-js-sdk only; no RNFB native coverage.

**Android native coverage** merges JVM unit (`*.exec`) and e2e (`*.ec`) into **`jacocoTestReport`** — that merged XML is what Codecov `android-native` uploads. Lines exercised only by allowlisted Android unit tests **count** toward the 100% touched-line bar below.

**iOS native coverage** merges in-package XCTest LCOV (`coverage/ios-unit/lcov.info` from `yarn tests:ios:unit`) and e2e LLVM export into **`coverage/ios-native/lcov.info`**. Lines exercised only by allowlisted iOS unit tests **count** toward the 100% touched-line bar — [IosTest-AD-1](../ios-architecture-decisions.md#iostest-ad-1).

# Coverage expectations (policy)

For **new code**:

* **Coverage only goes up** on files the change touches.
* **100% on touched TS/native/Ruby helper sources is the requirement**, not an aspiration. "Mostly covered" does not close the gate.
* **Android JVM unit Jacoco (`*.exec`)** counts toward that bar when allowlisted tests under `packages/*/android/src/test/java` exercise the touched lines — scope and e2e non-substitution: [AndroidTest-AD-1](../android-architecture-decisions.md#androidtest-ad-1); platforms where the module loads still need e2e ([platform coverage gate](../e2e/gates.md#platform-coverage-gate-blocking)).
* **iOS XCTest LCOV** counts toward that bar when allowlisted in-package tests (`yarn tests:ios:unit`) exercise touched `packages/*/ios/**` lines; unit LCOV **must merge** into `coverage/ios-native/lcov.info` — [IosTest-AD-1](../ios-architecture-decisions.md#iostest-ad-1); [§ Unit coverage (iOS XCTest)](pipelines.md#ios-xctest-unit-lcov).
* **iOS Ruby SimpleCov** counts toward that bar for touched `packages/app/**/*.rb` (exclude `__tests__`) when exercised by `yarn tests:ios:ruby` — [§ iOS Ruby SimpleCov](local.md#ios-ruby-simplecov).
* **The only acceptable uncovered line is covered by an [acceptable exception](../authoring/quality-standards.md#acceptable-exceptions)** — an evidence-backed intractable limitation, quantified (e.g. "~NN% provably-unreachable Swift codegen"), or a user-accepted deferral with recorded rationale.
* **HandleMap TurboModule/Helper wiring** is a user-accepted exception to that 100% bar: lines that only delegate to a package Registry or `RNFBHandleMap` (`put` / `get` / `take` / `takeAll`) may stay uncovered. Do **not** extract a production `*Bridge` type solely so XCTest/JUnit can compile those TurboModule branches. Non-trivial lifecycle (replace = take then put, take-if-idle, take-then-abort / abort-all, unique-put collision abort) belongs on Registry or an existing holder — [IosTest-AD-1](../ios-architecture-decisions.md#iostest-ad-1).
* **Every other gap is testable or dead code** — add the test (negative paths, failure branches, every reachable branch) or delete the unreachable/duplicate/superseded code.

An uncovered line surfaced in `independent-review` is a review finding subject to [zero-deferral resolution](../authoring/quality-standards.md#review-findings--resolve-do-not-defer): fix it (add the test or delete the code) or clear it against the bar. Gap passes **add tests and remove dead code** together.

## Coverage as completion signal

File-level coverage, not green tests/types alone, marks completion.

1. **Baseline** after full e2e (all relevant platforms).
2. Implement with tests.
3. **After** full e2e with single-test/suite narrowing reverted (area narrowing may persist per package workflow until pre-merge).
4. Touched files: coverage **only rises** until **intractable limits** (above).

**Plateau below that limit → refactor**, not ship:

* Large uncovered native blocks often mean **dormant code paths** — use coverage to find the live path, delete the rest.
* Duplicate traversal (e.g. visiting the same tree property twice) can pass tests while leaving untestable structure — simplify until coverage rises.

Do not hand off closable gaps. Package workflows may define snapshot tooling (e.g. [pipeline scripts](../../packages/firestore/pipeline-implementation-workflow.md)).

<a id="coverage-evidence-package"></a>

## Coverage evidence package

**Blocking.** Required before **`review` gate** closes when the frozen diff touches `packages/*/lib/**`, native bridge sources (`packages/*/{android,ios}/**`), **or** iOS Ruby helpers (`packages/app/**/*.rb`). Jest green alone is insufficient.

Produce after fresh e2e on every required platform (when native/lib touched), then post-process native artifacts ([§ stale coverage](local.md#stale-coverage-data)); for Ruby-only diffs, fresh `yarn tests:ios:ruby` is enough:

| Section | Contents |
| --- | --- |
| **Artifacts** | Timestamps for `coverage/ios-native/lcov.info`, `coverage/ios-ruby/lcov.info` (when Ruby touched), Android merged `jacocoTestReport.xml` (unit `*.exec` + e2e `*.ec`), and any Jest coverage run |
| **Touched regions** | Per-file or per-function line % for changed logic (not whole-package aggregates only) |
| **Branch map** | Table: branch / input shape → test or e2e that exercises it |
| **Gaps** | Every line or branch below 100%: **fix** (test or delete dead code), or **acceptable exception** with wire/runtime evidence in durable OKF (e.g. [pipeline platform parity](../../packages/firestore/pipeline-platform-parity.md) probe row) |

**Verdict line:** `100% on reachable touched lines` **or** `NOT 100%` with numbered gaps and disposition (fixed / intractable with evidence / user-accepted deferral).

Record in `.agents/reports/<item>/coverage-evidence.md` (preferred) or work-queue notes. Orchestrators **must not** close `coverage_evidence_gate` or `review_gate` without this file when lib/native bridge is touched.

Reviewers treat missing, stale, or NYC-only summaries as a **serious** finding ([change authoring § independent-review](../authoring/review-and-commit.md#independent-review)).

### Subagent return fields (native / lib bridge touched)

Blocking YAML (or equivalent table) before `coverage_evidence_gate` closes:

```yaml
coverage_verdict: "100% on reachable touched lines" | "NOT 100%"
coverage_artifacts:
  jacoco_xml: path   # Android; use lcov path for iOS native
  timestamp: ISO-8601
touched_regions:
  - file: packages/.../Foo.java
    lines: "L10-L45"
    line_pct: 100
branch_map:
  - branch: "onComplete when still registered"
    test: "Functions.e2e.js — streaming cancel race"
gaps: []  # or numbered: disposition fixed | intractable+evidence | user-accepted deferral
```

<a id="anti-patterns-not-coverage-evidence"></a>

### Anti-patterns (not coverage evidence)

| Looks like coverage | Why it is not |
| --- | --- |
| Jet NYC `text-summary` after narrowed `:test-cover` | Remapped TS aggregate for loaded modules — does not report Jacoco/lcov on native bridge lines |
| Whole-package or whole-harness statement % | Signal is **per changed file/region** in the frozen diff |
| Stale Jacoco XML / lcov without matching e2e run | Post-process deletes raw artifacts; re-run e2e first ([§ stale coverage](local.md#stale-coverage-data)) |
| E2e pass counts alone | Proves behaviour, not line/branch coverage on touched native code |

## Platform parity (pipeline and bridge code)

For native-bridge features, **platform parity precedes coverage expansion**: iOS/Android/macOS behavior must match unless blocked by native SDK. RNFB bridge gaps are defects, not permanent `Platform.*` e2e branches.

* **Policy and drift registry:** [Pipeline platform parity](../../packages/firestore/pipeline-platform-parity.md)
* **Work queue:** [Pipeline coverage and parity work queue](../../packages/firestore/pipeline-coverage-work-queue.md)
