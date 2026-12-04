---
type: Reference
title: 'Route: Expo config plugin or fixture change'
description: 'Files and commands for diffs under packages/*/plugin/**, the test-expo/ example, or the test-rn-bare/ RN CLI fixture.'
tags: [routes, testing, expo, ios, attw]
timestamp: 2026-12-02T00:00:00Z
---

# Route: Expo config plugin or fixture change

**Diff:** `packages/*/plugin/**` (config plugin sources and tests), `test-expo/**` (Expo example and documented-path iOS link closer), or `test-rn-bare/**` (RN CLI prebuilt RNCore iOS build fixture). None of these is Detox e2e. Package context: [packages/app](../packages/app/index.md). Other trees too: [mixed diffs](index.md#mixed-diffs).

**Work type:** `implementation` (`unit-focused`), then frozen `independent-review` and `commit` ([work types](../testing/authoring/loop.md#work-types)).

## Load

1. [Agent commands: fixtures](../testing/commands/fixtures.md): registry rows, DerivedData rules, and fixture traps (stale plugin build, `@expo/ui` autolink exclude, sources under `test-expo/node_modules`).
2. [Validation: Expo, RN CLI fixtures](../testing/validation/fixtures-and-e2e.md): which command closes which fixture.
3. [Jest](../testing/validation/jest.md) and [lint and formatting](../testing/validation/lint.md).
4. When `package.json` `exports`, `plugin/build` or published types change: [published types ADR](../testing/architecture-decisions.md) (Types-AD-3, Expo plugin smoke).

About 8,000 tokens with this file and `AGENTS.md` (steps 1 to 3).

## Commands

| Change | Command | Owner |
| --- | --- | --- |
| `packages/*/plugin/src` | `yarn lerna:prepare` first: the link run prebuilds from the existing `plugin/build` ([stale plugin build](../testing/commands/fixtures.md#test-expo-link-stale-plugin-build)) | [prepare must finish first](../testing/commands/core.md#prepare-must-finish-first) |
| Plugin tests | `yarn tests:jest --watchman=false packages/<pkg>/plugin` | [Jest](../testing/validation/jest.md#jest) |
| JS/TS lint (`packages/**`, `test-expo/**`) | `yarn lint:js` (one script; covers `test-expo/`) | [lint by tree](../testing/validation/lint.md#lint-by-tree--by-diff) |
| `test-expo/**` TS | `yarn tsc:compile:test-expo` | [core registry](../testing/commands/core.md#canonical-registry) |
| Expo documented-path iOS link (closer, build-only, needs full network) | `yarn test-expo:ios:link` | [fixtures registry](../testing/commands/fixtures.md#canonical-registry) |
| Expo iOS 27 UIScene launch smoke | `yarn test-expo:ios:launch-smoke`, only after link in the same checkout | [fixtures registry](../testing/commands/fixtures.md#canonical-registry) |
| Duplicate ObjC class check | `yarn test-expo-fixture:ios:dupes --modules <m>[,<m>...]` | [fixtures registry](../testing/commands/fixtures.md#canonical-registry) |
| `test-rn-bare/**` | `yarn test-rn-bare:ios:build` then `yarn test-rn-bare:ios:launch-smoke` | [RN CLI compile](../testing/validation/fixtures-and-e2e.md#rn-cli-prebuilt-rncore-ios-compile-not-e2e) |
| Exports, `plugin/build`, published types | `yarn attw:check` | [handoff checklist](../testing/validation/evidence-and-handoff.md#handoff-checklist) |
| `test-expo` screens or compare-types configs | `yarn docs:member:check` | [evidence template](../testing/validation/evidence-and-handoff.md#validation-evidence-package) |

Never ad-hoc `expo prebuild`, `xcodebuild`, `pod`, `simctl` or `cd test-expo && ...` ([forbidden](../testing/agent-command-policy.md#forbidden-always)).

## Not triggered by this diff

- `yarn tests:*` Detox e2e and the platform coverage gate (they cover `lib/**`, native and `packages/*/e2e/**`).
- `coverage_evidence` unless `lib/**`, native bridge or `packages/app/**/*.rb` is touched ([gates](../testing/authoring/gates.md#gates)).

## Review and handoff

For the reviewer pass: [independent-review](../testing/authoring/review-and-commit.md#independent-review) on a frozen tree with check-only lint, and the applicable [handoff checklist](../testing/validation/evidence-and-handoff.md#handoff-checklist) rows.
