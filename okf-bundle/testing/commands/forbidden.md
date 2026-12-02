---
type: Reference
title: 'Agent commands: forbidden (always)'
description: 'Commands agents must never run, with the reason and the canonical replacement.'
tags: [testing, agents, commands]
timestamp: 2026-12-02T00:00:00Z
---

# Agent commands: forbidden (always)

Part of [Agent command policy](../agent-command-policy.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Forbidden (always)

| Command | Why |
| --- | --- |
| `yarn workspace @react-native-firebase/* prepare` (and variants) | Not canonical; breaks root devDependency binary resolution |
| `cd packages/<pkg> && yarn prepare` / `yarn run build` | Same trap; not the postinstall / lerna code path |
| `yarn google-java-format`, bare `google-java-format`, `npx google-java-format`, `google-java-format -i` | Invented format entrypoints — **only** `yarn lint:android` for **Java** |
| `ktlint`, `npx ktlint`, invented `yarn` ktlint scripts, `cd tests/android && ./gradlew ktlintFormat` | Invented Kotlin format — **only** repo-root `./gradlew ktlintFormat` |
| `npm install` (any cwd) / `yarn` / `yarn install` only in `tests/` for monorepo deps | Root `yarn` applies patches and workspace links; tests-only install is insufficient |
| Ad-hoc `./gradlew …` outside allowlisted yarn scripts (`tests:android:unit`, `tests:android:build`, `tests:android:post-e2e-coverage`, `tests:android:test:jacoco-report`, etc.) and outside repo-root `./gradlew ktlintFormat` | Wrong task / cwd / report path; invents CI that does not match Codecov |
| Ad-hoc `xcodebuild test` / CocoaPods `test_spec` / `tests/ios/testingTests` as the iOS unit gate | Misses LCOV merge — **only** `yarn tests:ios:unit` ([IosTest-AD-1](../ios-architecture-decisions.md#iostest-ad-1)) |
| Ad-hoc `ruby packages/app/__tests__/…_test.rb` (or bare runner) as the validation gate | Misses SimpleCov / suite discovery — **only** `yarn tests:ios:ruby` |
| Ad-hoc `expo prebuild`, `xcodebuild`, `cd test-expo && tsc`, or `cd test-expo && …` as a test-expo link, typecheck, or launch gate | **Only** `yarn test-expo:ios:link` / `yarn tsc:compile:test-expo` from repo root — not Detox / `yarn tests:*` / `yarn test-rn-bare:ios:build` |
| Ad-hoc `pod`, `xcodebuild`, or `cd test-rn-bare && …` as the RN CLI prebuilt RNCore iOS build gate | **Only** `yarn test-rn-bare:ios:build` from repo root — not Detox / `yarn tests:*` / `yarn test-expo:ios:link`. Ad-hoc `pod` / `xcodebuild` stay never-use |
| `react-native init`, `npx @react-native-community/cli init`, `npx react-native init` | Not on the allowlist — seed checked-in RN CLI trees via [template gotcha](fixtures.md#react-native-community-template-checked-in-rn-cli-ios) |
| `yarn jet`, `npx jet`, `cd tests && yarn jet …` | [E2e agent rule](../running-e2e.md#agent-rule-read-first) |
| `detox test`, bare `detox`, `cd tests && detox …` | E2e agent rule |
| bare `bundle install` at repo root | Use **`yarn ruby:install`** or root **`yarn`** (`postinstallDev` includes ruby:install) |
| Ad-hoc Metro / emulator start | Use `yarn tests:packager:jet` (iOS/Android) or `yarn tests:macos:packager:jet` (macOS), `yarn tests:emulator:start` ([running e2e](../e2e/rules.md#rules)) |
| Direct `xcrun simctl delete` / `erase` / `rename` / `create` (and `simctl delete all` / `unavailable`, `simctl shutdown all`) as e2e device management | Destroys devices other worktrees, repos, or operators may be mid-run on. Provision with `yarn tests:e2e:setup-ios-sims` (create/reuse-only), free with `yarn tests:e2e:release --devices` (shutdown only). Legacy-simulator removal is human-operator — [migration](../e2e/slot-devices.md#ios-slot-simulator-migration) |
| Spawn / PATH probes to “test” Jet or genversion | Log triage only; fix product code and re-run canonical command |
