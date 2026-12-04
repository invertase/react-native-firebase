---
type: Reference
title: Change routes
description: 'Catalog that sends an agent, per change type, to the files and commands that change needs. Routes link to rule owners; they do not restate rules.'
tags: [routes, okf, workflow, validation]
timestamp: 2026-12-02T00:00:00Z
---

# Change routes

Find the row for what your diff touches and read only that route. Each route names the work type and validation tier, the files to load per step, the exact commands, and what that diff does not need. Routes link to the owning sections and add no rules; when a route and its owner disagree, the owner wins.

| Diff touches | Route |
| --- | --- |
| `docs/**` only (user docs, `docs.json`) | [docs-only](docs-only.md) |
| `packages/*/__tests__/**` only (Jest tests) | [tests-only](tests-only.md) |
| `packages/*/lib/**` (JS/TS runtime or types) | [js-lib](js-lib.md) |
| `packages/*/{ios,android}/**`, podspecs, committed `generated/**`, TurboModule specs, `packages/app/**/*.rb` | [native](native.md) |
| `packages/*/e2e/**`, or any `yarn tests:*` e2e run | [e2e](e2e.md) |
| `packages/*/plugin/**`, `test-expo/**`, `test-rn-bare/**` | [expo-plugin](expo-plugin.md) |
| `okf-bundle/**`, `AGENTS.md`, `CONTRIBUTING.md` | [okf-docs](okf-docs.md) |

<a id="mixed-diffs"></a>

## Mixed diffs

Load every route the diff matches and run the union of their commands; the highest validation tier wins. Example: `lib/**` plus a docs page is [js-lib](js-lib.md) plus [docs-only](docs-only.md). A diff that matches no route: follow [validation checklist § when to run what](../testing/validation/work-types.md#when-to-run-what).

<a id="other-areas"></a>

## Other areas

Each area index lists its own workflow; combine it with the route for the files you touch.

| Area | Start at |
| --- | --- |
| GitHub Actions, CI logs, Detox / Jet troubleshooting | [ci-workflows/index.md](../ci-workflows/index.md) |
| Nx cache, prepare graph, dependency-cycle linting, publish | [monorepo-tooling/index.md](../monorepo-tooling/index.md) |
| TurboModules, Codegen, New Architecture | [new-architecture/index.md](../new-architecture/index.md) |
| iOS SPM imports, RNCore podspec | [ios-spm-native-imports.md](../ios-spm-native-imports.md), [ios-rncore-podspec.md](../ios-rncore-podspec.md) |
| One package's workflow (Firestore Pipelines, Messaging, App Check, Auth, ...) | `okf-bundle/packages/<pkg>/index.md` via [index.md § Packages](../index.md#packages) |
| Docs site, TypeDoc, redirects | [documentation-site-maintenance.md](../documentation-site-maintenance.md) |

## Every route assumes

- Shell commands come only from the [agent rule](../testing/agent-command-policy.md#agent-rule-read-first) registry; anything else is [forbidden](../testing/agent-command-policy.md#forbidden-always).
- Work types and tiers: [change authoring § work types](../testing/authoring/loop.md#work-types). Term ids: [iteration vocabulary](../testing/iteration-vocabulary.md).
- Exit codes come from zsh: use `${pipestatus[1]}` or bare `$?` ([trap](../testing/commands/core.md#agent-shell-is-zsh)).
- `implementation`, `documentation` and `independent-review` are separate passes ([frozen tree](../testing/authoring/review-and-commit.md#frozen-tree)). A route's "Review and handoff" step is for the reviewer pass, not the authoring pass.
