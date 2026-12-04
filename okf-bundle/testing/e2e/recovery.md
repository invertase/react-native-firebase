---
type: Reference
title: 'E2e: recovery and diagnosis'
description: 'Pre-flight recovery, packager start and reset-cache, stalled run detection, interrupted runs, and diagnosing hangs.'
tags: [testing, e2e, recovery]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: recovery and diagnosis

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

<a id="pre-flight-recovery"></a>

**Pre-flight recovery (serial)** — when probes fail **after** [Android app reset](preflight-host-clear.md#android-app-reset-blocking), abort, kill, or `EADDRINUSE` on the Jet port. Canonical recovery uses the env-aware scripts below. `EADDRINUSE` on **`:8081`** (or a slotted Metro port) during packager restart is a different path — [packager reset-cache](#packager-reset-cache-eaddrinuse) (this block does **not** free Metro).

```bash
yarn tests:e2e:release
# If AVD/sim must go down too:
yarn tests:e2e:release --devices
yarn tests:e2e:check   # must exit 0
```

If release reports `owner=unrecorded`, another owner holds the identity: move to the free slot that check names. Do not reach for the [manual machine wipe](preflight-host-clear.md#manual-machine-wipe) unless the user directs it.

**Functions build lock.** `yarn tests:emulator:start` takes `.github/workflows/scripts/functions/.build.lock.d` while the functions package builds. A killed start used to leave that directory behind, and the next start waited 300s. A lock whose holder pid is gone is removed automatically. `yarn tests:e2e:release` does not clear it. If a start still fails with `timed out waiting for functions build lock` and no emulator start is running:

```bash
rm -rf .github/workflows/scripts/functions/.build.lock.d
```

Do **not** use `boot-simulator.sh` or `simctl shutdown all` as routine prep ([what not to do](rules.md#what-not-to-do)).

<a id="packager-start"></a>

**Packager start** — `yarn tests:packager:jet` / `jet-reset-cache` (and macOS variants). Honor `RCT_METRO_PORT`. Kill this checkout's **recorded** listener on that port (SIGTERM then SIGKILL — [run record](preflight-host-clear.md#run-record)), then start clean and record the new Metro. If a listener this checkout did not record still holds the port, fail fast naming its pid and the slot override — another worktree's live Metro is never killed. On a host with other RNFB worktrees, load the [slot env](environment.md#slot-lifecycle) before the first packager/emulator start. Metro's `TMPDIR` (its cache) is per listen port: `${RNFB_METRO_CACHE_ROOT:-$HOME/.metro}/rnfb-${RCT_METRO_PORT}`. The Metro log defaults to the caller's `${TMPDIR:-/tmp}/rnfb-metro-${RCT_METRO_PORT}.log` (`RNFB_METRO_LOG` overrides), read before `TMPDIR` is repointed at the cache. Wait until `http://127.0.0.1:${RCT_METRO_PORT}/status` contains `packager-status:running` (long documented timeout), then succeed or **fail** — no hidden restart inside `:test-cover`. Before start, **conditionally** `watchman watch-del` for **this Metro project root** (skip when a sibling Metro already owns that root — see below), then always `watch-project` the allowlist trees Metro would reload — not the whole monorepo plus native `*/build`. Never `watch-del` the repo root. Hard Watchman reset when alone, or with `RNFB_METRO_FORCE_WATCHMAN_RESET=1` when no sibling must survive.

**Slotted dual `tests/` packagers:** `yarn test:full --slot N` (and manual android∥ios) starts **two** `yarn tests:packager:jet` processes against the same `tests/` root on distinct `RCT_METRO_PORT` values, plus macOS on `tests-macos/` — **three** Metros total. After killing **this** port only, `scripts/e2e/start-packager.sh` **skips** `watchman watch-del` when a sibling Metro already owns `$METRO_ROOT`: a live process with Metro/react-native cmdline and cwd equal to that root (LISTEN not required — covers cold dual-start before either port binds). Emulator listeners (qemu/netsimd) with cwd under `tests/` do **not** count. Always runs the `watch-project` allowlist; never `watch-del` the repo root. Force a hard reset only with `RNFB_METRO_FORCE_WATCHMAN_RESET=1` when no sibling must survive. Same-platform parallel still needs separate worktrees ([parallel topology](environment.md#parallel-e2e-topology)).

<a id="packager-reset-cache-eaddrinuse"></a>

**Packager restart (`jet-reset-cache`)** — same kill-then-start as above (port from env, default `:8081`). Matching packager only — iOS/Android (`tests/`) vs macOS (`tests-macos/`); not interchangeable.

```bash
yarn tests:packager:jet-reset-cache
# yarn tests:macos:packager:jet-reset-cache
```

### Stalled run detection

See also [startup fail-fast poll](startup-fail-fast.md#startup-fail-fast-poll) (check immediately for launch-fail markers; do not wait this 5-minute window first).

Completion = shell exit code + log markers — not open-ended log tailing.

| Platform | Early markers (≈2–3 min) | Done |
| --- | --- | --- |
| **macOS** | `Jet client connected` | Jest `N passing` / `N failing`, preferably **and** `[jet-coverage] merged … before NYC shutdown` |
| **iOS/Android** | Detox launch done, `Jet client connected` | Same |

`✨ Tests Complete ✨` is **optional** if present — it is not always emitted on local macOS runs; treat it as a bonus signal, never a required one.

**If stalled** — no new markers for **5 minutes**, or past tier budget (~15m macOS, ~45–60m iOS/Android) without a Jest summary (`N passing`/`N failing`) or `[jet-coverage] merged … before NYC shutdown`: treat as [interrupted run](#interrupted-run-abort-killed-terminal-eaddrinuse-on-8090). Do not gate the stall decision on emoji `Tests Complete` alone. Run [pre-flight recovery](#pre-flight-recovery), confirm [host-clear probes](preflight-host-clear.md#host-clear-probes) and [services ready](preflight.md#2-services-ready), retry. Do not keep watching flat tee output. Launch-time failures are [startup fail-fast poll](startup-fail-fast.md#startup-fail-fast-poll), not this window.

Android `:test-cover` that **FAIL**s then Jest `did not exit` is a hang, not a stall to wait out — kill hung yarn/jest/detox PIDs, then [Android Detox launch ANR](platform-troubleshooting.md#android-detox-launch-anr-abi-mismatch) if logcat showed ANR / ABI mismatch, otherwise [interrupted run](#interrupted-run-abort-killed-terminal-eaddrinuse-on-8090).

- macOS bundle/Metro hangs → [ci-workflows/other.md § bundle load hang](../../ci-workflows/other.md#ci-failure-bundle-load-hang--could-not-connect-to-development-server)
- iOS Metro at launch → [ci-workflows/ios.md § Metro unresponsive](../../ci-workflows/ios.md)

Do not poll `pgrep`, process names, or `:8090` for _completion_ ([above](run-loop.md#how-a-platform-run-is-structured-androidios)). Stall detection uses **missing progress markers**, not exit polling.

### Interrupted run (abort, killed terminal, EADDRINUSE on :8090)

**Serial recovery.** Check the log before recovering. After a STOP/abort or a Shell tool interruption that leaves the exit status unknown, read the `/tmp/rnfb-e2e-<platform>.log` footer **first** — before `pkill`, [pre-flight recovery](#pre-flight-recovery), or any other kill/recovery step:

```bash
rg '^\s*\d+ (passing|failing)' /tmp/rnfb-e2e-<platform>.log | tail -2
rg 'jet-coverage.*merged .* before NYC' /tmp/rnfb-e2e-<platform>.log | tail -1
```

- **Done footers present** (Jest `N passing`/`N failing`, preferably with `[jet-coverage] merged … before NYC shutdown`) → treat the run as **complete**. Record pass/fail from the log; report exit as `unknown (tool aborted); log footer green|red` — do not conclude failure or incomplete just because the Shell tool gave no exit status.
- **Log shows incomplete or stalled** (no done footers, matches [stalled run detection](#stalled-run-detection)) → only then run [pre-flight recovery](#pre-flight-recovery), confirm [host-clear probes](preflight-host-clear.md#host-clear-probes) pass, then rerun from repo root: `yarn tests:<platform>:build && yarn tests:<platform>:test-cover` (foreground; tee if logging). Keep one `:test-cover` active at a time on a host.

<a id="macos-done-but-tee-pipe-still-blocked"></a>

#### macOS: done footer green but `tee`/shell never returns

**Failure mode (fixed):** the Jest summary and `[jet-coverage] merged … before NYC shutdown` footer print, but the foreground `| tee /tmp/rnfb-e2e-macos*.log` shell never exits — Agent Shell looks idle/hung forever. Root cause was spawning `io.invertase.testing` with `stdio: ['ignore', 'inherit', 'inherit']`: the app inherited the write end of the tee pipe, so the pipe never saw EOF even after the suite finished. Fixed by detaching macOS app stdio (`stdio: ['ignore', 'ignore', 'ignore']`) and hardening `killMacOsTestApp()` (soft kill → wait → SIGKILL → verify, on the pids this run spawned and recorded only) in [`tests-macos/.jetrc.js`](../../../tests-macos/.jetrc.js).

If this recurs: `yarn tests:e2e:release --only macos-app` in the run's slot env stops the recorded app pid so the tee pipe can close (`pgrep -x "$RNFB_MACOS_PRODUCT_NAME"` shows whether it is still alive); the anchored log footer ([done footers](#stalled-run-detection)) is still the authoritative completion signal, not the shell exit code alone. The recommended tee command (`yarn tests:macos:test-cover 2>&1 | tee /tmp/rnfb-e2e-macos.log` — [running one iteration](run-loop.md#running-one-iteration)) is unchanged by this fix.

`:test-cover` FAIL followed by Jest `did not exit` will **not** self-exit — kill the hung yarn/jest/detox PIDs, then recover. If Android logcat showed ANR / `Package uses different ABI(s) than its instrumentation`, use [Android Detox launch ANR](platform-troubleshooting.md#android-detox-launch-anr-abi-mismatch) (not gray-screen snapshot wipe alone). Packager `EADDRINUSE` on `:8081` is [packager reset-cache](#packager-reset-cache-eaddrinuse), not this `:8090` block.

## Diagnosing hangs

**Local stalls** — see [stalled run detection](#stalled-run-detection) first (Metro `/status`, `Jet client connected` markers).

**Native / device logs** (remove instrumentation before merge):

- **macOS** — `log show --predicate 'process == "io.invertase.testing"' --last 10m --style compact`; filter `com.facebook.react.log:javascript` for bundle errors. **Blank window / Jet never connects:** often `Native module NativeRNFBTurboApp is not registered` — [NewArch-AD-2](../../new-architecture/decisions/codegen-and-toolchain.md#newarch-ad-2--naming-nativernfbturbo--accepted) (web/macOS registry must include turbo keys). Other bundle errors → [other.md](../../ci-workflows/other.md)
- **iOS** — `xcrun simctl spawn booted log stream --level debug --style compact --predicate 'process == "testing"'`; silent hangs: `sample <pid>` on `testing`. Metro redbox **`Requiring unknown module "undefined"`** → [TurboModule stale toolchain](platform-troubleshooting.md#turbomodule-stale-toolchain-blocking).
- **Android** — `adb logcat` (filter your tags)

**Crashlytics on-disk report inspection (iOS / Android):**

- **iOS** — pending reports live under the app container's `Library/Caches/com.crashlytics.data/<bundle>/v5/reports/active/<execId>/` (`custom_exception_{a,b}.clsrecord`, `user_incremental_kv.clsrecord`). String fields such as the exception `reason` are **hex-encoded**, so a plain-text grep for the error message gives false negatives — hex-decode, or also match the hex form (e.g. `printf '%s' "$MSG" | xxd -p | tr -d '\n'`). The SDK processes and removes `active/` reports on the next app launch, so inspect before relaunching.
- **Android** — pending events are **plain JSON** at `files/.crashlytics.v3/<process>/open-sessions/<sessionId>/event<10 digits>`, with custom keys in that session's `keys` file. The next launch — including a background restart by datatransport `JobInfoSchedulerService` — can finalize sessions into `reports/`, so inspect before any relaunch and diff the whole `.crashlytics.v3/` tree rather than one path.
- **Android `run-as` access** — `adb shell run-as com.invertase.testing` needs a debuggable APK. Making the `tests/android` release build debuggable (to keep the embedded JS bundle without Metro) flips `BuildConfig.DEBUG`, which enables React Native developer support and makes the app expect Metro; also override `getUseDeveloperSupport()` → `false` in `tests/android` `MainApplication`. Both changes are local-only and never committed. Physical-device runs: [agent command policy § physical-device runs](../commands/core.md#physical-device-runs).

**Benign noise:** iOS Detox `EXEC_FAIL "xcrun simctl terminate … io.invertase.testing" … found nothing to terminate` — app wasn't running; ignore.

**Cloud API pressure** — Installations / Remote Config failures with FIS 503 or “Too many server requests” are live-project quota on **any** platform, not emulator issues. See [Firebase testing project — CI triage](../firebase-testing-project.md#ci-triage-cloud-api-quota-pressure).
