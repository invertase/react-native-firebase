---
type: Reference
title: 'iOS CI: e2e app orchestration, launch failures'
description: 'Detox + Jet orchestration in the test app and launch-phase failures 1 to 5 (early ready race, device registry lock, main-thread delay, waitForActive, Metro unresponsive), plus diagnosing from sim-app.log.'
tags: [ci, ios, detox, jet, troubleshooting]
timestamp: 2026-12-04T00:00:00Z
---

# iOS CI: e2e app orchestration, launch failures

Part of [iOS CI workflows](../ios.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

### E2E test app orchestration (Detox + Jet)

After pre-boot, failures often move inside app process `testing`: boot/install are fine, `launchApp` stalls while app stays alive.

#### 1. Early `ready` race

**Detox step symptom**

```
ws-server connection :50400<->:50415
ws-server The app has dispatched "ready" action too early.
```

**Cause** — iOS `DetoxManager` sends `ready` before server `login`; Detox 20.x drops it, so `launchApp()` waits forever.

**Mitigation** — Detox patch buffers early `ready` and replays after `login`; see [detox-patches.md](../detox-patches.md).

#### 2. Device registry lock (`ECOMPROMISED`)

**Symptom** — failure before test output, often first minute:

```
Error: Unable to update lock within the stale threshold
  code: 'ECOMPROMISED'
```

**Cause** — Detox locks `~/Library/Detox/device.registry.json`; 10s heartbeat can miss under CI load ([Detox #4210](https://github.com/wix/Detox/issues/4210)).

**Mitigation** — same Detox patch doubles stale to 20s in `ExclusiveLockfile.js`. We do **not** use `detox reset-lock-file` in CI (wipes the ledger). See [detox-patches.md](../detox-patches.md#device-registry-lock-ecompromised).

**Sentinel** — `proper-lockfile` + `ECOMPROMISED` in the Detox step log; build and Pre-Boot steps green.

#### 3. Main-thread delay before WebSocket handshake

**Symptom** — 30–60s gap between app launched and first `Connection 1: ready` / `handshake successful`; main-thread Firebase/RN/LLVM startup can defer WS callbacks.

**Mitigations**

| Change | Location |
|--------|----------|
| Wait for Jet (port 8090) before `launchApp` | `tests/e2e/firebase.test.js` |
| Defer `server.run()` until host `POST /launch-ready` on control port **8091** (`RNFB_JET_DEFER_RUN=1`) | Jet patch + `firebase.test.js` — [Jet host orchestration](../../testing/e2e/run-loop.md#jet-host-orchestration-ports-and-launch-gate) |
| `POST /orchestrate-state` + `[rnfb-e2e] orchestrate-state=` for launch/retry triage | `firebase.test.js` + Jet patch |
| Wait for Metro (`/status`) before `launchApp` | `tests/e2e/firebase.test.js` (debug Detox configs only; release skips Metro wait) |
| Bounded `launchApp` timeout / retries | [`tests/e2e/detoxLatencyPolicy.js`](../../../tests/e2e/detoxLatencyPolicy.js) (consumed by `firebase.test.js`); release uses `RNFB_LAUNCH_APP_RELEASE_TIMEOUT_MS` from the same module; Detox Login / CurrentStatus: [detox-patches](../detox-patches.md) |
| `detoxEnableSynchronization: '0'` at launch (native `equals("0")`; `'NO'` still installs Fabric idling) | `tests/e2e/firebase.test.js` — [running e2e § gray screen](../../testing/e2e/platform-troubleshooting.md#android-emulator-gray-screen--quick-boot-blocking) |
| `detoxURLBlacklistRegex: '.*'` | `tests/e2e/firebase.test.js` (existing) |

#### 4. `waitForActive` / scene never foreground-active

**Symptom** — `isReady` + `waitForActive`, no `waitForActiveDone`; app alive, scene remains unattached/inactive.

**Instrumentation** — `AppDelegate.mm` logs `[rnfb-lifecycle]` at launch, lifecycle notifications, and +30s/+60s probes.

**Distinguish from issue 5** — If `[rnfb-lifecycle]` probes show `UIApplication.state=active` / `foregroundActive` but Detox still hangs on `waitForActive`, the cause is likely Metro/JS bundle load failure (issue 5), not scene activation.

#### 5. Metro unresponsive at launch → `waitForActive` hang (active app)

**Symptom** — same as issue 4, but `[rnfb-lifecycle]` shows app active; usually debug-only (live Metro).

**Cause chain**:

1. Debug app requests `http://localhost:8081/status` from inside the simulator; TCP connects but Metro returns no bytes within ~10s (`NSURLErrorDomain Code=-1001`).
2. RN logs `No script URL provided. Make sure the packager is running...` and shows RedBox; DetoxSync adds an RN-load idling resource that never clears.
3. Detox WS login/`isReady` succeed (early-ready patch works), then `waitForActive` is received but **`waitForActiveDone` never arrives** even though UIKit is active.

Metro can look healthy on the **host** during pre-fetch minutes earlier while being unresponsive when the app actually launches.

**Instrumentation** — `AppDelegate.mm` observes `RCTJavaScriptDidFailToLoadNotification` and logs:

- `event=RCTJavaScriptDidFailToLoad` with NSError domain/code/description
- `event=packager-probe` — `[RCTBundleURLProvider isPackagerRunning:]`, `packagerServerHostPort`, resolved `bundleURL`
- `event=packager-status-fetch` — direct `http://localhost:8081/status` fetch from inside the app with explicit timeout and HTTP status/body or error

**Mitigations in this repo**

| Change | Location |
|--------|----------|
| Wait for Metro `/status` before `launchApp` | `tests/e2e/firebase.test.js` (debug Detox configs only) |
| In-process `launchApp` retry on launch failure (logs `launchApp failure reason=`) | `tests/e2e/firebase.test.js` (`RNFB_LAUNCH_APP_MAX_ATTEMPTS` — default in [`detoxLatencyPolicy.js`](../../../tests/e2e/detoxLatencyPolicy.js)) |
| Keep install on inner retry (`delete: false` on attempt 2+) | `tests/e2e/firebase.test.js` |
| Slow `terminateApp` (≥ `RNFB_SLOW_TERMINATE_MS`, default 10s) → reboot via `boot-simulator.sh` | `tests/e2e/firebase.test.js` |
| Full Jet e2e retry when inner launch retries exhausted, await-exit stall, or WS/coverage teardown retryable | `tests/e2e/firebase.test.js` (`retryableAtJetLevel`, `isRetryableE2eFailure`; stall → `stall-kill-jet`) |
| `simctl get_app_container` / `listapps` before and after each launch attempt | `tests/e2e/firebase.test.js` (`[rnfb-e2e] install-state`) |
| Bounded `launchApp` timeout | Debug: `RNFB_LAUNCH_APP_TIMEOUT_MS`; release: `RNFB_LAUNCH_APP_RELEASE_TIMEOUT_MS`. Defaults for both live in [`detoxLatencyPolicy.js`](../../../tests/e2e/detoxLatencyPolicy.js). On CI's boot-prepared simulator, the run's first launch skips `delete: true`, because Detox init (`behavior.init.reinstallApp`) has just reinstalled the app; later launches keep the existing delete rules |
| Metro log artifacts (`metro.log` + `/tmp/rnfb-metro-*.log`) | `.github/workflows/tests_e2e_ios.yml` |
| JS load failure + packager probe logging | `tests/ios/testing/AppDelegate.mm` |
| Bundle URL pinned to `127.0.0.1` (bypasses RN `localhost` fallback) | `tests/ios/testing/AppDelegate.mm` |

**Known intermittent pattern (community)** — RN iOS debug builds commonly hit `No script URL provided` when Metro is down, slow, or reachable from the host but not from the simulator process. Reported causes include: Metro event loop blocked under load (TCP connect succeeds, HTTP hangs — matches our `-1001` on `/status`), macOS network proxy intercepting `localhost:8081`, port 8081 contention, and `RCTBundleURLProvider` returning a nil bundle URL despite `isPackagerRunning=YES` ([react-native#49173](https://github.com/facebook/react-native/issues/49173)). On **iOS 26+ simulators**, hostname resolution for `localhost` vs `127.0.0.1` can be unreliable; hardcoding `127.0.0.1` in bundle URL resolution has been reported to fix intermittent Metro disconnects ([react-native#56447](https://github.com/facebook/react-native/issues/56447)). Our test app now pins the debug bundle URL to `127.0.0.1:8081` and the e2e harness retries `launchApp` on retryable launch failures (Metro/bundle timeout, FrontBoard errors) before failing the Jet attempt. Release uses an embedded bundle, shorter launch timeout, and no Metro wait. These are typically **environment/timing** flakes rather than app logic bugs.

#### Diagnosing from `sim-app.log`

Download the artifact (`gh run download <run-id> -n sim-app-debug-0_log`), unzip if needed, then search `sim-app.log`.

**Quick triage** — map Detox step timestamps to simulator log (`testing[<pid>]`):

```bash
# Detox orchestration inside the app process
rg 'testing\[' sim-app.log | rg -i 'waitForActive|waitForActiveDone|com\.wix\.Detox|ready action too early'

# App lifecycle confirmation (AppDelegate instrumentation)
rg '\[rnfb-lifecycle\]' sim-app.log

# Metro / JS bundle load failure (issue 5)
rg '\[rnfb-lifecycle\].*RCTJavaScriptDidFailToLoad|packager-probe|packager-status-fetch' sim-app.log
rg 'No script URL provided|com\.facebook\.react\.log' sim-app.log
rg 'testing\[' sim-app.log | rg '8081/status|index\.bundle'

# SpringBoard launch intent vs app scene state
rg 'com\.invertase\.testing' sim-app.log | rg -i 'foreground-interactive|visibility.*Foreground|running-active'
rg 'testing\[' sim-app.log | rg -i 'Deactivation reason|activationState|UISceneActivationState'

# WebSocket timing (main-thread block before handshake)
rg 'testing\[' sim-app.log | rg 'Connection 1: ready|handshake successful'

# Heavy startup on main thread (often precedes WS delay)
rg 'testing\[' sim-app.log | rg -i 'FIRApp|RNFB|RCTBridge|configure'
```

**Sentinel patterns**

| Pattern | Meaning |
|---------|---------|
| `ready action too early` in Detox step only | Early-ready race (patch should fix; check patch applied in `yarn install`) |
| `ECOMPROMISED` / `Unable to update lock within the stale threshold` | Device registry lock heartbeat missed — see [detox-patches.md](../detox-patches.md) |
| `codecov/project/ios-native` fail | Native lcov not uploaded — check process-coverage step and Codecov Uploads tab for `ios-native` flag |
| `waitForActive` without `waitForActiveDone` | Scene/active hang (issue 4) **or** Metro/JS load failure (issue 5) — check `[rnfb-lifecycle]` probes |
| `probe+30s` / `probe+60s` with `UIApplication.state=inactive` or scene `unattached` | App never became foreground-active (issue 4); compare with SpringBoard `foreground-interactive` lines |
| `probe+30s` / `probe+60s` with `active` / `foregroundActive` but no `waitForActiveDone` | Metro/JS bundle failure despite active UIKit (issue 5); check `RCTJavaScriptDidFailToLoad` and `packager-status-fetch` |
| `packager-status-fetch ... error domain=NSURLErrorDomain code=-1001` | Metro TCP reachable but HTTP timed out from simulator |
| `No script URL provided` in `com.facebook.react.log` | RN never got bundle URL; only `/status` attempts, no `index.bundle` |
| `FBSOpenApplicationServiceErrorDomain` / `unknown to FrontBoard` | LaunchServices race after terminate — see [issue 7](orchestration-jet.md#7-frontboard--launchservices-race-after-terminaterelaunch) |
| `Failed to send 'coverage-ready' message` | Coverage handshake flake — see [issue 8](orchestration-jet.md#8-coverage-teardown-handshake-failure-tests-pass-nyc-00) |
| `[rnfb-e2e] retry-eligibility ... retryable=false` | Check `checks=` JSON for which sub-condition blocked Jet attempt 2 |
| `handshake successful` 30–60s after `simctl launch` | Main-thread startup delay; not a boot failure |
| Only `com.apple.datamigrator` activity, no `testing[` | Pre-boot / migration issue — use Actions `[boot-status]` log, not Detox orchestration |

**Example healthy sequence** (abbreviated): `didFinishLaunching+after` → `UIApplicationDidBecomeActiveNotification` / scene `foregroundActive` → Detox `loginSuccess` → `isReady` → `waitForActiveDone`. A gap between SpringBoard foreground request and `[rnfb-lifecycle]` `active` is the smoking gun for issue 4. For issue 5, lifecycle probes show `active` but you will see `RCTJavaScriptDidFailToLoad` and/or `No script URL provided` before Detox stalls on `waitForActive`.

For Metro-side post-mortem, also download `metro-*_log` and check whether Metro logged bundle requests or stalled around the launch timestamp. The wrapper `metro.log` is often only 1–2 lines; prefer the packager detail log:

```bash
rg -i 'BUNDLE|index\.bundle|8081|error|ECONN|transform' metro.log /tmp/rnfb-metro-*.log
```

**Mitigations in this repo (summary)**

| Change | Location |
|--------|----------|
| Buffer early `ready`, replay after app `login` | `.yarn/patches/detox-npm-20.51.0-*.patch` → `AnonymousConnectionHandler.js` |
| Raise Login / CurrentStatus timeouts | [detox-patches inventory](../detox-patches.md) → `actions.js` |
| 2× device-registry lock stale (20s) | `.yarn/patches/detox-npm-20.51.0-*.patch` → `ExclusiveLockfile.js` |
| Jet + Metro wait, bounded `launchApp` with retry, Detox launch args, install-state + retry-eligibility logging | `tests/e2e/firebase.test.js` + [`detoxLatencyPolicy.js`](../../../tests/e2e/detoxLatencyPolicy.js) |
| Cloud quota Jet retry + cooldown + metrics/summary hooks | `tests/e2e/firebase.test.js`, `packages/app/e2e/cloud-metrics.js` — see [cloud API quota triage](../../testing/firebase-testing-project.md#ci-triage-cloud-api-quota-pressure) |
| Lifecycle + JS load / packager probe logging; bundle URL `127.0.0.1` | `tests/ios/testing/AppDelegate.mm` |
| Pre-boot + `bootstatus` + shutdown wait before install | `boot-simulator.sh` |
| Baseload shrink: one `sim-app.log` stream, load settle before Detox, optional video | `simulator-logging.sh`, `wait-for-load-settle.sh`, `tests_e2e_ios.yml` — [CI baseload policy](simulator-reliability.md#ci-baseload-policy-instrumentation) |
| Filtered logs, resource monitor, flake summary, Detox `tee` | `.github/workflows/tests_e2e_ios.yml`, `resource-monitor.sh`, `flake-summary.sh` |
| Metro log artifacts (`metro.log` + `/tmp/rnfb-metro-*.log`) | `.github/workflows/tests_e2e_ios.yml` |
