---
type: Reference
title: 'Validation: lint and formatting'
description: 'Lint-by-tree script table (blocking), what full yarn lint covers, and frozen-review check-only rules.'
tags: [testing, validation, lint]
timestamp: 2026-12-02T00:00:00Z
---

# Validation: lint and formatting

Part of [Validation checklist](../validation-checklist.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

<a id="lint-and-formatting"></a>

## Lint and formatting

**Blocking before `implementation` handoff and on the frozen tree for `independent-review`.** Run from repo root after prepare/compile when TS/JS changed. **Owner of which script to run** — [change authoring](../change-authoring-workflow.md) hops here; do not duplicate this table there.

**CI Lint job** (`.github/workflows/linting.yml`) is `yarn lint` = `lint:js` + `lint:deps` + `lint:android` + `lint:ios:check`. `lint:android` is **Java** (`google-java-format`); it does **not** format Kotlin. Kotlin format is repo-root `./gradlew ktlintFormat` ([agent command policy](../agent-command-policy.md)), not part of `yarn lint`.

### Lint-by-tree / by-diff

Run **only** the scripts whose trees are in the diff (exit 0). Do not run the rest.

| Tree in diff | Script | Notes |
| --- | --- | --- |
| `packages/**` or `test-expo/**` JS/TS | `yarn lint:js` | ESLint `packages/*` and `test-expo/` (one script; do not invent a `test-expo` lint entrypoint). Implementation may `yarn lint:js --fix` then re-run until clean. Prefer that over `yarn format:js`. A flood under `packages/app/__tests__/vendor/` is local Bundler vendor, not product lint. Do not treat it as the lint gate. [Agent command policy § JS lint / Bundler vendor](../commands/core.md#js-lint-bundler-vendor). |
| `packages/*/lib/**` | `yarn lint:deps` | Blocking. [dependency-cycle linting](../../monorepo-tooling/prepare-and-cache.md#dependency-cycle-linting). |
| Java under `packages/*/android` | `yarn lint:android` | **Implementation only.** `google-java-format --set-exit-if-changed --replace` on **`.java`** — **mutates**. Does **not** format `.kt`. Only Java entrypoint ([agent command policy](../agent-command-policy.md)); never invent `yarn google-java-format` / `npx google-java-format`. Can flake; rerun once/twice if failure is not clearly in diff. Commit formatter output. |
| Kotlin under `packages/*/android` or `tests/android/**/*.kt` | repo-root `./gradlew ktlintFormat` | **Implementation only.** **Mutates.** Include `tests/android/**/*.kt` when those files are in the diff. Invocation and filter: [agent command policy § Android Kotlin format](../commands/native.md#android-kotlin-format). Frozen review: do not run. |
| iOS native (`packages/*/ios` `.h` / `.cpp` / `.m` / `.mm`, not generated) | `yarn lint:ios:check` | clang-format **check** (`-n -Werror`). Implementation may `yarn lint:ios:fix` then re-check. Repo pins `clang-format@1.7.0` (exact, not `^`): `1.8.0` ships darwin **x86_64** only (needs Rosetta); `1.7.0`’s misnamed `darwin_x64` path is native **arm64**. Intel Mac is not a supported local `lint:ios` host (App Store / Xcode / macOS floor). |
| `docs/**`, or docs tooling (`scripts/docs-snippets-tsc.mjs`, `scripts/docs-member-check.mjs`, `scripts/lib/mdx-fences.mjs`, `eslint.docs-snippets.config.mjs`) | `yarn lint:markdown` (`yarn lint:markdown:fix` for Prettier formatting) then `yarn lint:spellcheck` then `yarn docs:tsc:check` then `yarn docs:member:check` then `yarn lint:docs-links` | Docs tree globs and the docs tooling files above (CI docs job). OKF-only diffs skip these. Gotchas below. Link-check: [§ docs.page link check](docs-lint.md#docs-page-link-check). |

A JS-only (or docs-only) diff does **not** require full `yarn lint`. Full `yarn lint` is the CI equivalent when the diff spans those package trees **and** mutating `lint:android` is allowed (`implementation`). Full `yarn lint` still does **not** run Kotlin `ktlintFormat`.

### Frozen `independent-review` (check-only)

Frozen review is [report/check-only except revert `.only`](../authoring/review-and-commit.md#frozen-tree). **Do not** run `yarn lint:android`, repo-root `./gradlew ktlintFormat`, or full `yarn lint` — those formatters **mutate** the tree. Run the **check-only** by-diff scripts: `lint:js` (JS/TS), `lint:deps` (lib), `lint:ios:check` (ios), `yarn lint:markdown`/`yarn lint:spellcheck`/`yarn lint:docs-links`/`docs:tsc:check`/`docs:member:check` (docs tree or [docs tooling](docs-lint.md#docs-lint-gotchas) only). There is no allowlisted check-only Kotlin ktlint task.
