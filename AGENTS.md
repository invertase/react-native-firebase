# React Native Firebase AGENTS Guide

## Project

- Yarn workspaces monorepo for React Native Firebase. Library code: `packages/**/lib`; e2e app: `tests/`. Contributor/review norms: `CONTRIBUTING.md`.
- Run from repo root; install once with `yarn`. Repo knowledge: [okf-bundle/index.md](okf-bundle/index.md).

## Route by change type

Read only the route for what your diff touches. It names the work type, validation tier, files to load per step, and exact commands. Several rows match: [mixed diffs](okf-bundle/routes/index.md#mixed-diffs). Paths that look like another type: [look-alike trees](okf-bundle/routes/index.md#look-alike-trees).

| Diff touches | Route |
| --- | --- |
| `docs/**` only | [docs-only](okf-bundle/routes/docs-only.md) |
| `packages/*/__tests__/**` only (Jest) | [tests-only](okf-bundle/routes/tests-only.md) |
| `packages/*/lib/**` | [js-lib](okf-bundle/routes/js-lib.md) |
| `packages/*/{ios,android}/**`, podspecs, `generated/**`, `packages/*/specs/*.ts` (TurboModule specs), codegen wiring, `packages/app/**/*.rb` | [native](okf-bundle/routes/native.md) |
| `packages/*/e2e/**`, `tests/**`, `tests-macos/**` (e2e test app), or any `yarn tests:*` e2e run | [e2e](okf-bundle/routes/e2e.md) |
| `packages/*/plugin/**`, `test-expo/**`, `test-rn-bare/**` | [expo-plugin](okf-bundle/routes/expo-plugin.md) |
| `okf-bundle/**`, `AGENTS.md`, `CONTRIBUTING.md` | [okf-docs](okf-bundle/routes/okf-docs.md) |
| CI, monorepo tooling, TurboModules, one package's workflow | [other areas](okf-bundle/routes/index.md#other-areas) |

## Every change

- **Agent shell commands:** [agent command policy](okf-bundle/testing/agent-command-policy.md#agent-rule-read-first) only (allowlist). E2e additionally [running-e2e.md § agent rule](okf-bundle/testing/running-e2e.md#agent-rule-read-first).
- **Change authoring:** [loop](okf-bundle/testing/authoring/loop.md#primary-loop): baseline → unit-focused implementation → `documentation?` → area-focused `independent-review` → commit. [Validation evidence](okf-bundle/testing/authoring/gates.md#validation-evidence-blocking) and, when required, [coverage evidence](okf-bundle/testing/code-coverage/policy.md#coverage-evidence-package) before gates close or push. Do not add OKF / `AGENTS.md` / `CONTRIBUTING.md` after a frozen review without another `independent-review`.
- Follow local package patterns; check `type-test.ts`, `__tests__/`, and plugin dirs before public API/platform changes. Package workflows: `okf-bundle/packages/<pkg>/index.md`.
- Follow [documentation-policy § public vs ephemeral vs private](okf-bundle/documentation-policy.md#durable-vs-ephemeral): GitHub-public **reference** docs, this file, commits, and PR titles must not contain ephemeral **fields** or Linear issue identifiers. Active work queues are Linear project documents ([work-queue documents](okf-bundle/documentation-policy.md#work-queue-documents)); do not create new `okf-bundle/**/*work-queue.md` files.

## PR instructions

- Keep pull requests scoped to one package or one repo concern where possible.
- PR titles: [documentation-policy § pull requests](okf-bundle/documentation-policy.md#pull-requests). Examples: `CONTRIBUTING.md`.
- When public APIs or observable behavior change, update tests, docs, and types in the same PR.
