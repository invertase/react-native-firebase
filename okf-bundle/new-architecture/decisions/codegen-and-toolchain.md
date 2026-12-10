---
type: Reference
title: 'NewArch ADRs: Codegen, naming and toolchain'
description: 'NewArch-AD-1, 2, 3, 5, 7, 20 to 24: New Architecture only, naming, typing, committed generated code, codegenConfig, RN/Codegen pins, wipe-then-regen, stock TurboModules, JNI CMake patch.'
tags: [new-architecture, turbomodule, codegen, adr]
timestamp: 2026-12-04T00:00:00Z
---

# NewArch ADRs: Codegen, naming and toolchain

Part of [New Architecture decisions (ADR)](../architecture-decisions.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## NewArch-AD-1 — New Architecture only — **Accepted**

One coordinated semver major across the monorepo. No dual old/new bridge per package (`functions` precedent: v24). The legacy bridge interop layer remains available to consumers via RN itself, but RNFB ships TurboModule-only.

**Why:** A per-package dual-bridge would multiply native surface and testing. A single coordinated break is cheaper to build and reason about.

---

## NewArch-AD-2 — Naming: `NativeRNFBTurbo*` — **Accepted**

Codegen spec/module names use the `NativeRNFBTurbo*` prefix (`NativeRNFBTurboAuth`, `NativeRNFBTurboFirestore`, …). Spec files must be prefixed `Native` per RN Codegen.

**Why:** Disambiguates from legacy `RNFB*` module names during transition; satisfies Codegen's `Native*` spec-file requirement.

**Web / macOS registration:** [`nativeModuleWeb.ts`](../../../packages/app/lib/internal/nativeModuleWeb.ts) registers JS-SDK shims by module name in the **registry object initializer** (not deferred to bottom-of-file calls) so `NativeRNFBTurbo*` keys exist before `RNFBNativeEventEmitter` instantiates during circular imports. When `APP_NATIVE_MODULE` changes, register **both** the legacy `RNFBAppModule` key and the turbo name. Missing that registration surfaces as a macOS blank window / `Native module NativeRNFBTurboApp is not registered`.

---

## NewArch-AD-3 — Strong Codegen typing — **Accepted**

Strong Codegen types wherever the API allows. Source of truth: `packages/*/lib/types/internal.ts`, native method inventories, firebase-js-sdk shapes. Use `Object` / open maps only where payloads are genuinely dynamic.

**Codegen-safe naming:** Spec methods and generated symbols must avoid language keywords or reserved identifiers across TypeScript, C++, Java, and ObjC++ targets. Known blockers: `delete` as a method name breaks generated native code; TypeScript primitive `object` is rejected by RN Codegen for NativeModule specs (`TSObjectKeyword`) — use a shaped type, Codegen `Object` for truly dynamic maps, or a named interface. Also avoid generated-target reserved words (`class`, `default`, `new`, `switch`, `case`, `try`, `catch`, `return`, `void`, `static`, `public`, `private`, `protected`, `namespace`, `operator`, `template`, `this`, `self`). If a legacy method already uses a reserved word, rename the spec method and keep the public JS API stable via the wrapper.

---

<a id="newarch-ad-5--commit-generated-code--accepted"></a>

## NewArch-AD-5 — Commit generated code — **Accepted**

**Library packages only:** `includesGeneratedCode: true`; commit Codegen output under `packages/*/android/.../generated` and `packages/*/ios/generated`, mirroring `packages/functions`. CLI `--source library`.

**Test app is not that contract.** `tests/package.json` must **not** set `includesGeneratedCode: true` — that makes CLI `--outputPath` the *final* dir and writes `tests/ios/ReactCodegen` / `tests/ios/Package.swift` while CocoaPods wants `tests/ios/build/generated/ios/ReactCodegen`. Test-app Codegen output is **build-time, not committed**. [`scripts/codegen-package.mjs`](../../../scripts/codegen-package.mjs) `testing` entry: `--source app`; CLI `--outputPath` is the RN app *base* (`ios` / `.`) because app codegen appends `build/generated/ios` and `android/app/build/generated/source/codegen`. Wipe those derived dirs **and** scrub/gitignore dumps at `tests/ios/Package.swift`, `tests/ios/ReactCodegen/`, `tests/ios/ReactAppDependencyProvider/`. Do not flatten test-app iOS output (keep nested `ReactCodegen`). Skip `scrubAppOnlyIosArtifacts`. That entry does **not** change library codegen.

**Guard (NewArch-AD-17.3):** CI runs `yarn codegen:verify` — wipe-then-regen ([NewArch-AD-22](#newarch-ad-22--codegen-is-wipe-then-regen-on-the-configured-outputpath--accepted)) then `git diff --exit-code` on the **library generated trees named above**. Test-app generated trees are not in that check.

---

## NewArch-AD-7 — `codegenConfig.name` = aggregate library name; one `codegenConfig` per package — **Accepted**

Each package has **one** `codegenConfig` whose `name` is an **aggregate library name** of the form `RNFB<Package>TurboModules` (e.g. `RNFBAppTurboModules`, `RNFBFunctionsTurboModules`, `RNFBFirestoreTurboModules`), **not** a module name. Multiple TurboModules in a package are listed under iOS `modulesProvider` (spec name → ObjC class) and live in the `specs/` dir; Android registers each shell in the package class. **One rule for every package**, single- and multi-spec alike — no degenerate exceptions.

**Why:** Multi-module packages (database ×5, firestore ×4) cannot name the library after one module, so the aggregate-library shape is mandatory for them; applying it everywhere gives a single rule reviewers can apply without thinking about spec count. The aggregate-library shape is the one RN documents and the one that generalizes.

**`functions` correction (one-time):** `functions` shipped with `codegenConfig.name: "NativeRNFBTurboFunctions"` (the *module* name). Rename to `RNFBFunctionsTurboModules` for consistency. **Downside: effectively none.** `codegenConfig.name` is the *generated-library* identifier (drives generated file/JNI/CMake target names) — it is **internal**, not a public/consumer symbol, and is **distinct from the module name** `NativeRNFBTurboFunctions` (the `RCT_EXPORT_MODULE` / `TurboModuleRegistry.get('NativeRNFBTurboFunctions')` key), which **stays unchanged**. The rename is mechanical: change `name`, re-run `yarn codegen` ([NewArch-AD-22](#newarch-ad-22--codegen-is-wipe-then-regen-on-the-configured-outputpath--accepted) wipe-then-regen removes the old library tree under the configured `outputPath`), and update `react-native.config.js` `cmakeListsPath` / shell imports **only if** those paths embed the old library name, then commit. Only risk is a build-wiring reference to the old library name outside the wiped tree; a clean codegen + build catches it. Track as a small standalone follow-up (low risk, no consumer impact).

**Gate:** every spec name appears as a `modulesProvider` key (iOS) and is registered in the package class (Android); `codegenConfig.name` matches `RNFB<Package>TurboModules`.

Reference: [`packages/app/package.json`](../../../packages/app/package.json) `codegenConfig`.

---

## NewArch-AD-20 — Pin the RN/Codegen toolchain; RN bumps are coordinated breaking changes — **Accepted**

Committed generated native artifacts ([NewArch-AD-5](#newarch-ad-5--commit-generated-code--accepted)) are **RN-version-specific templates**: CMake `target_compile_options` vs `target_compile_reactnative_options`, podspec `RCT_SCRIPT_RN_DIR` paths / `add_rncore_dependency`, and JSI/spec signatures all change across RN releases. `yarn codegen` stamps whatever `@react-native/codegen` + `react-native` the toolchain resolves **at run time**. If that diverges from the test app's RN, codegen emits artifacts that mismatch the app → the native build breaks and [`codegen:verify`](events-tests-process.md#newarch-ad-173--codegen-verify-ci--accepted) becomes environment-nondeterministic.

**This happened:** root `"@react-native-community/cli": "latest"` hoisted `@react-native/codegen@0.82` (and pulled `react-native@0.82`), while `packages/functions` carried a stray `"react-native": "^0.80.1"` devDep — together producing spurious 0.82/0.80 drift (CMake macro flip, functions podspec path/`add_rncore_dependency` changes) that would break the RN 0.78 build if committed.

**Decision:**

- Pin the RN/Codegen toolchain to the **mobile test app** (`tests/`) RN line via that workspace's dependencies — `react-native`, `@react-native/codegen`, and `@react-native-community/cli` fixed to the same line (no floating `latest` / `*` / stray package `react-native` devDeps). Do **not** use blanket root `resolutions` for those packages: the macOS e2e app (`tests-macos/`) may pin a different RN + `react-native-macos` pair. `yarn codegen` / `codegen:verify` must resolve the toolchain from **`tests/`**. Current pin values and the dual-app model live in [test app dependency pins](../../testing/test-app-dependency-pins.md) — do not restate version numbers here.
- **No floating specifiers** (`latest`, `*`, `^0.80`, …) for the RN toolchain in any workspace `package.json`. Individual packages must **not** declare their own `react-native` devDependency — rely on the hoisted version from the mobile test app (as `app-check` / `storage` do).
- Treat a React Native upgrade of the **mobile** app as **one coordinated breaking change**: bump `tests/` RN **and** regenerate all `generated/**`, rebuild native on iOS + Android, and re-run `codegen:verify` — in a single change. Bumping `tests-macos/` follows `react-native-macos` compatibility and does not by itself require codegen regen. See the **Updating React Native** checklist in [CONTRIBUTING.md](../../../CONTRIBUTING.md) and [test app dependency pins § When pins may move](../../testing/test-app-dependency-pins.md#when-pins-may-move).

**Why:** makes generated output reproducible everywhere (local + CI), prevents silent native-build breaks, and makes the RN coupling explicit and auditable.

---

## NewArch-AD-21 — Interim iOS `ResultT` alias without full codegen regen — **Superseded (exit complete)**

**Context (historical):** Consumer apps on RN **0.84+** require `using ResultT = Constants;` inside each codegen `Constants::Builder` ([RN #54919](https://github.com/facebook/react-native/pull/54919)). While the mobile test app was pinned to **0.78**, committed iOS headers omitted the alias, so an interim inject script patched headers after each 0.78 codegen pass.

**Exit (NewArch-AD-20 mobile bump):** The mobile app is on **RN 0.86.2**. Upstream `@react-native/codegen@0.86.2` emits `using ResultT = …` natively. The inject script (`scripts/patch-ios-codegen-resultt.mjs`) and its `codegen:verify` hook are **removed**. Regenerate with `yarn codegen:all` ([`scripts/codegen-package.mjs`](../../../scripts/codegen-package.mjs) from `tests/`).

**Do not reintroduce** the inject on the current mobile pin. macOS remains on 0.78 for the shell only and does not own codegen artifacts.

---

## NewArch-AD-22 — Codegen is wipe-then-regen on the configured outputPath — **Accepted**

**Decision:** Before every Codegen write to a package's configured `--outputPath`, **delete that directory entirely**, then run CLI codegen. Applies to:

- [`scripts/codegen-package.mjs`](../../../scripts/codegen-package.mjs) (mobile toolchain from `tests/`; used by each package's `android:codegen` / `ios:codegen` and by [`scripts/codegen-verify.mjs`](../../../scripts/codegen-verify.mjs))

ResultT inject ([NewArch-AD-21](#newarch-ad-21--interim-ios-resultt-alias-without-full-codegen-regen--superseded-exit-complete)) is **retired** on the current mobile pin (0.86 emits `ResultT` natively). Do not reintroduce `patch-ios-codegen-resultt.mjs` after wipe+regen.

**Why:** React Native Codegen does not reliably remove obsolete generated files when specs, `codegenConfig.name`, or templates change. Incremental overwrite leaves orphan classes / wrong library trees under the same `outputPath`, which break Android (`duplicate class`) or leave stale committed artifacts that [NewArch-AD-17.3](events-tests-process.md#newarch-ad-173--codegen-verify-ci--accepted) would not catch without a wipe. Wipe-then-regen makes the committed tree match a clean emit ([NewArch-AD-5](#newarch-ad-5--commit-generated-code--accepted)).

**Scope / limits:**

- Wipe targets **only** the configured `--outputPath` (e.g. `android/.../generated`, `ios/generated`). Hand-written sources outside that path (e.g. `RCTConvert+FIROptions`) are untouched.
- **Test app (`--source app`):** CLI `--outputPath` is the RN app *base* (`tests/ios` / `tests/`), not the artifact dir. RN appends `build/generated/ios` and `android/app/build/generated/source/codegen` — those derived dirs are `OUTPUT_PATHS.testing` and **are** the wipe targets. Also wipe/gitignore dumps at the iOS project base (`Package.swift`, `ReactCodegen/`, `ReactAppDependencyProvider/`) — [NewArch-AD-5](#newarch-ad-5--commit-generated-code--accepted). Do not wipe the whole `tests/ios/` tree.
- Wipe removes orphans **on the same path**. A **sibling** wrong tree from a prior bad `outputPath` (e.g. `src/main/java/.../generated` vs `src/reactnative/java/.../generated`) still needs a one-time manual delete. Keep **one** canonical tree; align shell imports, `build.gradle` `sourceSets`, and `cmakeListsPath`.
- After a `codegenConfig.name` rename ([NewArch-AD-7](#newarch-ad-7--codegenconfigname--aggregate-library-name-one-codegenconfig-per-package--accepted)), wipe clears the old library under `outputPath`; update `cmakeListsPath` / imports only when those paths embed the old name.

**Related:** [NewArch-AD-5](#newarch-ad-5--commit-generated-code--accepted), [NewArch-AD-7](#newarch-ad-7--codegenconfigname--aggregate-library-name-one-codegenconfig-per-package--accepted), [NewArch-AD-17.3](events-tests-process.md#newarch-ad-173--codegen-verify-ci--accepted), [NewArch-AD-20](#newarch-ad-20--pin-the-rncodegen-toolchain-rn-bumps-are-coordinated-breaking-changes--accepted), [NewArch-AD-21](#newarch-ad-21--interim-ios-resultt-alias-without-full-codegen-regen--superseded-exit-complete).

---

## NewArch-AD-23 — Stock upstream TurboModules; no alternate native framework — **Accepted**

**Decision:** New Architecture support stays on canonical upstream React Native TurboModules (Codegen specs, generated artifacts, Kotlin/Java spec implementations, and the thin Objective-C++ `getTurboModule:` adapter). Swift and Kotlin are implementation languages behind that contract. They are not a reason to change the module framework.

**Alternatives considered and rejected:**

- Expo Modules API. Swift/Kotlin-first, but adds the `expo` dependency. That dependency is outside the external list RNFB already ships.
- Nitro. Direct Swift↔C++ without an Objective-C++ adapter, but it is a third-party module ABI, also outside that list.

**Why:** `react-native` is already an unavoidable dependency. A second module framework is not. The language migration (Swift business logic, Kotlin spec implementations, Swift/Kotlin tests) does not change this.

**Not this decision:**

- NewArch-AD-1 rejects a dual old/new bridge. It does not choose among TurboModules, Expo Modules, and Nitro.
- NewArch-AD-12 governs the original TurboModule cutover commit (`feat(<pkg>)!: migrate <pkg> to TurboModules`). Later language-port slices are separate commits and do not re-open NewArch-AD-12.

---

## NewArch-AD-24 — JNI deprecation CMake patch until min RN ≥ 0.89 — **Accepted**

**Context:** React Native **0.89+** deprecates the `JavaTurboModule::invokeJavaMethod` overload that takes a cached `jmethodID` ([facebook/react-native#59619](https://github.com/facebook/react-native/pull/59619)). RNFB still commits library JNI under each package's `generated/jni/` for TurboModules ([NewArch-AD-5](#newarch-ad-5--commit-generated-code--accepted)). Stock codegen continues to emit the legacy call shape so builds keep working on React Native versions **before** 0.89. On 0.89+, `target_compile_reactnative_options` turns deprecation warnings into errors (`-Werror`), breaking all library codegen CMake targets.

**Decision:** After each successful **library** Android wipe-then-regen ([NewArch-AD-22](#newarch-ad-22--codegen-is-wipe-then-regen-on-the-configured-outputpath--accepted)), [`scripts/codegen-package.mjs`](../../../scripts/codegen-package.mjs) post-processes `jni/CMakeLists.txt` to append `target_compile_options(<react_codegen_* target> PRIVATE -Wno-error=deprecated-declarations)` with a stable `# RNFB:` marker comment. Scope: **16** library packages (not `testing` app codegen). Idempotent on re-run.

**Why not regenerate call sites now:** The replacement `invokeJavaMethod` overload exists only from RN **0.89**; rewriting committed `.cpp` output would break the documented compatibility window for older React Native lines still supported alongside the mobile test app pin.

**Exit criterion:** When RNFB's minimum supported React Native is **≥ 0.89**, run `yarn codegen:all` with a 0.89+ toolchain so upstream templates emit the new overload, commit regenerated JNI, and **remove** this CMake post-process (delete `patchAndroidJniDeprecationCMake` and the marker block from committed `CMakeLists.txt` files).

**Related:** [NewArch-AD-5](#newarch-ad-5--commit-generated-code--accepted), [NewArch-AD-22](#newarch-ad-22--codegen-is-wipe-then-regen-on-the-configured-outputpath--accepted), [agent-command-policy § TurboModule codegen](../../testing/commands/native.md#turbomodule-codegen).

---
