---
type: Reference
title: 'E2e: pre-flight step 1, host clear'
description: 'Host-clear table, Android app reset, host-clear probes, run record, and manual machine wipe.'
tags: [testing, e2e, pre-flight]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: pre-flight step 1, host clear

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

#### 1. Host clear

No in-flight test run on the target platform:

| Platform | Clear when |
| --- | --- |
| **Android** | [Android app reset](#android-app-reset-blocking) + `yarn tests:e2e:check --platform=android` pass |
| **iOS** | `yarn tests:e2e:check --platform=ios` passes — the identity's own simulator (`iPhone 17` serial, or the slot base) is not booted and no stray listener is on `:8090`. Other booted simulators are reported as INFO and do not fail the check. Detox boots `iPhone 17` from `tests/.detoxrc.js`; do not pre-boot or leave it running. The `test-expo` / `test-rn-bare` `ios:launch-smoke` scripts boot their simulator (default `iPhone 18 Pro`) and do not shut it down; it is never recorded, so release leaves it alone, and it does not block this check (it is not the identity's device). Shutting it down is a human-operator step. Plain [host-clear probes](#host-clear-probes) without `--platform=ios` intentionally do **not** fail on an unrelated booted simulator — see [global device scoping](slotted-parallel.md#global-device-scoping). |
| **macOS** | [Host-clear probes](#host-clear-probes) pass (no macOS test app process — default `io.invertase.testing`, or `RNFB_MACOS_PRODUCT_NAME` when set) |

Also wait for any visible unfinished `yarn tests:*:test-cover`.

A Jet port that accepts loopback connections but has no listener `lsof` can attribute to this user (likely another user's server, such as a root service in a cloud guest image) is BUSY with `owner=unrecorded` in `yarn tests:e2e:check`; release cannot stop it, so free the port from its owner or use a free slot. `tests/e2e/firebase.test.js` likewise fails its pre-spawn Android Jet host-clear and its retry drain after about 2 s of such accepts, instead of waiting 30 s for the port to close. Neither treats a missing or unresponsive `lsof` as a foreign listener.

<a id="android-app-reset-blocking"></a>

**Android app reset (blocking)** — run **before every** Android `:test-cover`, not only after a failed run:

```bash
ANDROID_SERIAL="${ANDROID_SERIAL:-emulator-5554}"
adb -s "$ANDROID_SERIAL" shell am force-stop com.invertase.testing
adb -s "$ANDROID_SERIAL" shell am force-stop com.invertase.testing.test
# Or via generic release (also clears Jet/Metro per env):
# yarn tests:e2e:release --only android-apps,jet
```

The main app (`com.invertase.testing`) can sit on **“waiting for jet to start tests…”** while the [host-clear probe](#host-clear-probes) still passes (it only checks `com.invertase.testing.test`). A stale main app then connects as a **second Jet client** after Detox launches a fresh run → `Received a message from the client, but server wasn't running` and no Mocha summary. Force-stop **both** packages, then re-run the probe.

On **darwin** hosts, also clear the macOS test app before Android `:test-cover` when they share a Jet port (serial default `:8090`, or the same `JET_REMOTE_PORT` / platform Jet in slotted runs). Alternating macOS and Android without killing the macOS app leaves a stale macOS Jet client → duplicate clients and `server wasn't running`.

```bash
MACOS_APP="${RNFB_MACOS_PRODUCT_NAME:-io.invertase.testing}"
! pgrep -x "$MACOS_APP" >/dev/null 2>&1
# or: yarn tests:e2e:release --only macos-app,jet
# Release stops only the macOS app pid this checkout's run recorded (never killall by name).
```

(`firebase.test.js` runs this automatically via `ensureAndroidJetHostClear` before spawning Android Jet; use the probe manually when prepping from the runbook.)

<a id="host-clear-probes"></a>

**Host-clear probes** — `yarn tests:e2e:check` / `yarn tests:e2e:release` (scripts under `scripts/e2e/`). They resolve [configurable e2e environment](environment.md#configurable-e2e-environment) first, else **serial defaults only**. **Exit 0 = clear.** Mellifera does **not** feed these commands a JSON file — it exports the same `RNFB_*` env, then calls these yarn targets ([e2e parallel design § layers](../e2e-parallel-design.md#rnfb-mellifera-tart-layers)).

`yarn tests:e2e:check` **default** reports Jet + apps + simulators — not Metro/emulator ports (those are [services ready](preflight.md#2-services-ready)). Pass `--services` to treat Metro/emulator as BUSY. `--platform=android|ios|macos` scopes devices ([global device scoping](slotted-parallel.md#global-device-scoping)). Android host-clear also reports **stray `emulator-*` serials** (console ports outside serial **5554** and slotted **5556+2n**, e.g. Detox FreePortFinder **10000–20000** guests `emulator-16xxx`). A stray this checkout's run recorded, or that a recorded process spawned, is BUSY, and default `yarn tests:e2e:release --devices` frees it. A stray whose qemu runs from this checkout on **this identity's AVD** (`owner=this-checkout-unrecorded`, any port including FreePortFinder) is also BUSY — same as an allocated-serial cold-boot respawn — and default `--devices` stops it. Any other stray is INFO with its owner, qemu cwd and AVD: strays are host-global, so another owner's stray would otherwise fail every identity's check, and no slot move clears it. A stray on another identity's AVD that traces to this checkout stays INFO — stop it from the shell that started it, or manually with `yarn tests:e2e:release --include-unrecorded --devices --only android-emulator` in that identity's env. Only the manual `--all-slots` wipe stops another owner's stray.

**Default (no args, no slot env):** serial ports/devices only. Do **not** wipe leftover `TestingAVD-N` / slot sims / slotted `12xxx` ports. Preferred slot scope is `eval "$(yarn tests:e2e:export-slot-env …)"` then check/release; direct `--slot=N` uses the same **0..effective max** guard and fails before probes or release. iOS device scope targets the exact neutral base name — [iOS slot simulators](slot-devices.md#ios-slot-simulators).

<a id="run-record"></a>

**Run record (release scope).** An e2e run may only perturb what it started and works with. Each start records what it owns under `.e2e-run/<slot-N|serial>/` (override the base with `RNFB_E2E_RUN_RECORD_DIR`; git-ignored): Metro (`yarn tests:packager:*`), the Firebase emulator suite (`yarn tests:emulator:start`), the Jet listeners and macOS app (`:test-cover`), and the Android emulator / iOS simulator **instance** the run booted or worked with. Pids are recorded at spawn (Metro, the emulator suite, and Jet; on macOS, Jet records itself from `tests-macos/.jetrc.js` `before()`, before it opens its ports), so an interrupted start is still freed. Pid entries carry the process start time (`/proc` on Linux, `ps lstart` in `LC_ALL=C TZ=UTC` elsewhere) and are named per process instance, so a reused pid never counts. A listener counts as owned when it, or an ancestor, is a recorded pid. Device entries carry an instance token — the qemu pid + start time (Android, serial taken from qemu `-port`) or the `launchd_sim` pid + start time (iOS) — recorded at test start, after every harness reboot (the Android cold boot and iOS simulator reboot in both the `launchApp` retry and the Jet-attempt retry, even when the reboot throws), and when Detox setup booted the device but the test never started. The harness cold boot stops only this run's emulator — its recorded instance, or the qemu on its own console port that traces to this checkout, with `emu kill` sent only when one was selected and `emu avd name` matches — never by AVD name, so another owner's `-read-only` emulator on the same AVD (even on this console port) keeps running; it re-records only this checkout's qemu on the serial it spawned. An unrecorded emulator on the identity's AVD that traces to this checkout (`owner=this-checkout-unrecorded`, e.g. Detox/harness cold-boot respawn after the recorded qemu died) is BUSY, and default `yarn tests:e2e:release --devices` stops it — otherwise release/check could report CLEAR while `TestingAVD-N` / the slot serial stayed up. Another owner's emulator on the identity's own serial is BUSY instead (this run's Detox would attach to it), with its owner, cwd and the first free slot. Release leaves that foreign instance running and therefore exits non-zero; move the run to the named slot. Release acts on a recorded device only while that exact instance is alive; a device another owner has since rebooted is left alone, and the entry is pruned once its instance is gone.

**Kill policy:** default `yarn tests:e2e:release` frees **recorded resources** — SIGTERM then SIGKILL of recorded listener PIDs on in-scope ports, `kill` of the recorded macOS app pid (never `killall` by name), `simctl shutdown <udid>` of the recorded simulator instance, and with `--devices` `adb -s <serial> emu kill` (only once `emu avd name` matches) plus a signal to the recorded qemu pid, a qemu a recorded process spawned, or this checkout's unrecorded qemu on the identity's AVD (`owner=this-checkout-unrecorded`, cwd in this repo — cold-boot respawns). It never stops the shared adb server. Anything else on the identity's ports is another owner's: release prints `owner=… left running`, the holder's command and cwd, and exits non-zero if the port stays busy. No process-group / starter-shell assumptions. CI launch-smoke scripts (`test-expo` / `test-rn-bare` `ios:launch-smoke`) follow the same rule: they fail fast if their Metro port is held and stop only the Metro tree they spawned; `simulator-logging.sh` restarts only its own UDID's log streams unless on a single-tenant runner (`CI=true` or `RNFB_SIM_UI_RESET=1`).

**Fail fast, never take over:** `yarn tests:e2e:check` annotates each busy port, app, and device with an owner. `owner=this-checkout` is recorded (release frees it). `owner=this-checkout-unrecorded` runs from this checkout but no run recorded it; for Metro/Jet/macOS/apps/non-identity devices check prints the exact manual command, e.g. `yarn tests:e2e:release --include-unrecorded --only metro`. For this identity's AVD qemu (any port), the BUSY line names default `yarn tests:e2e:release --devices` instead — that path does not need `--include-unrecorded`. `owner=unrecorded` is another owner: check names the first free slot (ports, `TestingAVD-N` qemu and slot simulator all idle) and the override `eval "$(yarn tests:e2e:export-slot-env <platform> N)"`. Move the run there, or free the holder from its owner. Scripts never pick a slot for you and never kill another owner. Harness fail-fast messages (Metro, Jet, macOS app) show the same owner, cwd, and hint.

**One-time upgrade note.** Processes started before the run record existed (a Metro, emulator suite, or booted device from an older checkout of this branch) are unrecorded, so the first check after upgrading can report them `owner=this-checkout-unrecorded` (an emulator by its qemu cwd, which is under `tests/` when Detox booted it). An unrecorded qemu on **this identity's AVD** (allocated serial or FreePortFinder stray) is BUSY and default `yarn tests:e2e:release --devices` stops it; an unrecorded stray on another identity's AVD stays INFO. A simulator's `launchd_sim` is a child of launchd running from `/`, so an unrecorded simulator cannot be traced to a checkout and shows `owner=unrecorded`; shut it down yourself if it is yours (`xcrun simctl shutdown <udid>`). For ports/apps still needing the manual flag, run the printed `yarn tests:e2e:release --include-unrecorded --only <category>` once in that identity's env; later runs record what they start.

<a id="manual-machine-wipe"></a>

**Manual machine wipe (explicit user direction only).** General scripts, `yarn test:full`, Mellifera, and CI never pass these flags:

| Flag | Scope |
| --- | --- |
| `--include-unrecorded` | Also kill unrecorded holders on **this identity's** ports and the macOS app by name, and force-stop the test apps on the configured serial when that emulator traces to this checkout. With `--devices`, default release already stops this checkout's unrecorded emulator on the identity's AVD; this flag still covers that path plus other unrecorded device holders and the identity's simulator when it traces to this checkout. Another owner's device and its apps are reported and left running. |
| `--all-slots` (implies the above) | Whole machine through **effective max** (default/cap **7**; [slot index](environment.md#e2e-slot-index)): every slot's ports, `TestingAVD-N`, slot sims, macOS `.sN`, plus stray `emulator-*` serials. It kills other owners' live runs, so only use it when the user says the machine is theirs. |

```bash
yarn tests:e2e:check
yarn tests:e2e:check --services
yarn tests:e2e:check --platform=ios
yarn tests:e2e:release
# yarn tests:e2e:release --only jet,android-apps
# yarn tests:e2e:release --devices
# Manual, explicit user direction only (kills every owner):
# yarn tests:e2e:release --all-slots --devices
```

Manual one-liners (defaults only — use when debugging without the scripts):

```bash
JET_PORT="${JET_REMOTE_PORT:-${RNFB_ANDROID_JET_PORT:-${RNFB_IOS_JET_PORT:-${RNFB_MACOS_JET_PORT:-8090}}}}"
test -z "$(lsof -nP -iTCP:${JET_PORT} -sTCP:LISTEN -t 2>/dev/null || true)"
ANDROID_SERIAL="${ANDROID_SERIAL:-emulator-5554}"
! adb -s "$ANDROID_SERIAL" shell pidof com.invertase.testing.test >/dev/null 2>&1
! pgrep -x "${RNFB_MACOS_PRODUCT_NAME:-io.invertase.testing}" >/dev/null 2>&1
```
