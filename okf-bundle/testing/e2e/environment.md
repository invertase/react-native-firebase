---
type: Reference
title: 'E2e: environment and slot topology'
description: 'Devices and stale-process environment notes, configurable e2e environment, parallel topology, slot lifecycle, and slot index.'
tags: [testing, e2e, environment, slots]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: environment and slot topology

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Environment

- **Devices** — Serial iOS/Android: Detox boots `iPhone 17` / `TestingAVD`. Slotted Android: `TestingAVD-N`. Slotted iOS: `.detoxrc` names `RN E2E iOS slot-N`; patched Detox boots that exact base or fails when it is registry-taken — [iOS slot simulators](slot-devices.md#ios-slot-simulators). iOS `:test-cover` should preflight with `yarn tests:e2e:check --platform=ios`, which fails when the identity's own simulator is already booted — see [global device scoping](slotted-parallel.md#global-device-scoping). macOS auto-starts app.
- **adb empty** — `adb devices` should list no emulator this run did not start. `adb kill-server` restarts the shared server for every owner: explicit user direction only ([manual machine wipe](preflight-host-clear.md#manual-machine-wipe)).
- **Stale processes (serial default)** — one Metro (`:8081`) per packager project (`tests/` for iOS/Android, `tests-macos/` for macOS), one emulator set (`:8080`, `:9099`, `:9000`, `:4400`, `:5001`, …). Stray listener on `:8090` after a run → [pre-flight recovery](recovery.md#pre-flight-recovery), then restart background services with [Rules §1–2](rules.md#rules) (`yarn tests:packager:jet` or `yarn tests:macos:packager:jet`, `yarn tests:emulator:start`). Reset-cache `EADDRINUSE` on `:8081` → [packager reset-cache](recovery.md#packager-reset-cache-eaddrinuse). Slotted runs: [configurable e2e environment](#configurable-e2e-environment).
- **Android Gradle home** — leave `GRADLE_USER_HOME` unset so Gradle uses the host default (`~/.gradle`). Slotted `export-slot-env` does **not** isolate a per-slot Gradle home; independent git worktrees share `~/.gradle` by design (Gradle’s user home is built for concurrent CI). If a host does not default there, optionally set `GRADLE_USER_HOME=$HOME/.gradle` as host setup — not slot isolation. Historical “cross-worktree Gradle race” (`bundleLibRuntimeToDirDebug` resolving another tree’s absolute `node_modules` paths) was **rsync path poisoning** (stale `autolinking.json` / config-cache worktree roots), not a Gradle cache concurrency bug.

<a id="configurable-e2e-environment"></a>

### Configurable e2e environment

Serial e2e uses committed defaults (Metro `:8081`, Jet `:8090`, emulators `:8080` / `:9099` / …). Slotted parallel runs export **per-platform prefixed** ports (e.g. `RNFB_ANDROID_JET_PORT`, `RNFB_IOS_METRO_PORT`) **before** Metro/native build and `:test-cover`. Unset vars keep legacy serial behaviour.

<a id="parallel-e2e-topology"></a>
<a id="slot-lifecycle"></a>

**Parallel e2e topology (worktrees):** same-platform parallel needs **one git worktree per concurrent instance** of that platform. Populate each instance with `git worktree add` (or clone) + `yarn` in **that** tree — never `rsync` sources between local slot worktrees. A single worktree may run **at most** `1× android ∥ 1× ios ∥ 1× macos` (distinct Metro/Jet/emulator blocks + distinct AVD/sim + distinct macOS `PRODUCT_NAME`). Example: `3× android + 3× ios + 3× macos` ⇒ three worktrees. Do **not** launch two of the same platform from one worktree — native products, Detox configs, coverage, and (macOS) one `macos/build` tree are not multi-instance-safe. Why: [e2e parallel design](../e2e-parallel-design.md). iOS derived data is `tests/ios/build`; macOS is `tests-macos/macos/build`. Do **not** change Swift explicit-module (or other) xcodebuild settings to paper over concurrent builds — [infrastructure change bar](rules.md#e2e-infrastructure-change-bar).

**The Law — same runbook as serial:** load slot env in this shell, then use the [Rules §1–4](rules.md#rules) yarn scripts. On a shared host, load that env before the first packager or emulator start. iOS is one order: `yarn tests:ios:pod:install`, then `yarn tests:ios:build` (compiles only; does not install pods), then host-clear, then `yarn tests:emulator:start` and `yarn tests:packager:jet`, then [services ready](preflight.md#2-services-ready) (Metro status contains `packager-status:running` after the build), then `yarn tests:ios:test-cover`. The agent emulator command is `yarn tests:emulator:start` (`yarn tests:emulator:start-ci` is CI-only). The agent test command is `yarn tests:ios:test-cover`. `yarn tests:ios:test` is a different script. `:test-cover` does not build; the native app has to exist first.

```bash
# iOS
eval "$(yarn tests:e2e:clear-slot-env)"                 # serial only: drop leftover export-slot-env
eval "$(yarn tests:e2e:export-slot-env ios N)"          # omit for serial defaults; N is the slot index
yarn tests:ios:pod:install                              # separate prior step; :build does not install pods; serialize across worktrees
yarn tests:ios:build                                    # compiles only; does not run tests
yarn tests:e2e:check --platform=ios                     # host-clear
yarn tests:emulator:start                               # long-running; not the CI-only -ci script
yarn tests:packager:jet                                 # long-running; status body contains packager-status:running
# services-ready (that status check after the build), then:
yarn tests:ios:test-cover                               # does not build
yarn tests:e2e:release [--devices]                      # optional
```

Android and macOS keep slot env, then packager, emulator, `:build`, and `:test-cover`. macOS `pod:install` stays a separate prior step before `yarn tests:macos:build`. That block is not the iOS order.

```bash
# Android or macOS
eval "$(yarn tests:e2e:clear-slot-env)"                 # serial only: drop leftover export-slot-env
eval "$(yarn tests:e2e:export-slot-env <platform> N)"   # android or macos; omit for serial defaults
yarn tests:e2e:check                                    # optional; default = serial-only; slotted = env from the line above
yarn tests:packager:jet                                 # macos: yarn tests:macos:packager:jet
yarn tests:emulator:start
yarn tests:macos:pod:install                            # macOS, when needed — serialize across worktrees (shared CocoaPods CDN)
yarn tests:<platform>:build                             # compiles only; does not invoke pod install
yarn tests:<platform>:test-cover
yarn tests:e2e:release [--devices]                      # optional
```

No second lifecycle (no host flock, no Metro-after-build, no slotted packager/test-cover yarn aliases, no `clean-slot-build-artifacts`). Collision control is **slot identity + check/release**. Mellifera leases slots; Tart may host a slot VM — [layers](../e2e-parallel-design.md#rnfb-mellifera-tart-layers).

<a id="e2e-slot-index"></a>

**Slot index (`N`):** decimal integer **0..effective max**, where effective max is **min(configured `E2E_SLOTTED_MAX`, hard 7)**. The same guard applies to `yarn tests:e2e:export-slot-env` (and apply) and to canonical `yarn tests:e2e:check --slot=N` / `release --slot=N`. Invalid or out-of-range fails **before any export, probe, or release action** (`eval "$(…)"` cannot apply a partial env). Lowering `E2E_SLOTTED_MAX` is honored; raising it cannot exceed Detox slot **7**. Preferred lifecycle selector remains `eval "$(yarn tests:e2e:export-slot-env …)"` then check/release.

**`--all-slots` sweeps** (ports, Android AVDs, exact iOS neutral bases, macOS `.sN`, check/release) use that same effective max. The release sweep is the [manual machine wipe](preflight-host-clear.md#manual-machine-wipe).

**Setup count:** `yarn tests:e2e:setup-android-avds [count]` / `yarn tests:e2e:setup-ios-sims [count]` accept a strict decimal integer **1..8** (default **1**). `count=8` provisions indices **0..7**. Invalid values and **9+** fail **before any inventory or device command**. Setup count is the hard Detox inventory bound, independent of a lowered sweep ceiling.
