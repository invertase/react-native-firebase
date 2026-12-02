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
6. The [command constraints](commands/constraints.md#command-constraints) apply to every shell session in this repo.

## Canonical registry

The allowlist is one registry split by domain. A command is allowed only when it is a row in one of these files, or linked from one as canonical:

| Intent | Registry file |
| --- | --- |
| Install, prepare, TS/JS validation, JS lint, test-expo typecheck, read-only `gh`, `yarn frog` | [core](commands/core.md#canonical-registry) |
| Docs lint, docs snippet type-check, docs member check | [docs](commands/docs.md#canonical-registry) |
| Android Java / Kotlin format, Ruby lint and unit tests, Android JVM and iOS XCTest unit tests, TurboModule codegen | [native](commands/native.md#canonical-registry) |
| `test-expo/` link, launch smoke, duplicate ObjC class check; `test-rn-bare/` build and launch smoke | [fixtures](commands/fixtures.md#canonical-registry) |
| E2e and coverage, pre-flight, slot devices, slotted parallel, coverage post-process, Detox cache, CocoaPods provisioning, App Check helper secret | [e2e](commands/e2e.md#canonical-registry) |

Never run: [forbidden (always)](commands/forbidden.md). Before any native `:build`: [install / patch / fmt gate](commands/native-build-gate.md#install-patch-fmt-gate-blocking).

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
- [Agent commands: forbidden (always)](commands/forbidden.md): Commands agents must never run, with the reason and the canonical replacement.
  <a id="forbidden-always"></a>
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
