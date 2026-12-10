---
type: Reference
title: 'Agent commands: core'
description: 'Allowlisted install, prepare, TS/JS validation, JS lint, read-only GitHub CLI and friction-log commands, prepare ordering, and shell traps.'
tags: [testing, agents, commands, yarn]
timestamp: 2026-12-02T00:00:00Z
---

# Agent commands: core

Part of [Agent command policy](../agent-command-policy.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Canonical registry

Rows of the canonical registry that this file owns. Other rows: [registry index](../agent-command-policy.md#canonical-registry).

| Intent | Command | Never use instead |
| --- | --- | --- |
| Install / refresh deps | `yarn` (repo root; `postinstallDev` → `yarn prepare && yarn lerna:prepare && yarn ruby:install`) | `yarn workspace …`, `npm install`, `npm install` in a package, `yarn install` / `yarn` in `tests/` alone for root deps, skipping root `yarn` before e2e/build |
| Root Gemfile gems (CocoaPods, RuboCop, etc.) | `yarn ruby:install` (runs `bundle check \|\| bundle install` when `bundle` is on PATH, `ruby` on PATH is `>= 3.3.1` and `bundle --version` runs; otherwise **skips with exit 0** and one line naming why — JS-only checkouts, CI without setup-ruby, macOS system Ruby 2.6 `/usr/bin/bundle`); included in root `yarn` via `postinstallDev`. CI: `BUNDLE_FROZEN=true bundle install` **before** yarn in e2e/publish workflows | bare `bundle install` at repo root |
| Transpile `lib/**` → `dist/module/**` (all packages) | `yarn lerna:prepare` | `yarn workspace @react-native-firebase/* prepare`, `cd packages/<pkg> && yarn prepare`, `cd packages/<pkg> && yarn run build` |
| Transpile one package | `yarn lerna run prepare --scope @react-native-firebase/<pkg>` | `yarn workspace @react-native-firebase/<pkg> prepare` |
| After `packages/*/lib/**` edits (Metro serves `dist/module/**`) | `yarn lerna:prepare`; Metro restart when already running ([running e2e § prepare completion gate](../e2e/preflight.md#prepare-completion-gate-blocking)) — platform `:build` only when [running e2e § Rules #3](../e2e/rules.md#rules) requires native/codegen/instrumentation, not for JS alone | ad-hoc `bob`, `babel`, or package-scoped prepare |
| TS/JS validation sequence | [validation checklist](../validation-checklist.md) | ad-hoc `tsc` in package dirs unless listed there |
| test-expo TypeScript check | `yarn tsc:compile:test-expo` (repo root; `tsc --project test-expo/tsconfig.json`) | `cd test-expo && tsc`; `cd test-expo && …` as a typecheck gate |
| JS lint (implementation / review gate) | `yarn lint:js`, `yarn lint:js --fix` (`eslint packages/* test-expo`; already includes `test-expo/`) | package-scoped `eslint`, `npx eslint`; a second `test-expo` lint entrypoint |
| Read-only GitHub state (PRs, checks, runs, issues) | `gh pr view` / `list` / `checks` / `diff`, `gh run list` / `view` (logs ok), `gh issue view` / `list`, and `gh api` with GET on read endpoints only. Prefer `--json` with `--jq` / `-q`. Needs unrestricted network (`full_network` in a sandboxed agent shell, see [sandbox / permissions](#shell-sandbox-permissions)). GitHub is authoritative for CI check state | `gh pr create` / `edit` / `merge` / `close` / `comment` / `review` / `ready`; `gh pr checkout` (mutates the local working tree); `gh run rerun` / `cancel`; `gh issue create` / `edit` / `comment` / `close`; `gh release`; `gh workflow run`; `gh repo` mutations; `gh auth`; `gh secret`; `gh api` with POST / PUT / PATCH / DELETE, `-X` other than GET, or write fields (`-f` / `-F`) |
| Workflow friction — read the inventory at item pickup; record friction met during the work | `yarn frog list` (current friction inventory); `yarn frog log` (interactive — record the friction just encountered) | Direct/global `frog`; `npx` / `yarn dlx` (and other package-runner downloads); reading, grepping, or hand-editing storage; ad-hoc friction records; inventing other `frog` subcommands or flags |

### Prepare / transpile (detail)

`yarn lerna:prepare` runs each package's **`prepare`** script (`build` → `compile` via react-native-builder-bob). That is what produces **`dist/module/**`** consumed by Metro in debug e2e — only **release\*\* builds pre-bundle/embed JS ([running e2e § Rules #3](../e2e/rules.md#rules)).

- **`yarn compile`** (package script) is **not** a standalone agent entrypoint — it is invoked **inside** `prepare` via lerna. Do not run `cd packages/<pkg> && yarn compile` for handoff unless [validation checklist](../validation-checklist.md) explicitly adds an exception (none today).
- **`yarn`** at repo root runs `postinstallDev` → `yarn prepare && yarn lerna:prepare && yarn ruby:install`; a fresh install already transpiles and installs root Gemfile gems. Re-run **`yarn lerna:prepare`** after `lib/**` edits without reinstalling.

<a id="prepare-must-finish-first"></a>

### Prepare must finish first (blocking)

**`yarn`**, **`yarn lerna:prepare`**, and **`yarn lerna run prepare --scope …`** are **blocking foreground** commands. Wait for the shell to return **exit code 0** before starting **any** other command — including in the same agent turn via parallel tool calls.

| Do not start until prepare exits 0 | Why |
| --- | --- |
| `yarn tests:*` (e2e, packager, build) | Metro (debug JS) reads **`dist/module/**`**, not `lib/\*\*` — partial prepare → missing modules, stale bundles |
| `yarn tests:packager:jet-reset-cache` / `yarn tests:macos:packager:jet-reset-cache` | Reset after prepare, not during it. Free `:8081` first — [running e2e § packager reset-cache](../e2e/recovery.md#packager-reset-cache-eaddrinuse). Mobile packager is `tests/`; macOS packager is `tests-macos/` |
| `yarn tsc:compile`, `yarn tsc:compile:test-expo`, Jest, `compare:types` | May read transpiled output or assume `dist/` is current |
| Another `yarn` / scoped prepare | Overlapping Nx/Lerna runs race on `dist/` |

**Agent rule:** one prepare invocation per message batch; wait for completion; then run the next step (Metro restart if needed → pre-flight → `:test-cover`). [Running e2e § prepare completion gate](../e2e/preflight.md#prepare-completion-gate-blocking) is the e2e-side mirror of this rule.

**Symptoms when violated:** `Cannot find module '…/dist/module/…'`, Metro 500 on bundle, e2e failures before tests run, or green Metro `/status` while the app loads a half-written `dist/`.

## When install or prepare fails

1. Re-run from repo root: **`yarn`** or **`yarn lerna:prepare`** (full log — do not truncate).
2. Note the **first** Nx/Lerna project that failed (e.g. `@react-native-firebase/functions:prepare`).
3. Fix **product code** in that package (TypeScript errors, missing exports, etc.).
4. Re-run **`yarn lerna:prepare`** — same command, same cwd.
5. Do **not** “verify tooling” with `yarn workspace … prepare`, `yarn bin …`, or package-scoped `yarn run build` — Yarn 4 uses **different PATH** for those invocations ([genversion trap](#genversion--prepare-paths)).

## Known traps

<a id="known-traps"></a>

<a id="shell-sandbox-permissions"></a>

### Cursor Shell sandbox / permissions

When a Shell command returns with **no exit status** (e.g. "execution backend unavailable") under default sandbox permissions, retry the **same** canonical command with `required_permissions: ["all"]` — do **not** invent an alternate command because the sandboxed attempt failed to start.

`yarn test-expo:ios:link` needs unrestricted network on the first attempt. Expo prebuild updates the CocoaPods repo from `cdn.cocoapods.org`, which returns 403 under the default agent sandbox. Request full network up front. A 403 is not a product failure.

Local e2e (`yarn tests:*:test-cover`), the packager, emulator start, native builds, and host pre-flight probes that need real devices/simulators typically need unrestricted permissions on this host. A "no exit status" result on those commands is a sandbox artifact, not evidence the run failed or is incomplete — see [running e2e § running one iteration](../e2e/run-loop.md#running-one-iteration) for checking the tee log footer before concluding anything from a missing exit code. Startup-fail markers on the tee are immediate hard infra — [startup fail-fast poll](../e2e/startup-fail-fast.md#startup-fail-fast-poll) (`TELNET` / `emulator-16` / `ReactContext is null` / serial leftover `:12007`+`5554`; idle APP_STATUS is healthy; `currentStatus` / status-query timeout is latency, not a wave-kill).

<a id="agent-shell-is-zsh"></a>

### Agent shell is zsh (`PIPESTATUS` is bash-only)

`${PIPESTATUS[0]}` is **bash**. zsh spells it `${pipestatus[1]}` (1-indexed), and the bash form expands to the **empty string** — `yarn <target> 2>&1 | tee /tmp/x.log; echo "EXIT=${PIPESTATUS[0]}"` prints `EXIT=` whether the target passed or failed. Tee-to-log is the normal pattern for long-running targets and every gate wants a per-command exit code, so a real exit 1 can be recorded as a pass and turn into a false finding. Use `${pipestatus[1]}`, or run the command bare and read `$?`.

### genversion / prepare paths

- **`genversion` exists** at root `node_modules/.bin` after `yarn`.
- **`yarn lerna:prepare`** (and `yarn install` → `postinstallDev`) runs prepare via Nx with root toolchain on PATH → bare `genversion` in package `"build"` scripts **works**.
- **`yarn workspace … prepare`** or **`cd packages/foo && yarn run build`** does **not** expose root-only devDependencies → `command not found: genversion`. That is **not** corrupt `node_modules`; do **not** patch scripts with `yarn run -T genversion` unless deliberately changing repo policy on `main`.

### JS lint / Bundler vendor

<a id="js-lint-bundler-vendor"></a>

- `yarn lint:js` is `eslint packages/* test-expo --max-warnings=0`. That already covers `packages/app/__tests__/` and `test-expo/`. Do not invent a second lint entrypoint for `test-expo/`. `scripts/version.js` is not in it.
- After `bundle install --gemfile=packages/app/__tests__/Gemfile`, Bundler follows root `.bundle/config` `BUNDLE_PATH: vendor/bundle` and drops a gitignored tree at `packages/app/__tests__/vendor/`. ESLint `globalIgnores` does not list that path, so lint reports thousands of vendor findings.
- That is local checkout noise, not a product lint failure. CI without that tree stays green.
- Do not invent a delete-vendor command as the lint gate. Do not patch `eslint.config.mjs` to hide it. Root `yarn ruby:install` or root `yarn` is the canonical install path above.

<a id="physical-device-runs"></a>

**Physical-device runs:** builds and runs on physical iOS or Android devices are not on the allowlist; run them only with explicit user authorization.
