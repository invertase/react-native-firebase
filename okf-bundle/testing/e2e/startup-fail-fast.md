---
type: Reference
title: 'E2e: startup fail-fast poll'
description: 'Startup fail-fast markers, poll cadence, and hard-infra vs latency classification.'
tags: [testing, e2e, fail-fast]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: startup fail-fast poll

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

<a id="startup-fail-fast-poll"></a>
<a id="startup-fail-fast-markers"></a>

### Startup fail-fast poll

Startup failures are **immediate**. After a startup-fail marker, do **not** wait for `launchApp` (timeouts in [`tests/e2e/detoxLatencyPolicy.js`](../../../tests/e2e/detoxLatencyPolicy.js)) or the 5-minute [stalled run](recovery.md#stalled-run-detection) window.

This is **tee-log monitoring**, not process polling. It complements [running one iteration](run-loop.md#running-one-iteration) and [stalled run detection](recovery.md#stalled-run-detection); it does not change Detox flags ([infrastructure change bar](rules.md#e2e-infrastructure-change-bar)).

After starting `:test-cover` teed to a **unique** path (`/tmp/rnfb-e2e-<platform>-<item>.log`):

1. Check the tee **immediately**, then every **~5s for ~60s** (or `notify_on_output` / AwaitShell `pattern` with the markers below).
2. On **any** marker: **STOP** the run, scoped [pre-flight recovery](recovery.md#pre-flight-recovery) / `yarn tests:e2e:release`, and return YAML. Do not AwaitShell the full `launchApp` timeout.
3. After a **healthy** launch (`Jet client connected` / `launch-ready received`), use existing stalled-run / done-footer rules.

**Startup-fail markers** (abort immediately; do not wait the full `launchApp` timeout):

| Match | Do not match |
| --- | --- |
| `ReactContext is null` (dead Fabric launch that does not recover) | Detox `ws-client:APP_STATUS The app seems to be idle` (healthy idle after `launch-ready`) |
| `TELNET_ERROR` / `Cannot connect` | Load-induced `ws-client:APP_STATUS` + `currentStatus` / status-query timeout (`response within …ms timeout`) — latency, not hard infra; do not serialize Android or kill a 9-cell wave for it |
| serial leftover: `waiting for Metro on port 12007` **and** `emulator-5554` | slotted android slot-0 `waiting for Metro on port 12007` with `emulator-5556` (healthy) |
| `emulator-16` in the adb list | — |
| `Jest did not exit` | — |
| `Could not connect to development server` / `No script URL provided` | — |
| `Detox.framework could not be found` | — |
| `Package uses different ABI(s) than its instrumentation` | — |
| `Received a message from the client, but server wasn't running` | — |
| `[rnfb-e2e] launchApp timed out after` | In-process `launchApp` retry still running (max 2; logs `launchApp failure reason=` first) |

**notify_on_output / AwaitShell `pattern`:** `ReactContext is null\|TELNET_ERROR\|Cannot connect\|emulator-16\|Jest did not exit` — same string as `E2E_STARTUP_FAILFAST_NOTIFY_PATTERN`. **Must not** use bare `APP_STATUS`, bare `currentStatus`, bare `…ms timeout`, or bare `waiting for Metro on port 12007` (slot-0 Metro is `:12007`). Serial leftover `:12007` is `waiting for Metro on port 12007` **together with** `emulator-5554`.

First infra fail on a wave (`pod:install` / `:build` / preflight / startup-fail marker): abort remaining cells (do not wait), then scoped release in each cell's slot env (the [manual machine wipe](preflight-host-clear.md#manual-machine-wipe) only at explicit user direction). `yarn tests:<platform>:pod:install` or `:build` failure is infra (stop the wave) — not a product mocha fail to wait out.
