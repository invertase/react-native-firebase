---
type: Reference
title: 'Agent commands: Expo and RN CLI fixtures'
description: 'Allowlisted test-expo link, launch smoke, duplicate ObjC class check, test-rn-bare build and launch smoke, DerivedData rules, and fixture traps.'
tags: [testing, agents, commands, expo]
timestamp: 2026-12-02T00:00:00Z
---

# Agent commands: Expo and RN CLI fixtures

Part of [Agent command policy](../agent-command-policy.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Canonical registry

Rows of the canonical registry that this file owns. Other rows: [registry index](../agent-command-policy.md#canonical-registry).

| Intent | Command | Never use instead |
| --- | --- | --- |
| Expo documented-path iOS link (workspace `test-expo/`; also the user-facing Expo example) | `yarn test-expo:ios:link` (repo root; script `.github/workflows/scripts/test-expo-ios-link.sh`). **Build-only** (`xcodebuild build`; does not launch). Builds into `RNFB_TEST_EXPO_DERIVED_DATA` (default `/tmp/test-expo-derived-data-<tag>`), wiped before every `xcodebuild`; Swift package checkouts in `RNFB_TEST_EXPO_SPM_PACKAGES` (default `/tmp/test-expo-spm-packages-<tag>`, never wiped, shared with the launch smoke and the fixture runner) — [§ Expo iOS DerivedData](#expo-ios-derived-data). Keep `expo.autolinking.exclude: ["@expo/ui"]` in `test-expo/package.json` — [gotcha](#expo-router-autolink-exclude-expo-ui). After `packages/*/plugin/src` edits run `yarn lerna:prepare` first — [gotcha](#test-expo-link-stale-plugin-build) | ad-hoc `expo prebuild` / `xcodebuild` outside that script; `cd test-expo && …` as the agent gate (link, typecheck, or launch); `yarn test-rn-bare:ios:build` as this closer; dropping the `@expo/ui` autolink exclude |
| Expo iOS 27 UIScene launch smoke (`test-expo/`; after link) | `yarn test-expo:ios:launch-smoke` (repo root; script `.github/workflows/scripts/test-expo-ios-launch-smoke.sh`). **Debug build + launch** on an iOS 27 simulator via `simctl` (runs its own Debug `xcodebuild`, which reuses `RNFB_TEST_EXPO_SPM_PACKAGES`; starts fixture Metro internally; requires prior `yarn test-expo:ios:link` in the same checkout). Simulator: `RNFB_TEST_EXPO_IOS27_DEVICE` (default `iPhone 18 Pro`) on `RNFB_TEST_EXPO_IOS27_RUNTIME` (default `iOS 27.0`); set both when the host has no such available simulator (the script exits 1). Not Detox | ad-hoc `simctl` / `xcodebuild` / `cd test-expo && expo start` outside that script; `open -a Simulator`; Device Hub |
| Expo per-module duplicate Objective-C class check (generated blank Expo app under gitignored `test-expo/.fixtures/<modules>/`) | `yarn test-expo-fixture:ios:dupes --modules <m>[,<m>…] [--expect-duplicates N \| --report-only]` (repo root; script `.github/workflows/scripts/test-expo-fixture-ios-dupes.sh`). Generates `@react-native-firebase/app` + the listed modules with `lib/make-expo-fixture.sh` (pins from `test-expo/package.json`), prebuilds, builds Release unsigned for the iOS Simulator from an empty DerivedData (`RNFB_TEST_EXPO_FIXTURE_DERIVED_DATA`, default `/tmp/test-expo-fixture-derived-data-<tag>-<modules>`; Swift package checkouts in the shared `RNFB_TEST_EXPO_SPM_PACKAGES`), then runs the shared `check-duplicate-objc-classes.sh` scan on the built `.app`. Build-only — [§ Expo iOS DerivedData](#expo-ios-derived-data). `--modules` is required; `--modules ""` builds app only; invalid, duplicate, or unpinned (not in `test-expo/package.json`) module names exit 2 before any build; `--expect-duplicates N` (default 0) passes only on exactly N duplicated classes: with 0 the `GULNetwork` canary must have exactly one owner, with N > 0 `GULNetwork` must be among the duplicates (proves the control exercised the GoogleUtilities graph); `--report-only` lists every duplicate plus the `GULNetwork` and `FIRApp` owners and exits 0 unless a scan guard fails. `--report-only` and `--expect-duplicates` are mutually exclusive; flag errors exit 2 before any build. Needs unrestricted network, like `yarn test-expo:ios:link`. Fixtures live under `test-expo/` — [gotcha](#expo-fixture-under-test-expo) | ad-hoc `expo prebuild` / `xcodebuild` / `create-expo-app` / `npm install` in the fixture; `cd test-expo/.fixtures/… && …`; reusing a DerivedData between module combinations; `yarn test-expo:ios:link` as this check |
| RN CLI prebuilt RNCore iOS build (workspace `test-rn-bare/`) | `yarn test-rn-bare:ios:build` (repo root; script `.github/workflows/scripts/test-rn-bare-ios-build.sh`). Dynamic probe (`RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE=1`) deletes its DerivedData before xcodebuild — [§ dynamic probe DerivedData](#dynamic-firebase-probe-derived-data) | ad-hoc `pod` / `xcodebuild`; `cd test-rn-bare && …`; `tests/` e2e / `yarn tests:*`; `yarn test-expo:ios:link` as this closer; reusing `RNFB_TEST_RN_BARE_DERIVED_DATA` to skip a clean probe |
| RN CLI iOS 27 UIScene launch smoke (`test-rn-bare/`; after build) | `yarn test-rn-bare:ios:launch-smoke` (repo root; script `.github/workflows/scripts/test-rn-bare-ios-launch-smoke.sh`). **Launch** on an iOS 27 simulator via `simctl` (requires prior `yarn test-rn-bare:ios:build` in the same checkout). Simulator: `RNFB_TEST_RN_BARE_IOS27_DEVICE` (default `iPhone 18 Pro`) on the shared `RNFB_IOS_SIM_RUNTIME` (default `iOS 27.0`); a missing device of that name is created on that runtime from `RNFB_IOS_BASE_SIMULATOR` (default `iPhone 17`), and the script exits 1 when the host has no such available runtime. Not Detox. Dynamic probe: same command with `RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE=1` after a probe build — [§ dynamic probe launch smoke](#dynamic-firebase-probe-launch-smoke) | ad-hoc `simctl` / `xcodebuild` / `cd test-rn-bare && …` outside that script; `open -a Simulator`; Device Hub; `yarn test-expo:ios:launch-smoke` as this closer |

<a id="dynamic-firebase-probe-derived-data"></a>

### Dynamic Firebase probe DerivedData

`yarn test-rn-bare:ios:build` with `RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE=1` deletes its DerivedData path before `xcodebuild`, including when `RNFB_TEST_RN_BARE_DERIVED_DATA` overrides that path. Evidence from a probe that did not start from an empty DerivedData is invalid. Do not reuse `RNFB_TEST_RN_BARE_DERIVED_DATA` to save time. A new worktree does not reset `${TMPDIR:-/tmp}` DerivedData. The normal (non-probe) build does not delete DerivedData.

<a id="dynamic-firebase-probe-launch-smoke"></a>

### Dynamic Firebase probe launch smoke

`yarn test-rn-bare:ios:launch-smoke` does its own Debug `xcodebuild` and never reads the build script's Release DerivedData (`RNFB_TEST_RN_BARE_DERIVED_DATA`). It launches the probe graph only because the preceding probe `yarn test-rn-bare:ios:build` left a probe Pods project behind, so run it with the same `RNFB_TEST_RN_BARE_DYNAMIC_FIREBASE=1` in the same checkout, right after that build. With the flag on it also:

- fails if the Pods project is not a probe install;
- builds Debug into its own DerivedData (`RNFB_TEST_RN_BARE_LAUNCH_DERIVED_DATA`, default `${TMPDIR:-/tmp}/test-rn-bare-launch-derived-data-dynamic-firebase`), deleted first, and launches only from there;
- fails unless `RNFBFirebase.framework` is embedded in the app, the app binary (`testrnbare` or `testrnbare.debug.dylib`) has an undefined `RNFBFirebase` `AppClient` symbol (`nm -u`, so the facade is what calls configure), `RNFBFirebase.framework/RNFBFirebase` is mapped into the running process (`lsof`), and the probe-owned `RNFB_PROBE_CONFIGURE_OK` breadcrumb, written right after `RNFBFirebaseAppClient.configure()`, appears in the app's `tmp/rnfb-smoke-report.txt` report file (primary configure proof; the app log's NSLog copy is a fallback, because the unified log does not always keep it). FirebaseCore's `I-COR000001` / `Configuring the default app.` is soft-only: missing I-COR with a present breadcrumb (and passing dyld/scene checks) is insufficient to conclude configure was skipped — treat as debug-logging/capture flake (warn + diagnostics). The app is still launched with `-- -FIRDebugEnabled` after the log stream reports ready so I-COR can be observed when available.
- On CI (`test-rn-bare-ios-build-dynamic-firebase`), a failed job uploads probe launch / metro / xcodebuild logs (and optional `${APP_LOG}.retro.txt` from a retrospective `simctl … log show`) as artifact `rn-bare-dynfb-launch-smoke-logs`.

The probe install sets the Swift compilation condition `RNFB_DYNAMIC_FIREBASE_PROBE` (next to the `RNFB_DYNAMIC_FIREBASE_PROBE=1` preprocessor define) on the `RNFBApp` pod and on the app's native targets. The undefined-symbol check above doubles as proof the condition reached the app target: if `AppDelegate.swift` compiled its `#else` branch, the binary would not reference the facade. A flag-off `pod install` removes the condition from the app project again.

Flag off keeps the original build, app lookup, and assertions.

The probe moves Firebase products off `RNFBApp` (onto `RNFBFirebase`), not every Swift package product: in the monorepo the `messaging` / `analytics` siblings always exist, so `RNFBApp` still declares `GULMethodSwizzler` / `GULNetwork` / `GULReachability` ([GoogleUtilities declarer](../../ios-spm-native-imports.md#googleutilities-explicit-spm_dependency-lets-pods-share-one-product)). The probe's single-copy assertions are unaffected: `FIRApp` is defined once, in `RNFBFirebase`.

A probe `pod install` rewrites the tracked `test-rn-bare/ios/testrnbare.xcodeproj/project.pbxproj`. Restore it with `git checkout -- test-rn-bare/ios/testrnbare.xcodeproj/project.pbxproj` before committing.

<a id="expo-ios-derived-data"></a>

### Expo iOS DerivedData

`yarn test-expo:ios:link` (`RNFB_TEST_EXPO_DERIVED_DATA`, default `/tmp/test-expo-derived-data-<tag>`) and `yarn test-expo-fixture:ios:dupes` (`RNFB_TEST_EXPO_FIXTURE_DERIVED_DATA`, default `/tmp/test-expo-fixture-derived-data-<tag>-<modules>`) delete their DerivedData path before every `xcodebuild`, so each run starts from an empty DerivedData. Both check the path with the shared `lib/derived-data-path.sh` before any build and exit 2 when it is empty (an override set to the empty string is not replaced by the default), has a `..` component, is `/`, `$HOME`, the repo root, or an ancestor of `$HOME` / the repo root, or its basename does not contain `derived-data` / `DerivedData`.

`yarn test-expo:ios:link`, `yarn test-expo:ios:launch-smoke`, and `yarn test-expo-fixture:ios:dupes` share Swift package checkouts in `RNFB_TEST_EXPO_SPM_PACKAGES` (default `/tmp/test-expo-spm-packages-<tag>`, `-clonedSourcePackagesDirPath`). No runner wipes it.

`<tag>` is the first 8 hex characters of the `shasum` (SHA-1) of the resolved (`pwd -P`) repo root (`repo_path_tag` in `lib/derived-data-path.sh`), so each worktree gets its own `/tmp` defaults. `<modules>` is the checked `--modules` list joined with `-` (`app` for `--modules ""`).

### `@react-native-community/template` (checked-in RN CLI `ios/`)

<a id="react-native-community-template-checked-in-rn-cli-ios"></a>

- **`@react-native-community/template` is not installed by root `yarn`.** It is not a `react-native` dependency, so a green install does **not** put the community template under `node_modules`.
- Seeding or refreshing a **checked-in** RN CLI `ios/` tree (fixture app under the monorepo) after yarn **cannot** assume that package exists. The checked-in vanilla CLI compile fixture is `test-rn-bare/` (closer `yarn test-rn-bare:ios:build`). Do not re-seed it.
- **Workaround:** one-shot pin `@react-native-community/template@<RN line>` on the fixture package, copy `ios/` + JS entry files from the template into the fixture, then **remove** the pin. Do not leave the template as a durable dependency.
- **Never** `react-native init` / `npx @react-native-community/cli init` / `npx react-native init` — not on the agent allowlist (see [Forbidden](../agent-command-policy.md#forbidden-always)).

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
