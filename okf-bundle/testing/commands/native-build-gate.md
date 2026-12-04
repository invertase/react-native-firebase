---
type: Reference
title: 'Agent commands: install / patch / fmt gate'
description: 'Blocking install, patch, fmt and CocoaPods checks before any native :build, and the fmt / Apple Clang 21 trap.'
tags: [testing, agents, commands, ios, build]
timestamp: 2026-12-02T00:00:00Z
---

# Agent commands: install / patch / fmt gate

Part of [Agent command policy](../agent-command-policy.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

<a id="install-patch-fmt-gate-blocking"></a>

### Install / patch / fmt gate (blocking before native `:build`)

**Canonical owner** for install + patch freshness before Detox native builds. E2e docs link here — do not restate this procedure elsewhere.

**Before any** `yarn tests:ios:build`, `yarn tests:android:build`, or other Detox native build path:

1. **Root `yarn` MUST have run and exited 0** in this checkout. Required on a fresh checkout, after deleting `node_modules`, after pulling patch changes, and whenever patches may be stale. Do **not** start native `:build` until that install finished successfully.
2. Root `yarn` applies **`.yarn/patches`** (jet, detox, mocha-remote) and workspace **`patch-package`**. **`tests/patches/detox+20.51.0.patch`** is required for slotted iOS exact-base-or-fail allocation ([running e2e § iOS slot simulators](../e2e/slot-devices.md#ios-slot-simulators)) — it is **not** the Yarn Berry Detox patch. **macOS** still applies **`tests-macos/patches/react-native+0.78.3.patch`** (fmt **12.1.0**). **Mobile RN 0.86.2** ships fmt **12.1.0** upstream (no `tests/patches/react-native+*.patch` fmt bump). `tests` / `tests-macos` `prepare` is `patch-package` and must **not** be Nx-cache-skipped ([MonoTool-AD-12](../../monorepo-tooling/architecture-decisions.md#monotool-ad-12--never-nx-cache-prepare-when-the-script-is-patch-package--accepted)). Without the tests Detox patch applied, an occupied neutral slot may cause stock Detox to create a suffixed device outside the slot contract.
3. **Verify** the React Native fmt podspec reports version **≥ 12.1.0** (Xcode 26 / Apple Clang 21-safe floor for this pin). **Yarn exit 0 alone is not sufficient** — always run the check below before native `:build` (a prepare cache-skip historically left fmt at **11.0.2** despite a green install):

```bash
# Mobile toolchain (tests/) — required before ios/android :build
rg 'spec\.version|:tag' tests/node_modules/react-native/third-party-podspecs/fmt.podspec
# macOS app (tests-macos/) — required before macos :build (path may be workspace-local or hoisted)
rg 'spec\.version|:tag' tests-macos/node_modules/react-native/third-party-podspecs/fmt.podspec \
  || rg 'spec\.version|:tag' node_modules/react-native/third-party-podspecs/fmt.podspec
```

Expect `12.1.0` (or higher) on both `spec.version` and `:tag`.

Before **slotted** iOS `:test-cover`, also confirm `tests/patches/detox+20.51.0.patch` landed (expect a match; missing means an occupied neutral base can trigger stock Detox clone creation / suffix escape instead of exact-base-or-fail — [iOS slot simulators](../e2e/slot-devices.md#ios-slot-simulators)):

```bash
rg 'RN_E2E_SLOT_BASE_NAME' tests/node_modules/detox/src/devices/allocation/drivers/ios/SimulatorAllocDriver.js
```

4. If fmt is still **11.0.2** (or anything **< 12.1.0**): **STOP**. Re-run root `yarn` / fix patch application for **macOS** (including Nx `tests-macos:prepare` cache policy — [MonoTool-AD-12](../../monorepo-tooling/architecture-decisions.md#monotool-ad-12--never-nx-cache-prepare-when-the-script-is-patch-package--accepted)). On mobile 0.86+, fmt should already be ≥12.1.0 without a patch; if not, investigate the resolved `react-native` version. Do **not** invent Podfile `post_install` fmt hacks, `FMT_USE_CONSTEVAL` / `base.h` patches, c++17-for-fmt-only, or web-search workarounds.
5. **Before `yarn tests:ios:build` on a clean checkout:** run root `yarn` (which includes `yarn ruby:install`), then run **`yarn tests:ios:pod:install`** and wait for exit 0. Re-run the Pod install after `tests/ios/Podfile` / `Podfile.lock`, package podspec, or native dependency-resolution changes, and whenever `tests/ios/Pods` is absent. Root `yarn` does **not** create the CocoaPods xcconfig or file-list support files; the shared build invokes Detox/Xcode and does **not** provision them. CI installs the root bundle before yarn, then uses this same Pods-before-build order in `.github/workflows/tests_e2e_ios.yml`.
   - **Expected lockfile drift:** `yarn tests:ios:pod:install` commonly rewrites the `hermes-engine` `SPEC CHECKSUMS` entry in `tests/ios/Podfile.lock` (the prebuilt Hermes podspec checksum varies by host/cache). Keep the regenerated lockfile while building and testing — reverting it mid-run fails the CocoaPods sandbox/manifest sync check. After the run, restore `tests/ios/Podfile.lock` and never stage it with unrelated changes.

**Symptoms when violated:** Apple Clang 21 consteval errors compiling unpatched fmt **11.0.2**; missing `tests/ios/Pods` xcconfig or file-list support files; an occupied slotted iOS base causing stock Detox to create a suffixed simulator instead of failing (tests Detox patch-package skipped); agents inventing Podfile/fmt workarounds instead of re-running root `yarn` / fixing prepare cache policy.

### fmt / Apple Clang 21 (unpatched React Native)

- Unpatched RN **0.78** ships fmt **11.0.2**. On Xcode 26 / Apple Clang 21 that fails consteval builds.
- **Canonical fix (macOS 0.78):** root `yarn` applying `tests-macos/patches/react-native+0.78.3.patch` → fmt **12.1.0**. Mobile **0.86.2** already ships fmt **12.1.0**. See [install / patch / fmt gate](#install-patch-fmt-gate-blocking).
- **Trap:** yarn exit **0** does **not** prove a macOS patch landed. If Nx cache-skips `react-native-firebase-tests-macos:prepare` (`patch-package`), fmt stays at **11.0.2**. Durable policy: [MonoTool-AD-12](../../monorepo-tooling/architecture-decisions.md#monotool-ad-12--never-nx-cache-prepare-when-the-script-is-patch-package--accepted). **Always** run the fmt `rg` verification before native `:build`.
- **Never** invent Podfile `post_install` fmt hacks, `FMT_USE_CONSTEVAL`, `base.h` patches, or c++17-for-fmt-only as a substitute for a missed install/patch.
