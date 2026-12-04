# Testing

Owner of every testing topic in the bundle. Pick a file by task; to pick by change type, start at [routes](../routes/index.md). Each split doc's old path (for example `running-e2e.md`) stays as a short catalog that keeps every old `#anchor`.

* [Documentation/commit policy](../documentation-policy.md) — public vs ephemeral vs private, OKF scan, [Efficiency](../documentation-policy.md#efficiency)
* [Iteration vocabulary](iteration-vocabulary.md) — work type, tier, and queue field identifiers
* [compare-types justification bar](../../.github/scripts/compare-types/README.md#justification-bar) — firebase-js-sdk type/API drift justification

## Agent commands: [agent-command-policy.md](agent-command-policy.md)

**Read the [agent rule](agent-command-policy.md#agent-rule-read-first) before any shell command.** **`yarn` / `yarn lerna:prepare` must exit 0 before any other command.** Registry split by domain:

* [core](commands/core.md) — install, prepare ([§ prepare must finish first](commands/core.md#prepare-must-finish-first)), TS/JS validation, `yarn lint:js`, test-expo typecheck, read-only `gh`, `yarn frog`; shell traps ([§ agent shell is zsh](commands/core.md#agent-shell-is-zsh))
* [docs](commands/docs.md) — docs lint, docs snippet type-check, docs member check
* [native](commands/native.md) — Android Java / Kotlin format, Ruby lint and tests, JVM / XCTest unit tests, [TurboModule codegen](commands/native.md#turbomodule-codegen)
* [native build gate](commands/native-build-gate.md) — [install / patch / fmt gate](commands/native-build-gate.md#install-patch-fmt-gate-blocking) before native `:build`
* [fixtures](commands/fixtures.md) — Expo example + documented-path iOS **link**, launch smoke, per-module duplicate ObjC class check (`yarn test-expo-fixture:ios:dupes`), RN CLI prebuilt RNCore iOS **build** (not Detox)
* [e2e](commands/e2e.md) — `yarn tests:*`, pre-flight, slots, coverage post-process, [App Check e2e helper secret](commands/e2e.md#app-check-e2e-helper-secret)
* [forbidden (always)](agent-command-policy.md#forbidden-always) · [constraints block](commands/constraints.md#command-constraints) (condensed, for prompts)

## Change authoring: [change-authoring-workflow.md](change-authoring-workflow.md)

Verified product change loop (unit-focused → `documentation?` → area-focused `independent-review` → commit).

* [loop, work types, tiers](authoring/loop.md) — [§ primary loop](authoring/loop.md#primary-loop), [§ work types](authoring/loop.md#work-types)
* [gates and evidence](authoring/gates.md) — [§ gates](authoring/gates.md#gates); [§ validation evidence (blocking)](authoring/gates.md#validation-evidence-blocking); [§ forbidden shortcuts](authoring/gates.md#forbidden-shortcuts)
* [quality standards](authoring/quality-standards.md) — acceptable exceptions, review findings, language port contracts
* [implementation pass](authoring/implementation.md) — host rule, inner loop, [platform SDK bridge contracts](authoring/implementation.md#platform-sdk-bridge-contracts), [e2e diagnosis escalation](authoring/implementation.md#e2e-diagnosis-escalation), harness narrowing
* [frozen review and commit](authoring/review-and-commit.md) — [§ frozen tree](authoring/review-and-commit.md#frozen-tree); [§ independent-review](authoring/review-and-commit.md#independent-review); [§ commit](authoring/review-and-commit.md#commit)

## Validation: [validation-checklist.md](validation-checklist.md)

* [when to run what](validation/work-types.md) · [prepare, compile, types](validation/compile-and-types.md) · [Jest](validation/jest.md) · [native unit tests](validation/native-unit.md)
* [lint and formatting](validation/lint.md) (blocking, by tree) · [docs lint](validation/docs-lint.md) ([§ docs.page link check](validation/docs-lint.md#docs-page-link-check))
* [Expo, RN CLI fixtures and e2e](validation/fixtures-and-e2e.md) · [OKF bundle review](validation/okf-review.md#okf-bundle-review) (frozen `independent-review` when those files are in the tree)
* [evidence package and handoff checklist](validation/evidence-and-handoff.md) — [§ validation evidence package](validation/evidence-and-handoff.md#validation-evidence-package)

## E2e: [running-e2e.md](running-e2e.md)

Canonical e2e commands; start here for `:test-cover`. [§ agent rule (read first)](running-e2e.md#agent-rule-read-first).

* Before the first run: [prerequisites](e2e/prerequisites.md) · [rules](e2e/rules.md) ([§ test-app native modules](e2e/rules.md#test-app-native-modules): `NativeRNFBTesting` / `RNFBTestingMessaging` probes vs package `Coverage` flush; [§ infrastructure change bar](e2e/rules.md#e2e-infrastructure-change-bar)) · [gates and tiers](e2e/gates.md) ([§ harness narrowing gate](e2e/gates.md#harness-narrowing-gate-blocking); [§ platform coverage gate](e2e/gates.md#platform-coverage-gate-blocking)) · [narrowing and harness overrides](e2e/narrowing.md)
* Every run: [pre-flight](e2e/preflight.md) + [host clear](e2e/preflight-host-clear.md) · [running one iteration](e2e/run-loop.md) · [startup fail-fast poll](e2e/startup-fail-fast.md#startup-fail-fast-poll)
* On failure: [recovery and diagnosis](e2e/recovery.md) ([§ stalled run detection](e2e/recovery.md#stalled-run-detection)) · [platform troubleshooting](e2e/platform-troubleshooting.md)
* Parallel and full: [environment and slot topology](e2e/environment.md) ([§ slot lifecycle](e2e/environment.md#slot-lifecycle); [§ slot index](e2e/environment.md#e2e-slot-index)) · [slotted parallel](e2e/slotted-parallel.md) · [slot env variables](e2e/slot-env-variables.md) · [iOS slot simulators](e2e/slot-devices.md#ios-slot-simulators) (exact `.detoxrc` base or fail; [migration](e2e/slot-devices.md#ios-slot-simulator-migration)) · [full suite](e2e/full-suite.md)
* [E2e parallel design](e2e-parallel-design.md) — why resources collide, parameterization, coordinator rollout (commands stay in the e2e files)

## Coverage: [coverage-design.md](coverage-design.md)

Policy, Codecov / native gates (merged Android `jacocoTestReport`; iOS unit + e2e LCOV). The folder is `code-coverage/` because the repo `.gitignore` ignores every folder named `coverage`.

* [policy](code-coverage/policy.md) — [§ coverage expectations (policy)](code-coverage/policy.md#coverage-expectations-policy); [§ evidence package](code-coverage/policy.md#coverage-evidence-package)
* [reading coverage locally](code-coverage/local.md) — [iOS Ruby SimpleCov](code-coverage/local.md#ios-ruby-simplecov) (`yarn tests:ios:ruby`, flag `ios-ruby`)
* [unit and TS e2e pipelines](code-coverage/pipelines.md) · [native e2e (Jacoco, LLVM)](code-coverage/native.md) · [Codecov (CI)](code-coverage/codecov-ci.md)
* [test-app modules](code-coverage/test-app-modules.md) — [§ react-native-coverage](code-coverage/test-app-modules.md#react-native-coverage) (package `flush()`; probe modules in [e2e rules](e2e/rules.md#test-app-native-modules))
* [migration rollback](code-coverage/migration-rollback.md#coverage-migration-rollback) · [invariants and troubleshooting](code-coverage/invariants-and-troubleshooting.md)

## Decisions and environment

* [Android unit testing ADR](android-architecture-decisions.md#androidtest-ad-1) — JUnit-first; Robolectric when Android APIs are required; omit `@Config` / `sdk` unless proven (`AndroidTest-AD-1`)
* [iOS unit testing ADR](ios-architecture-decisions.md#iostest-ad-1) — macOS/host-first in-package XCTest (Foundation-only, or [stub headers](ios-architecture-decisions.md#iostest-ad-1-stub-headers) for React/Firebase/UIKit); Simulator only if UIKit required (`IosTest-AD-1`)
* [Published types ADR](architecture-decisions.md) — attw / Expo plugin decisions (`Types-AD-*`); [Types-AD-5](architecture-decisions.md#types-ad-5--pack-ignores-nested-ios-unit-build-trees--accepted) (attw allowlisted pack stage)
* [Firebase testing project](firebase-testing-project.md) — cloud vs emulator, live FIS/RC, helper callables, rules/indexes, deploy
* [Test app dependency pins](test-app-dependency-pins.md) — intentional RN / CLI locks (mobile + Expo/RN CLI fixtures share one line; `react-native-macos` is independent)
* [Local iOS e2e reproduction (Tart lab)](local-ios-e2e-reproduction.md) — optional VM stress path; [temporarily suspended](local-ios-e2e-reproduction.md#status-suspended); canonical e2e stays [running e2e](running-e2e.md)
