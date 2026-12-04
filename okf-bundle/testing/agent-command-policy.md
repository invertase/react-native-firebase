---
type: Reference
title: Agent command policy
description: Canonical allowlist for agent shell commands — install, prepare, validation, e2e, Expo example typecheck, documented-path iOS link and per-module duplicate ObjC class check, RN CLI prebuilt RNCore iOS build, read-only GitHub CLI queries, and workflow-friction logging. Supersedes improvised diagnostics.
tags: [testing, validation, agents, workflow, yarn]
timestamp: 2026-12-02T00:00:00Z
---

# Agent command policy

Single source for **which shell commands agents may run** in this repo. E2e `yarn tests:*` detail lives in [running e2e](running-e2e.md) ([agent rule](running-e2e.md#agent-rule-read-first)). `test-expo/` is a user-facing Expo example **and** the documented-path iOS **link** closer (not Detox; the closer is **build-only**). `test-rn-bare/` is the RN CLI prebuilt RNCore iOS **build** fixture (not Detox, not an example app). Each command is only its registry row (registry files listed below). Ad-hoc `pod` / `xcodebuild` stay **never-use** (with or without those rows).

> If a command is not listed here (or linked from here as canonical), **do not run it** — including “diagnostic probes” suggested by log output, package READMEs, or Yarn CLI help.

## Agent rule (read first)

<a id="agent-rule-read-first"></a>

1. Run **only** commands in the [registry](#canonical-registry) below (repo root unless noted).
2. **`yarn` / `yarn lerna:prepare` must finish before anything else** — see [prepare must finish first](commands/core.md#prepare-must-finish-first). Do not parallelize install/prepare with e2e, Metro, builds, or other shell commands.
3. **Before any native `:build`:** root `yarn` exit 0 **and** patched fmt **≥ 12.1.0** — [install / patch / fmt gate](commands/native-build-gate.md#install-patch-fmt-gate-blocking). Do **not** invent Podfile/fmt workarounds.
4. When a canonical command fails: read the **full** output, fix **product code** (or re-run root `yarn` for a patch miss), re-run the **same** command. Do **not** switch invocation style.
5. Do **not** infer alternate commands from error strings (`command not found: genversion`, `Couldn't find a script named "jet"`, etc.) — see [known traps](commands/core.md#known-traps).
6. Never run anything in [forbidden (always)](#forbidden-always), directly below.
7. The [command constraints](commands/constraints.md#command-constraints) apply to every shell session in this repo.

<a id="forbidden-always"></a>

## Forbidden (always)

| Command | Why |
| --- | --- |
| `yarn workspace @react-native-firebase/* prepare` (and variants) | Not canonical; breaks root devDependency binary resolution |
| `cd packages/<pkg> && yarn prepare` / `yarn run build` | Same trap; not the postinstall / lerna code path |
| `yarn google-java-format`, bare `google-java-format`, `npx google-java-format`, `google-java-format -i` | Invented format entrypoints — **only** `yarn lint:android` for **Java** |
| `ktlint`, `npx ktlint`, invented `yarn` ktlint scripts, `cd tests/android && ./gradlew ktlintFormat` | Invented Kotlin format — **only** repo-root `./gradlew ktlintFormat` |
| `npm install` (any cwd) / `yarn` / `yarn install` only in `tests/` for monorepo deps | Root `yarn` applies patches and workspace links; tests-only install is insufficient |
| Ad-hoc `./gradlew …` outside allowlisted yarn scripts (`tests:android:unit`, `tests:android:build`, `tests:android:post-e2e-coverage`, `tests:android:test:jacoco-report`, etc.) and outside repo-root `./gradlew ktlintFormat` | Wrong task / cwd / report path; invents CI that does not match Codecov |
| Ad-hoc `xcodebuild test` / CocoaPods `test_spec` / `tests/ios/testingTests` as the iOS unit gate | Misses LCOV merge — **only** `yarn tests:ios:unit` ([IosTest-AD-1](ios-architecture-decisions.md#iostest-ad-1)) |
| Ad-hoc `ruby packages/app/__tests__/…_test.rb` (or bare runner) as the validation gate | Misses SimpleCov / suite discovery — **only** `yarn tests:ios:ruby` |
| Ad-hoc `expo prebuild`, `xcodebuild`, `cd test-expo && tsc`, or `cd test-expo && …` as a test-expo link, typecheck, or launch gate | **Only** `yarn test-expo:ios:link` / `yarn tsc:compile:test-expo` from repo root — not Detox / `yarn tests:*` / `yarn test-rn-bare:ios:build` |
| Ad-hoc `pod`, `xcodebuild`, or `cd test-rn-bare && …` as the RN CLI prebuilt RNCore iOS build gate | **Only** `yarn test-rn-bare:ios:build` from repo root — not Detox / `yarn tests:*` / `yarn test-expo:ios:link`. Ad-hoc `pod` / `xcodebuild` stay never-use |
| `react-native init`, `npx @react-native-community/cli init`, `npx react-native init` | Not on the allowlist — seed checked-in RN CLI trees via [template gotcha](commands/fixtures.md#react-native-community-template-checked-in-rn-cli-ios) |
| `yarn jet`, `npx jet`, `cd tests && yarn jet …` | [E2e agent rule](running-e2e.md#agent-rule-read-first) |
| `detox test`, bare `detox`, `cd tests && detox …` | E2e agent rule |
| bare `bundle install` at repo root | Use **`yarn ruby:install`** or root **`yarn`** (`postinstallDev` includes ruby:install) |
| Ad-hoc Metro / emulator start | Use `yarn tests:packager:jet` (iOS/Android) or `yarn tests:macos:packager:jet` (macOS), `yarn tests:emulator:start` ([running e2e](e2e/rules.md#rules)) |
| Direct `xcrun simctl delete` / `erase` / `rename` / `create` (and `simctl delete all` / `unavailable`, `simctl shutdown all`) as e2e device management | Destroys devices other worktrees, repos, or operators may be mid-run on. Provision with `yarn tests:e2e:setup-ios-sims` (create/reuse-only), free with `yarn tests:e2e:release --devices` (shutdown only). Legacy-simulator removal is human-operator — [migration](e2e/slot-devices.md#ios-slot-simulator-migration) |
| Spawn / PATH probes to “test” Jet or genversion | Log triage only; fix product code and re-run canonical command |

## Canonical registry

The allowlist is one registry split by domain. A command is allowed only when it is a row in one of these files, or linked from one as canonical:

| Intent | Registry file |
| --- | --- |
| Install, prepare, TS/JS validation, JS lint, test-expo typecheck, read-only `gh`, `yarn frog` | [core](commands/core.md#canonical-registry) |
| Docs lint, docs snippet type-check, docs member check | [docs](commands/docs.md#canonical-registry) |
| Android Java / Kotlin format, Ruby lint and unit tests, Android JVM and iOS XCTest unit tests, TurboModule codegen | [native](commands/native.md#canonical-registry) |
| `test-expo/` link, launch smoke, duplicate ObjC class check; `test-rn-bare/` build and launch smoke | [fixtures](commands/fixtures.md#canonical-registry) |
| E2e and coverage, pre-flight, slot devices, slotted parallel, coverage post-process, Detox cache, CocoaPods provisioning, App Check helper secret | [e2e](commands/e2e.md#canonical-registry) |

Never run: [forbidden (always)](#forbidden-always). Before any native `:build`: [install / patch / fmt gate](commands/native-build-gate.md#install-patch-fmt-gate-blocking).

## Files

Content moved from this file into the files below. Headings and anchors keep their names in the new file; each old anchor sits on the line under its new home, so old `#links` still land here and point on.

- [Agent commands: e2e and coverage](commands/e2e.md): Allowlisted e2e, pre-flight, slot, coverage post-process, Detox cache, CocoaPods provisioning, and App Check helper secret commands.
  <a id="app-check-e2e-helper-secret"></a><a id="app-check-e2e-helper-secret-local-access--merge"></a><a id="jet"></a>
- [Agent commands: Expo and RN CLI fixtures](commands/fixtures.md): Allowlisted test-expo link, launch smoke, duplicate ObjC class check, test-rn-bare build and launch smoke, DerivedData rules, and fixture traps.
  <a id="dynamic-firebase-probe-derived-data"></a><a id="dynamic-firebase-probe-launch-smoke"></a><a id="dynamic-firebase-probe-deriveddata"></a><a id="expo-ios-derived-data"></a><a id="expo-ios-deriveddata"></a><a id="react-native-community-template-checked-in-rn-cli-ios"></a><a id="expo-router-autolink-exclude-expo-ui"></a><a id="test-expo-link-stale-plugin-build"></a><a id="test-expo-node-modules-expo-sources"></a><a id="expo-fixture-under-test-expo"></a><a id="react-native-communitytemplate-checked-in-rn-cli-ios"></a><a id="expo-router-autolink-exclude-expoui"></a><a id="config-plugin-edits-need-prepare-before-the-link-run"></a><a id="expo-sources-live-only-under-test-exponode_modules"></a><a id="expo-fixtures-live-under-test-expo"></a>
- [Agent commands: core](commands/core.md): Allowlisted install, prepare, TS/JS validation, JS lint, read-only GitHub CLI and friction-log commands, prepare ordering, and shell traps.
  <a id="prepare-must-finish-first"></a><a id="prepare--transpile-detail"></a><a id="prepare-must-finish-first-blocking"></a><a id="when-install-or-prepare-fails"></a><a id="known-traps"></a><a id="shell-sandbox-permissions"></a><a id="agent-shell-is-zsh"></a><a id="cursor-shell-sandbox--permissions"></a><a id="agent-shell-is-zsh-pipestatus-is-bash-only"></a><a id="genversion--prepare-paths"></a><a id="js-lint-bundler-vendor"></a><a id="js-lint--bundler-vendor"></a><a id="physical-device-runs"></a>
- [Agent commands: install / patch / fmt gate](commands/native-build-gate.md): Blocking install, patch, fmt and CocoaPods checks before any native :build, and the fmt / Apple Clang 21 trap.
  <a id="install-patch-fmt-gate-blocking"></a><a id="install--patch--fmt-gate-blocking-before-native-build"></a><a id="fmt--apple-clang-21-unpatched-react-native"></a>
- [Agent commands: native lint, unit tests, codegen](commands/native.md): Allowlisted Android Java/Kotlin format, iOS Ruby lint and tests, Android JVM and iOS XCTest unit tests, TurboModule codegen, and their traps.
  <a id="android-java-format"></a><a id="android-kotlin-format"></a><a id="android-build--unit--jacoco"></a><a id="ios-xctest-in-package"></a><a id="ios-ruby-spm-helpers"></a><a id="turbomodule-codegen"></a>
- [Agent commands: constraints block](commands/constraints.md): Condensed plain-text constraints block for pasting into agent prompts; each line is owned by a section of the command files.
  <a id="command-constraints"></a>
- [Agent commands: docs](commands/docs.md): Allowlisted docs lint, docs snippet type-check, and docs member check commands.

## Related docs

| Topic | Owner |
| --- | --- |
| E2e commands, pre-flight, tiers | [running-e2e.md](running-e2e.md) |
| App Check e2e helper secret (local access/merge) | [§ App Check e2e helper secret](commands/e2e.md#app-check-e2e-helper-secret) — commands; field/skip semantics [running e2e § macOS App Check](e2e/narrowing.md#macos-app-check-helper-secret); Secret Manager **set**/deploy [firebase-testing-project](firebase-testing-project.md#e2e-cloud-helper-callables) |
| Expo example + documented-path iOS **link** (not Detox, build-only) | This file — registry rows `yarn test-expo:ios:link` and `yarn tsc:compile:test-expo`; JS lint is `yarn lint:js`; [autolink exclude gotcha](commands/fixtures.md#expo-router-autolink-exclude-expo-ui); app index [packages/app](../packages/app/index.md); native `RNFB*` discovery [iOS SPM § Expo precompiled linkage repair](../ios-spm-native-imports.md#expo-precompiled-module-linkage-repair) |
| RN CLI prebuilt RNCore iOS **build** (not Detox) | This file — registry row `yarn test-rn-bare:ios:build`; app index [packages/app](../packages/app/index.md) |
| Install / patch / fmt / iOS Pods before `:build` | [§ install / patch / fmt gate](commands/native-build-gate.md#install-patch-fmt-gate-blocking) |
| Test-app RN / CLI pins (mobile + Expo/RN CLI fixtures share the mobile line; macOS separate) | [test-app-dependency-pins.md](test-app-dependency-pins.md) |
| Validation sequence | [validation-checklist.md](validation-checklist.md) |
| Android JVM unit ADR | [AndroidTest-AD-1](android-architecture-decisions.md#androidtest-ad-1) |
| iOS XCTest unit ADR | [IosTest-AD-1](ios-architecture-decisions.md#iostest-ad-1) |
| iOS Ruby unit / SimpleCov | [coverage design § iOS Ruby](code-coverage/local.md#ios-ruby-simplecov); [validation checklist § iOS Ruby](validation/native-unit.md#ios-ruby-unit-tests) |
| JS lint vs local Bundler vendor | [§ JS lint / Bundler vendor](commands/core.md#js-lint-bundler-vendor) |
| Work types and gates | [change-authoring-workflow.md](change-authoring-workflow.md) |
| Doc / commit policy | [documentation-policy.md](../documentation-policy.md) |
