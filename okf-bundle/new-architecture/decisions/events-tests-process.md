---
type: Reference
title: 'NewArch ADRs: events, test harness and process'
description: 'NewArch-AD-4, 12, 13, 16, 17: events deferred to Phase C, one commit per package, harness defaults and local overrides, Phase S, spec contract and parity tests.'
tags: [new-architecture, turbomodule, testing, adr]
timestamp: 2026-12-04T00:00:00Z
---

# NewArch ADRs: events, test harness and process

Part of [New Architecture decisions (ADR)](../architecture-decisions.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## NewArch-AD-4 — Events deferred to Phase C — **Accepted**

Keep the legacy event path (`RNFBNativeEventEmitter` → app-module proxy → `RNFBRCTEventEmitter` / `ReactNativeFirebaseEventEmitter` → `SharedEventEmitter` fan-out) under TurboModules. Codegen EventEmitter cutover is a **future** change, not part of the method-call shell.

**Escalation:** if area-focused e2e or device testing shows a package's events cannot work over the legacy proxy under TurboModules, cut that package's event path over in its own change rather than waiting. **Highest risk:** `messaging` (background/iOS AppDelegate, headless JS task).

### messaging — EventEmitter stays on the legacy proxy

**Decision:** `messaging` ships the **method-call TurboModule shell** only. Event emit/subscribe stays on the legacy proxy until a future Codegen EventEmitter cutover.

| Assertion | Primary source |
|-----------|----------------|
| Native emit sites do not use the messaging module bridge | iOS categories/delegates (`RNFBMessaging+AppDelegate.m`, `+UNUserNotificationCenter.m`, `+FIRMessagingDelegate.m`) call `RNFBRCTEventEmitter`; Android receiver/service/module call `ReactNativeFirebaseEventEmitter` |
| JS subscribes via the app-module proxy, not the messaging shell | `packages/messaging/lib/index.ts` — `nativeEvents` array → `RNFBNativeEventEmitter` → `NativeRNFBTurboApp` ([NewArch-AD-18 E1](js-runtime.md#newarch-ad-18--raw-vs-wrapped-resolver-policy--accepted)) |
| Android background (quit/killed) is outside the event-proxy path | `ReactNativeFirebaseMessagingHeadlessService` (`HeadlessJsTaskService`); `AppRegistry.registerHeadlessTask('ReactNativeFirebaseMessagingHeadlessTask', …)` in `packages/messaging/lib/index.ts` |
| iOS background data messages couple shell method + event proxy | `RNFBMessaging+AppDelegate.m` — `signalBackgroundMessageHandlerSet` on shell, then `RNFBRCTEventEmitter` for `messaging_message_received_background` |
| iOS emitter implementation is legacy bridge API (Phase C debt) | `packages/app/ios/RNFBApp/RNFBRCTEventEmitter.m` — `bridge enqueueJSCall:@"RCTDeviceEventEmitter"` |

The deferral discriminator is **not** satisfied by structure alone: nothing in the messaging native tree requires EventEmitter cutover when the shell becomes a TurboModule.

**Testing:** Messaging is the highest-risk legacy-proxy package. Area-focused e2e must cover **event delivery**, not only turbo method calls — foreground message receipt, token refresh, notification-opened, and (on iOS) background handler timing against `signalBackgroundMessageHandlerSet`. Device validation is required where the harness cannot automate FCM delivery or AppDelegate background races. Escalate event cutover **only** if that testing proves the proxy fails. iOS `RCTRootView` / `addCustomPropsToUserProps` headless wiring is a separate shell implementation concern, not an event-path escalation trigger.

---

## NewArch-AD-12 — One commit per package — **Accepted**

Convert a whole package (all its legacy modules → all its specs) in one [change authoring](../../testing/authoring/loop.md#primary-loop) loop (`documentation?` before frozen `independent-review`); land it as one `feat(<pkg>)!: migrate <pkg> to TurboModules` (breaking: New Architecture required). Multiple specs ≠ multiple commits — they share `codegenConfig`, generated artifacts, podspec/gradle guards, and JS wiring that only build and pass e2e together.

---

## NewArch-AD-13 — Test harness: committed defaults + gitignored local overrides — **Accepted**

`tests/globals.js` and `tests/app.js` keep the **committed defaults** (`RNFBDebug = false`, full `platformSupportedModules`, durable product wiring such as the `NativeRNFBTurbo*` resolver routing). Local per-run choices (`RNFBDebug = true`, a focused module list) live in a small **gitignored overrides file** that the harness reads if present.

**Why:** Durable product wiring (e.g. routing `NativeRNFBTurbo*` through the resolver) currently shares files with ephemeral narrowing, so a `git checkout` revert of narrowing also drops product wiring — this already happened once. It also bites human developers who narrow locally and then lose or accidentally commit it. Separating committed defaults from a gitignored overrides file makes the durable wiring un-revertable and the local narrowing impossible to commit.

**Mechanism:**

- Committed **`tests/harness.overrides.example.js`** — the shape demonstrator. Heavily commented for a human or agent: what each field means, valid values, and exactly what to paste to narrow modules / enable `RNFBDebug`. Exports an empty/no-op override so copying it changes nothing until edited.
- Gitignored **`tests/harness.overrides.js`** — the real local file; developers/agents copy the example to this name and edit it.
- `tests/globals.js` / `tests/app.js` read `harness.overrides.js` if present, else fall back to committed defaults. Because `tests/app.js` uses `require.context` (Metro static analysis), the override must express module narrowing as a **filter list the harness applies to the static set**, not a dynamic `require`.

**Ordering caution (do this in order):** add `tests/harness.overrides.js` to `.gitignore` **first** and verify it is ignored (`git check-ignore`), **then** create the local file — so the real overrides file can never be accidentally tracked. The committed example file (`harness.overrides.example.js`) must **not** be ignored.

### NewArch-AD-13a — Optional overrides need a resolver stub (Metro dependency-map integrity) — **Accepted**

The optional `require('./harness.overrides.js')` in `tests/app.js` / `tests/globals.js` sits in a `try/catch`, so Metro treats it as an **optional dependency**. When the gitignored file is **absent** (the default), Metro 0.81.x (RN 0.78) **omits the unresolved optional dependency from the requiring module's serialized dependency-id array** instead of inserting a placeholder. That shifts every later dependency index down by one and drops the module's **final** dependency — surfacing at runtime, during the very first `App()` render, as `Requiring unknown module "undefined"`. It is deterministic and independent of caches, `node_modules`, `lazy` bundling, and RN version; it was masked whenever a developer happened to have a local `harness.overrides.js` present, and it breaks any clean checkout / CI that runs e2e without one.

**Decision:** `tests/metro.config.js` `resolveRequest` resolves `./harness.overrides.js` to a **committed empty stub** (`tests/harness.overrides.stub.js` → `module.exports = {}`) whenever the local file does not exist; a present local override resolves normally. The dependency then always resolves, so the dependency map stays intact.

**Why not just commit a real `harness.overrides.js`:** keeping the override gitignored (AD-13) preserves "local narrowing can never be committed"; the resolver stub restores Metro integrity without giving that up. Keep the `try/catch` as defense-in-depth. The stub must never carry overrides.

---

## NewArch-AD-16 — Phase S (async→sync conversion) — **Open**

Some RNFB methods are `Promise<T>` only because the legacy bridge forced async, while firebase-js-sdk is synchronous. TurboModules support sync JSI methods, so those can return to sync parity. **Discriminator:** keep `Promise<T>` when the native work has real latency (network / disk / keychain / token); convert only pure bridge-forced async.

**Open question driving the gap-analysis:** the "keep async if it does network/IO/disk" rule assumes firebase-js-sdk's sync methods do **not** do blocking IO for the same functionality. That must be verified per method (does the web SDK do the work in-memory, or defer it?), because if web is genuinely sync-and-non-blocking, RNFB may be able to be sync too. Do not lock the conversion list until that inventory exists. Blocked by NewArch-AD-9 (`requiresMainQueueSetup = NO`) — sync methods require it.

---

## NewArch-AD-17 — Spec contract + parity tests — **Accepted**

Jest-level tests, reused across packages:

1. **Resolution/enumeration contract** — **Accepted.** A fixture that models a TurboModule (methods **non-own on the prototype**, constants own; `Object.keys(raw) === []`) and asserts every spec method is callable through the **real wrapper** (`getNativeModule`/`getAppModule`). Catches the NewArch-AD-8 enumeration class — and now the NewArch-AD-14 Proxy behavior — in sub-second Jest instead of 30-minute e2e. Build alongside the Phase 0 re-implementation. **Must include a 2-host merge fixture** (two mock TurboModule hosts, disjoint method sets) that exercises the [NewArch-AD-14a routing composite Proxy](js-runtime.md#newarch-ad-14a--multi-host-merge-routing-composite-proxy-required-for-multi-module) — because Phase 0 (`app`/`utils` resolved as separate single-host surfaces) does not, yet Phase 1 (firestore/database) depends on it.

<a id="newarch-ad-171--jest-turbomodule-contract-test--accepted"></a>

### NewArch-AD-17.1 — Jest TurboModule contract test — **Accepted**

**Canonical file:** [`packages/app/__tests__/nativeModuleContract.test.ts`](../../../packages/app/__tests__/nativeModuleContract.test.ts)

**Describe block (grep anchor):** `TurboModule wrapper contract (NewArch-AD-17.1)`

**Scoped Jest command:**

```bash
yarn tests:jest -- packages/app/__tests__/nativeModuleContract.test.ts
```

**Full suite** (`yarn tests:jest`) must also stay green — the contract test is part of the global Jest run, not a separate harness.

**Fixtures required in that file:**

| Case | Asserts |
|------|---------|
| TurboModule host shape | Methods non-own on prototype; `Object.keys(raw) === []` |
| Single-host wrapper | Every spec method callable via `getNativeModule()` |
| 2-host merge (NewArch-AD-14a) | Routing composite Proxy dispatches to the correct host per method name |

**When required:** any change to [`nativeModule.ts`](../../../packages/app/lib/internal/registry/nativeModule.ts), `withTurboConstants`, or TurboModule wrapper behavior — re-run the scoped command above before closing `implementation_gate` or `review_gate`.
2. **Spec↔native parity** — **Accepted.** Assert each package's spec method-name set equals the union of Android `@ReactMethod` (generated Java spec) and iOS TurboModule protocol methods (generated ObjC spec header), and (NewArch-AD-11) the union across a package's specs has no duplicate names.

<a id="newarch-ad-172--spec-native-parity-test--accepted"></a>

### NewArch-AD-17.2 — Spec↔native parity test — **Accepted**

**Canonical file:** [`packages/app/__tests__/turboModuleSpecNativeParity.test.ts`](../../../packages/app/__tests__/turboModuleSpecNativeParity.test.ts)

**Describe block (grep anchor):** `Spec↔native parity (NewArch-AD-17.2)`

**Scoped Jest command:**

```bash
yarn tests:jest -- packages/app/__tests__/turboModuleSpecNativeParity.test.ts
```

**Helper:** [`specNativeParityHelper.ts`](../../../packages/app/__tests__/specNativeParityHelper.ts) — parses TS spec interfaces, Android generated `*Spec.java` `@ReactMethod` names, and iOS generated `@protocol NativeRNFBTurbo*Spec` method names.

3. **Codegen-up-to-date CI** — **Accepted.** Root `yarn codegen:verify` runs [`scripts/codegen-verify.mjs`](../../../scripts/codegen-verify.mjs) (wipe-then-regen via [`scripts/codegen-package.mjs`](../../../scripts/codegen-package.mjs) `--all`, including the test-app `testing` entry) then `git diff --exit-code` on the **library generated trees** ([NewArch-AD-5](codegen-and-toolchain.md#newarch-ad-5--commit-generated-code--accepted)). Test-app output is not committed and is not part of that diff. Wired in the CI lint job ([`.github/workflows/linting.yml`](../../../.github/workflows/linting.yml)).

<a id="newarch-ad-173--codegen-verify-ci--accepted"></a>

### NewArch-AD-17.3 — Codegen verify CI — **Accepted**

**Command:** `yarn codegen:verify`

**When required:** any change to `packages/*/specs/**` or Codegen/RN version bumps that could regenerate native artifacts — run before closing `implementation_gate` or `review_gate`.

**Git check:** library generated trees only — [NewArch-AD-5](codegen-and-toolchain.md#newarch-ad-5--commit-generated-code--accepted) (globs owned there; do not restate).

**Wipe-then-regen:** [`scripts/codegen-package.mjs`](../../../scripts/codegen-package.mjs) (invoked by package `android:codegen` / `ios:codegen` and by [`scripts/codegen-verify.mjs`](../../../scripts/codegen-verify.mjs)) must **delete each package's configured `--outputPath`** before CLI codegen writes ([NewArch-AD-22](codegen-and-toolchain.md#newarch-ad-22--codegen-is-wipe-then-regen-on-the-configured-outputpath--accepted)). ResultT inject is retired on the current mobile pin ([NewArch-AD-21](codegen-and-toolchain.md#newarch-ad-21--interim-ios-resultt-alias-without-full-codegen-regen--superseded-exit-complete) superseded).

**Why:** The current Jest mocks are plain enumerable objects and structurally cannot reproduce the enumeration bug that already cost an iteration; these tests close that blind spot and make iterations faster and higher quality.

**Determinism requirement:** `codegen:verify` is only meaningful if `yarn codegen` is reproducible. It resolves the RN/Codegen toolchain at run time, so the toolchain **must** be pinned to the app's RN line ([NewArch-AD-20](codegen-and-toolchain.md#newarch-ad-20--pin-the-rncodegen-toolchain-rn-bumps-are-coordinated-breaking-changes--accepted)); otherwise a host/CI with a drifted `@react-native/codegen` or `react-native` emits spurious drift (0.82/0.80 macros, podspec path changes) or masks real drift.

---
