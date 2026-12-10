---
type: Reference
title: 'iOS CI: Jet WebSocket, relaunch and coverage teardown failures'
description: 'Failures 6 to 8: Jet WebSocket disconnects, reconnect send race, release transformFailure masking, FrontBoard relaunch race, and coverage teardown handshake failure.'
tags: [ci, ios, jet, coverage, troubleshooting]
timestamp: 2026-12-04T00:00:00Z
---

# iOS CI: Jet WebSocket, relaunch and coverage teardown failures

Part of [iOS CI workflows](../ios.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

#### 6. Jet WebSocket disconnect (1006 / 1001)

**Symptom** (Detox step, debug and release):

```
[🟨] Jet client disconnected - for no particular reason (code = 1006).
[jet-ws] transient_disconnect code=1006 grace_ms=30000 waiting_for_reconnect
```

The app process (`testing[<pid>]`) often stays alive in `sim-app.log` — the break is the **simulator → host** mocha-remote WebSocket on port **8090**, not a native crash.

**Cause** — Transient abnormal WebSocket closure (1006 = no close frame; 1001 = going away). Common in long debug+coverage runs (live Metro + Istanbul `__coverage__` growth + port 8090 forwarding). mocha-remote-client auto-reconnects in ~1s; Jet and mocha-remote-server now preserve the runner during a grace window instead of exiting immediately.

**Mitigations in this repo**

| Change | Location |
|--------|----------|
| 30s reconnect grace for 1006/1001 before fatal exit | `.yarn/patches/jet-npm-0.9.0-dev.13-*.patch` → `cli.js` |
| `reconnectGraceMs: 30000` | `tests/.jetrc.js` |
| mocha-remote-server preserves runner + sends `pull-coverage` on reconnect | `.yarn/patches/mocha-remote-server-npm-1.13.2-*.patch` |
| Assign `this.client` **before** `emit('connection')`; `Server.send()` warns instead of throwing | mocha-remote-server patch → `Server.js` |
| Client WS keepalive (`ping` when supported) + `readyState` logging on send failure | `.yarn/patches/mocha-remote-client-npm-1.13.2-*.patch` |
| `disconnect_context` logs `loadavg`, `process.memoryUsage()`, orchestrate phase, current test/suite, coverage-upload flag | Jet patch → `cli.js` |
| One Jet e2e retry when grace expires (`RETRYABLE_DISCONNECT`) or session/coverage retryable | `tests/e2e/firebase.test.js` |
| Structured WS / orchestration logging | `[jet-ws]`, `[rnfb-e2e]`, `[mocha-remote-ws]` prefixes |

**Diagnosing from CI logs** (start with `detox-step-*_log` or `flake-summary-*`):

```bash
# Jet WS lifecycle
rg '\[jet-ws\]|\[rnfb-e2e\]|\[mocha-remote-ws\]|Jet client disconnected|RETRYABLE_DISCONNECT' detox-step.log

# Disconnect resource context (+ orchestrate phase when defer-run enabled)
rg '\[jet-ws\] disconnect_context|\[rnfb-e2e\] orchestrate-state' detox-step.log

# Grace window recovered (no e2e retry needed)
rg '\[jet-ws\] reconnect_recovered|\[mocha-remote-ws\] reconnect_recovered' detox-step.log

# Fatal transient disconnect → e2e retry eligible
rg '\[jet-ws\] (transient_disconnect|fatal_disconnect|RETRYABLE_DISCONNECT)' detox-step.log

# Retry decision tree
rg '\[rnfb-e2e\] retry-eligibility' detox-step.log

# Runner load at disconnect time
rg 'disconnect_context|resource-monitor' detox-step.log resource-monitor.log
```

**Sentinel patterns**

| Pattern | Meaning |
|---------|---------|
| `transient_disconnect code=1006` then `reconnect_recovered` | Flaky WS; grace window saved the run |
| `fatal_disconnect code=1006 grace_expired_ms=30000` + `RETRYABLE_DISCONNECT` | Grace failed; e2e should retry once |
| `[rnfb-e2e] Retrying after transient Jet WS` | Second Jet attempt starting (simulator reboot) |
| `disconnect_context` with high loadavg / RSS | Correlate with `resource-monitor-*_log` snapshot at same UTC timestamp |
| Release passes, debug fails with 1006 | Points at Metro/debug+coverage load, not test logic |
| `reconnect_recovered` alone then ordinary product assertion (single `Jet tests on `) | **Not** Jet-retryable — bare reconnect must not mask deterministic product bugs. Tradeoff: avoids false retries; D1 (Release `transformFailure` mask) + D4 (secondary app-name collision) cover related flakes separately |
| `reconnect_recovered` **and** desync signal (`Jet tests on ` ≥2 / suite re-entry, or `Unknown% ( 0/0 )`, or `[🟥] Stopped the server`) | Mid-suite reconnect left polluted JS / Firebase registry or lost coverage; Jet attempt 2 should trigger (`jetReconnectDesync` in `retry-eligibility`) |
| `reconnect_recovered` then `Error: No client connected` or `send skipped action=pull-coverage` | Reconnect send race (issue 6b); Jet attempt 2 should trigger |
| `awaiting-jet-exit` + ~20m silence + coverage `0/0` + `stall-kill-jet` (then Jet attempt 2 / iOS reboot) | Jet never produced mocha after `launch-ready` — stall is **retryable** once (`retryableAtJetLevel`); inspect `[rnfb-e2e] stall-diagnostics` / `lsof` on `:8090`/`:8091`/`:8081`, `[jet-control] server.run starting` vs defer-only, and Metro detail in `/tmp/rnfb-metro-*.log` inside `metro-*_log` |

#### 6b. Reconnect send race under extreme host load

**Symptom** (often **release** matrix leg, mid-run during heavy emulator tests e.g. Functions `HttpsError`):

```
[jet-ws] transient_disconnect code=1006 grace_ms=30000 waiting_for_reconnect
[jet-ws] reconnect_recovered code=1006 elapsed_ms=~30000
Error: No client connected
```

Or, after the server patch, the Jet process stays up but logs:

```
[mocha-remote-ws] send skipped action=pull-coverage readyState=...
```

**Cause** — macOS GitHub runners can become **heavily I/O saturated** at any time (Spotlight indexing is a common contributor). We **cannot** disable Spotlight — `xcodebuild` / Xcode expect an up-to-date index. Under load averages in the hundreds, a transient WS 1006 is more likely; the 30s grace window often **does** recover the transport, but upstream `mocha-remote-server` used to `emit('connection')` **before** assigning `this.client`. Jet's `connection` listener immediately called `server.send({ action: 'pull-coverage' })`, which threw `No client connected` and **killed the Jet Node process** (uncaught exception). That failure was **not** classified as retryable WS disconnect — `retry-eligibility` showed all `false`.

A duplicate proactive `pull-coverage` in the Jet patch made the race worse (two senders on reconnect).

**Mitigations in this repo**

| Change | Location |
|--------|----------|
| `this.client = ws` before `emit('connection')`; protocol check first | mocha-remote-server patch → `handleConnection` |
| Single `pull-coverage` after reconnect (server only, when runner active) | mocha-remote-server patch → `handleConnection` |
| Remove Jet `connection` handler `pull-coverage` (keep `reconnect_recovered` log) | Jet patch → `cli.js` |
| `Server.send()` logs `[mocha-remote-ws] send skipped` instead of throwing | mocha-remote-server patch → `Server.js` |
| `JET_NO_CLIENT_CONNECTED_RE` → retryable Jet session failure | `tests/e2e/firebase.test.js` |

**Diagnosing**

```bash
rg 'reconnect_recovered|No client connected|send skipped action=pull-coverage' detox-step.log
rg '\[rnfb-e2e\] retry-eligibility' detox-step.log
rg 'disconnect_context|resource-monitor' detox-step.log resource-monitor.log
```

Correlate `disconnect_context loadavg=…` with `resource-monitor-*_log` — high loadavg during disconnect is expected on saturated runners and is **not** something we can eliminate; orchestration must tolerate it.

**Reference symptom** — grace can recover after a disconnect, then Jet may still crash on `No client connected`.

#### 6c. Release `transformFailure` masks real errors (Metro symbolication)

**Symptom** (Release builds, or Debug when Metro is not serving the app bundle — any failing assertion):

```
Failed to transform failure: Bundle was not loaded from Metro.
```

**Cause** — Jet `JetProvider.transformFailure` calls RN `symbolicateStackTrace`, which talks to Metro. Release embeds JS (no Metro); when symbolication throws, mocha-remote replaces the **original** test failure with `Failed to transform failure: …`, hiding the real assertion.

**Mitigation in this repo**

| Change | Location |
|--------|----------|
| Catch symbolication failure; `console.warn` one line; return original `err` | `.yarn/patches/jet-npm-0.9.0-dev.13-*.patch` → `src/index.tsx`, `lib/*/index.js` |

**Sentinel patterns**

| Pattern | Meaning |
|---------|---------|
| `[jet] symbolicateStackTrace unavailable; returning original error` | Soft-fail path hit; original test error preserved |
| `Failed to transform failure: Bundle was not loaded from Metro.` | Pre-fix masking — patch missing or not applied after install |

#### 7. FrontBoard / LaunchServices race after terminate+relaunch

**Symptom** — Second `launchApp` attempt fails after a slow or failed first launch:

```
FBSOpenApplicationServiceErrorDomain
Application "io.invertase.testing" is unknown to FrontBoard
```

Often preceded by `[rnfb-e2e] terminateApp ... elapsed=60000ms` (or similar) in `detox-step-*_log`.

**Cause** — Detox `terminateApp` / `simctl` teardown left LaunchServices in a bad state, or `delete: true` on retry removed the install while SpringBoard still tracked the old bundle.

**Mitigations in this repo**

| Change | Location |
|--------|----------|
| `RETRYABLE_LAUNCH_RE` includes `unknown to FrontBoard` / `FBSOpenApplicationServiceErrorDomain` | `tests/e2e/firebase.test.js` |
| Inner retry keeps install (`delete: false` on attempt 2+) | `tests/e2e/firebase.test.js` |
| Slow terminate (≥ `RNFB_SLOW_TERMINATE_MS`) → full `boot-simulator.sh` reboot before relaunch | `tests/e2e/firebase.test.js` |
| Exhausted inner launch retries escalate to **Jet attempt 2** (`retryableAtJetLevel`) | `tests/e2e/firebase.test.js` |
| `simctl get_app_container` + `listapps` logging (`[rnfb-e2e] install-state`) | `tests/e2e/firebase.test.js` |
| Filtered sim app log artifact | `sim-app.log` |
| `wait_shutdown` before `simctl install` on reboot | `boot-simulator.sh` |

**Diagnosing**

```bash
rg 'install-state|launchApp failure|FrontBoard|FBSOpenApplication|terminateApp' detox-step.log
rg -i 'invertase|FrontBoard|unknown' sim-app.log
```

#### 8. Coverage teardown handshake failure (tests pass, NYC 0/0)

**Symptom** — Full Jet suite passes, then `"after all"` / coverage teardown fails:

```
Failed to send 'coverage-ready' message: WebSocket is closed
[jet-coverage] merged 0 file(s)
Coverage summary: Unknown% ( 0/0 )
```

May follow `[jet-ws] reconnect_recovered` mid-run — transport reconnected but the coverage upload socket was already dead.

**Cause** — mocha-remote **transport** reconnect ≠ **coverage handshake** recovery (`coverage-ready` → server `pull-coverage` → `coverage-data` → `coverage-ack`).

**Mitigations in this repo**

| Change | Location |
|--------|----------|
| Server sends `pull-coverage` proactively after reconnect | mocha-remote-server patch only (Jet `connection` handler must not duplicate) |
| Client `uploadCoverage()` retries up to 3× with backoff; logs `readyState` at send | mocha-remote-client patch |
| `[jet-coverage] server recv coverage-ready` / client send logging | mocha-remote-server + client patches |
| `JET_COVERAGE_TEARDOWN_RE` → retryable Jet session failure | `tests/e2e/firebase.test.js` |
| Jet attempt 2 on reconnect + lost coverage (`JET_COVERAGE_LOST_RE`) | `tests/e2e/firebase.test.js` |

**Diagnosing**

```bash
rg '\[jet-coverage\]|coverage-ready|coverage-ack|pull-coverage|merged 0 file' detox-step.log
rg '\[rnfb-e2e\] retry-eligibility' detox-step.log
```

| Pattern | Meaning |
|---------|---------|
| `reconnect_recovered` then `coverage-ready.*WebSocket is closed` | Handshake flake; should be Jet-retryable |
| `[jet-coverage] client send coverage-ready attempt=2` | Client retry in progress |
| `merged 0 file(s)` after disconnect | NYC got no JS coverage — check handshake lines above |

See also [coverage design — e2e TypeScript coverage](../../testing/code-coverage/pipelines.md#e2e-typescript-coverage-jet--nyc).

**Cloud API quota (Installations / Remote Config)** — platform-agnostic; see [firebase testing project — CI triage](../../testing/firebase-testing-project.md#ci-triage-cloud-api-quota-pressure).
