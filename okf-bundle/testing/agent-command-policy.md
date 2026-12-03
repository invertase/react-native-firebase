---
type: Reference
title: Agent command policy
description: Canonical allowlist for agent shell commands — install, prepare, validation, e2e, Expo example typecheck, documented-path iOS link and per-module duplicate ObjC class check, RN CLI prebuilt RNCore iOS build, read-only GitHub CLI queries, and workflow-friction logging. Supersedes improvised diagnostics.
tags: [testing, validation, agents, workflow, yarn]
timestamp: 2026-10-01T00:00:00Z
---

# Agent command policy

Single source for **which shell commands agents may run** in this repo. E2e `yarn tests:*` detail lives in [running e2e](running-e2e.md) ([agent rule](running-e2e.md#agent-rule-read-first)). `test-expo/` is a user-facing Expo example **and** the documented-path iOS **link** closer (not Detox; the closer is **build-only**). `test-rn-bare/` is the RN CLI prebuilt RNCore iOS **build** fixture (not Detox, not an example app). Each command is only its registry row below. Ad-hoc `pod` / `xcodebuild` stay **never-use** (with or without those rows).

> If a command is not listed here (or linked from here as canonical), **do not run it** — including “diagnostic probes” suggested by log output, package READMEs, or Yarn CLI help.

## Agent rule (read first)

<a id="agent-rule-read-first"></a>

1. Run **only** commands in the [registry](#canonical-registry) below (repo root unless noted).
2. **`yarn` / `yarn lerna:prepare` must finish before anything else** — see [prepare must finish first](#prepare-must-finish-first). Do not parallelize install/prepare with e2e, Metro, builds, or other shell commands.
3. **Before any native `:build`:** root `yarn` exit 0 **and** patched fmt **≥ 12.1.0** — [install / patch / fmt gate](#install-patch-fmt-gate-blocking). Do **not** invent Podfile/fmt workarounds.
4. When a canonical command fails: read the **full** output, fix **product code** (or re-run root `yarn` for a patch miss), re-run the **same** command. Do **not** switch invocation style.
5. Do **not** infer alternate commands from error strings (`command not found: genversion`, `Couldn't find a script named "jet"`, etc.) — see [known traps](#known-traps).
6. The [command constraints](#command-constraints) below apply to every shell session in this repo.

## Canonical registry

| Intent                                                          | Command                                                                                                                                                                                                                                                                                    | Never use instead                                                                                                                                             |
| --------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Install / refresh deps                                          | `yarn` (repo root; `postinstallDev` → `yarn prepare && yarn lerna:prepare && yarn ruby:install`)                                                                                                                                                                                           | `yarn workspace …`, `npm install`, `npm install` in a package, `yarn install` / `yarn` in `tests/` alone for root deps, skipping root `yarn` before e2e/build |
| Root Gemfile gems (CocoaPods, RuboCop, etc.)                    | `yarn ruby:install` (runs `bundle check \|\| bundle install` when `bundle` is on PATH, `ruby` on PATH is `>= 3.3.1` and `bundle --version` runs; otherwise **skips with exit 0** and one line naming why — JS-only checkouts, CI without setup-ruby, macOS system Ruby 2.6 `/usr/bin/bundle`); included in root `yarn` via `postinstallDev`. CI: `BUNDLE_FROZEN=true bundle install` **before** yarn in e2e/publish workflows | bare `bundle install` at repo root                                                                                                                            |
| Transpile `lib/**` → `dist/module/**` (all packages)            | `yarn lerna:prepare`                                                                                                                                                                                                                                                                       | `yarn workspace @react-native-firebase/* prepare`, `cd packages/<pkg> && yarn prepare`, `cd packages/<pkg> && yarn run build`                                 |
| Transpile one package                                           | `yarn lerna run prepare --scope @react-native-firebase/<pkg>`                                                                                                                                                                                                                              | `yarn workspace @react-native-firebase/<pkg> prepare`                                                                                                         |
| After `packages/*/lib/**` edits (Metro serves `dist/module/**`) | `yarn lerna:prepare`; Metro restart when already running ([running e2e § prepare completion gate](running-e2e.md#prepare-completion-gate-blocking)) — platform `:build` only when [running e2e § Rules #3](running-e2e.md#rules) requires native/codegen/instrumentation, not for JS alone | ad-hoc `bob`, `babel`, or package-scoped prepare                                                                                                              |
| TS/JS validation sequence                                       | [validation checklist](validation-checklist.md)                                                                                                                                                                                                                                            | ad-hoc `tsc` in package dirs unless listed there                                                                                                              |
| test-expo TypeScript check                                      | `yarn tsc:compile:test-expo` (repo root; `tsc --project test-expo/tsconfig.json`)                                                                                                                                                                                                          | `cd test-expo && tsc`; `cd test-expo && …` as a typecheck gate                                                                                                 |
| JS lint (implementation / review gate)                          | `yarn lint:js`, `yarn lint:js --fix` (`eslint packages/* test-expo`; already includes `test-expo/`)                                                                                                                                                                                        | package-scoped `eslint`, `npx eslint`; a second `test-expo` lint entrypoint                                                                                   |
| Android Java format / lint                                      | `yarn lint:android` (Java only; not Kotlin)                                                                                                                                                                                                                                                | `yarn google-java-format`, bare `google-java-format`, `google-java-format -i`, `npx google-java-format`, using this script on `.kt`                           |
| Android Kotlin format                                           | repo-root `./gradlew ktlintFormat` with `-PinternalKtlintGitFilter=` (newline-separated repo-root-relative `packages/*/android/**/*.kt` and, if touched, `tests/android/**/*.kt`)                                                                                                          | `ktlint` / `npx ktlint`; yarn format scripts; `cd tests/android && ./gradlew …`; other Gradle ktlint tasks; `-PrnfbKtlintGitFilter` on the **root** wrapper |
| Docs lint                                                       | `yarn lint:markdown`, `yarn lint:markdown:fix`, `yarn lint:spellcheck`, `yarn lint:docs-links`. When and what each runs: [validation checklist § docs lint gotchas](validation-checklist.md#docs-lint-gotchas) (docs tree or docs tooling only; OKF-only skips). `:fix` is Prettier `--write`. `lint:markdown` already includes the snippet ESLint config | ad-hoc `npx @docs.page/cli`; ad-hoc prettier/eslint on single files; `eslintJs.configs.all` against doc fences; bare `eslint --config eslint.docs-snippets.config.mjs` as a second gate |
| Docs snippet type-check                                         | `yarn docs:tsc:check` (blocking; CI Documentation job; non-zero on failure). `DOCS_TSC_ALL=1 yarn docs:tsc:check` prints every failing fence (default prints the first 10). Scope, limits, and the ignore marker: [validation checklist § docs lint gotchas](validation-checklist.md#docs-lint-gotchas)                                                                                                                                                     | ad-hoc `tsc` on doc fences / hand-copied snippets; treating the default first-10 output as the full list |
| Docs member check                                               | `yarn docs:member:check` (blocking; CI Documentation job; docs vs compare-types configs and `test-expo` screens). What it checks and its guards: [validation checklist § docs lint gotchas](validation-checklist.md#docs-lint-gotchas) | inventing a second docs↔screen sync check; requiring a `vertexai` screen |
| iOS Ruby lint (RuboCop)                                         | `yarn lint:ruby` (also runs inside `yarn tests:ios:ruby`)                                                                                                                                                                                                                                  | ad-hoc `rubocop`, `bundle exec rubocop` without the Gemfile/config                                                                                            |
| Android JVM unit tests                                          | `yarn tests:android:unit`                                                                                                                                                                                                                                                                  | ad-hoc `./gradlew …` outside this yarn script; bare Robolectric/JUnit IDE-only as the agent gate                                                              |
| iOS XCTest unit tests (in-package)                              | `yarn tests:ios:unit`                                                                                                                                                                                                                                                                      | ad-hoc `xcodebuild test`; CocoaPods `test_spec`; `tests/ios/testingTests` host UI tests                                                                       |
| iOS Ruby unit tests (SPM / CocoaPods helpers)                   | `yarn lint:ruby` / `yarn tests:ios:ruby` (after root `yarn` or `yarn ruby:install` when gems are missing)                                                                                                                                                                                  | ad-hoc `ruby packages/app/__tests__/…_test.rb`, bare `ruby …/run_with_coverage.rb` without the yarn script as the agent gate                                  |
| iOS CocoaPods provisioning before shared build                 | `yarn tests:ios:pod:install` (after root `yarn` or `yarn ruby:install` when gems are missing; required order below)                                                                                                                                                                         | bare `pod install`, `cd tests/ios && pod install`, or assuming `yarn tests:ios:build` creates CocoaPods support files                                          |
| Expo documented-path iOS link (workspace `test-expo/`; also the user-facing Expo example) | `yarn test-expo:ios:link` (repo root; script `.github/workflows/scripts/test-expo-ios-link.sh`). **Build-only** (`xcodebuild build`; does not launch). Builds into `RNFB_TEST_EXPO_DERIVED_DATA` (default `/tmp/test-expo-derived-data-<tag>`), wiped before every `xcodebuild`; Swift package checkouts in `RNFB_TEST_EXPO_SPM_PACKAGES` (default `/tmp/test-expo-spm-packages-<tag>`, never wiped, shared with the launch smoke and the fixture runner) — [§ Expo iOS DerivedData](#expo-ios-derived-data). Keep `expo.autolinking.exclude: ["@expo/ui"]` in `test-expo/package.json` — [gotcha](#expo-router-autolink-exclude-expo-ui). After `packages/*/plugin/src` edits run `yarn lerna:prepare` first — [gotcha](#test-expo-link-stale-plugin-build) | ad-hoc `expo prebuild` / `xcodebuild` outside that script; `cd test-expo && …` as the agent gate (link, typecheck, or launch); `yarn test-rn-bare:ios:build` as this closer; dropping the `@expo/ui` autolink exclude |
| Expo iOS 27 UIScene launch smoke (`test-expo/`; after link) | `yarn test-expo:ios:launch-smoke` (repo root; script `.github/workflows/scripts/test-expo-ios-launch-smoke.sh`). **Debug build + launch** on an iOS 27 simulator via `simctl` (runs its own Debug `xcodebuild`, which reuses `RNFB_TEST_EXPO_SPM_PACKAGES`; starts fixture Metro internally; requires prior `yarn test-expo:ios:link` in the same checkout). Simulator: `RNFB_TEST_EXPO_IOS27_DEVICE` (default `iPhone 18 Pro`) on `RNFB_TEST_EXPO_IOS27_RUNTIME` (default `iOS 27.0`); set both when the host has no such available simulator (the script exits 1). Not Detox | ad-hoc `simctl` / `xcodebuild` / `cd test-expo && expo start` outside that script; `open -a Simulator`; Device Hub |
| Expo per-module duplicate Objective-C class check (generated blank Expo app under gitignored `test-expo/.fixtures/<modules>/`) | `yarn test-expo-fixture:ios:dupes --modules <m>[,<m>…] [--expect-duplicates N \| --report-only]` (repo root; script `.github/workflows/scripts/test-expo-fixture-ios-dupes.sh`). Generates `@react-native-firebase/app` + the listed modules with `lib/make-expo-fixture.sh` (pins from `test-expo/package.json`), prebuilds, builds Release unsigned for the iOS Simulator from an empty DerivedData (`RNFB_TEST_EXPO_FIXTURE_DERIVED_DATA`, default `/tmp/test-expo-fixture-derived-data-<tag>-<modules>`; Swift package checkouts in the shared `RNFB_TEST_EXPO_SPM_PACKAGES`), then runs the shared `check-duplicate-objc-classes.sh` scan on the built `.app`. Build-only — [§ Expo iOS DerivedData](#expo-ios-derived-data). `--modules` is required; `--modules ""` builds app only; invalid, duplicate, or unpinned (not in `test-expo/package.json`) module names exit 2 before any build; `--expect-duplicates N` (default 0) passes only on exactly N duplicated classes: with 0 the `GULNetwork` canary must have exactly one owner, with N > 0 `GULNetwork` must be among the duplicates (proves the control exercised the GoogleUtilities graph); `--report-only` lists every duplicate plus the `GULNetwork` and `FIRApp` owners and exits 0 unless a scan guard fails. `--report-only` and `--expect-duplicates` are mutually exclusive; flag errors exit 2 before any build. Needs unrestricted network, like `yarn test-expo:ios:link`. Fixtures live under `test-expo/` — [gotcha](#expo-fixture-under-test-expo) | ad-hoc `expo prebuild` / `xcodebuild` / `create-expo-app` / `npm install` in the fixture; `cd test-expo/.fixtures/… && …`; reusing a DerivedData between module combinations; `yarn test-expo:ios:link` as this check |
| RN CLI prebuilt RNCore iOS build (workspace `test-rn-bare/`)    | `yarn test-rn-bare:ios:build` (repo root; script `.github/workflows/scripts/test-rn-bare-ios-build.sh`). Dynamic probe (`RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE=1`) deletes its DerivedData before xcodebuild — [§ dynamic probe DerivedData](#dynamic-firebase-probe-derived-data) | ad-hoc `pod` / `xcodebuild`; `cd test-rn-bare && …`; `tests/` e2e / `yarn tests:*`; `yarn test-expo:ios:link` as this closer; reusing `RNFB_TEST_RN_BARE_DERIVED_DATA` to skip a clean probe |
| RN CLI iOS 27 UIScene launch smoke (`test-rn-bare/`; after build) | `yarn test-rn-bare:ios:launch-smoke` (repo root; script `.github/workflows/scripts/test-rn-bare-ios-launch-smoke.sh`). **Launch** on an iOS 27 simulator via `simctl` (requires prior `yarn test-rn-bare:ios:build` in the same checkout). Simulator: `RNFB_TEST_RN_BARE_IOS27_DEVICE` (default `iPhone 18 Pro`) on the shared `RNFB_IOS_SIM_RUNTIME` (default `iOS 27.0`); a missing device of that name is created on that runtime from `RNFB_IOS_BASE_SIMULATOR` (default `iPhone 17`), and the script exits 1 when the host has no such available runtime. Not Detox. Dynamic probe: same command with `RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE=1` after a probe build — [§ dynamic probe launch smoke](#dynamic-firebase-probe-launch-smoke) | ad-hoc `simctl` / `xcodebuild` / `cd test-rn-bare && …` outside that script; `open -a Simulator`; Device Hub; `yarn test-expo:ios:launch-smoke` as this closer |
| RN SwiftPM-mode iOS build (fresh RN CLI app, no Podfile; after root `yarn`) | `yarn test-rn-swiftpm:ios:build` (repo root; script `.github/workflows/scripts/test-rn-swiftpm-ios-build.sh`). **Build-only** (Debug, iOS Simulator). Creates the app in `RNFB_TEST_RN_SWIFTPM_WORK_DIR` (default `/tmp/test-rn-swiftpm`, app dir replaced each run); `RNFB_TEST_RN_SWIFTPM_DERIVED_DATA` overrides DerivedData (default `<work dir>/DerivedData`) | ad-hoc `npx react-native spm …` / `xcodebuild` outside that script; `yarn test-rn-bare:ios:build` as this closer |
| Android merged Jacoco (unit + e2e)                              | `yarn tests:android:post-e2e-coverage` (after e2e); `yarn tests:android:test:jacoco-report` when regenerating the merge report                                                                                                                                                             | `./gradlew jacocoAndroidTestReport` as Codecov path; inventing other jacoco yarn scripts                                                                      |
| Native coverage presence guard (silent-empty fail)            | `yarn tests:coverage:assert-presence` (also invoked from `tests:android:post-e2e-coverage` and `tests:ios:test:process-coverage`; exit **2** on empty/missing when strict)                                                                                                                  | Ignoring empty LCOV/Jacoco; treating missing `.ec` / `packagesHits=0` as soft success in CI                                                                   |
| Native coverage baseline capture (repeatability)              | `yarn tests:coverage:capture-baseline` (after Law `:test-cover` + process; see `tests/coverage-artifacts/README.md`)                                                                                                                                                                          | Hand-editing `coverage-baseline.json`; inventing parallel capture scripts                                                                                    |
| Native coverage config generate (Gradle properties)           | `yarn tests:coverage:generate-native-config`                                                                                                                                                                                                                                                  | Hand-editing generated `tests/android/coverage.properties` as the source of truth                                                                            |
| E2e + coverage                                                  | [running e2e](running-e2e.md) — **only** `yarn tests:*`                                                                                                                                                                                                                                    | `jet`, `npx jet`, `yarn jet`, `detox test`, bare `detox`, `cd tests && …`, `cd tests-macos && …`, direct Metro/emulator starts                                |
| iOS Detox framework cache rebuild                               | `yarn tests:ios:detox-framework-cache:rebuild`                                                                                                                                                                                                                                             | `cd tests && yarn detox clean-framework-cache`, `cd tests && yarn detox build-framework-cache`, bare `detox …`                                                |
| Host pre-flight (before each `:test-cover`)                     | [running e2e § pre-flight](running-e2e.md#pre-flight-is-the-host-clear-to-start) — host-clear + services ready + **[checkout ownership](running-e2e.md#services-checkout-ownership-blocking)** + harness tier. `yarn tests:e2e:check` / `yarn tests:e2e:release` ([host-clear probes](running-e2e.md#host-clear-probes)) | Port/HTTP checks alone when Metro/emulators belong to another worktree; `pgrep`/spawn probes of Jet/Detox as completion signals; ad-hoc `pgrep` / hardcoded `:8090` only; improvised kill lists; `killall` / `pkill -f` by name; `adb kill-server`; `yarn tests:e2e:release --all-slots` or `--include-unrecorded` without explicit user direction ([manual machine wipe](running-e2e.md#manual-machine-wipe)) |
| E2e slot devices (first use of a slot)                          | `yarn tests:e2e:setup-android-avds [count]` / `yarn tests:e2e:setup-ios-sims [count]` — **create/reuse-only** of the exact iOS neutral base; count is a strict decimal **1..8** ([slot index](running-e2e.md#e2e-slot-index)). Patched Detox reuses that base or fails when registry-taken; check/release target its exact name — [iOS slot simulators](running-e2e.md#ios-slot-simulators). Teardown of a running device is `yarn tests:e2e:release --devices` (shutdown, never delete)                                    | Direct `xcrun simctl create/delete/erase/rename`, `avdmanager` / `sdkmanager` device commands, `simctl delete all`/`unavailable`, `simctl shutdown all`. Removing a legacy simulator is a **human-operator** step — [migration](running-e2e.md#ios-slot-simulator-migration) |
| Slotted parallel                                                | [running e2e § slot lifecycle](running-e2e.md#slot-lifecycle) — `eval "$(yarn tests:e2e:export-slot-env <platform> N)"` then the **same** `yarn tests:packager:*` / `yarn tests:emulator:start` / `pod:install` / `:build` / `:test-cover` as serial. macOS packager is `yarn tests:macos:packager:*` (`tests-macos/`); mobile is `yarn tests:packager:*` (`tests/`) | ad-hoc port math; second lifecycle helpers as the runbook; rsync between local worktrees; host flock; Metro-after-build; disabling Swift explicit modules; Debug `RCT_NO_LAUNCH_PACKAGER` as a Metro fix; using the mobile packager for macOS Jet (or vice versa) |
| TurboModule codegen (all migrated / CI)                         | `yarn codegen:verify` (wipe + regen + diff); `yarn codegen:all` for local regen via package scripts                                                                                                                         | ad-hoc CLI without wipe; inventing alternate codegen yarn scripts — see [TurboModule codegen](#turbomodule-codegen)                                           |
| Read-only GitHub state (PRs, checks, runs, issues)              | `gh pr view` / `list` / `checks` / `diff`, `gh run list` / `view` (logs ok), `gh issue view` / `list`, and `gh api` with GET on read endpoints only. Prefer `--json` with `--jq` / `-q`. Needs unrestricted network (`full_network` in a sandboxed agent shell, see [sandbox / permissions](#shell-sandbox-permissions)). GitHub is authoritative for CI check state | `gh pr create` / `edit` / `merge` / `close` / `comment` / `review` / `ready`; `gh pr checkout` (mutates the local working tree); `gh run rerun` / `cancel`; `gh issue create` / `edit` / `comment` / `close`; `gh release`; `gh workflow run`; `gh repo` mutations; `gh auth`; `gh secret`; `gh api` with POST / PUT / PATCH / DELETE, `-X` other than GET, or write fields (`-f` / `-F`) |
| Workflow friction — read the inventory at item pickup; record friction met during the work | `yarn frog list` (current friction inventory); `yarn frog log` (interactive — record the friction just encountered)                                                                                              | Direct/global `frog`; `npx` / `yarn dlx` (and other package-runner downloads); reading, grepping, or hand-editing storage; ad-hoc friction records; inventing other `frog` subcommands or flags |
| Install App Check e2e helper secret into local harness overrides | Capture+merge recipe in [§ App Check e2e helper secret](#app-check-e2e-helper-secret) only — `functions:secrets:access` stdout is captured into `E2E_HELPER_SECRET` and merged into gitignored `tests/harness.overrides.js` (preserves `modules` / `RNFBDebug`). Repo root after `yarn`; equivalently via [`.github/workflows/scripts/firebase-cli.sh`](../../.github/workflows/scripts/firebase-cli.sh). Requires `firebase login` with access to `react-native-firebase-testing`. Field semantics: [running e2e § local harness overrides](running-e2e.md#local-harness-overrides-harnessoverridesjs) | Bare `functions:secrets:access` (prints secret into the transcript); `gcloud secrets …`; inventing other Secret Manager CLIs; `firebase functions:secrets:set` (operator/deploy only — [firebase-testing-project](firebase-testing-project.md#e2e-cloud-helper-callables)); CI-style overwrite-only write when other override fields already exist; committing `harness.overrides.js`; echoing / logging the secret |

<a id="app-check-e2e-helper-secret"></a>

### App Check e2e helper secret (local access + merge)

**Canonical owner** for the shell recipe that fetches `E2E_HELPER_SECRET` and installs it as `e2eHelperSecret` in gitignored `tests/harness.overrides.js`. Why / skip behavior / iOS–Android debug tokens: [running e2e § macOS App Check helper secret](running-e2e.md#macos-app-check-helper-secret). Secret Manager **set** + deploy: [firebase-testing-project § e2e cloud helper callables](firebase-testing-project.md#e2e-cloud-helper-callables).

Repo root after `yarn`. Run **only** the capture+merge form below — never a bare `functions:secrets:access` (its stdout is the secret). Do **not** echo or log the secret; do **not** commit `tests/harness.overrides.js`.

Merges into an existing overrides file (preserves `modules` / `RNFBDebug` / other fields). If the file exists but fails to load, exit 1 and do **not** write. Never use the CI overwrite-only write from `.github/workflows/tests_e2e_other.yml` when those fields already exist:

```bash
E2E_HELPER_SECRET="$(./node_modules/.bin/firebase functions:secrets:access E2E_HELPER_SECRET --project react-native-firebase-testing)" \
node -e 'const fs=require("fs"); const path=require("path"); const f="tests/harness.overrides.js"; let o={}; if(fs.existsSync(f)){ try{ o=require(path.resolve(f)); }catch(e){ console.error("failed to load "+f+": "+e.message); process.exit(1);} } if(!process.env.E2E_HELPER_SECRET){ console.error("empty secret"); process.exit(1);} o.e2eHelperSecret=process.env.E2E_HELPER_SECRET; fs.writeFileSync(f, "module.exports = " + JSON.stringify(o, null, 2) + ";\n");'
```

`functions:secrets:set` is **not** on this allowlist for routine agent use.

<a id="dynamic-firebase-probe-derived-data"></a>

### Dynamic Firebase probe DerivedData

`yarn test-rn-bare:ios:build` with `RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE=1` deletes its DerivedData path before `xcodebuild`, including when `RNFB_TEST_RN_BARE_DERIVED_DATA` overrides that path. Evidence from a probe that did not start from an empty DerivedData is invalid. Do not reuse `RNFB_TEST_RN_BARE_DERIVED_DATA` to save time. A new worktree does not reset `${TMPDIR:-/tmp}` DerivedData. The normal (non-probe) build does not delete DerivedData.

<a id="dynamic-firebase-probe-launch-smoke"></a>

### Dynamic Firebase probe launch smoke

`yarn test-rn-bare:ios:launch-smoke` does its own Debug `xcodebuild` and never reads the build script's Release DerivedData (`RNFB_TEST_RN_BARE_DERIVED_DATA`). It launches the probe graph only because the preceding probe `yarn test-rn-bare:ios:build` left a probe Pods project behind, so run it with the same `RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE=1` in the same checkout, right after that build. With the flag on it also:

- fails if the Pods project is not a probe install;
- builds Debug into its own DerivedData (`RNFB_TEST_RN_BARE_LAUNCH_DERIVED_DATA`, default `${TMPDIR:-/tmp}/test-rn-bare-launch-derived-data-dynamic-firebase`), deleted first, and launches only from there;
- fails unless `RNFBFirebase.framework` is embedded in the app, the app binary (`testrnbare` or `testrnbare.debug.dylib`) has an undefined `RNFBFirebase` `AppClient` symbol (`nm -u`, so the facade is what calls configure), `RNFBFirebase.framework/RNFBFirebase` is mapped into the running process (`lsof`), and the probe-owned `RNFB_PROBE_CONFIGURE_OK` breadcrumb appears in the app log (NSLog after `RNFBFirebaseAppClient.configure()`; primary configure proof at default log level). FirebaseCore's `I-COR000001` / `Configuring the default app.` is soft-only: missing I-COR with a present breadcrumb (and passing dyld/scene checks) is insufficient to conclude configure was skipped — treat as debug-logging/capture flake (warn + diagnostics). The app is still launched with `-- -FIRDebugEnabled` after the log stream reports ready so I-COR can be observed when available.
- On CI (`test-rn-bare-ios-build-dynamic-firebase`), a failed job uploads probe launch / metro / xcodebuild logs (and optional `${APP_LOG}.retro.txt` from a retrospective `simctl … log show`) as artifact `rn-bare-dynfb-launch-smoke-logs`.

The probe install sets the Swift compilation condition `RNFB_DYNAMIC_FIREBASE_PROBE` (next to the `RNFB_DYNAMIC_FIREBASE_PROBE=1` preprocessor define) on the `RNFBApp` pod and on the app's native targets. The undefined-symbol check above doubles as proof the condition reached the app target: if `AppDelegate.swift` compiled its `#else` branch, the binary would not reference the facade. A flag-off `pod install` removes the condition from the app project again.

Flag off keeps the original build, app lookup, and assertions.

The probe moves Firebase products off `RNFBApp` (onto `RNFBFirebase`), not every Swift package product: in the monorepo the `messaging` / `analytics` siblings always exist, so `RNFBApp` still declares `GULMethodSwizzler` / `GULNetwork` / `GULReachability` ([GoogleUtilities declarer](../ios-spm-native-imports.md#googleutilities-explicit-spm_dependency-lets-pods-share-one-product)). The probe's single-copy assertions are unaffected: `FIRApp` is defined once, in `RNFBFirebase`.

A probe `pod install` rewrites the tracked `test-rn-bare/ios/testrnbare.xcodeproj/project.pbxproj`. Restore it with `git checkout -- test-rn-bare/ios/testrnbare.xcodeproj/project.pbxproj` before committing.

<a id="expo-ios-derived-data"></a>

### Expo iOS DerivedData

`yarn test-expo:ios:link` (`RNFB_TEST_EXPO_DERIVED_DATA`, default `/tmp/test-expo-derived-data-<tag>`) and `yarn test-expo-fixture:ios:dupes` (`RNFB_TEST_EXPO_FIXTURE_DERIVED_DATA`, default `/tmp/test-expo-fixture-derived-data-<tag>-<modules>`) delete their DerivedData path before every `xcodebuild`, so each run starts from an empty DerivedData. Both check the path with the shared `lib/derived-data-path.sh` before any build and exit 2 when it is empty (an override set to the empty string is not replaced by the default), has a `..` component, is `/`, `$HOME`, the repo root, or an ancestor of `$HOME` / the repo root, or its basename does not contain `derived-data` / `DerivedData`.

`yarn test-expo:ios:link`, `yarn test-expo:ios:launch-smoke`, and `yarn test-expo-fixture:ios:dupes` share Swift package checkouts in `RNFB_TEST_EXPO_SPM_PACKAGES` (default `/tmp/test-expo-spm-packages-<tag>`, `-clonedSourcePackagesDirPath`). No runner wipes it.

`<tag>` is the first 8 hex characters of the `shasum` (SHA-1) of the resolved (`pwd -P`) repo root (`repo_path_tag` in `lib/derived-data-path.sh`), so each worktree gets its own `/tmp` defaults. `<modules>` is the checked `--modules` list joined with `-` (`app` for `--modules ""`).

### Prepare / transpile (detail)

`yarn lerna:prepare` runs each package's **`prepare`** script (`build` → `compile` via react-native-builder-bob). That is what produces **`dist/module/**`** consumed by Metro in debug e2e — only **release\*\* builds pre-bundle/embed JS ([running e2e § Rules #3](running-e2e.md#rules)).

- **`yarn compile`** (package script) is **not** a standalone agent entrypoint — it is invoked **inside** `prepare` via lerna. Do not run `cd packages/<pkg> && yarn compile` for handoff unless [validation checklist](validation-checklist.md) explicitly adds an exception (none today).
- **`yarn`** at repo root runs `postinstallDev` → `yarn prepare && yarn lerna:prepare && yarn ruby:install`; a fresh install already transpiles and installs root Gemfile gems. Re-run **`yarn lerna:prepare`** after `lib/**` edits without reinstalling.

<a id="prepare-must-finish-first"></a>

### Prepare must finish first (blocking)

**`yarn`**, **`yarn lerna:prepare`**, and **`yarn lerna run prepare --scope …`** are **blocking foreground** commands. Wait for the shell to return **exit code 0** before starting **any** other command — including in the same agent turn via parallel tool calls.

| Do not start until prepare exits 0        | Why                                                                                                            |
| ----------------------------------------- | -------------------------------------------------------------------------------------------------------------- |
| `yarn tests:*` (e2e, packager, build)     | Metro (debug JS) reads **`dist/module/**`**, not `lib/\*\*` — partial prepare → missing modules, stale bundles |
| `yarn tests:packager:jet-reset-cache` / `yarn tests:macos:packager:jet-reset-cache` | Reset after prepare, not during it. Free `:8081` first — [running e2e § packager reset-cache](running-e2e.md#packager-reset-cache-eaddrinuse). Mobile packager is `tests/`; macOS packager is `tests-macos/` |
| `yarn tsc:compile`, `yarn tsc:compile:test-expo`, Jest, `compare:types` | May read transpiled output or assume `dist/` is current                                        |
| Another `yarn` / scoped prepare           | Overlapping Nx/Lerna runs race on `dist/`                                                                      |

**Agent rule:** one prepare invocation per message batch; wait for completion; then run the next step (Metro restart if needed → pre-flight → `:test-cover`). [Running e2e § prepare completion gate](running-e2e.md#prepare-completion-gate-blocking) is the e2e-side mirror of this rule.

**Symptoms when violated:** `Cannot find module '…/dist/module/…'`, Metro 500 on bundle, e2e failures before tests run, or green Metro `/status` while the app loads a half-written `dist/`.

<a id="install-patch-fmt-gate-blocking"></a>

### Install / patch / fmt gate (blocking before native `:build`)

**Canonical owner** for install + patch freshness before Detox native builds. E2e docs link here — do not restate this procedure elsewhere.

**Before any** `yarn tests:ios:build`, `yarn tests:android:build`, or other Detox native build path:

1. **Root `yarn` MUST have run and exited 0** in this checkout. Required on a fresh checkout, after deleting `node_modules`, after pulling patch changes, and whenever patches may be stale. Do **not** start native `:build` until that install finished successfully.
2. Root `yarn` applies **`.yarn/patches`** (jet, detox, mocha-remote) and workspace **`patch-package`**. **`tests/patches/detox+20.51.0.patch`** is required for slotted iOS exact-base-or-fail allocation ([running e2e § iOS slot simulators](running-e2e.md#ios-slot-simulators)) — it is **not** the Yarn Berry Detox patch. **macOS** still applies **`tests-macos/patches/react-native+0.78.3.patch`** (fmt **12.1.0**). **Mobile RN 0.86.2** ships fmt **12.1.0** upstream (no `tests/patches/react-native+*.patch` fmt bump). `tests` / `tests-macos` `prepare` is `patch-package` and must **not** be Nx-cache-skipped ([MonoTool-AD-12](../monorepo-tooling/architecture-decisions.md#monotool-ad-12--never-nx-cache-prepare-when-the-script-is-patch-package--accepted)). Without the tests Detox patch applied, an occupied neutral slot may cause stock Detox to create a suffixed device outside the slot contract.
3. **Verify** the React Native fmt podspec reports version **≥ 12.1.0** (Xcode 26 / Apple Clang 21-safe floor for this pin). **Yarn exit 0 alone is not sufficient** — always run the check below before native `:build` (a prepare cache-skip historically left fmt at **11.0.2** despite a green install):

```bash
# Mobile toolchain (tests/) — required before ios/android :build
rg 'spec\.version|:tag' tests/node_modules/react-native/third-party-podspecs/fmt.podspec
# macOS app (tests-macos/) — required before macos :build (path may be workspace-local or hoisted)
rg 'spec\.version|:tag' tests-macos/node_modules/react-native/third-party-podspecs/fmt.podspec \
  || rg 'spec\.version|:tag' node_modules/react-native/third-party-podspecs/fmt.podspec
```

Expect `12.1.0` (or higher) on both `spec.version` and `:tag`.

Before **slotted** iOS `:test-cover`, also confirm `tests/patches/detox+20.51.0.patch` landed (expect a match; missing means an occupied neutral base can trigger stock Detox clone creation / suffix escape instead of exact-base-or-fail — [iOS slot simulators](running-e2e.md#ios-slot-simulators)):

```bash
rg 'RN_E2E_SLOT_BASE_NAME' tests/node_modules/detox/src/devices/allocation/drivers/ios/SimulatorAllocDriver.js
```

4. If fmt is still **11.0.2** (or anything **< 12.1.0**): **STOP**. Re-run root `yarn` / fix patch application for **macOS** (including Nx `tests-macos:prepare` cache policy — [MonoTool-AD-12](../monorepo-tooling/architecture-decisions.md#monotool-ad-12--never-nx-cache-prepare-when-the-script-is-patch-package--accepted)). On mobile 0.86+, fmt should already be ≥12.1.0 without a patch; if not, investigate the resolved `react-native` version. Do **not** invent Podfile `post_install` fmt hacks, `FMT_USE_CONSTEVAL` / `base.h` patches, c++17-for-fmt-only, or web-search workarounds.
5. **Before `yarn tests:ios:build` on a clean checkout:** run root `yarn` (which includes `yarn ruby:install`), then run **`yarn tests:ios:pod:install`** and wait for exit 0. Re-run the Pod install after `tests/ios/Podfile` / `Podfile.lock`, package podspec, or native dependency-resolution changes, and whenever `tests/ios/Pods` is absent. Root `yarn` does **not** create the CocoaPods xcconfig or file-list support files; the shared build invokes Detox/Xcode and does **not** provision them. CI installs the root bundle before yarn, then uses this same Pods-before-build order in `.github/workflows/tests_e2e_ios.yml`.
   - **Expected lockfile drift:** `yarn tests:ios:pod:install` commonly rewrites the `hermes-engine` `SPEC CHECKSUMS` entry in `tests/ios/Podfile.lock` (the prebuilt Hermes podspec checksum varies by host/cache). Keep the regenerated lockfile while building and testing — reverting it mid-run fails the CocoaPods sandbox/manifest sync check. After the run, restore `tests/ios/Podfile.lock` and never stage it with unrelated changes.

**Symptoms when violated:** Apple Clang 21 consteval errors compiling unpatched fmt **11.0.2**; missing `tests/ios/Pods` xcconfig or file-list support files; an occupied slotted iOS base causing stock Detox to create a suffixed simulator instead of failing (tests Detox patch-package skipped); agents inventing Podfile/fmt workarounds instead of re-running root `yarn` / fixing prepare cache policy.

## When install or prepare fails

1. Re-run from repo root: **`yarn`** or **`yarn lerna:prepare`** (full log — do not truncate).
2. Note the **first** Nx/Lerna project that failed (e.g. `@react-native-firebase/functions:prepare`).
3. Fix **product code** in that package (TypeScript errors, missing exports, etc.).
4. Re-run **`yarn lerna:prepare`** — same command, same cwd.
5. Do **not** “verify tooling” with `yarn workspace … prepare`, `yarn bin …`, or package-scoped `yarn run build` — Yarn 4 uses **different PATH** for those invocations ([genversion trap](#genversion--prepare-paths)).

## Forbidden (always)

| Command                                                                                                                                                                          | Why                                                                                 |
| -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| `yarn workspace @react-native-firebase/* prepare` (and variants)                                                                                                                 | Not canonical; breaks root devDependency binary resolution                          |
| `cd packages/<pkg> && yarn prepare` / `yarn run build`                                                                                                                           | Same trap; not the postinstall / lerna code path                                    |
| `yarn google-java-format`, bare `google-java-format`, `npx google-java-format`, `google-java-format -i`                                                                          | Invented format entrypoints — **only** `yarn lint:android` for **Java**             |
| `ktlint`, `npx ktlint`, invented `yarn` ktlint scripts, `cd tests/android && ./gradlew ktlintFormat`                                                                              | Invented Kotlin format — **only** repo-root `./gradlew ktlintFormat`                |
| `npm install` (any cwd) / `yarn` / `yarn install` only in `tests/` for monorepo deps                                                                                             | Root `yarn` applies patches and workspace links; tests-only install is insufficient |
| Ad-hoc `./gradlew …` outside allowlisted yarn scripts (`tests:android:unit`, `tests:android:build`, `tests:android:post-e2e-coverage`, `tests:android:test:jacoco-report`, etc.) and outside repo-root `./gradlew ktlintFormat` | Wrong task / cwd / report path; invents CI that does not match Codecov              |
| Ad-hoc `xcodebuild test` / CocoaPods `test_spec` / `tests/ios/testingTests` as the iOS unit gate                                                                                  | Misses LCOV merge — **only** `yarn tests:ios:unit` ([IosTest-AD-1](ios-architecture-decisions.md#iostest-ad-1)) |
| Ad-hoc `ruby packages/app/__tests__/…_test.rb` (or bare runner) as the validation gate                                                                                           | Misses SimpleCov / suite discovery — **only** `yarn tests:ios:ruby`                 |
| Ad-hoc `expo prebuild`, `xcodebuild`, `cd test-expo && tsc`, or `cd test-expo && …` as a test-expo link, typecheck, or launch gate                                                 | **Only** `yarn test-expo:ios:link` / `yarn tsc:compile:test-expo` from repo root — not Detox / `yarn tests:*` / `yarn test-rn-bare:ios:build` |
| Ad-hoc `pod`, `xcodebuild`, or `cd test-rn-bare && …` as the RN CLI prebuilt RNCore iOS build gate                                                                                | **Only** `yarn test-rn-bare:ios:build` from repo root — not Detox / `yarn tests:*` / `yarn test-expo:ios:link`. Ad-hoc `pod` / `xcodebuild` stay never-use |
| `react-native init`, `npx @react-native-community/cli init`, `npx react-native init`                                                                                              | Not on the allowlist — seed checked-in RN CLI trees via [template gotcha](#react-native-community-template-checked-in-rn-cli-ios) |
| `yarn jet`, `npx jet`, `cd tests && yarn jet …`                                                                                                                                  | [E2e agent rule](running-e2e.md#agent-rule-read-first)                              |
| `detox test`, bare `detox`, `cd tests && detox …`                                                                                                                                | E2e agent rule                                                                      |
| bare `bundle install` at repo root                                                                                              | Use **`yarn ruby:install`** or root **`yarn`** (`postinstallDev` includes ruby:install)                                                                         |
| Ad-hoc Metro / emulator start                                                                                                                                                    | Use `yarn tests:packager:jet` (iOS/Android) or `yarn tests:macos:packager:jet` (macOS), `yarn tests:emulator:start` ([running e2e](running-e2e.md#rules)) |
| Direct `xcrun simctl delete` / `erase` / `rename` / `create` (and `simctl delete all` / `unavailable`, `simctl shutdown all`) as e2e device management                            | Destroys devices other worktrees, repos, or operators may be mid-run on. Provision with `yarn tests:e2e:setup-ios-sims` (create/reuse-only), free with `yarn tests:e2e:release --devices` (shutdown only). Legacy-simulator removal is human-operator — [migration](running-e2e.md#ios-slot-simulator-migration) |
| Spawn / PATH probes to “test” Jet or genversion                                                                                                                                  | Log triage only; fix product code and re-run canonical command                      |

## Known traps

<a id="known-traps"></a>

<a id="shell-sandbox-permissions"></a>

### Cursor Shell sandbox / permissions

When a Shell command returns with **no exit status** (e.g. "execution backend unavailable") under default sandbox permissions, retry the **same** canonical command with `required_permissions: ["all"]` — do **not** invent an alternate command because the sandboxed attempt failed to start.

`yarn test-expo:ios:link` needs unrestricted network on the first attempt. Expo prebuild updates the CocoaPods repo from `cdn.cocoapods.org`, which returns 403 under the default agent sandbox. Request full network up front. A 403 is not a product failure.

Local e2e (`yarn tests:*:test-cover`), the packager, emulator start, native builds, and host pre-flight probes that need real devices/simulators typically need unrestricted permissions on this host. A "no exit status" result on those commands is a sandbox artifact, not evidence the run failed or is incomplete — see [running e2e § running one iteration](running-e2e.md#running-one-iteration) for checking the tee log footer before concluding anything from a missing exit code. Startup-fail markers on the tee are immediate hard infra — [startup fail-fast poll](running-e2e.md#startup-fail-fast-poll) (`TELNET` / `emulator-16` / `ReactContext is null` / serial leftover `:12007`+`5554`; idle APP_STATUS is healthy; `currentStatus` / status-query timeout is latency, not a wave-kill).

<a id="agent-shell-is-zsh"></a>

### Agent shell is zsh (`PIPESTATUS` is bash-only)

`${PIPESTATUS[0]}` is **bash**. zsh spells it `${pipestatus[1]}` (1-indexed), and the bash form expands to the **empty string** — `yarn <target> 2>&1 | tee /tmp/x.log; echo "EXIT=${PIPESTATUS[0]}"` prints `EXIT=` whether the target passed or failed. Tee-to-log is the normal pattern for long-running targets and every gate wants a per-command exit code, so a real exit 1 can be recorded as a pass and turn into a false finding. Use `${pipestatus[1]}`, or run the command bare and read `$?`.

### genversion / prepare paths

- **`genversion` exists** at root `node_modules/.bin` after `yarn`.
- **`yarn lerna:prepare`** (and `yarn install` → `postinstallDev`) runs prepare via Nx with root toolchain on PATH → bare `genversion` in package `"build"` scripts **works**.
- **`yarn workspace … prepare`** or **`cd packages/foo && yarn run build`** does **not** expose root-only devDependencies → `command not found: genversion`. That is **not** corrupt `node_modules`; do **not** patch scripts with `yarn run -T genversion` unless deliberately changing repo policy on `main`.

### Jet

- **`yarn jet --help`** working or failing in `tests/` is **not** a valid e2e or install gate.
- Jet is started **internally** by `yarn tests:<platform>:test-cover`. Stale `:8090` → [pre-flight recovery](running-e2e.md#pre-flight-recovery), then re-run the same `:test-cover` command.
- Metro `EADDRINUSE` on `:8081` from `yarn tests:packager:jet-reset-cache` or `yarn tests:macos:packager:jet-reset-cache` → [packager reset-cache](running-e2e.md#packager-reset-cache-eaddrinuse) (free `:8081`, then the same yarn target). Not the `:8090` pre-flight kill. Do **not** use the mobile packager for macOS Jet (or vice versa).

<a id="android-java-format"></a>

### Android Java format

- There is **no** `yarn google-java-format` script. Invented `google-java-format` / `npx google-java-format` invocations are forbidden.
- **Canonical:** `yarn lint:android` (repo root) — wraps `google-java-format --set-exit-if-changed --replace` on **Java** under `packages/*/android/src` and fails if the tree would change. Outside a git work tree (for example an rsync copy of the checkout) it skips the `git diff` step and relies on the formatter exit alone. It does **not** format Kotlin.
- **Needs JDK 21+:** the bundled `google-java-format` 1.35.0 jar runs on whatever `java` is first on `PATH` (not Gradle's JDK). On JDK < 21 it fails many files, untouched ones included, with `NoClassDefFoundError: com/sun/tools/javac/tree/JCTree$JCAnyPattern`. This is a host JDK problem, not a formatting failure. Put a JDK 21 first on `PATH` for the same command, e.g. `J21="$(/usr/libexec/java_home -v 21 -F)" && PATH="$J21/bin:$PATH" yarn lint:android` (macOS; stops if no JDK 21 is found. Without `-F`, `java_home` returns another installed JDK instead of failing; a Homebrew `/opt/homebrew/opt/openjdk@21/bin` works as the `PATH` entry instead).

<a id="android-kotlin-format"></a>

### Android Kotlin format

- **Canonical:** repo-root `./gradlew ktlintFormat` (the root wrapper forwards into `tests/android`). Do **not** invent a yarn wrapper, a `ktlint` CLI, or `cd tests/android && ./gradlew …`.
- Pass `-PinternalKtlintGitFilter=` with newline-separated **repo-root-relative** paths (`packages/<pkg>/android/**/*.kt`; `tests/android/**/*.kt` when those files are in the diff). The root wrapper remaps that property; do not pass `-PrnfbKtlintGitFilter` to **root** `./gradlew`. Omit or empty filter → **no** `.kt` files formatted.
- Other Gradle tasks stay yarn-only (`tests:android:unit` / `:build` / Jacoco rows). `ktlintFormat` is the Gradle exception, not a license to invent Gradle.

### Android build / unit / Jacoco

- **Do not** invent `cd tests && yarn install`, then bare `./gradlew` from an arbitrary cwd.
- Unit: **`yarn tests:android:unit`** only. Runner choice and `@Config` / `sdk` policy: [AndroidTest-AD-1](android-architecture-decisions.md#androidtest-ad-1).
- Merged coverage after e2e: **`yarn tests:android:post-e2e-coverage`** (Codecov path is `jacocoTestReport`, not e2e-only `jacocoAndroidTestReport`) — [coverage design](coverage-design.md).
- Optional explicit merge: **`yarn tests:android:test:jacoco-report`**.

### iOS XCTest (in-package)

- **Canonical:** `yarn tests:ios:unit` — discovers `packages/*/ios/*UnitTests/*.xcodeproj`, macOS destination, writes `coverage/ios-unit/lcov.info` and **merges into** `coverage/ios-native/lcov.info` ([IosTest-AD-1](ios-architecture-decisions.md#iostest-ad-1); [coverage design](coverage-design.md)).
- **Forbidden as the agent gate:** ad-hoc `xcodebuild test`, CocoaPods `test_spec`, `tests/ios/testingTests` host UI tests.

### JS lint / Bundler vendor

<a id="js-lint-bundler-vendor"></a>

- `yarn lint:js` is `eslint packages/* test-expo --max-warnings=0`. That already covers `packages/app/__tests__/` and `test-expo/`. Do not invent a second lint entrypoint for `test-expo/`. `scripts/version.js` is not in it.
- After `bundle install --gemfile=packages/app/__tests__/Gemfile`, Bundler follows root `.bundle/config` `BUNDLE_PATH: vendor/bundle` and drops a gitignored tree at `packages/app/__tests__/vendor/`. ESLint `globalIgnores` does not list that path, so lint reports thousands of vendor findings.
- That is local checkout noise, not a product lint failure. CI without that tree stays green.
- Do not invent a delete-vendor command as the lint gate. Do not patch `eslint.config.mjs` to hide it. Root `yarn ruby:install` or root `yarn` is the canonical install path above.


### iOS Ruby (SPM helpers)

<a id="ios-ruby-spm-helpers"></a>

- **Canonical:** `yarn tests:ios:ruby` — discovers all `packages/app/__tests__/*_test.rb`, SimpleCov → `coverage/ios-ruby/lcov.info`, Codecov flag `ios-ruby`.
- **CI home:** `tests_e2e_ios.yml` (debug + spm) only — not Jest / `tests_e2e_other.yml`.
- **Forbidden as the agent gate:** `ruby packages/app/__tests__/firebase_spm_test.rb` (or any single-suite / bare-ruby invocation). One-off debugging may use bare ruby locally; gate close / handoff evidence must cite the yarn target.
- First-time / Gemfile change: **`yarn ruby:install`** (or root `yarn`, which runs it via `postinstallDev`). Path via committed `.bundle/config`. When `bundle` is not on PATH, the `ruby` on PATH is older than 3.3.1, or `bundle --version` fails (macOS system Ruby 2.6 cannot load the lockfile's Bundler), `yarn ruby:install` **skips with exit 0** and prints one `ruby:install:` line naming why (no setup-ruby required in lint/Jest/Android CI). Host setup: [CONTRIBUTING § Ruby for iOS and macOS work](../../CONTRIBUTING.md#ruby-for-ios-and-macos-work). CI uses `BUNDLE_FROZEN=true bundle install` **before** yarn in e2e/publish workflows; after yarn, `yarn ruby:install` is a no-op (`bundle check` succeeds). Do not `gem update cocoapods xcodeproj`.
- **Host Ruby floor:** `>= 3.3.1`. Ruby **3.3.0** cannot load lockfile `simplecov` **1.1.1** (`anonymous block parameter is also used within block`, CRuby [#20090](https://bugs.ruby-lang.org/issues/20090)). Do **not** downgrade simplecov to paper over it. With rbenv, pin a newer patch (e.g. `RBENV_VERSION=3.3.3`).
- Never `bundle install --gemfile=packages/app/__tests__/Gemfile`. That writes a gitignored vendor tree under `packages/app/__tests__/vendor/` and then `yarn lint:js` explodes. See [JS lint / Bundler vendor](#js-lint-bundler-vendor).
- Blocking when Ruby sources or `*_test.rb` touched: [validation checklist § iOS Ruby](validation-checklist.md#ios-ruby-unit-tests).

### `@react-native-community/template` (checked-in RN CLI `ios/`)

<a id="react-native-community-template-checked-in-rn-cli-ios"></a>

- **`@react-native-community/template` is not installed by root `yarn`.** It is not a `react-native` dependency, so a green install does **not** put the community template under `node_modules`.
- Seeding or refreshing a **checked-in** RN CLI `ios/` tree (fixture app under the monorepo) after yarn **cannot** assume that package exists. The checked-in vanilla CLI compile fixture is `test-rn-bare/` (closer `yarn test-rn-bare:ios:build`). Do not re-seed it.
- **Workaround:** one-shot pin `@react-native-community/template@<RN line>` on the fixture package, copy `ios/` + JS entry files from the template into the fixture, then **remove** the pin. Do not leave the template as a durable dependency.
- **Never** `react-native init` / `npx @react-native-community/cli init` / `npx react-native init` — not on the agent allowlist (see [Forbidden](#forbidden-always)).

### expo-router autolink exclude (`@expo/ui`)

<a id="expo-router-autolink-exclude-expo-ui"></a>

`expo-router` depends on `@expo/ui`. Yarn can resolve a `@expo/ui` that does not compile against the fixture's `expo-modules-core` (`ContentOriginRegistry` / `ShadowNodeProxy`). `test-expo` does not use Expo UI. Keep `expo.autolinking.exclude: ["@expo/ui"]` in `test-expo/package.json`. Do not drop it as unused config. Dropping it makes `yarn test-expo:ios:link` fail at compile (exit 65).

### Config plugin edits need prepare before the link run

<a id="test-expo-link-stale-plugin-build"></a>

`yarn test-expo:ios:link` prebuilds from the existing `packages/*/plugin/build` and does not rebuild config plugins, so after a `packages/*/plugin/src` edit it can exit 0 on the stale build. Run `yarn lerna:prepare` first, then confirm the generated native file (e.g. `test-expo/ios/testexpo/AppDelegate.swift`) contains the plugin change.

### Expo sources live only under `test-expo/node_modules`

<a id="test-expo-node-modules-expo-sources"></a>

Root `node_modules` has no `expo`, `@expo/config-plugins` or `expo-build-properties` ([why](#expo-fixture-under-test-expo)). When checking config-plugin behaviour (mod-compiler ordering, `SceneEventForwarder`, `expo-build-properties` mods), read those sources under `test-expo/node_modules/` with read-only file tools. Do not use `node -e` / `node -p` to resolve or inspect them; neither is on the allowlist.

### Expo fixtures live under `test-expo/`

<a id="expo-fixture-under-test-expo"></a>

`.yarnrc.yml` sets `nmHoistingLimits: workspaces`, so the repo root `node_modules` does not hold `expo` or the RNFB symlinks, and its `react-native` is a different version than `test-expo`'s pin. A generated Expo fixture installs nothing and resolves packages by walking up to `test-expo/node_modules`. `lib/make-expo-fixture.sh` therefore refuses an `--out` outside `test-expo/`; `yarn test-expo-fixture:ios:dupes` writes to gitignored `test-expo/.fixtures/<modules>/`. Do not generate fixtures at the repo root or in `/tmp`.

### TurboModule codegen

<a id="turbomodule-codegen"></a>

- **`cd packages/<pkg> && yarn ios:codegen`** (or `yarn android:codegen`) often fails with **`unknown command 'codegen'`** after a clean `yarn` — `@react-native-community/cli` resolves from the **test app** workspace.
- Package scripts **wipe then regen** the configured `--outputPath` ([NewArch-AD-22](../new-architecture/architecture-decisions.md#newarch-ad-22--codegen-is-wipe-then-regen-on-the-configured-outputpath--accepted)). Prefer those yarn scripts when CLI resolution works.
- **Canonical (mobile toolchain from `tests/`):** use each package's `yarn android:codegen` / `yarn ios:codegen` script, which delegates to [`scripts/codegen-package.mjs`](../../scripts/codegen-package.mjs). The shared runner wipes the configured output path and invokes the pinned mobile CLI from `tests/`; do not run the CLI manually. RN 0.86 emits `ResultT` natively, so the former inject script is retired ([NewArch-AD-21](../new-architecture/architecture-decisions.md#newarch-ad-21--interim-ios-resultt-alias-without-full-codegen-regen--accepted)).
- **CI / library packages:** `yarn codegen:verify`. Library vs test-app codegen (committed trees, `includesGeneratedCode`, git-diff guard, test-app dump gitignore): [NewArch-AD-5](../new-architecture/architecture-decisions.md#newarch-ad-5--commit-generated-code--accepted). Test-app iOS CLI `--outputPath` is `ios` (project base); wipe is `ios/build/generated/ios` plus `tests/ios/Package.swift` and sibling app dumps.
- After **library** regen: commit the generated trees named in NewArch-AD-5, then `:build` + Metro reset-cache before `:test-cover`.

### fmt / Apple Clang 21 (unpatched React Native)

- Unpatched RN **0.78** ships fmt **11.0.2**. On Xcode 26 / Apple Clang 21 that fails consteval builds.
- **Canonical fix (macOS 0.78):** root `yarn` applying `tests-macos/patches/react-native+0.78.3.patch` → fmt **12.1.0**. Mobile **0.86.2** already ships fmt **12.1.0**. See [install / patch / fmt gate](#install-patch-fmt-gate-blocking).
- **Trap:** yarn exit **0** does **not** prove a macOS patch landed. If Nx cache-skips `react-native-firebase-tests-macos:prepare` (`patch-package`), fmt stays at **11.0.2**. Durable policy: [MonoTool-AD-12](../monorepo-tooling/architecture-decisions.md#monotool-ad-12--never-nx-cache-prepare-when-the-script-is-patch-package--accepted). **Always** run the fmt `rg` verification before native `:build`.
- **Never** invent Podfile `post_install` fmt hacks, `FMT_USE_CONSTEVAL`, `base.h` patches, or c++17-for-fmt-only as a substitute for a missed install/patch.

## Command constraints

<a id="command-constraints"></a>

```text
RNFB agent command policy: okf-bundle/testing/agent-command-policy.md ONLY.
E2e: okf-bundle/testing/running-e2e.md yarn tests:* ONLY.
Expo example + documented-path iOS link (not Detox, build-only): yarn test-expo:ios:link ONLY — never ad-hoc expo prebuild / xcodebuild / cd test-expo; never yarn test-rn-bare:ios:build as that closer. Expo iOS 27 UIScene launch smoke (not Detox): yarn test-expo:ios:launch-smoke ONLY after link in the same checkout — never ad-hoc simctl launch / open -a Simulator / Device Hub. Typecheck: yarn tsc:compile:test-expo ONLY — never cd test-expo && tsc. JS lint is yarn lint:js (already includes test-expo/). Keep test-expo/package.json expo.autolinking.exclude ["@expo/ui"] — #expo-router-autolink-exclude-expo-ui. Per-module duplicate Objective-C class check (generated blank Expo app, build-only): yarn test-expo-fixture:ios:dupes --modules <m>[,<m>…] [--expect-duplicates N | --report-only] ONLY (--modules required; --modules "" = app only) — never ad-hoc expo prebuild / xcodebuild / create-expo-app / npm install in test-expo/.fixtures/; --expect-duplicates N passes only on exactly N duplicates (0: GULNetwork has one owner; N > 0: GULNetwork is duplicated); --report-only excludes --expect-duplicates; flag errors and invalid/duplicate/unpinned module names exit 2 before any build. Both Expo iOS runners wipe their DerivedData before every xcodebuild and refuse empty or unsafe override paths (exit 2); test-expo link, launch smoke, and the fixture runner share RNFB_TEST_EXPO_SPM_PACKAGES (never wiped); /tmp defaults carry a per-worktree repo-path tag — #expo-ios-derived-data.
RN CLI prebuilt RNCore iOS build (not Detox): yarn test-rn-bare:ios:build ONLY — never ad-hoc pod / xcodebuild / cd test-rn-bare; never tests/ e2e; never yarn test-expo:ios:link as that closer. Ad-hoc pod / xcodebuild stay never-use. Dynamic probe (RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE=1) deletes its DerivedData path before xcodebuild. Evidence from a probe that did not start from an empty DerivedData is invalid. Do not reuse RNFB_TEST_RN_BARE_DERIVED_DATA to save time. A new worktree does not reset ${TMPDIR:-/tmp} DerivedData. RN CLI iOS 27 UIScene launch smoke (not Detox): yarn test-rn-bare:ios:launch-smoke ONLY after build in the same checkout — never ad-hoc simctl launch / open -a Simulator / Device Hub; never yarn test-expo:ios:launch-smoke as that closer. Dynamic probe launch smoke: run it with the same RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE=1 immediately after the probe build; it wipes and uses its own RNFB_TEST_RN_BARE_LAUNCH_DERIVED_DATA. After a probe, git checkout -- test-rn-bare/ios/testrnbare.xcodeproj/project.pbxproj before committing.
Never react-native init / npx @react-native-community/cli init — @react-native-community/template is not installed by root yarn; one-shot pin + copy ios/ + JS, then remove pin — #react-native-community-template-checked-in-rn-cli-ios.
Never: yarn workspace prepare, yarn jet, npx jet, cd packages/* && yarn prepare/build for diagnostics.
Never invent format/install: yarn google-java-format, bare/npx google-java-format, npm install, yarn install in tests/ alone — use root yarn first; Java format = yarn lint:android ONLY (not Kotlin). Kotlin format = repo-root ./gradlew ktlintFormat ONLY with -PinternalKtlintGitFilter= (repo-root-relative packages/*/android/**/*.kt and, if touched, tests/android/**/*.kt); never ktlint CLI / npx ktlint / invented yarn ktlint. See #android-kotlin-format.
Never invent Android Gradle: ad-hoc ./gradlew outside yarn tests:android:unit / :build / :post-e2e-coverage / :test:jacoco-report and outside repo-root ./gradlew ktlintFormat; bare detox/jet/metro.
E2e slot devices: yarn tests:e2e:setup-ios-sims / setup-android-avds (create/reuse-only of the exact iOS neutral base; count decimal 1..8). Patched Detox reuses that base or fails when registry-taken (tests/patches/detox+20.51.0.patch via tests prepare; exact slot-0..7). yarn tests:e2e:release --devices shuts down the exact base. Direct check/release --slot=N uses the same 0..effective max guard as export-slot-env. Never direct xcrun simctl create/delete/erase/rename, simctl delete all|unavailable, simctl shutdown all. Legacy RNFB E2E iOS slot-N removal is human-operator only — okf-bundle/testing/running-e2e.md#ios-slot-simulator-migration.
Prepare/install: yarn or yarn lerna:prepare must exit 0 before ANY other command — never parallelize with e2e/Metro/build.
Before native :build: root yarn exit 0 + verify tests/node_modules/react-native/third-party-podspecs/fmt.podspec (and tests-macos copy when building macOS) ≥ 12.1.0 — okf-bundle/testing/agent-command-policy.md#install-patch-fmt-gate-blocking. Before iOS build on a clean checkout: root yarn, then yarn tests:ios:pod:install exit 0. If fmt < 12.1.0: STOP and re-run yarn; never invent Podfile/FMT_USE_CONSTEVAL/c++17 fmt hacks.
Area harness: okf-bundle/testing/running-e2e.md#local-harness-overrides-harnessoverridesjs — copy harness.overrides.example.js to gitignored harness.overrides.js; set modules + RNFBDebug; delete overrides after run. macOS App Check custom-provider e2e needs e2eHelperSecret — capture+merge ONLY via #app-check-e2e-helper-secret (never bare secrets:access; never secrets:set; never CI overwrite-only when modules/RNFBDebug exist; never commit harness.overrides.js).
TurboModule contract test (NewArch-AD-17.1): packages/app/__tests__/nativeModuleContract.test.ts — yarn tests:jest -- packages/app/__tests__/nativeModuleContract.test.ts
Android JVM unit (AndroidTest-AD-1, JUnit-first; omit @Config/sdk unless proven): yarn tests:android:unit — not a substitute for platform e2e.
iOS Ruby (SPM helpers): yarn tests:ios:ruby — never ad-hoc ruby packages/app/__tests__/…_test.rb as the gate. Never bundle install --gemfile=packages/app/__tests__/Gemfile. Host Ruby >= 3.3.1 (not 3.3.0); do not downgrade simplecov.
JS lint vendor flood under packages/app/__tests__/vendor/: local Bundler tree, not product lint. Never invent delete-vendor as the lint gate. See #js-lint-bundler-vendor.
Docs snippet type-check (blocking): yarn docs:tsc:check (DOCS_TSC_ALL=1 prints every failing fence): compiles docs/**/*.mdx js, javascript, jsx, ts, typescript and tsx fences; any failed fence or fence-grammar error exits non-zero. CI Documentation job. Detail: validation-checklist.md#docs-lint-gotchas. Never invent ad-hoc tsc on doc fences instead.
Docs member check (blocking): yarn docs:member:check: compare-types extraInRN names must be mentioned under docs/<pkg>/** except names in DEPRECATED_EXEMPT that are verified @deprecated in package source; runtime functions the usage pages teach must be referenced by the matching test-expo screen. No vertexai screen required. Detail: validation-checklist.md#docs-lint-gotchas. Never invent a second docs↔screen sync gate.
Docs lint: yarn lint:markdown already runs the snippet ESLint config (eslint.docs-snippets.config.mjs) and Prettier over the docs tooling files. Do not point eslintJs.configs.all at doc fences.
GitHub state (read-only): gh pr view/list/checks/diff, gh run list/view, gh issue view/list, gh api GET on read endpoints ONLY (needs full_network when sandboxed; GitHub is authoritative for CI check state). Never any gh command that writes (create/edit/merge/close/comment/review/ready, pr checkout (mutates the local working tree), run rerun/cancel, workflow run, release, repo mutations, auth, secret, gh api POST/PUT/PATCH/DELETE, -X other than GET, or -f/-F write fields).
Agent shell is zsh: capture exit codes with ${pipestatus[1]} or bare $? — ${PIPESTATUS[0]} is bash-only and expands to empty. See #agent-shell-is-zsh.
On failure: fix product code (or re-run yarn for patch miss), re-run the same canonical command.
Gate close / push: return [validation evidence package](validation-checklist.md#validation-evidence-package) and [coverage evidence package](coverage-design.md#coverage-evidence-package) when lib/native/Ruby helpers touched — required before commit or publication ([change authoring § validation evidence](change-authoring-workflow.md#validation-evidence-blocking)).
```

<a id="physical-device-runs"></a>

**Physical-device runs:** builds and runs on physical iOS or Android devices are not on the allowlist; run them only with explicit user authorization.

## Related docs

| Topic                                         | Owner                                                                                                                                               |
| --------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- |
| E2e commands, pre-flight, tiers               | [running-e2e.md](running-e2e.md)                                                                                                                    |
| App Check e2e helper secret (local access/merge) | [§ App Check e2e helper secret](#app-check-e2e-helper-secret) — commands; field/skip semantics [running e2e § macOS App Check](running-e2e.md#macos-app-check-helper-secret); Secret Manager **set**/deploy [firebase-testing-project](firebase-testing-project.md#e2e-cloud-helper-callables) |
| Expo example + documented-path iOS **link** (not Detox, build-only) | This file — registry rows `yarn test-expo:ios:link` and `yarn tsc:compile:test-expo`; JS lint is `yarn lint:js`; [autolink exclude gotcha](#expo-router-autolink-exclude-expo-ui); app index [packages/app](../packages/app/index.md); native `RNFB*` discovery [iOS SPM § Expo precompiled linkage repair](../ios-spm-native-imports.md#expo-precompiled-module-linkage-repair) |
| RN CLI prebuilt RNCore iOS **build** (not Detox) | This file — registry row `yarn test-rn-bare:ios:build`; app index [packages/app](../packages/app/index.md)                                         |
| Install / patch / fmt / iOS Pods before `:build` | [§ install / patch / fmt gate](#install-patch-fmt-gate-blocking)                                                                                 |
| Test-app RN / CLI pins (mobile + Expo/RN CLI fixtures share the mobile line; macOS separate) | [test-app-dependency-pins.md](test-app-dependency-pins.md)                          |
| Validation sequence                           | [validation-checklist.md](validation-checklist.md)                                                                                                  |
| Android JVM unit ADR                          | [AndroidTest-AD-1](android-architecture-decisions.md#androidtest-ad-1)                                                                              |
| iOS XCTest unit ADR                           | [IosTest-AD-1](ios-architecture-decisions.md#iostest-ad-1)                                                                                          |
| iOS Ruby unit / SimpleCov                     | [coverage design § iOS Ruby](coverage-design.md#ios-ruby-simplecov); [validation checklist § iOS Ruby](validation-checklist.md#ios-ruby-unit-tests) |
| JS lint vs local Bundler vendor               | [§ JS lint / Bundler vendor](#js-lint-bundler-vendor)                                                                                              |
| Work types and gates                          | [change-authoring-workflow.md](change-authoring-workflow.md)                                                                                        |
| Doc / commit policy                           | [documentation-policy.md](../documentation-policy.md)                                                                                               |
