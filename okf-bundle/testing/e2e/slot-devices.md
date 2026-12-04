---
type: Reference
title: 'E2e: iOS slot simulators and macOS process identity'
description: 'Exact neutral iOS slot simulator contract, legacy migration (human operator only), and macOS process identity.'
tags: [testing, e2e, ios, macos, slots]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: iOS slot simulators and macOS process identity

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

<a id="ios-slot-simulators"></a>

#### iOS slot simulators (exact neutral base or fail)

Slotted iOS devices use a **repo-neutral base name**: **`RN E2E iOS slot-N`**, with `N` a [slot index](environment.md#e2e-slot-index). [`tests/.detoxrc.js`](../../../tests/.detoxrc.js) `ios.sim.debug.slotN` sets `device.name` to that **base**. The name is deliberately not RNFB-specific so one Mac can host other React Native e2e stacks — Detox or Appium — on the same slot devices; on such a host RNFB's reserved index is **slot 3** (the `yarn test:full --slot 3` example above). Serial unslotted iOS stays **`iPhone 17`** and Android stays `TestingAVD` / `TestingAVD-N`.

| Surface | Name / owner |
| --- | --- |
| `.detoxrc` `device.name` for `ios.sim.debug.slotN` | `RN E2E iOS slot-N` — the **base** |
| `yarn tests:e2e:setup-ios-sims` | create/reuse of the **base** only |
| Device that runs slotted iOS | exact **`RN E2E iOS slot-N`** base |
| `RNFB_IOS_SIMULATOR` from `export-slot-env` | the exact base used by Detox, check, and release |
| Serial `ios.sim.debug` | stock Detox allocates **`iPhone 17`**, on `RNFB_IOS_SIM_RUNTIME` when set; CI pins the booted UDID instead ([ios.md § simulator reliability](../../ci-workflows/ios.md#simulator-reliability)) |

**Stock Detox is not sufficient for this contract.** Detox 20.51.0 reuses a free matching base, but when every match is registry-taken it calls `AppleSimUtils.create()` and creates a suffixed simulator. [`tests/patches/detox+20.51.0.patch`](../../../tests/patches/detox+20.51.0.patch) (`patch-package` via `tests` `prepare`) preserves free exact-base reuse for `RN E2E iOS slot-0`…`slot-7`, but fails before creation when the base is taken. The error directs the operator to confirm Mellifera/manual ownership, release the owner, and inspect the Detox device registry only when no owner is active. Serial `iPhone 17` and unrelated simulator configurations keep stock allocation behavior. Apply the patch with root `yarn` — [install / patch / fmt gate](../commands/native-build-gate.md#install-patch-fmt-gate-blocking). This is **not** the Yarn Berry Detox patch under `.yarn/patches/` ([detox-patches.md](../../ci-workflows/detox-patches.md)).

**Setup is create/reuse-only.** `yarn tests:e2e:setup-ios-sims [count]` creates a missing base and reports an existing one as `exists`. It never deletes, renames, erases, shuts down, or re-creates a device.

**An occupied base is a hard ownership conflict.** Detox must not escape a Mellifera/manual slot lease by creating another simulator. Release the owning run, or resolve a stale registry entry only after confirming no owner is active.

**Check/release are exact-name scoped.** After [export](environment.md#e2e-slot-index) (or a range-validated `--slot=N`), `yarn tests:e2e:check` reports BUSY when the selected slot's exact base is booted; `yarn tests:e2e:release --devices` issues `simctl shutdown <udid>` for the simulator that slot's run [recorded](preflight-host-clear.md#run-record) (shutdown only — release never deletes a simulator). Matching is whole-name, so `slot-1` never picks up `slot-10` or any suffixed name. The manual `--include-unrecorded` shuts down the exact base only when it traces to this checkout, which in practice means recorded: an unrecorded simulator's `launchd_sim` runs from `/`, so it is left running — shut it down with `xcrun simctl shutdown <udid>`. Only `--all-slots` shuts down by name, every exact base through **effective max** plus serial `iPhone 17` ([manual machine wipe](preflight-host-clear.md#manual-machine-wipe)).

<a id="ios-slot-simulator-migration"></a>

##### Migrating a host off legacy `RNFB E2E iOS slot-N` (human operator only)

Hosts provisioned before the neutral base still hold `RNFB E2E iOS slot-N` devices (and their `-Detox` clones). Nothing in the runbook selects them, so they are inert; the only reason to remove them is reclaiming disk on a host that is about to run a slotted iOS wave.

This is a **human-operator** procedure. Agents must not run it — `xcrun simctl delete` is not in the [agent command registry](../agent-command-policy.md#canonical-registry), and unregistered direct `simctl` device commands are [forbidden](../agent-command-policy.md#forbidden-always). An agent that needs the migration asks the operator to run it.

For the **one** slot `N` being migrated (shown for `N=3`):

```bash
xcrun simctl delete 'RNFB E2E iOS slot-3'         # exact legacy base
xcrun simctl delete 'RNFB E2E iOS slot-3-Detox'   # exact legacy Detox clone
yarn tests:e2e:setup-ios-sims 4                   # recreate neutral bases 0..3 (create/reuse-only)
```

| Safety rule | Why |
| --- | --- |
| Delete **only** the two exact legacy names for the selected `N` | A broader match can destroy a device another worktree, repo, or operator is mid-run on |
| Never prefix/glob delete (`RNFB E2E iOS*`), `simctl delete all`, `simctl delete unavailable`, or `simctl shutdown all` | Not scoped to this migration; also [what not to do](rules.md#what-not-to-do) |
| Never delete a neutral `RN E2E iOS slot-N` base | It is the live slot device, shared with any other e2e stack on this host |
| Never delete, rename, or erase serial **`iPhone 17`** | Serial unslotted e2e and CI depend on it |
| Recreate only via `yarn tests:e2e:setup-ios-sims` | A hand-rolled `simctl create` can pick a different device type or runtime than the setup script resolves |

<a id="macos-process-identity-concurrency"></a>

#### macOS process identity (concurrency)

| Surface | Default | Concurrent macOS |
| --- | --- | --- |
| **Process / `PRODUCT_NAME`** | `io.invertase.testing` | Set `RNFB_MACOS_PRODUCT_NAME` (e.g. `io.invertase.testing.s1`) — required for isolation |
| App path | `…/${PRODUCT_NAME}.app/Contents/MacOS/${PRODUCT_NAME}` | Follows product name |
| `CFBundleIdentifier` | `org.reactjs.native.io-invertase-testing` | `RNFB_MACOS_BUNDLE_IDENTIFIER` or derived `org.reactjs.native.${PRODUCT_NAME with dots→hyphens}` |
| Metro `app=` query | matches bundle ID | [`tests-macos/.jetrc.js`](../../../tests-macos/.jetrc.js) reads the same env |
| Firebase / GoogleService | **None on macOS target** | No cloud re-registration for JS/Other e2e |

`yarn tests:macos:build` exports `RNFB_MACOS_PRODUCT_NAME_SUFFIX` into the xcodebuild environment (pbxproj expansion only). Check uses `RNFB_MACOS_PRODUCT_NAME` for `pgrep`; release and the Jet harness stop only the app pid the run spawned and [recorded](preflight-host-clear.md#run-record) under that name (`killall` by name is only in the manual `--include-unrecorded` path). Same-platform parallel still needs **one worktree per macOS instance** ([parallel topology](environment.md#parallel-e2e-topology)). Mild residual: shared `io.invertase.firebase` preferences suite across apps.
