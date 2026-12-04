---
type: Reference
title: 'E2e: pre-flight'
description: 'Pre-flight steps before every :test-cover: prepare complete, services ready, checkout ownership, and harness tier. Host-clear detail is a separate file.'
tags: [testing, e2e, pre-flight]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: pre-flight

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

### Pre-flight: is the host clear to start?

**Canonical owner** for host-clear probes, recovery after abort, and service checks. Other OKF docs link here by reference — do not duplicate commands or probes elsewhere.

Run **all four** steps before every `:test-cover`. After an [interrupted run](recovery.md#interrupted-run-abort-killed-terminal-eaddrinuse-on-8090), run [pre-flight recovery](recovery.md#pre-flight-recovery) and re-run the probes.

<a id="prepare-completion-gate-blocking"></a>

#### 0. Prepare complete (when `packages/*/lib/**` changed)

If product code under `packages/*/lib/**` was edited in this session, **`yarn lerna:prepare`** (or scoped `yarn lerna run prepare --scope …`) must have **fully finished with exit code 0** before pre-flight steps 1–3 or any `:test-cover` / `:build`.

- **Wait** for the prepare shell to return — do not batch prepare in parallel with Metro restart, pre-flight probes, or e2e in the same agent turn.
- **Then** restart Metro when it was already running: [packager reset-cache](recovery.md#packager-reset-cache-eaddrinuse) (matching iOS/Android vs macOS packager — not interchangeable).
- **Then** continue with host-clear probes and service checks below.

Skipping this gate causes missing or half-written `dist/module/**` while Metro `/status` still returns 200 — a common source of bundle-load and module-not-found failures that look like product bugs.

Owner for install/prepare serialization: [agent command policy § prepare must finish first](../commands/core.md#prepare-must-finish-first).

**Stale install after a merge or pull (blocking).** A merge or pull that changes React Native or native dependency versions (or the Apple app lifecycle) leaves `node_modules`, `tests/ios/Pods`, and the native builds on the old version. Symptom: `:test-cover` fails before any Mocha test runs (iOS app killed shortly after launch, `NoSceneLifecycleAdoption` / `AppWillTerminateWithError` / `waitForActive`; Android `No instrumentation runner found` after a cold boot). Treat this as a stale install first, not a host, Simulator, or Metro fault. Re-run the [install / patch / fmt gate](../commands/native-build-gate.md#install-patch-fmt-gate-blocking) (root `yarn`), then `yarn tests:ios:pod:install` (if it fails on stale Pods or hermes-engine podspec drift, delete the gitignored `tests/ios/Pods` and re-run it), then `yarn tests:ios:build` / `yarn tests:android:build`, then one `:test-cover` per platform.

#### 2. Services ready

Metro and emulators must be **running and responsive** — do not assume from a prior session or background start. This is the **opposite** of [host-clear](preflight-host-clear.md#host-clear-probes) (clear = nothing listening; ready = packager/emulators up).

```bash
METRO_PORT="${RCT_METRO_PORT:-${RNFB_METRO_PORT:-8081}}"
FIRESTORE_PORT="${RNFB_ANDROID_EMULATOR_FIRESTORE_PORT:-${RNFB_IOS_EMULATOR_FIRESTORE_PORT:-${RNFB_MACOS_EMULATOR_FIRESTORE_PORT:-8080}}}"
FUNCTIONS_PORT="${RNFB_ANDROID_EMULATOR_FUNCTIONS_PORT:-${RNFB_IOS_EMULATOR_FUNCTIONS_PORT:-${RNFB_MACOS_EMULATOR_FUNCTIONS_PORT:-5001}}}"
curl -sf "http://127.0.0.1:${METRO_PORT}/status"
curl -sf "http://127.0.0.1:${FIRESTORE_PORT}" >/dev/null
test -n "$(lsof -nP -iTCP:${FUNCTIONS_PORT} -sTCP:LISTEN -t 2>/dev/null || true)"   # Functions emulator — listener only
```

**Metro alive or dead (blocking, last check before `:test-cover`).** Run the Metro `curl` again after `:build` and read the body. Do not discard it. **Alive:** body contains `packager-status:running`. **Dead:** `curl` fails, or the body does not contain that string. A port listener with any other HTTP success is dead. If dead, start `yarn tests:packager:jet` (iOS/Android) or `yarn tests:macos:packager:jet` (macOS) again and require alive. Do not start `:test-cover` while Metro is dead. Metro can pass this check before `:build` and be dead after it. Slotted android∥ios may share one `tests/` root on distinct ports (sibling-safe `watch-del`); re-start only the dead port.

If Metro or Firestore checks fail: start `yarn tests:packager:jet` (iOS/Android) or `yarn tests:macos:packager:jet` (macOS) and `yarn tests:emulator:start` (background) from **this checkout's repo root**; re-check until both pass. After **`yarn lerna:prepare` has finished** (step [0](#prepare-completion-gate-blocking)) or test-runner patch edits, restart the packager via [packager start](recovery.md#packager-reset-cache-eaddrinuse) — never restart Metro while prepare is still running.

A listener on the Metro/Firestore ports (or Functions) alone is **not** sufficient for Metro/Firestore — their HTTP checks must succeed. **Functions:** verify the listener is up; `curl -sf` of the Functions root path exits non-zero (**404**) — expected, not a service failure.

`yarn tests:emulator:start` honors the active platform’s `RNFB_*_EMULATOR_*` ports (serial `firebase.json` defaults when unset), including Firebase Tools aux binds (websocket / eventarc / tasks). Ready-check uses **those** ports, never a hardcoded `:8080` / `:5001`. Interactive `--no-daemon` may stay foreground; CI / background callers wait until the suite is ready then return — same implementation, two invocation modes.

<a id="services-checkout-ownership-blocking"></a>

**Checkout ownership (blocking on multi-worktree hosts)** — HTTP/port checks can pass while Metro or Firebase emulators belong to a **different** RNFB worktree (shared `:8081` / `:8080` / `:5001` / `:9099`). That is **not** services-ready for this checkout.

After the curls above succeed, verify listener **cwd** paths are under **this** repo root (`$REPO_ROOT`):

```bash
# REPO_ROOT = absolute path to this worktree (pwd at monorepo root)
listen_cwd() { # usage: listen_cwd <port>
  local pid
  pid="$(lsof -nP -iTCP:"$1" -sTCP:LISTEN -t 2>/dev/null | head -1)"
  test -n "$pid" || return 1
  lsof -a -p "$pid" -d cwd 2>/dev/null | awk '/cwd/ {print $NF; exit}'
}
metro_cwd="$(listen_cwd 8081)"
fs_cwd="$(listen_cwd 8080)"
case "$metro_cwd" in "$REPO_ROOT"|"$REPO_ROOT"/*) ;; *) echo "Metro cwd not this checkout: $metro_cwd"; false ;; esac
case "$fs_cwd" in "$REPO_ROOT"|"$REPO_ROOT"/*) ;; *) echo "Firestore emulator cwd not this checkout: $fs_cwd"; false ;; esac
```

Expected shapes when started via this checkout's `yarn tests:*`: Metro cwd ends with `/tests` (iOS/Android packager) or `/tests-macos` (macOS packager); Firestore/Auth/Functions cwd ends with `/.github/workflows/scripts`. A full parallel slot that runs android/ios **and** macos has **three** Metro listeners (android + ios share `tests/` on distinct ports; macos on `tests-macos/`) — verify **each**. Two `tests/` Metros are OK because packager start **skips** `watch-del` when a sibling owns that root ([packager start](recovery.md#packager-reset-cache-eaddrinuse)). If ownership fails: stop the foreign listeners (or finish that worktree's run), then start `yarn tests:packager:jet` and/or `yarn tests:macos:packager:jet` plus `yarn tests:emulator:start` from **this** `$REPO_ROOT` and re-check curls **and** cwd. Do not proceed to `:test-cover` on a foreign-owned stack.

#### 3. Harness matches validation tier

Confirm local harness overrides (or committed files for **full** tier only) match the item's **`validation_tier`** ([iteration vocabulary](../iteration-vocabulary.md#work-queue-fields)), **not** the branch's committed harness alone.

| Tier | Harness before `:test-cover` |
| --- | --- |
| **Unit-focused** (`implementation`) | **Area narrowing required** — [`tests/harness.overrides.js`](narrowing.md#local-harness-overrides-harnessoverridesjs) with `modules` + `RNFBDebug: true`; `.only` OK locally. |
| **Area-focused** (`independent-review`, `baseline-capture`) | **Area narrowing required** — same overrides file; load **full** spec file(s) for the package area; **no** `.only`; `RNFBDebug: true`. |
| **Full** (`pre-merge-validation`) | **No** `harness.overrides.js` (delete or `{}`); full app in committed `tests/app.js`; `RNFBDebug: false`. |

Committed full harness on the branch does **not** override **unit-focused** or **area-focused** tier for local runs. Package workflows define **which module/spec** (e.g. [pipelines § area harness](../../packages/firestore/pipeline-implementation-workflow.md#pipeline-area-harness)). **How:** [local harness overrides](narrowing.md#local-harness-overrides-harnessoverridesjs). Never commit `harness.overrides.js`.

See [Harness narrowing gate (blocking)](gates.md#harness-narrowing-gate-blocking) — a run that skips step 3 does **not** close `implementation_gate` or `review_gate`.
