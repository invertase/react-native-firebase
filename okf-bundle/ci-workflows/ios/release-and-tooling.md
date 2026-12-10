---
type: Reference
title: 'iOS CI: release archive, operations and pinned tools'
description: 'ios-release-archive job, operational notes, local stress iteration, and the pinned Homebrew utilities (applesimutils, xcbeautify) with how to update them.'
tags: [ci, ios, release, homebrew]
timestamp: 2026-12-04T00:00:00Z
---

# iOS CI: release archive, operations and pinned tools

Part of [iOS CI workflows](../ios.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

### `ios-release-archive` job — real-device archive validation

The simulator Release build does not exercise Xcode's real-device Archive
action or its install-style post-processing. This job therefore runs an
unsigned `generic/platform=iOS` Release archive (SPM-only; CocoaPods Firebase
is not supported with Firebase Apple SDK 13+). It requires no signing identity
or simulator.

After archiving, `.github/workflows/scripts/verify-ios-release-archive.sh`
checks each embedded binary's `@rpath` framework dependencies against the
frameworks present in the archived app. A failure names the missing framework
and referencing binary with an `[ios-release-archive] MISSING:` line.

This gate covers archive compilation and missing-framework embedding. It does
not launch the app and is not equivalent to a signed device or TestFlight test;
runtime-only failures still require a real launch. The SPM embedding decision
and its original failure mode are documented in
[`ios-spm-native-imports.md`](../../ios-spm-native-imports.md#runtime-framework-embedding).
A `"...xcframework-ios.signature"` (or `-ios-simulator.signature`) couldn't
be copied to `"Signatures"` failure from this job is a known Xcode Archive
bug, not a regression — see
[archive signature-copy collision](../../ios-spm-native-imports.md#archive-signature-copy-collision).

### Operational notes

- **macOS runner load / Spotlight** — GHA macOS hosts may run Spotlight indexing (or other disk-heavy work) at any time and saturate disk I/O. Disabling Spotlight is **not** an option for Xcode CI. Design for tolerance: longer grace windows, non-throwing `Server.send()`, Jet e2e retry on orchestration crashes, trimmed CI instrumentation ([CI baseload policy](simulator-reliability.md#ci-baseload-policy-instrumentation)), `resource-monitor` + `disconnect_context` for triage. Do not treat high `loadavg` alone as a misconfiguration.
- **Release vs debug** — matrix runs both; each has separate artifacts (`debug` / `release` in the artifact name).
- **Retry** — Pre-Boot retries up to 3 times with 60s between attempts (clean shutdown + boot each time). Jet e2e retries once on retryable WS / launch / coverage teardown / **cloud quota** failures (simulator reboot via `boot-simulator.sh` on iOS; cloud quota adds cooldown — [cloud API quota triage](../../testing/firebase-testing-project.md#ci-triage-cloud-api-quota-pressure)).
- **Do not boot the simulator only inside Detox** — historical races where the testee never sent “ready” to the Detox proxy; pre-boot remains mandatory.
- **CI helper scripts** (repo root relative):

| Script | Env vars | Role |
|--------|----------|------|
| `.github/workflows/scripts/simulator-logging.sh` | `RNFB_RECORD_SCREENS` (0/1), `RNFB_SIM_LOG_DIR`, `RNFB_SIM_LOG_STDOUT` | One filtered `sim-app.log` stream; optional sim video — sourced by `boot-simulator.sh` |
| `.github/workflows/scripts/wait-for-load-settle.sh` | `RNFB_LOAD_SETTLE_MAX_LOAD` (default **20**), `RNFB_LOAD_SETTLE_MAX_WAIT_SEC`, `RNFB_LOAD_SETTLE_POLL_SEC` | Poll host load immediately before Detox |
| `.github/workflows/scripts/resource-monitor.sh` | `RNFB_RESOURCE_MONITOR_INTERVAL_SEC` (default 10), `RNFB_RESOURCE_MONITOR_LOG` | Background `uptime` + `ps` snapshots during Detox |
| `.github/workflows/scripts/flake-summary.sh` | `RNFB_DETOX_LOG`, `RNFB_FLAKE_SUMMARY_OUT` | Post-run `rg` digest → `flake-summary.txt` |
| `.github/workflows/scripts/configure-apple-ci.sh` | `XCODE_VERSION` / `RNFB_CI_XCODE_SELECTOR`, `RNFB_IOS_SIM_RUNTIME`, `RNFB_CI_REQUIRE_IOS_SIM_RUNTIME` | Post-`setup-xcode` gate: stable Xcode major 27 + optional iOS 27 runtime pin |

Detox steps use `tee detox-step.log` and `exit ${PIPESTATUS[0]}` so the artifact preserves full output while the step still fails correctly.

### Local stress iteration (optional)

> **CI/manual mirror only.** The steps below reproduce CI deflake semantics on a developer machine. Local e2e runs must use [running-e2e.md](../../testing/running-e2e.md) only — do not substitute `boot-simulator.sh`, `resource-monitor.sh`, or `flake-summary.sh` for the canonical `:build && :test-cover` loop.

To deflake without pushing every change, mirror CI on a macOS machine or VM (SSH is fine): emulators → build → `boot-simulator.sh` (pre-boot, CI-only) → `wait-for-load-settle.sh` → `resource-monitor.sh` → `:test-cover` per [running e2e](../../testing/running-e2e.md) → `flake-summary.sh`. Wrap in a loop over `iterations` and collect `local-e2e-artifacts/iter-N-*` directories.

### Pinned Homebrew utilities

CI installs macOS build helpers from **vendored formulae** in `.github/homebrew-rnfb/Formula/` instead of live taps (`wix/brew`, `homebrew-core`). Each formula file is frozen in git with pinned `url`, source `sha256`, and bottle hashes — similar in spirit to SHA-pinned GitHub Actions.

| Formula | Version | Upstream source | Used in |
|---------|---------|-----------------|---------|
| `applesimutils.rb` | 0.9.12 | [wix/homebrew-brew](https://github.com/wix/homebrew-brew), pinned in vendored formula | iOS e2e (`tests_e2e_ios.yml`) |
| `xcbeautify.rb` | 3.2.1 | [homebrew-core](https://github.com/Homebrew/homebrew-core), pinned in vendored formula | iOS e2e + macOS e2e (`tests_e2e_other.yml`) |

**Workflow install** — both workflows call `.github/workflows/scripts/install-homebrew-rnfb.sh` (from repo root). Homebrew 6+ refuses bare `brew install --formula path/to.rb`; the script copies formulae into a local `invertase/rnfb` tap, trusts it once per job, then installs:

```bash
# iOS e2e (tests_e2e_ios.yml)
bash .github/workflows/scripts/install-homebrew-rnfb.sh applesimutils xcbeautify

# macOS e2e (tests_e2e_other.yml)
bash .github/workflows/scripts/install-homebrew-rnfb.sh xcbeautify
```

**Why** — Third-party taps can change formula definitions on every `brew update`. Vendoring avoids supply-chain drift and Brew 6 untrusted-tap warnings for live third-party taps. We still `brew trust invertase/rnfb` for the ephemeral local tap copy each job creates. The install script **uninstalls any existing `homebrew-core` (or other tap) install** of the same formula name first — GHA macOS images often preinstall `xcbeautify`, and Brew refuses same-name formulae from two taps.

#### When to update a pinned formula

- CI **Install brew utilities** fails after a macOS runner / Xcode image bump (common for `xcbeautify` Swift/`on_sequoia` conditionals).
- You need a newer **applesimutils** or **xcbeautify** feature or bugfix.
- A security advisory affects the pinned upstream release (bump `url` / version and checksums).

#### How to update a pinned formula

1. **Fetch the upstream formula** you want to vendor (usually `master`, or a specific commit if you need a known-good revision):

   ```bash
   # applesimutils (wix tap)
   curl -fsSL "https://raw.githubusercontent.com/wix/homebrew-brew/master/Formula/applesimutils.rb" \
     -o /tmp/applesimutils.rb

   # xcbeautify (homebrew-core)
   curl -fsSL "https://raw.githubusercontent.com/Homebrew/homebrew-core/master/Formula/x/xcbeautify.rb" \
     -o /tmp/xcbeautify.rb
   ```

2. **Record the upstream commit** (for the table above and the file header):

   ```bash
   # applesimutils
   gh api repos/wix/homebrew-brew/commits \
     -f path=Formula/applesimutils.rb -f per_page=1 \
     --jq '.[0].sha[:12]'

   # xcbeautify
   gh api repos/Homebrew/homebrew-core/commits \
     -f path=Formula/x/xcbeautify.rb -f per_page=1 \
     --jq '.[0].sha[:12]'
   ```

3. **Merge into `.github/homebrew-rnfb/Formula/<name>.rb`** — keep the RNFB header at the top (replace version + commit), then paste the upstream `class` body. Remove `head "..."` lines if present (frozen vendored formulae should not track moving branches). Example header:

   ```ruby
   # frozen_string_literal: true
   # RNFB CI vendored formula — do not install from third-party taps in workflows.
   # Upstream: wix/homebrew-brew @ <12-char-sha> — AppleSimulatorUtils <version>
   # Update: see okf-bundle/ci-workflows/ios.md#pinned-homebrew-utilities
   ```

4. **Verify locally on macOS** (from repo root):

   ```bash
   bash .github/workflows/scripts/install-homebrew-rnfb.sh <name>
   <name> --version    # xcbeautify
   applesimutils --help # applesimutils (no --version)
   ```

   If upgrading a formula already in your Cellar, uninstall first: `brew uninstall <name>`.

5. **Update this doc** — bump the version and upstream-commit columns in the table above.

6. **Open a PR** — CI will exercise the same install script as production workflows. Watch the **Install brew utilities** step timing (`applesimutils` often builds from source on `xcode-27`).

#### Local dev (optional)

Match CI with the install script, or install a single formula file via the script:

```bash
bash .github/workflows/scripts/install-homebrew-rnfb.sh applesimutils xcbeautify
```

See also `CONTRIBUTING.md` and `tests/README.md`.

**`applesimutils` on modern runners** — upstream bottles target older macOS releases; GHA `xcode-27` typically **builds from source** (needs Xcode). Expect a longer “Install brew utilities” step than `xcbeautify`, which usually installs from a matching bottle.
