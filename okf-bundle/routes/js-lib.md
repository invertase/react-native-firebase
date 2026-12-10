---
type: Reference
title: 'Route: JS/TS library change'
description: 'Files and commands, step by step, for a diff under packages/*/lib/** (JS/TS runtime or published types).'
tags: [routes, testing, jest, lint, coverage, e2e]
timestamp: 2026-12-02T00:00:00Z
---

# Route: JS/TS library change

**Diff:** `packages/*/lib/**`, with or without tests in `packages/*/__tests__/**` and `type-test.ts`. Native, `e2e/**`, plugin or docs too: [mixed diffs](index.md#mixed-diffs). Package workflow, if any: `okf-bundle/packages/<pkg>/index.md`.

**Work types:** `implementation` (tier `unit-focused`), `documentation?` when user docs or types change, frozen `independent-review` (tier `area-focused`), `commit` ([loop](../testing/authoring/loop.md#primary-loop)). Gates: `implementation`, `coverage_evidence` (**required** for `lib/**`), `review`, `commit` ([gates](../testing/authoring/gates.md#gates)).

Load one step at a time; each step is about 4,000 to 7,000 tokens with this file and `AGENTS.md`.

## Step 1: build and unit loop

Load [agent commands: core](../testing/commands/core.md) (prepare rules), [Jest](../testing/validation/jest.md), [lint and formatting](../testing/validation/lint.md).

| Command | Rule |
| --- | --- |
| `yarn lerna:prepare` | After every `lib/**` edit, **exit 0 before any other command**, never in parallel ([prepare must finish first](../testing/commands/core.md#prepare-must-finish-first)); restart a running packager after it ([prepare completion gate](../testing/e2e/preflight.md#prepare-completion-gate-blocking)) |
| `yarn tests:jest --watchman=false <paths>` | Focused while iterating ([Jest](../testing/validation/jest.md#jest)) |
| `yarn tsc:compile`, `yarn tsc:compile:consumer` | [Prepare and compile](../testing/validation/compile-and-types.md#prepare-and-compile) |
| `yarn lint:js`, `yarn lint:deps` | Both blocking for a `lib/**` diff ([lint by tree](../testing/validation/lint.md#lint-by-tree--by-diff)); full `yarn lint` not required for a JS-only diff |

## Step 2: e2e on every required platform

`lib/**` of a module that loads on native or macOS triggers the [platform coverage gate](../testing/e2e/gates.md#platform-coverage-gate-blocking): area-narrowed `:test-cover` on every platform where the module loads in committed `tests/app.js` (macOS first when the path is TS/web-only). `lib/**` alone needs prepare and a Metro restart, not a native `:build` ([rules § 3](../testing/e2e/rules.md#rules)). Follow the [e2e route](e2e.md) steps.

## Step 3: evidence and coverage

Load [gates and evidence](../testing/authoring/gates.md) and [coverage policy](../testing/code-coverage/policy.md); for per-file numbers, [reading coverage locally](../testing/code-coverage/local.md#reading-per-file-coverage-locally).

- `implementation` evidence: prepare / tsc / Jest exit codes, e2e pass count per required platform with log path, lint evidence ([evidence row](../testing/authoring/gates.md#validation-evidence-blocking)).
- `coverage_evidence`: the full [coverage evidence package](../testing/code-coverage/policy.md#coverage-evidence-package) with verdict line. Jet NYC `text-summary` after a narrowed run is not coverage proof ([forbidden shortcuts](../testing/authoring/gates.md#forbidden-shortcuts)).
- Template: [validation evidence package](../testing/validation/evidence-and-handoff.md#validation-evidence-package).

## Step 4: review and handoff (reviewer pass)

Load [frozen review and commit](../testing/authoring/review-and-commit.md) and [compile and types](../testing/validation/compile-and-types.md).

- Area-focused e2e on the frozen tree, check-only lint, coverage package closed.
- `yarn compare:types`: **blocking** for a package registered there; the touched package needs zero undocumented or stale differences ([type parity](../testing/validation/compile-and-types.md#api-reference-and-type-parity)).
- `yarn reference:api` when public surface changed; `yarn attw:check` when `package.json` `exports` or published types changed ([handoff checklist](../testing/validation/evidence-and-handoff.md#handoff-checklist)).
- Changing `nativeModule.ts`, `nativeModuleAndroidIos.ts` or TurboModule wrapper behaviour adds the contract test row in that checklist.
- Public API or observable behaviour change: tests, docs and types in the same PR (`AGENTS.md`).
