---
type: Reference
title: 'Validation: evidence package and handoff checklist'
description: 'Validation evidence template (blocking) and the handoff checklist.'
tags: [testing, validation, evidence, handoff]
timestamp: 2026-12-02T00:00:00Z
---

# Validation: evidence package and handoff checklist

Part of [Validation checklist](../validation-checklist.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

<a id="validation-evidence-package"></a>

## Validation evidence package

**Blocking.** Before closing **`implementation_gate`**, **`review_gate`**, **`commit_gate`**, or publishing (`git push` / PR update), record evidence per [change authoring § validation evidence](../authoring/gates.md#validation-evidence-blocking). Minimum template:

```markdown
| Step                      | Command                              | Exit | Evidence                                                                                                                                     |
| ------------------------- | ------------------------------------ | ---- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| prepare                   | yarn lerna:prepare                   | 0    | —                                                                                                                                            |
| jest                      | yarn tests:jest <paths>              | 0    | N/N tests                                                                                                                                    |
| ios Ruby unit             | yarn tests:ios:ruby                  | 0    | when `packages/app/**/*.rb` or `packages/app/__tests__/*_test.rb` touched — coverage/ios-ruby/lcov.info ([§ iOS Ruby](native-unit.md#ios-ruby-unit-tests)) |
| android JVM unit          | yarn tests:android:unit              | 0    | when `packages/*/android/**` Java changed — [AndroidTest-AD-1](../android-architecture-decisions.md#androidtest-ad-1)                           |
| ios XCTest unit           | yarn tests:ios:unit                  | 0    | when `packages/*/ios/**` ObjC/C++ or `*UnitTests.xcodeproj` changed — [IosTest-AD-1](../ios-architecture-decisions.md#iostest-ad-1)              |
| e2e macOS                 | yarn tests:macos:test-cover          | 0    | X passing — /tmp/...log                                                                                                                      |
| e2e iOS                   | yarn tests:ios:test-cover            | 0    | Y passing — /tmp/...log                                                                                                                      |
| e2e Android               | yarn tests:android:test-cover        | 0    | Z passing — /tmp/...log                                                                                                                      |
| android merged Jacoco     | yarn tests:android:post-e2e-coverage | 0    | jacocoTestReport.xml (unit + e2e) — [coverage design](../coverage-design.md)                                                                    |
| compare:types             | yarn compare:types                   | 0    | <pkg> 0/0/0                                                                                                                                  |
| lint (by-tree)            | [§ lint and formatting](lint.md#lint-and-formatting) | 0    | matching scripts; frozen review: check-only (no `lint:android` / `ktlintFormat` / full `yarn lint`)                                          |
| lint:deps (lib diff)      | yarn lint:deps                       | 0    | when `packages/*/lib/**` in diff — [dependency-cycle linting](../../monorepo-tooling/prepare-and-cache.md#dependency-cycle-linting)             |
| lint:markdown (CI docs)   | yarn lint:markdown                   | 0    | when `docs/**` or docs tooling in diff (ESLint, snippet ESLint, Prettier; [§ gotchas](docs-lint.md#docs-lint-gotchas))                                  |
| lint:spellcheck (CI docs) | yarn lint:spellcheck                 | 0    | when `docs/**` in diff                                                                                                                       |
| docs:tsc:check (CI docs)  | yarn docs:tsc:check                  | 0    | when `docs/**` or docs tooling in diff; failed fence, fence-grammar error, or no compilable fence exits 1                                   |
| docs:member:check (CI docs) | yarn docs:member:check             | 0    | when `docs/**`, docs tooling, compare-types configs, test-expo screens, or a new `packages/*` directory in diff                              |
| lint:docs-links (CI docs) | yarn lint:docs-links                 | 0    | when `docs/**` in diff — errors fail; bot-gate warnings do not                                                                               |
| coverage                  | post-process + region table          | —    | [coverage evidence package](../code-coverage/policy.md#coverage-evidence-package); closes `coverage_evidence_gate` when lib/native bridge or `packages/app/**/*.rb` touched |
```

Exit codes must be the **real** ones: the agent shell is zsh, where `${PIPESTATUS[0]}` silently expands to empty — [agent command policy § agent shell is zsh](../commands/core.md#agent-shell-is-zsh).

**History rewrite invalidates** prior rows — re-run and replace the table after amend/rebase.

## Handoff checklist

- [ ] `yarn lerna:prepare` (after any `packages/*/lib/**` edits)
- [ ] `yarn tsc:compile`, `yarn tsc:compile:consumer`
- [ ] `yarn tsc:compile:test-expo` when `test-expo/**` TS is in the diff ([agent command policy](../agent-command-policy.md))
- [ ] `yarn attw:check` when `package.json` `exports`, `plugin/build`, or published types changed ([Types-AD](../architecture-decisions.md))
- [ ] `yarn reference:api`
- [ ] Redirect audit when TypeDoc config changed ([documentation site maintenance § redirect audit](../../documentation-site-maintenance.md#redirect-audit-required-when-typedoc-config-changes))
- [ ] `yarn tests:jest`
- [ ] `yarn tests:ios:ruby` when `packages/app/**/*.rb` or `packages/app/__tests__/*_test.rb` touched ([§ iOS Ruby](native-unit.md#ios-ruby-unit-tests); [coverage design](../code-coverage/local.md#ios-ruby-simplecov))
- [ ] `yarn tests:android:unit` when `packages/*/android/**` Java / `src/test/java` changed ([AndroidTest-AD-1](../android-architecture-decisions.md#androidtest-ad-1))
- [ ] `yarn tests:ios:unit` when `packages/*/ios/**` ObjC/C++ or `packages/*/ios/*UnitTests` changed ([IosTest-AD-1](../ios-architecture-decisions.md#iostest-ad-1))
- [ ] TurboModule wrapper contract ([NewArch-AD-17.1](../../new-architecture/decisions/events-tests-process.md#newarch-ad-171--jest-turbomodule-contract-test--accepted)) when `packages/app/lib/internal/registry/nativeModule.ts`, `nativeModuleAndroidIos.ts`, or TurboModule wrapper behavior changed: `yarn tests:jest -- packages/app/__tests__/nativeModuleContract.test.ts`
- [ ] `yarn compare:types` (stale config entries removed)
- [ ] Lint by-tree / by-diff per [§ lint and formatting](lint.md#lint-and-formatting) (frozen `independent-review`: check-only — no `yarn lint:android` / `./gradlew ktlintFormat` / full `yarn lint`)
- [ ] E2e green on **every required platform** for the changed module ([platform coverage gate](../e2e/gates.md#platform-coverage-gate-blocking); [harness narrowing gate](../e2e/gates.md#harness-narrowing-gate-blocking); no `.only`; committed `RNFBDebug` remains `false`)
- [ ] Android post-e2e merged Jacoco when Android native touched: `yarn tests:android:post-e2e-coverage` → `jacocoTestReport.xml` ([coverage design](../coverage-design.md))
- [ ] [Validation evidence package](#validation-evidence-package) recorded (exit codes, e2e counts, log paths)
- [ ] [Coverage evidence package](../code-coverage/policy.md#coverage-evidence-package) when lib/native bridge **or** `packages/app/**/*.rb` touched — `coverage_evidence_gate` closed with verdict line; gaps investigated to fix, delete, or acceptable-exception bar
- [ ] Durable OKF / `AGENTS.md` / `CONTRIBUTING.md` promoted in `documentation` **before** frozen review; [OKF bundle scan](okf-review.md#okf-bundle-review) completed in `independent-review` when those files changed (contract findings → `documentation?` then re-scan, not `commit`-pass edits)

Package workflows may add items (e.g. pipeline before/after snapshots — [pipeline workflow](../../packages/firestore/pipeline-implementation-workflow.md)).
