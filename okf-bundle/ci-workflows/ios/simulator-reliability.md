---
type: Reference
title: 'iOS CI: simulator reliability and instrumentation'
description: 'Why iOS simulators flake on CI, what the workflow does about it, simulator logging and video, CI baseload policy, Detox configuration, and Codecov on the debug matrix.'
tags: [ci, ios, simulator, detox, troubleshooting]
timestamp: 2026-12-04T00:00:00Z
---

# iOS CI: simulator reliability and instrumentation

Part of [iOS CI workflows](../ios.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

### Problem

On GHA macOS runners, `simctl list` can show `Booted` before the simulator is test-ready:

1. First-boot `com.apple.datamigrator` can run for minutes; app install/launch is unreliable until done.
2. Device names are ambiguous across runtimes; `boot-simulator.sh` resolves or creates a **UDID** on the pinned iOS 27 runtime (`RNFB_IOS_SIM_RUNTIME`, default `iOS 27.0`) before boot/install. In CI it also writes that UDID to `$GITHUB_ENV` as `RNFB_IOS_SIMULATOR_UDID`. The serial `simulator` device in `tests/.detoxrc.js` passes it to Detox as `id`, or, without a UDID (outside CI), `RNFB_IOS_SIM_RUNTIME` as `os`, so Detox allocates the simulator this step booted; `e2e_sanitize_serial_env` keeps both variables. `tests/e2e/firebase.test.js` fails before the first launch if Detox's device is not that UDID. Matched by name alone, Detox can pick a same-named simulator on another runtime the image ships and cold-boot it during the Detox step, next to the pre-booted one.
3. `Booted` ≠ ready; install/launch during migration can hang/fail.

### What we do

**Pre-boot step** (`.github/workflows/scripts/boot-simulator.sh`), run via `nick-fields/retry` before Detox:

> **Not for local operators.** `boot-simulator.sh` is **CI-only** (this workflow) or invoked **internally** by `tests/e2e/firebase.test.js` on iOS test-runner retry. Local e2e: [running-e2e.md](../../testing/running-e2e.md) only — [host-clear probes](../../testing/e2e/preflight-host-clear.md#host-clear-probes), [agent rule](../../testing/running-e2e.md#agent-rule-read-first). Do not run `boot-simulator.sh` as operator prep.

| Phase | What happens |
|--------|----------------|
| `resolve_device` | Read simulator name from `tests/.detoxrc.js` (e.g. `iPhone 17` or `RN E2E iOS slot-N`) |
| `resolve_udid` | `rnfb_ensure_ios_simulator_udid` on `RNFB_IOS_SIM_RUNTIME` (default iOS 27.0); export `RNFB_IOS_SIMULATOR_UDID` (and append it to `$GITHUB_ENV` in CI) |
| `kill_resolved` | Kill Device Hub (or legacy Simulator.app), terminate app, `simctl shutdown` the resolved UDID |
| `boot_command` | `xcrun simctl boot <udid>` |
| `foreground_simulator` | `open <selected-Xcode>/Applications/DeviceHub.app --args -CurrentDeviceUDID <udid>` (never `open -a Simulator` / `open -a Device Hub`) |
| `wait_for_full_boot` | Poll every 20s (up to 11 min) until `simctl bootstatus` reports ready |
| `wait_shutdown` | If device is still `Booted` when install is about to run, poll up to 120s for `Shutdown` (avoids LaunchServices races after Jet retries) |
| `install_app` | `simctl install` the built `testing.app` **only after** bootstatus succeeds |

During `wait_for_full_boot`, `[boot-status]` logs:

- Whether `simctl list` shows the device as `Booted`
- **Data migration** snippets from `xcrun simctl bootstatus <name> -d` (probed with a short timeout so the step keeps printing progress instead of looking hung)
- Elapsed time per poll

Wait for **`simctl bootstatus`**, not just `Booted`.

**Timeouts** (tuned for first-boot migration on latest iOS):

| Setting | Value | Notes |
|---------|-------|--------|
| Pre-Boot retry step | 12 min × 3 attempts | was 5 min |
| Job `timeout-minutes` | 87 | +7 min vs previous 80 |
| Detox test step | 62 min | +7 min vs previous 55 |

Simulator device caching deferred; bad migration cache needs invalidation policy.

### Simulator logging and video (troubleshooting)

Artifacts upload on every run (`if: always()`).

| Artifact | Source | Use when |
|----------|--------|----------|
| `sim-app-<buildmode>-<iteration>_log` | One filtered `log stream` → `sim-app.log` (`testing` + SpringBoard/invertase) | `[rnfb-lifecycle]`, Detox WS, Metro probes, FrontBoard launch failures |
| `detox-step-<buildmode>-<iteration>_log` | Detox/Jet step stdout/stderr (`tee detox-step.log`) | `[jet-ws]`, `[rnfb-e2e]`, `[jet-coverage]`, Jest output — primary orchestration log |
| `flake-summary-<buildmode>-<iteration>` | `.github/workflows/scripts/flake-summary.sh` → `flake-summary.txt` | Pre-digested `rg` hits across detox/sim-app/metro/resource-monitor logs |
| `resource-monitor-<buildmode>-<iteration>_log` | `.github/workflows/scripts/resource-monitor.sh` → `resource-monitor.log` | Periodic `uptime` + `ps` snapshots (10s default) to correlate WS drops with CPU/memory pressure |
| `metro-<buildmode>-<iteration>_log` | Wrapper `metro.log` plus packager detail `/tmp/rnfb-metro-*.log` (`scripts/e2e/start-packager.sh`; the workflow pins `RNFB_METRO_LOG` to `/tmp`; debug only) | Metro hung, slow bundle, or unresponsive `/status` during app launch — wrapper alone is often 1–2 lines; inspect the detail log |
| `simulator-<buildmode>-<iteration>_video` | `simctl recordVideo` → `simulator.mp4` | Visual confirmation (**`workflow_dispatch` / `workflow_call` `record_screens: true` only**) |
| `screenrecording-<buildmode>-<iteration>` | `screencapture` of the Mac desktop | Includes Device Hub window (**`record_screens: true` only**) |
| `screenrecording-setup-<buildmode>-<iteration>.mov` | Guidepup setup recording | Very early environment setup (**`record_screens: true` only**) |
| `emulator-scripts-logs-<buildmode>-<iteration>` | `.github/workflows/scripts/*.log` | Script output if redirected |

Video artifacts upload only when **`record_screens: true`** (see [CI baseload policy](#ci-baseload-policy-instrumentation) below).

### CI baseload policy (instrumentation)

**Why** — macOS GHA runners showed `loadavg` in the hundreds during iOS e2e. Unfiltered simulator debug log streams (~1M+ lines/run before Detox), host syslog with `--backtrace`, dual video capture (host + sim), and three separate log streams kept baseline CPU/disk load high. A pre-Detox gate at load **10** never cleared within the wait budget.

**What changed** — shrink always-on instrumentation; gate load immediately before Jet/Detox orchestration at a realistic threshold (**20**).

**Workflow order** (`.github/workflows/tests_e2e_ios.yml`, before Detox):

| Step | Script / action | Notes |
|------|-----------------|-------|
| Pre-Boot Simulator | `RNFB_START_SIM_LOGS=0 ./boot-simulator.sh` | Boot + install only; no log streams |
| Start Simulator App Log | `RNFB_SIM_BOOT_MODE=logs ./boot-simulator.sh` | One filtered stream + `resource-monitor.sh`; sim video only if `RNFB_RECORD_SCREENS=1`. Streams from `RNFB_IOS_SIMULATOR_UDID` (from `$GITHUB_ENV`), not `booted` |
| Wait for host load to settle | `wait-for-load-settle.sh` | Poll until `load1 < 20` or 1200s timeout; `continue-on-error: true` |
| Detox Test Debug / Release | `yarn tests:ios:test-cover` / `:release` | Jet orchestration begins here |

**Removed (high I/O / never triaged from artifacts)**

| Was | Why removed |
|-----|-------------|
| Host `log stream --backtrace` → `syslog.log` | Whole-machine syslog; heavy under Spotlight/indexing |
| Unfiltered `simctl log stream` → `simulator.log` | Millions of debug lines; triage uses filtered app/SpringBoard lines only |
| Separate `testing.log` + `springboard-invertase.log` | Merged into one stream (below) |

**Single sim log** — `simulator-logging.sh` writes **`sim-app.log`** via one predicate:

```text
process == "testing" OR (process == "SpringBoard" AND eventMessage CONTAINS "invertase")
```

Covers `[rnfb-lifecycle]`, Detox/Metro app lines, and FrontBoard/LaunchServices invertase failures.

**Optional video — `record_screens` input** — on `workflow_dispatch` and `workflow_call` only; default **`false`**. PR/push runs leave it off.

| When `record_screens: true` | When false (default) |
|-----------------------------|-------------------------|
| Guidepup setup recording | Skipped |
| Host `screencapture` → `screenrecording.*` | Skipped |
| `simctl recordVideo` → `simulator.mp4` | Skipped |

Set explicitly for UI regressions: `gh workflow run tests_e2e_ios.yml -f record_screens=true`.

**Load settle env** (`wait-for-load-settle.sh`):

| Variable | Default | Role |
|----------|---------|------|
| `RNFB_LOAD_SETTLE_MAX_LOAD` | **20** | Proceed when 1-min loadavg drops below this |
| `RNFB_LOAD_SETTLE_MAX_WAIT_SEC` | 1200 | Stop waiting and proceed anyway |
| `RNFB_LOAD_SETTLE_POLL_SEC` | 5 | Poll interval |

Log markers: `[load-settle] ts=… elapsed=… load1=… threshold=20` in the workflow step; copied into `flake-summary.txt` when present.

**Triage** — Debug legs often plateau higher than release (Metro still running). Saturated runners may never reach 20; treat `[load-settle] WARN: timed out` as informational — Detox still runs. Correlate flakes with `resource-monitor-*_log` and `[jet-ws] disconnect_context loadavg=…` rather than expecting idle hosts.

**When to use which log**

- **Boot / migration / “simulator won’t start”** — read the **Pre-Boot Simulator** step log in GitHub Actions first. Look for `[boot-status]` lines and `bootstatus -d` migration output.
- **Detox / app / test failures** — start with **`detox-step-*_log`** or **`flake-summary-*`** (fast triage). For native app instrumentation, download **`sim-app-*_log`**. Jet WS drops (1006/1001) appear in the Detox step (`[jet-ws]`, `[rnfb-e2e]`). For debug Metro issues, also download `metro-*_log`.
- **FrontBoard / relaunch after terminate** — `sim-app-*_log` plus `[rnfb-e2e] install-state` / `launchApp failure` lines in `detox-step-*_log`.
- **Runner load during flake** — `resource-monitor-*_log` (correlate timestamps with `[jet-ws] disconnect_context` loadavg/mem lines).
- **UI regressions** — re-run with `record_screens: true` → `simulator-*_video` or `screenrecording-*`.

**Downloading artifacts**

Workflow page **Artifacts**, or:

```bash
gh run download <run-id> -n sim-app-debug-0_log
```

**Analyzing `sim-app.log`**

Useful patterns:

```bash
rg 'testing\[' sim-app.log | rg -i 'waitForActive|waitForActiveDone|com\.wix\.Detox|ready action too early'
rg '\[rnfb-lifecycle\]' sim-app.log
rg '\[rnfb-lifecycle\].*RCTJavaScriptDidFailToLoad|packager-probe|packager-status-fetch' sim-app.log
rg 'No script URL provided|com\.facebook\.react\.log' sim-app.log
rg -i 'invertase|FrontBoard|unknown' sim-app.log
```

Long `datamigrator` activity with no `io.invertase.testing` means migration/pre-boot install not done.

### Detox configuration

Device type comes from `tests/.detoxrc.js`; boot script and Detox use it. No hard-coded UDID: in CI, Detox takes the UDID the boot step resolved ([simulator reliability](#problem)).

**Missing Detox framework cache** — if iOS `:test-cover` fails before tests with `Detox.framework could not be found`, rebuild the local cache: [running e2e § iOS Detox framework cache](../../testing/e2e/platform-troubleshooting.md#ios-detox-framework-cache) (`yarn tests:ios:detox-framework-cache:rebuild`). CI restores `~/Library/Detox/ios` from Actions cache keyed by Xcode version.

### Codecov (debug matrix only)

Debug leg: `yarn tests:ios:unit` (in-package XCTest; [IosTest-AD-1](../../testing/ios-architecture-decisions.md#iostest-ad-1)) then Detox → `yarn tests:ios:test:process-coverage` + Codecov flags `e2e-ts-ios`, `ios-native`; `codecov/project/ios-native` blocks on missing native upload. **debug+spm** also runs `yarn tests:ios:ruby` and uploads Codecov flag `ios-ruby` (no `flag_management` hard gate — [coverage design § iOS Ruby](../../testing/code-coverage/local.md#ios-ruby-simplecov)). Release skips coverage. Unit LCOV merges into `coverage/ios-native/lcov.info` — [coverage design](../../testing/coverage-design.md).
