---
type: Reference
title: 'E2e: full suite orchestrator'
description: 'yarn test:full flags, deterministic release, overlapping verify / Jest, and scratch paths.'
tags: [testing, e2e, full]
timestamp: 2026-12-02T00:00:00Z
---

# E2e: full suite orchestrator

Part of [Running e2e tests](../running-e2e.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

<a id="run-full-tests"></a>

### Full suite orchestrator (`yarn test:full`)

`scripts/run-full-tests.sh` is the **prescribed full gate** for pre-merge validation in a single worktree. It runs install → Apple pods (ios ∥ macos) → parallel verify (builds, tsc, attw, lint, jest, android/ios unit) → `:test-cover` e2e with coverage post-process. attw ∥ ios unit: [Types-AD-5](../architecture-decisions.md#types-ad-5--pack-ignores-nested-ios-unit-build-trees--accepted).

<a id="overlapping-verify-jest"></a>

**Overlapping verify / Jest:** when several worktrees run `yarn test:full` (or the verify phase) concurrently while Apple `:build` writes under `tests/ios/build` / `tests-macos/macos/build`, a Jest walk that recurses those trees can hit ENOENT (live SPM extracts) or SIGSEGV under multi-worker verify. Committed-harness scans skip `build` / `Pods` / `DerivedData` (and similar) directories — [`packages/app/__tests__/harnessCommittedDefaults.test.ts`](../../../packages/app/__tests__/harnessCommittedDefaults.test.ts). If verify still flakes under heavy overlap, retry that worktree’s verify (or the full command) once; do not treat a single ENOENT/SIGSEGV under sibling `:build` as product failure.

**Deterministic by default:** every run performs scoped `yarn tests:e2e:release --devices` + check before e2e, and the same release after (pass or fail). That release clears the Metro, Jet, Firebase emulator suite, test apps, and AVD/sims this checkout's runs [recorded](preflight-host-clear.md#run-record) — `--devices` adds device teardown on top of the port release, not instead of it ([release script default](../../../scripts/e2e/release-e2e-resources.sh)). A port held by another owner fails the pre-flight check instead of being killed. `yarn test:full` never wipes the machine; the old `--clear-whole-host` flag now exits 2 and points to the [manual machine wipe](preflight-host-clear.md#manual-machine-wipe). Fast reuse / tight edit loops use the decomposed `yarn tests:*` commands in this doc — not `yarn test:full`.

```bash
yarn test:full                              # serial unslotted e2e (ios → android → macos; Metro switch)
yarn test:full --slot 3                     # slotted parallel e2e (1× android ∥ 1× ios ∥ 1× macos)
yarn test:full --verbose                    # stream output (default: compact status + LOGDIR logs)
```

| Flag | Default | Purpose |
| --- | --- | --- |
| `--slot N` | off (serial) | Parallel slotted e2e in this worktree. `N` must be a [slot index](environment.md#e2e-slot-index) `export-slot-env` would accept. Each platform subprocess gets its own `eval "$(yarn tests:e2e:export-slot-env <platform> N)"` — **never** one android export for all three. |
| `--verbose` | off | Stream step output. Default prints one status line per phase; full logs under `${TMPDIR:-/tmp}/rnfb-full-*` (preserved on failure). |

<a id="e2e-scratch-paths"></a>

**Scratch paths:** RNFB's e2e and fixture scripts write logs and scratch files outside the checkout only under `${TMPDIR:-/tmp}`: the `yarn test:full` LOGDIR, the release recheck output (one file per run, removed on exit), the Metro log, the Firebase emulator log (`RNFB_EMULATOR_LOG`), and the test-expo / test-rn-bare logs and DerivedData. A caller that points `TMPDIR` at a per-run directory removes all of them by deleting it. The Metro cache is separate ([packager start](recovery.md#packager-start)): point `RNFB_METRO_CACHE_ROOT` into the same directory to include it. Explicit path overrides (`RNFB_*_LOG`, `RNFB_TEST_RN_BARE_*`, `RNFB_TEST_EXPO_*`) still win; CI workflows pin the paths they upload as artifacts.
