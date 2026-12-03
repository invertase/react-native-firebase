---
type: Reference
title: Validation checklist
description: Canonical command sequence for validating RNFB TS/JS changes, e2e, and handoff.
tags: [testing, validation, jest, compare-types, lint, coverage]
timestamp: 2026-09-10T00:00:00Z
---

# Validation checklist

Validation commands for development/handoff. Other docs/skills link here; do not restate.

Coverage acceptance: [expectations](coverage-design.md#coverage-expectations-policy) + [completion signal](coverage-design.md#coverage-as-completion-signal) on every touched file.

## When to run what

<a id="work-types"></a>

Work types and tiers: [change authoring workflow](change-authoring-workflow.md#work-types). Term ids: [iteration vocabulary](iteration-vocabulary.md).

| Work type              | Scope                                                                                                                                                                                                                                                                                                          | Shortcuts                                                                                                                                                                                                                                                                                                                             |
| ---------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `gap-analysis`         | `compare:types`, config read, SDK declarations                                                                                                                                                                                                                                                                 | n/a                                                                                                                                                                                                                                                                                                                                   |
| `baseline-capture`     | Full loaded spec(s) + e2e on [**every required platform**](running-e2e.md#platform-coverage-gate-blocking)                                                                                                                                                                                                     | **area-focused** tier; [area narrowing required](running-e2e.md#harness-narrowing-gate-blocking); no `.only`, no `:test-cover-reuse`; **no platform shortcuts**                                                                                                                                                                       |
| `implementation`       | Unit-focused Jest + e2e on **every required platform** when native bridge, **committed `**/generated/**`**, podspec/spec/codegen wiring, or macOS TS/runtime path changed — **Jest-only / `yarn codegen:verify` do not close `implementation_gate`**; `lib/**` edits need `yarn lerna:prepare` + Metro restart, not platform `:build` for JS alone ([running e2e § Rules #3](running-e2e.md#rules)) | **unit-focused** tier; [harness overrides + RNFBDebug](running-e2e.md#local-harness-overrides-harnessoverridesjs) before `:test-cover`; optional `.only` / sub-suite for diagnosis; [platform coverage gate](running-e2e.md#platform-coverage-gate-blocking) — no platform shortcuts                                                  |
| `documentation`        | Promote user docs + durable OKF + `AGENTS.md` + `CONTRIBUTING.md` on the same change set **before** `independent-review`                                                                                                                                                                                       | none — does **not** run the [OKF bundle scan](#okf-bundle-review); loop: [change authoring § work types](change-authoring-workflow.md#work-types)                                                                                                                                                                                  |
| `independent-review`   | Full checklist; e2e on **every required platform** (macOS / iOS / Android per harness); **this pass is the OKF scan** when `okf-bundle/` reference docs, `AGENTS.md`, or `CONTRIBUTING.md` are in the frozen tree                                                                                                | **area-focused** tier; [platform coverage gate](running-e2e.md#platform-coverage-gate-blocking) — **no shortcuts**; [frozen tree](change-authoring-workflow.md#frozen-tree) (report-only except revert `.only`); never commit overrides, sub-suite `.only`, or temporary `tests/app.js` edits ([fail-fast §](running-e2e.md#fail-fast-rnfbdebug-and-sub-suite-narrowing)) |
| `commit`               | Stage after gates closed                                                                                                                                                                                                                                                                                       | [change authoring § commit](change-authoring-workflow.md#commit) — staging only; OKF contract findings → `documentation?` then re-scan                                                                                                                                                                                              |
| `pre-merge-validation` | Full unfocused suite                                                                                                                                                                                                                                                                                           | **full** tier — [running-e2e § merge](running-e2e.md#before-merge-pr-handoff); entire PR branch, once                                                                                                                                                                                                                                 |

## Prepare and compile

Repo root. **Agents:** [agent command policy](agent-command-policy.md) — only these invocations; never `yarn workspace … prepare` or package-scoped `yarn run build` for diagnostics.

```bash
yarn                                  # install + postinstallDev (lerna:prepare + ruby:install)
yarn lerna:prepare                    # after packages/*/lib/** edits — transpiles lib → dist/module via each package prepare target
yarn tsc:compile
yarn tsc:compile:consumer
yarn tsc:compile:test-expo         # when test-expo/** TS in the diff — [agent command policy](agent-command-policy.md); never `cd test-expo && tsc`
yarn attw:check                    # scoped attw + Expo plugin smoke; allowlisted pack stage — [Types-AD](architecture-decisions.md)
```

`yarn lerna:prepare` runs each package **`prepare`** script (`build` then `compile`/bob). That is the canonical **`lib/**`→`dist/module/**`** path. Do **not** use `cd packages/<pkg> && yarn compile` as a substitute — `compile` is a step **inside** `prepare`, not a standalone agent entrypoint.

**Blocking:** `yarn` and `yarn lerna:prepare` must **exit 0 before any other command** (Jest, tsc, e2e, Metro, builds) — never parallelize. [Agent command policy § prepare must finish first](agent-command-policy.md#prepare-must-finish-first); e2e pre-flight: [running e2e § prepare completion gate](running-e2e.md#prepare-completion-gate-blocking). **Before native `:build`:** [install / patch / fmt gate](agent-command-policy.md#install-patch-fmt-gate-blocking) (fmt **≥ 12.1.0**).

## API reference and type parity

```bash
yarn reference:api                    # after consumer tsc
yarn compare:types                    # remove stale config entries when fixed
```

Configs: `.github/scripts/compare-types/configs/`. Package workflows define ordering (e.g. [pipelines](../packages/firestore/pipeline-implementation-workflow.md#compare-types-gap-analysis)).

When **`typedoc.json` or `packages/*/typedoc.json`** changes anything that can alter reference URL structure, also run the [legacy redirect audit](../documentation-site-maintenance.md#redirect-audit-required-when-typedoc-config-changes) (verify every `docs.json` → `redirects` target; add mappings for newly orphaned legacy `/reference/...` paths).

For any package registered in `compare:types`, type parity is a **review-gate requirement**, not a best-effort signal. Before closing `independent-review`, the touched package must have:

- no undocumented differences,
- no stale config entries,
- and any intentional RN-only exports documented in that package config to the [compare-types justification bar](../../.github/scripts/compare-types/README.md#justification-bar).

If `yarn compare:types` fails because of unrelated packages, keep the touched package's result in the handoff and add/fix a work-queue item for the unrelated drift. Do not close a review gate for a registered package when its own compare-types output is failing.

## Jest

```bash
yarn tests:jest                       # full suite at handoff
```

Focused example:

```bash
yarn tests:jest --watchman=false packages/firestore/__tests__/pipelines.test.ts
```

Optional: `yarn tests:jest-coverage`.

<a id="jest-collect-coverage-from-order"></a>
**Focused coverage:** `--collectCoverageFrom` is an array option, so test paths placed after it are swallowed as globs and Jest runs every suite; put the test paths first and pass one brace glob (`yarn tests:jest --watchman=false packages/analytics/plugin packages/auth/plugin --coverage --coverageReporters=text '--collectCoverageFrom=packages/{analytics,auth}/plugin/src/**/*.ts'`).

<a id="jest-unhandled-rejections"></a>
**Unhandled rejections:** on Node 24 an unhandled promise rejection crashes the Jest process (`triggerUncaughtException`), aborting the file so other tests report nothing; a `process.on('unhandledRejection')` listener in a test cannot reliably observe it (Jest sandboxes `process`). Assert the handler is attached instead: spy the method returning the promise, wrap the returned promise's `then` to capture the derived promise, and assert that resolves (pattern: `packages/app-check/__tests__/initializeAppCheck.test.ts`). When proving such tests fail on old code, run them one at a time (`-t`) so each failure is reported.

<a id="jest-ios-slot-1-host-dependency"></a>

**Host-dependent test (darwin).** `packages/app/__tests__/iosSimulatorHelpers.test.js` › "resolves slot-1 UDID on pinned runtime when present" runs live `simctl` on macOS and fails unless an **`RN E2E iOS slot-1`** simulator exists on `RNFB_IOS_SIM_RUNTIME` (default `iOS 27.0`); on Linux it only static-checks the helper. On a Mac without that device the full suite exits 1 whatever the diff is. To provision it: `yarn tests:e2e:setup-ios-sims 2` (creates slot-0 and slot-1; create/reuse-only — [setup count](running-e2e.md#e2e-slot-index), [iOS slot simulators](running-e2e.md#ios-slot-simulators)). When a reviewer cannot provision it, rerun that file alone (`yarn tests:jest --watchman=false packages/app/__tests__/iosSimulatorHelpers.test.js`) to show only that test fails, and record the `jest` row with the real exit and evidence such as `N-1/N suites; 1 host-dependent failure (no slot-1 sim), unrelated to diff`. This exemption does not apply when the diff touches `scripts/e2e/lib/ios-simulator-helpers.sh`, `scripts/e2e/create-ios-simulators.sh`, or that test file.

## Android JVM unit tests

When `packages/*/android/**` Java bridge/state-machine logic changed (or added under `src/test/java`):

```bash
yarn tests:android:unit               # JUnit-first — [AndroidTest-AD-1](android-architecture-decisions.md#androidtest-ad-1)
```

Produces Jacoco `*.exec` that **counts** toward native touched-line coverage when merged. After Android e2e:

```bash
yarn tests:android:post-e2e-coverage  # pull .ec → jacocoTestReport (unit + e2e merge)
# optional explicit merge:
yarn tests:android:test:jacoco-report
```

Merged Codecov path: `jacocoTestReport.xml` — [coverage design](coverage-design.md). JVM unit does **not** replace [platform coverage gate](running-e2e.md#platform-coverage-gate-blocking) e2e.

<a id="ios-xctest-unit-tests"></a>

## iOS XCTest unit tests

When `packages/*/ios/**` Objective-C/C++ bridge logic changed (or an in-package `*UnitTests.xcodeproj` was added):

```bash
yarn tests:ios:unit                   # macOS/host-first — [IosTest-AD-1](ios-architecture-decisions.md#iostest-ad-1)
```

Produces `coverage/ios-unit/lcov.info` and **merges into** `coverage/ios-native/lcov.info`. After iOS e2e, `yarn tests:ios:test:process-coverage` merges unit LCOV again so e2e export does not drop XCTest hits — [coverage design](coverage-design.md) (non-zero exit from the trailing NYC JS report can leave `coverage/ios-native/lcov.info` already written and usable). In-package XCTest does **not** replace [platform coverage gate](running-e2e.md#platform-coverage-gate-blocking) e2e.

<a id="ios-ruby-unit-tests"></a>

## iOS Ruby unit tests (SPM / CocoaPods helpers)

**Blocking for `implementation_gate` / `review_gate` / handoff** when the diff touches any of:

- `packages/app/**/*.rb` (production helpers such as `firebase_spm.rb`, `firebase_json.rb`)
- `packages/app/__tests__/*_test.rb`

```bash
yarn ruby:install                                         # root Gemfile; included in root yarn via postinstallDev; skips exit 0 when bundle not on PATH, ruby < 3.3.1, or bundle cannot run
yarn tests:ios:ruby                                       # yarn lint:ruby (RuboCop) then all *_test.rb + SimpleCov → coverage/ios-ruby/lcov.info
yarn lint:ruby                                          # RuboCop only (same Gemfile; not part of root yarn lint)
```

Do not `bundle install --gemfile=packages/app/__tests__/Gemfile`. That vendors under `packages/app/__tests__/vendor/` and `yarn lint:js` then fails on vendor. [JS lint / Bundler vendor](agent-command-policy.md#js-lint-bundler-vendor).

Host Ruby must be **>= 3.3.1** (not 3.3.0); do not downgrade lockfile `simplecov` — [agent command policy § iOS Ruby](agent-command-policy.md#ios-ruby-spm-helpers).

Opt-in shape/embed suites skip cleanly when cocoapods/xcodeproj are absent; exit **0** when only skips occur alongside a green unit suite. Coverage artifact and Codecov flag **`ios-ruby`**: [coverage design § iOS Ruby](coverage-design.md#ios-ruby-simplecov). Touched production Ruby lines need test support in the [coverage evidence package](coverage-design.md#coverage-evidence-package) before `review_gate` closes — same spirit as JS/native touched-line bar. Canonical command only ([agent command policy](agent-command-policy.md)); do **not** use ad-hoc `ruby packages/app/__tests__/…_test.rb` as the gate.

<a id="lint-and-formatting"></a>

## Lint and formatting

**Blocking before `implementation` handoff and on the frozen tree for `independent-review`.** Run from repo root after prepare/compile when TS/JS changed. **Owner of which script to run** — [change authoring](change-authoring-workflow.md) hops here; do not duplicate this table there.

**CI Lint job** (`.github/workflows/linting.yml`) is `yarn lint` = `lint:js` + `lint:deps` + `lint:android` + `lint:ios:check`. `lint:android` is **Java** (`google-java-format`); it does **not** format Kotlin. Kotlin format is repo-root `./gradlew ktlintFormat` ([agent command policy](agent-command-policy.md)), not part of `yarn lint`.

### Lint-by-tree / by-diff

Run **only** the scripts whose trees are in the diff (exit 0). Do not run the rest.

| Tree in diff | Script | Notes |
| ------------ | ------ | ----- |
| `packages/**` or `test-expo/**` JS/TS | `yarn lint:js` | ESLint `packages/*` and `test-expo/` (one script; do not invent a `test-expo` lint entrypoint). Implementation may `yarn lint:js --fix` then re-run until clean. Prefer that over `yarn format:js`. A flood under `packages/app/__tests__/vendor/` is local Bundler vendor, not product lint. Do not treat it as the lint gate. [Agent command policy § JS lint / Bundler vendor](agent-command-policy.md#js-lint-bundler-vendor). |
| `packages/*/lib/**` | `yarn lint:deps` | Blocking. [dependency-cycle linting](../monorepo-tooling/prepare-and-cache.md#dependency-cycle-linting). |
| Java under `packages/*/android` | `yarn lint:android` | **Implementation only.** `google-java-format --set-exit-if-changed --replace` on **`.java`** — **mutates**. Does **not** format `.kt`. Only Java entrypoint ([agent command policy](agent-command-policy.md)); never invent `yarn google-java-format` / `npx google-java-format`. Can flake; rerun once/twice if failure is not clearly in diff. Commit formatter output. |
| Kotlin under `packages/*/android` or `tests/android/**/*.kt` | repo-root `./gradlew ktlintFormat` | **Implementation only.** **Mutates.** Include `tests/android/**/*.kt` when those files are in the diff. Invocation and filter: [agent command policy § Android Kotlin format](agent-command-policy.md#android-kotlin-format). Frozen review: do not run. |
| iOS native (`packages/*/ios` `.h` / `.cpp` / `.m` / `.mm`, not generated) | `yarn lint:ios:check` | clang-format **check** (`-n -Werror`). Implementation may `yarn lint:ios:fix` then re-check. Repo pins `clang-format@1.7.0` (exact, not `^`): `1.8.0` ships darwin **x86_64** only (needs Rosetta); `1.7.0`’s misnamed `darwin_x64` path is native **arm64**. Intel Mac is not a supported local `lint:ios` host (App Store / Xcode / macOS floor). |
| `docs/**`, or docs tooling (`scripts/docs-snippets-tsc.mjs`, `scripts/docs-member-check.mjs`, `scripts/lib/mdx-fences.mjs`, `eslint.docs-snippets.config.mjs`) | `yarn lint:markdown` (`yarn lint:markdown:fix` for Prettier formatting) then `yarn lint:spellcheck` then `yarn docs:tsc:check` then `yarn docs:member:check` then `yarn lint:docs-links` | Docs tree globs and the docs tooling files above (CI docs job). OKF-only diffs skip these. Gotchas below. Link-check: [§ docs.page link check](#docs-page-link-check). |

<a id="docs-lint-gotchas"></a>

**Docs lint gotchas** (docs tree or docs tooling only):

- **`yarn lint:markdown`:** three steps, all blocking. (1) ESLint on `docs/**/*.mdx` with the base config. (2) ESLint with `eslint.docs-snippets.config.mjs` (`flatCodeBlocks` over `js`, `javascript`, `jsx`, `ts`, `typescript` and `tsx` fences): parse errors, `no-undef` (`js` / `jsx` fences), unused variables (`@typescript-eslint` rule for `ts` / `tsx` fences) and `react/jsx-no-undef` (`ts` / `tsx` fences). Top-level named function and arrow helper bindings are exempt from the unused-variable check (the config appends a `void (...)` reference); fences marked `// codeblock-ignore` are skipped. (3) Prettier `--check` on `docs/**/*.mdx` and the docs tooling `.mjs` files (exact table column padding). `yarn lint:markdown:fix` runs Prettier `--write` over the same set ([agent command policy](agent-command-policy.md)). Wide tables: prefix `{/* prettier-ignore */}`, compact single-space cells, see `docs/migrating-to-v26.mdx`.
- **Spellcheck frontmatter:** `spellchecker-cli` exits **0** when frontmatter fails to parse (`Failed to parse YAML frontmatter, ignoring it`) and skips checking that page's frontmatter. `yarn lint:spellcheck` runs it through `scripts/spellcheck.mjs`, which streams the output through unchanged and turns that case into exit **1** with a fix hint. Unquoted colons in values (e.g. `description: v27: Imagen API removal`) are the common trigger — quote the value. Keep that wrapper in place if the script is ever rewritten; a bare `spellchecker` invocation restores the silent pass.
- **`yarn docs:tsc:check`:** blocking. Compiles the `js`, `javascript`, `jsx`, `ts`, `typescript` and `tsx` fences in `docs/**/*.mdx` against the consumer type surface (`tsconfig.consumer.json`); other fence languages are counted and listed as not compiled. Exit **1** on a failed fence, on a fence-grammar error (unclosed fence, `~~~` fence, or a fence inside a blockquote), or when no compilable fence is found. The fence grammar (indented fences are de-indented, CRLF is normalised) is shared with `docs:member:check` in `scripts/lib/mdx-fences.mjs`. Imports are hoisted with the TypeScript compiler API and the rest of the fence is wrapped in an async function, so top-level `await` and `export default` compile. Unhandled forms (`export const`, `export { ... }`, `export =`, `import x = require()`) need the ignore marker. Opt out of an intentionally partial fence with `// codeblock-ignore` as the first non-blank line inside the fence. Limits: strict mode is off, so null misuse and implicit `any` are not reported, and all fences share one type environment, so a fence can pass because another fence pulls in a global type. Failures print `<mdx>:<line in the mdx file>`. The console shows the first 10 failing fences followed by `and M more ... not shown`; set `DOCS_TSC_ALL=1` on the same command to print every failing fence, then filter that output by path to confirm one docs area. Generated files in gitignored `.docs-snippets-tsc/` are named `docs__<path>.block<N>.<ext>`. Do not re-check with `yarn tsc --project tsconfig.docs-snippets.generated.json <files>` (TS5042: project cannot mix with source files) or a full-project `yarn tsc -p` (the `tsc` CLI drops cross-file semantic diagnostics). For TS2307 on an `@react-native-firebase/*` package whose `dist/typescript` is missing, the output names the prepare command from the [agent command policy](agent-command-policy.md#prepare-must-finish-first).
- **`yarn docs:member:check`:** blocking. For each `.github/scripts/compare-types/configs/<pkg>.ts`: (1) every `extraInRN` name must be mentioned (prose or code) under that package's docs tree (`perf-config` → `docs/perf`, `firestore-pipelines` → `docs/firestore`), except names in the `DEPRECATED_EXEMPT` list in `scripts/docs-member-check.mjs` (config basename → name → reason; each entry needs a non-empty reason, and an exempt name that docs still mention does not fail); (2) every runtime function the taught pages import by name from the package must be referenced by the matching `test-expo/app` screen. The screen must value-import the name from the same specifier the docs use, and the local binding must appear as an identifier outside import statements (comments and strings do not count). This proves a reference, not a call. Taught pages are `docs/<docsPkg>/usage/**` by default; `app` reads `docs/app/**`; `firestore-pipelines` reads `docs/firestore/pipelines/**` and only the `@react-native-firebase/firestore/pipelines` specifier. A package that needs a screen and teaches zero names fails. Limits: namespace and default imports teach nothing; `// codeblock-ignore` fences still count as taught; a local that shadows an imported name is not detected. A screen control for an untaught function does not fail. Guards: every `packages/*` directory with a `package.json` needs a compare-types config or an `EXEMPT_PACKAGES` entry with a reason (`vertexai`), and a stale exemption fails; `NO_SCREEN` packages (none today) fail if a screen file exists; the check verifies every `DEPRECATED_EXEMPT` name is in that config's `extraInRN` and that each top-level exported declaration of it under `packages/<docsPkg>/lib/**` carries an `@deprecated` JSDoc tag, so an exemption cannot hide a live API (only top-level declarations are seen: re-export specifiers, `export { A as X }` aliases, namespace members, `export import` and destructured exports are not, so such a name fails closed with "not found"), and a stale entry (config gone, name not in `extraInRN`, name not found in source, or no longer deprecated) fails. Migration guides are not packages. `DOCS_MEMBER_VERBOSE=1` lists the taught names and each verified deprecated exemption with its `@deprecated` file:line.

A JS-only (or docs-only) diff does **not** require full `yarn lint`. Full `yarn lint` is the CI equivalent when the diff spans those package trees **and** mutating `lint:android` is allowed (`implementation`). Full `yarn lint` still does **not** run Kotlin `ktlintFormat`.

### Frozen `independent-review` (check-only)

Frozen review is [report/check-only except revert `.only`](change-authoring-workflow.md#frozen-tree). **Do not** run `yarn lint:android`, repo-root `./gradlew ktlintFormat`, or full `yarn lint` — those formatters **mutate** the tree. Run the **check-only** by-diff scripts: `lint:js` (JS/TS), `lint:deps` (lib), `lint:ios:check` (ios), `yarn lint:markdown`/`yarn lint:spellcheck`/`yarn lint:docs-links`/`docs:tsc:check`/`docs:member:check` (docs tree or [docs tooling](#docs-lint-gotchas) only). There is no allowlisted check-only Kotlin ktlint task.

<a id="docs-page-link-check"></a>

### `yarn lint:docs-links` — fix failures; bot-gate warnings only

When `docs/**` is in the diff, **`yarn lint:docs-links` exit code 0** is blocking ([change authoring § validation evidence](change-authoring-workflow.md#validation-evidence-blocking)). Record it during `documentation` and re-confirm on frozen `independent-review` — [change authoring § work types](change-authoring-workflow.md#work-types); missing that evidence when `docs/**` was touched is **serious**. Which failures are errors vs warnings, and the `rnfirebase.io` override: [documentation site maintenance § Docs.page link check](../documentation-site-maintenance.md#docs-page-link-check-ci).

**Agents must fix every `error` line** (internal links, assets, MDX render, metadata, true external 404s). Do not hand off or close gates while errors remain.

**The only acceptable non-fix** is a **`warn`** on an **external** link where the checker reports a **bot/WAF gate** (common on npmjs.com, stackoverflow.com, some Google support URLs). Those URLs are often valid in a browser. **Do not** replace, remove, or “fix” those links to clear warnings, and do not relax check severity (flags or `docs.json` overrides) to hide real failures.

If an external link is a true **404** / **not found** at **error** severity, fix it like any other error. If unsure, verify in a browser; 403 from npm/SO in warn output alone is not grounds to change the link. An **error** that clears on re-run — a **5xx** or timeout on any host, or a bot-gate status (e.g. **429**) on `rnfirebase.io` — is a host/rate problem, not a broken link: re-run until exit 0; do not change the link or the override. One that fails on every re-run is a real breakage — fix it.

## Expo example and documented-path iOS link (not e2e)

`test-expo/` is a user-facing Expo example **and** the documented-path iOS link closer. Closer: **`yarn test-expo:ios:link`** only (build-only; does not launch) — [agent command policy](agent-command-policy.md). Typecheck: **`yarn tsc:compile:test-expo`**. JS lint: **`yarn lint:js`** (already includes `test-expo/`; do not invent a second lint entrypoint). Not Detox; do not add `yarn tests:ios:*` or ad-hoc `expo prebuild` / `xcodebuild` / `cd test-expo && …` as those gates. App package: [packages/app](../packages/app/index.md).

## RN CLI prebuilt RNCore iOS compile (not e2e)

Workspace fixture `test-rn-bare/`: **`yarn test-rn-bare:ios:build`** then **`yarn test-rn-bare:ios:launch-smoke`** (iOS 27 UIScene gate; CI runs both, and again for the dynamic Firebase probe with facade-reference, framework-load, and configure assertions — [probe launch smoke](agent-command-policy.md#dynamic-firebase-probe-launch-smoke)) — [agent command policy](agent-command-policy.md). Not Detox; not the Expo link/launch closers; do not add `yarn tests:ios:*` or ad-hoc `pod` / `xcodebuild` / `simctl` as those closers. App package: [packages/app](../packages/app/index.md).

RN SwiftPM mode (fresh RN CLI app, no Podfile): **`yarn test-rn-swiftpm:ios:build`** (build-only) when a change touches `packages/app/spm/**`, `packages/*/spm-autolinking-plugin.js`, or the SwiftPM declarations — [agent command policy](agent-command-policy.md). Not Detox; not `yarn test-rn-bare:ios:build`.

## E2e with coverage

[Pre-flight](running-e2e.md#pre-flight-is-the-host-clear-to-start) (host-clear probes + services + **[checkout ownership](running-e2e.md#services-checkout-ownership-blocking)** + harness tier) before every run — [agent command policy](agent-command-policy.md) and [e2e agent rule](running-e2e.md#agent-rule-read-first): use **only** `yarn tests:*` commands from [running e2e](running-e2e.md). Match harness to work type — **unit-focused**/**area-focused** never use full app load ([running e2e § harness](running-e2e.md#3-harness-matches-validation-tier)).

Commands: [Running e2e tests](running-e2e.md). Post-process: [Coverage design](coverage-design.md) (iOS `tests:ios:test:process-coverage`, Android `tests:android:unit` + `tests:android:post-e2e-coverage` → merged `jacocoTestReport`).

Some suites hit **cloud APIs**, e.g. Firestore Pipelines → `pipelines-e2e` Enterprise DB ([pipelines.md](../packages/firestore/pipelines.md#backend-cloud-enterprise-not-the-local-emulator)).

## OKF bundle review

When the frozen tree includes `okf-bundle/` reference docs, `AGENTS.md`, or `CONTRIBUTING.md`, **`independent-review` is this scan**. Confirm every [OKF update contract](../documentation-policy.md#okf-update-contract) row: Canonical location, DRY, [Efficiency](../documentation-policy.md#efficiency), link hygiene, Durability. **Report only** — do not edit the frozen tree. The `documentation` work type promotes durable text; it does not run this scan. Close `commit` only after this scan when those files changed. Do not add OKF after a frozen review without another `independent-review`.

Goal: each iteration improves OKF and removes conflicting guidance. Check meanings live in the contract; do not treat this list as a thinner substitute.

<a id="validation-evidence-package"></a>

## Validation evidence package

**Blocking.** Before closing **`implementation_gate`**, **`review_gate`**, **`commit_gate`**, or publishing (`git push` / PR update), record evidence per [change authoring § validation evidence](change-authoring-workflow.md#validation-evidence-blocking). Minimum template:

```markdown
| Step                      | Command                              | Exit | Evidence                                                                                                                                     |
| ------------------------- | ------------------------------------ | ---- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| prepare                   | yarn lerna:prepare                   | 0    | —                                                                                                                                            |
| jest                      | yarn tests:jest <paths>              | 0    | N/N tests                                                                                                                                    |
| ios Ruby unit             | yarn tests:ios:ruby                  | 0    | when `packages/app/**/*.rb` or `packages/app/__tests__/*_test.rb` touched — coverage/ios-ruby/lcov.info ([§ iOS Ruby](#ios-ruby-unit-tests)) |
| android JVM unit          | yarn tests:android:unit              | 0    | when `packages/*/android/**` Java changed — [AndroidTest-AD-1](android-architecture-decisions.md#androidtest-ad-1)                           |
| ios XCTest unit           | yarn tests:ios:unit                  | 0    | when `packages/*/ios/**` ObjC/C++ or `*UnitTests.xcodeproj` changed — [IosTest-AD-1](ios-architecture-decisions.md#iostest-ad-1)              |
| e2e macOS                 | yarn tests:macos:test-cover          | 0    | X passing — /tmp/...log                                                                                                                      |
| e2e iOS                   | yarn tests:ios:test-cover            | 0    | Y passing — /tmp/...log                                                                                                                      |
| e2e Android               | yarn tests:android:test-cover        | 0    | Z passing — /tmp/...log                                                                                                                      |
| android merged Jacoco     | yarn tests:android:post-e2e-coverage | 0    | jacocoTestReport.xml (unit + e2e) — [coverage design](coverage-design.md)                                                                    |
| compare:types             | yarn compare:types                   | 0    | <pkg> 0/0/0                                                                                                                                  |
| lint (by-tree)            | [§ lint and formatting](#lint-and-formatting) | 0    | matching scripts; frozen review: check-only (no `lint:android` / `ktlintFormat` / full `yarn lint`)                                          |
| lint:deps (lib diff)      | yarn lint:deps                       | 0    | when `packages/*/lib/**` in diff — [dependency-cycle linting](../monorepo-tooling/prepare-and-cache.md#dependency-cycle-linting)             |
| lint:markdown (CI docs)   | yarn lint:markdown                   | 0    | when `docs/**` or docs tooling in diff (ESLint, snippet ESLint, Prettier; [§ gotchas](#docs-lint-gotchas))                                  |
| lint:spellcheck (CI docs) | yarn lint:spellcheck                 | 0    | when `docs/**` in diff                                                                                                                       |
| docs:tsc:check (CI docs)  | yarn docs:tsc:check                  | 0    | when `docs/**` or docs tooling in diff; failed fence, fence-grammar error, or no compilable fence exits 1                                   |
| docs:member:check (CI docs) | yarn docs:member:check             | 0    | when `docs/**`, docs tooling, compare-types configs, test-expo screens, or a new `packages/*` directory in diff                              |
| lint:docs-links (CI docs) | yarn lint:docs-links                 | 0    | when `docs/**` in diff — errors fail; bot-gate warnings do not                                                                               |
| coverage                  | post-process + region table          | —    | [coverage evidence package](coverage-design.md#coverage-evidence-package); closes `coverage_evidence_gate` when lib/native bridge or `packages/app/**/*.rb` touched |
```

Exit codes must be the **real** ones: the agent shell is zsh, where `${PIPESTATUS[0]}` silently expands to empty — [agent command policy § agent shell is zsh](agent-command-policy.md#agent-shell-is-zsh).

**History rewrite invalidates** prior rows — re-run and replace the table after amend/rebase.

## Handoff checklist

- [ ] `yarn lerna:prepare` (after any `packages/*/lib/**` edits)
- [ ] `yarn tsc:compile`, `yarn tsc:compile:consumer`
- [ ] `yarn tsc:compile:test-expo` when `test-expo/**` TS is in the diff ([agent command policy](agent-command-policy.md))
- [ ] `yarn attw:check` when `package.json` `exports`, `plugin/build`, or published types changed ([Types-AD](architecture-decisions.md))
- [ ] `yarn reference:api`
- [ ] Redirect audit when TypeDoc config changed ([documentation site maintenance § redirect audit](../documentation-site-maintenance.md#redirect-audit-required-when-typedoc-config-changes))
- [ ] `yarn tests:jest`
- [ ] `yarn tests:ios:ruby` when `packages/app/**/*.rb` or `packages/app/__tests__/*_test.rb` touched ([§ iOS Ruby](#ios-ruby-unit-tests); [coverage design](coverage-design.md#ios-ruby-simplecov))
- [ ] `yarn tests:android:unit` when `packages/*/android/**` Java / `src/test/java` changed ([AndroidTest-AD-1](android-architecture-decisions.md#androidtest-ad-1))
- [ ] `yarn tests:ios:unit` when `packages/*/ios/**` ObjC/C++ or `packages/*/ios/*UnitTests` changed ([IosTest-AD-1](ios-architecture-decisions.md#iostest-ad-1))
- [ ] TurboModule wrapper contract ([NewArch-AD-17.1](../new-architecture/architecture-decisions.md#newarch-ad-171--jest-turbomodule-contract-test--accepted)) when `packages/app/lib/internal/registry/nativeModule.ts`, `nativeModuleAndroidIos.ts`, or TurboModule wrapper behavior changed: `yarn tests:jest -- packages/app/__tests__/nativeModuleContract.test.ts`
- [ ] `yarn compare:types` (stale config entries removed)
- [ ] Lint by-tree / by-diff per [§ lint and formatting](#lint-and-formatting) (frozen `independent-review`: check-only — no `yarn lint:android` / `./gradlew ktlintFormat` / full `yarn lint`)
- [ ] E2e green on **every required platform** for the changed module ([platform coverage gate](running-e2e.md#platform-coverage-gate-blocking); [harness narrowing gate](running-e2e.md#harness-narrowing-gate-blocking); no `.only`; committed `RNFBDebug` remains `false`)
- [ ] Android post-e2e merged Jacoco when Android native touched: `yarn tests:android:post-e2e-coverage` → `jacocoTestReport.xml` ([coverage design](coverage-design.md))
- [ ] [Validation evidence package](validation-checklist.md#validation-evidence-package) recorded (exit codes, e2e counts, log paths)
- [ ] [Coverage evidence package](coverage-design.md#coverage-evidence-package) when lib/native bridge **or** `packages/app/**/*.rb` touched — `coverage_evidence_gate` closed with verdict line; gaps investigated to fix, delete, or acceptable-exception bar
- [ ] Durable OKF / `AGENTS.md` / `CONTRIBUTING.md` promoted in `documentation` **before** frozen review; [OKF bundle scan](#okf-bundle-review) completed in `independent-review` when those files changed (contract findings → `documentation?` then re-scan, not `commit`-pass edits)

Package workflows may add items (e.g. pipeline before/after snapshots — [pipeline workflow](../packages/firestore/pipeline-implementation-workflow.md)).
