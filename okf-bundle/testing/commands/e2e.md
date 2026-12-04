---
type: Reference
title: 'Agent commands: e2e and coverage'
description: 'Allowlisted e2e, pre-flight, slot, coverage post-process, Detox cache, CocoaPods provisioning, and App Check helper secret commands.'
tags: [testing, agents, commands, e2e, coverage]
timestamp: 2026-12-02T00:00:00Z
---

# Agent commands: e2e and coverage

Part of [Agent command policy](../agent-command-policy.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Canonical registry

Rows of the canonical registry that this file owns. Other rows: [registry index](../agent-command-policy.md#canonical-registry).

| Intent | Command | Never use instead |
| --- | --- | --- |
| iOS CocoaPods provisioning before shared build | `yarn tests:ios:pod:install` (after root `yarn` or `yarn ruby:install` when gems are missing; required order below) | bare `pod install`, `cd tests/ios && pod install`, or assuming `yarn tests:ios:build` creates CocoaPods support files |
| Android merged Jacoco (unit + e2e) | `yarn tests:android:post-e2e-coverage` (after e2e); `yarn tests:android:test:jacoco-report` when regenerating the merge report | `./gradlew jacocoAndroidTestReport` as Codecov path; inventing other jacoco yarn scripts |
| Native coverage presence guard (silent-empty fail) | `yarn tests:coverage:assert-presence` (also invoked from `tests:android:post-e2e-coverage` and `tests:ios:test:process-coverage`; exit **2** on empty/missing when strict) | Ignoring empty LCOV/Jacoco; treating missing `.ec` / `packagesHits=0` as soft success in CI |
| Native coverage baseline capture (repeatability) | `yarn tests:coverage:capture-baseline` (after Law `:test-cover` + process; see `tests/coverage-artifacts/README.md`) | Hand-editing `coverage-baseline.json`; inventing parallel capture scripts |
| Native coverage config generate (Gradle properties) | `yarn tests:coverage:generate-native-config` | Hand-editing generated `tests/android/coverage.properties` as the source of truth |
| E2e + coverage | [running e2e](../running-e2e.md) — **only** `yarn tests:*` | `jet`, `npx jet`, `yarn jet`, `detox test`, bare `detox`, `cd tests && …`, `cd tests-macos && …`, direct Metro/emulator starts |
| iOS Detox framework cache rebuild | `yarn tests:ios:detox-framework-cache:rebuild` | `cd tests && yarn detox clean-framework-cache`, `cd tests && yarn detox build-framework-cache`, bare `detox …` |
| Host pre-flight (before each `:test-cover`) | [running e2e § pre-flight](../e2e/preflight.md#pre-flight-is-the-host-clear-to-start) — host-clear + services ready + **[checkout ownership](../e2e/preflight.md#services-checkout-ownership-blocking)** + harness tier. `yarn tests:e2e:check` / `yarn tests:e2e:release` ([host-clear probes](../e2e/preflight-host-clear.md#host-clear-probes)) | Port/HTTP checks alone when Metro/emulators belong to another worktree; `pgrep`/spawn probes of Jet/Detox as completion signals; ad-hoc `pgrep` / hardcoded `:8090` only; improvised kill lists; `killall` / `pkill -f` by name; `adb kill-server`; `yarn tests:e2e:release --all-slots` or `--include-unrecorded` without explicit user direction ([manual machine wipe](../e2e/preflight-host-clear.md#manual-machine-wipe)) |
| E2e slot devices (first use of a slot) | `yarn tests:e2e:setup-android-avds [count]` / `yarn tests:e2e:setup-ios-sims [count]` — **create/reuse-only** of the exact iOS neutral base; count is a strict decimal **1..8** ([slot index](../e2e/environment.md#e2e-slot-index)). Patched Detox reuses that base or fails when registry-taken; check/release target its exact name — [iOS slot simulators](../e2e/slot-devices.md#ios-slot-simulators). Teardown of a running device is `yarn tests:e2e:release --devices` (shutdown, never delete) | Direct `xcrun simctl create/delete/erase/rename`, `avdmanager` / `sdkmanager` device commands, `simctl delete all`/`unavailable`, `simctl shutdown all`. Removing a legacy simulator is a **human-operator** step — [migration](../e2e/slot-devices.md#ios-slot-simulator-migration) |
| Slotted parallel | [running e2e § slot lifecycle](../e2e/environment.md#slot-lifecycle) — `eval "$(yarn tests:e2e:export-slot-env <platform> N)"` then the **same** `yarn tests:packager:*` / `yarn tests:emulator:start` / `pod:install` / `:build` / `:test-cover` as serial. macOS packager is `yarn tests:macos:packager:*` (`tests-macos/`); mobile is `yarn tests:packager:*` (`tests/`) | ad-hoc port math; second lifecycle helpers as the runbook; rsync between local worktrees; host flock; Metro-after-build; disabling Swift explicit modules; Debug `RCT_NO_LAUNCH_PACKAGER` as a Metro fix; using the mobile packager for macOS Jet (or vice versa) |
| Install App Check e2e helper secret into local harness overrides | Capture+merge recipe in [§ App Check e2e helper secret](#app-check-e2e-helper-secret) only — `functions:secrets:access` stdout is captured into `E2E_HELPER_SECRET` and merged into gitignored `tests/harness.overrides.js` (preserves `modules` / `RNFBDebug`). Repo root after `yarn`; equivalently via [`.github/workflows/scripts/firebase-cli.sh`](../../../.github/workflows/scripts/firebase-cli.sh). Requires `firebase login` with access to `react-native-firebase-testing`. Field semantics: [running e2e § local harness overrides](../e2e/narrowing.md#local-harness-overrides-harnessoverridesjs) | Bare `functions:secrets:access` (prints secret into the transcript); `gcloud secrets …`; inventing other Secret Manager CLIs; `firebase functions:secrets:set` (operator/deploy only — [firebase-testing-project](../firebase-testing-project.md#e2e-cloud-helper-callables)); CI-style overwrite-only write when other override fields already exist; committing `harness.overrides.js`; echoing / logging the secret |

<a id="app-check-e2e-helper-secret"></a>

### App Check e2e helper secret (local access + merge)

**Canonical owner** for the shell recipe that fetches `E2E_HELPER_SECRET` and installs it as `e2eHelperSecret` in gitignored `tests/harness.overrides.js`. Why / skip behavior / iOS–Android debug tokens: [running e2e § macOS App Check helper secret](../e2e/narrowing.md#macos-app-check-helper-secret). Secret Manager **set** + deploy: [firebase-testing-project § e2e cloud helper callables](../firebase-testing-project.md#e2e-cloud-helper-callables).

Repo root after `yarn`. Run **only** the capture+merge form below — never a bare `functions:secrets:access` (its stdout is the secret). Do **not** echo or log the secret; do **not** commit `tests/harness.overrides.js`.

Merges into an existing overrides file (preserves `modules` / `RNFBDebug` / other fields). If the file exists but fails to load, exit 1 and do **not** write. Never use the CI overwrite-only write from `.github/workflows/tests_e2e_other.yml` when those fields already exist:

```bash
E2E_HELPER_SECRET="$(./node_modules/.bin/firebase functions:secrets:access E2E_HELPER_SECRET --project react-native-firebase-testing)" \
node -e 'const fs=require("fs"); const path=require("path"); const f="tests/harness.overrides.js"; let o={}; if(fs.existsSync(f)){ try{ o=require(path.resolve(f)); }catch(e){ console.error("failed to load "+f+": "+e.message); process.exit(1);} } if(!process.env.E2E_HELPER_SECRET){ console.error("empty secret"); process.exit(1);} o.e2eHelperSecret=process.env.E2E_HELPER_SECRET; fs.writeFileSync(f, "module.exports = " + JSON.stringify(o, null, 2) + ";\n");'
```

`functions:secrets:set` is **not** on this allowlist for routine agent use.

### Jet

- **`yarn jet --help`** working or failing in `tests/` is **not** a valid e2e or install gate.
- Jet is started **internally** by `yarn tests:<platform>:test-cover`. Stale `:8090` → [pre-flight recovery](../e2e/recovery.md#pre-flight-recovery), then re-run the same `:test-cover` command.
- Metro `EADDRINUSE` on `:8081` from `yarn tests:packager:jet-reset-cache` or `yarn tests:macos:packager:jet-reset-cache` → [packager reset-cache](../e2e/recovery.md#packager-reset-cache-eaddrinuse) (free `:8081`, then the same yarn target). Not the `:8090` pre-flight kill. Do **not** use the mobile packager for macOS Jet (or vice versa).
