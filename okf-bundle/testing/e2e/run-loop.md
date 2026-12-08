---
type: Reference
title: 'E2e: running one iteration'
description: 'Serialized e2e loops, how a platform run is structured, test-runner host orchestration log triage, and running one iteration.'
tags: [testing, e2e]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: running one iteration

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Serialized e2e loops (shared dev host)

Use [validation tiers](gates.md#e2e-validation-tiers-unit-focused--area-focused--full): **unit-focused**, **area-focused**, **full**. Match tier to [work type](../authoring/loop.md#work-types). **Serial default:** one unslotted `:test-cover` from clean [pre-flight](preflight.md#pre-flight-is-the-host-clear-to-start). Slotted cross-platform concurrency: [parallel e2e topology](environment.md#parallel-e2e-topology). Log long output; upstream gets exit code + short summary.

**Policy:** [OKF documentation and commit policy](../../documentation-policy.md) — public vs ephemeral vs private; [Efficiency](../../documentation-policy.md#efficiency). **Terms:** [iteration vocabulary](../iteration-vocabulary.md).

### How a platform run is structured (Android/iOS)

**Internal only — do not invoke sub-commands.** Wait on the single repo-root `:test-cover` command; Detox/Jest and the test runner start automatically.

```text
yarn tests:android:test-cover   # only command you run
  └─ (internal) detox → jest → firebase.test.js → test runner on :8090 → app
```

macOS: `yarn tests:macos:test-cover` only — same `:8090` transport, no Detox.

**Do not poll `pgrep`, `detox`, process names, or `:8090` for completion.** They match stale wrappers, orphans, zombies, and contention. Tee-log [startup fail-fast](startup-fail-fast.md#startup-fail-fast-poll) is required — that is log-marker polling, not process polling.

<a id="jet-host-orchestration-ports-and-launch-gate"></a>
<a id="test-runner-host-orchestration-log-triage-only"></a>

#### Test-runner host orchestration (log triage only)

**No commands to run from this section** — for interpreting `:test-cover` logs and CI artifacts only. Patch workflow: [detox-patches.md](../../ci-workflows/detox-patches.md#updating-the-jet-patch-headless). CI triage: [iOS orchestration](../../ci-workflows/ios/orchestration-launch.md#e2e-test-app-orchestration-detox--jet).

| Port | Protocol | Role |
| --- | --- | --- |
| **8090** (default `JET_REMOTE_PORT`) | WebSocket (`mocha-remote-*`) | App ↔ host test transport; drives Mocha in the app |
| **8091** (default `JET_REMOTE_PORT + 1`, override `RNFB_JET_CONTROL_PORT`) | HTTP POST only | Host ↔ test-runner **control plane** — not used by the app |

**Why two ports** — Port 8090 is a WebSocket server (`ws` library). Plain HTTP `POST` to that socket (e.g. `/launch-ready`) gets **426 Upgrade Required** and can crash the runner with `ERR_HTTP_HEADERS_SENT` if a control handler shares the same HTTP stack. Control endpoints therefore live on a **separate** small HTTP server (`startControlHttpServer` in the test-runner patch).

**Launch gate (orchestration race fix)** — `firebase.test.js` starts the test runner with `RNFB_JET_DEFER_RUN=1`. It listens on 8090 and **defers** `server.run()` until the host signals launch success:

1. On Android, host force-stops both test packages and clears any stray **8090** listener before spawning Jet.
2. Host waits for TCP **8090**, then Metro (debug) if needed, then `launchAppWithRetry`.
3. Host `POST`s **`/orchestrate-state`** (`{ "phase": "launch-pending" | "launch-ok" | … }`) to the control port (best-effort diagnostics).
4. After `launchApp` succeeds, host `POST`s **`/launch-ready`** → test runner calls `server.run()` and the app may receive the mocha-remote `run` action.
5. Mocha tests must not start during a stuck or retried `launchApp`; on inner launch retry the host may kill and respawn the test runner before `terminateApp`/simulator reboot.
6. After `launch-ready`, `awaitJetExitWithStallGuard` aborts if Jet has not exited within `RNFB_JET_AWAIT_EXIT_STALL_MS` (default 20m), or, on iOS only, earlier if Jet prints no test output (no `Jet tests on ios` title) within `RNFB_JET_FIRST_PROGRESS_MS` (default 5m): the app's JS never loaded, typically because the first Metro bundle request hit the 60s iOS request timeout on a saturated host. That stall is **retryable once** via Jet attempt 2 (iOS sim reboot); orchestrate state `stall-kill-jet`.

**Log markers** — `[rnfb-e2e] orchestrate-state=…`, `[jet-control] deferring server.run until POST /launch-ready`, `[jet-control] launch-ready received`, `[jet-control] server.run starting`, `[jet-control] listening on http://…:8091`, `[jet-coverage] …`, `Jet client connected`, `orchestrate-state=stall-kill-jet`.

**Pre-flight** — [Host-clear probes](preflight-host-clear.md#host-clear-probes) check **8090 only** (stray test-runner WS listener). **8091** may be open during a run; do not treat it as a stale-process signal by itself.

#### CI iOS instrumentation (not local)

GitHub Actions **Testing E2E iOS** adds CI-only steps local `:test-cover` does not run: pre-boot (`boot-simulator.sh`), one filtered **`sim-app.log`** stream, **`wait-for-load-settle.sh`** (threshold **20**) immediately before Detox, and optional video when `record_screens: true`. Host syslog and unfiltered simulator logs are **disabled** to reduce runner baseload.

**Canonical owner:** [iOS CI baseload policy](../../ci-workflows/ios/simulator-reliability.md#ci-baseload-policy-instrumentation). Artifact names and triage: [simulator logging and video](../../ci-workflows/ios/simulator-reliability.md#simulator-logging-and-video-troubleshooting).

### Running one iteration

See also [startup fail-fast poll](startup-fail-fast.md#startup-fail-fast-poll) and [stalled run detection](recovery.md#stalled-run-detection).

1. [Pre-flight](preflight.md#pre-flight-is-the-host-clear-to-start); if [host-clear probes](preflight-host-clear.md#host-clear-probes) fail, [pre-flight recovery](recovery.md#pre-flight-recovery) first.
2. One `:test-cover` Shell command. Prefer `block_until_ms` large enough for a **healthy** run (~15m macOS, ~45–60m iOS/Android). `block_until_ms: 0` is OK **if** you then poll the **tee file** (or `notify_on_output` / AwaitShell `pattern`) per [startup fail-fast poll](startup-fail-fast.md#startup-fail-fast-poll). Do **not** poll `pgrep`, Detox, process names, or `:8090` for **completion**. If the Shell tool returns no exit status under default sandbox permissions, see [agent command policy § Shell sandbox / permissions](../commands/core.md#shell-sandbox-permissions) before retrying or concluding failure.
3. From repo root, tee the canonical command to a **unique** path (`/tmp/rnfb-e2e-<platform>-<item>.log`). **Never** overwrite a known-good 1×3 log. The short `/tmp/rnfb-e2e-<platform>.log` name is a human convenience only — agents must not reuse it across diagnostic items.

```bash
yarn tests:android:test-cover 2>&1 | tee /tmp/rnfb-e2e-android-<item>.log
yarn tests:ios:test-cover     2>&1 | tee /tmp/rnfb-e2e-ios-<item>.log
yarn tests:macos:test-cover   2>&1 | tee /tmp/rnfb-e2e-macos-<item>.log
```

Do not substitute other entrypoints — see [agent rule](../running-e2e.md#agent-rule-read-first).

4. Completion — **prefer shell exit code** when the Shell tool returns one: `0` finished; non-zero failed/aborted. If the Shell tool is **aborted, interrupted, or returns no exit status**, do **not** conclude failure or incomplete from that alone — check the tee log footer for [done markers](recovery.md#stalled-run-detection) before deciding; see [interrupted run](recovery.md#interrupted-run-abort-killed-terminal-eaddrinuse-on-8090).
5. Parse log tail with **anchored** patterns; do not infer from processes. Do **not** use bare `rg 'passing|failing'` — it matches mid-suite test titles too (e.g. `accepts passing in…`), not just the Jest summary line:

```bash
rg '^\s*\d+ (passing|failing)' /tmp/rnfb-e2e-<platform>.log | tail -2
rg '^\s+\d+\)' /tmp/rnfb-e2e-<platform>.log                        # failure blocks, if any
rg 'jet-coverage.*merged .* before NYC' /tmp/rnfb-e2e-<platform>.log | tail -1
rg 'Tests Complete' /tmp/rnfb-e2e-<platform>.log | tail -1          # optional, see below
```

**Done footers** (either is sufficient; both together is strongest): Jest summary `N passing` / `N failing`, **and** — on the coverage path — `[jet-coverage] merged … before NYC shutdown`. `✨ Tests Complete ✨` is **optional** — it is not always emitted on local macOS runs; never require it alone as the done signal. Other markers: `[rnfb-e2e] orchestrate-state=`, `[jet-control] launch-ready received`.

6. Return only platform, exit code (or `unknown (tool aborted); log footer green|red` when the Shell tool gave no exit status — [interrupted run](recovery.md#interrupted-run-abort-killed-terminal-eaddrinuse-on-8090)), pass/fail line, failing tests, log path, optional coverage-gap line. No full log upstream.
7. **Waiting on output:** during the first ~60s, `notify_on_output` / AwaitShell `pattern` **must** be the [startup-fail notify pattern](startup-fail-fast.md#startup-fail-fast-poll) (`E2E_STARTUP_FAILFAST_NOTIFY_PATTERN` in [`scripts/e2e/lib/e2e-startup-failfast.sh`](../../../scripts/e2e/lib/e2e-startup-failfast.sh) — hard infra only, not `currentStatus` / status-query timeout). After a healthy launch, never pattern bare `passing` or bare `APP_STATUS` — use an anchored pattern such as `^\s*\d+ (passing|failing)` or `jet-coverage.*merged .* before NYC`. Prefer the Shell tool's own exit code when it returns normally after launch is healthy.
