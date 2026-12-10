---
type: Reference
title: 'Validation: prepare, compile, API reference, type parity'
description: 'Prepare and tsc commands, reference:api, compare:types review-gate bar, and the TypeDoc redirect audit trigger.'
tags: [testing, validation, tsc, compare-types]
timestamp: 2026-12-02T00:00:00Z
---

# Validation: prepare, compile, API reference, type parity

Part of [Validation checklist](../validation-checklist.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Prepare and compile

Repo root. **Agents:** [agent command policy](../agent-command-policy.md) — only these invocations; never `yarn workspace … prepare` or package-scoped `yarn run build` for diagnostics.

```bash
yarn                                  # install + postinstallDev (lerna:prepare + ruby:install)
yarn lerna:prepare                    # after packages/*/lib/** edits — transpiles lib → dist/module via each package prepare target
yarn tsc:compile
yarn tsc:compile:consumer
yarn tsc:compile:test-expo         # when test-expo/** TS in the diff — [agent command policy](../agent-command-policy.md); never `cd test-expo && tsc`
yarn attw:check                    # scoped attw + Expo plugin smoke; allowlisted pack stage — [Types-AD](../architecture-decisions.md)
```

`yarn lerna:prepare` runs each package **`prepare`** script (`build` then `compile`/bob). That is the canonical **`lib/**`→`dist/module/**`** path. Do **not** use `cd packages/<pkg> && yarn compile` as a substitute — `compile` is a step **inside** `prepare`, not a standalone agent entrypoint.

**Blocking:** `yarn` and `yarn lerna:prepare` must **exit 0 before any other command** (Jest, tsc, e2e, Metro, builds) — never parallelize. [Agent command policy § prepare must finish first](../commands/core.md#prepare-must-finish-first); e2e pre-flight: [running e2e § prepare completion gate](../e2e/preflight.md#prepare-completion-gate-blocking). **Before native `:build`:** [install / patch / fmt gate](../commands/native-build-gate.md#install-patch-fmt-gate-blocking) (fmt **≥ 12.1.0**).

## API reference and type parity

```bash
yarn reference:api                    # after consumer tsc
yarn compare:types                    # remove stale config entries when fixed
```

Configs: `.github/scripts/compare-types/configs/`. Package workflows define ordering (e.g. [pipelines](../../packages/firestore/pipeline-implementation-workflow.md#compare-types-gap-analysis)).

When **`typedoc.json` or `packages/*/typedoc.json`** changes anything that can alter reference URL structure, also run the [legacy redirect audit](../../documentation-site-maintenance.md#redirect-audit-required-when-typedoc-config-changes) (verify every `docs.json` → `redirects` target; add mappings for newly orphaned legacy `/reference/...` paths).

For any package registered in `compare:types`, type parity is a **review-gate requirement**, not a best-effort signal. Before closing `independent-review`, the touched package must have:

- no undocumented differences,
- no stale config entries,
- and any intentional RN-only exports documented in that package config to the [compare-types justification bar](../../../.github/scripts/compare-types/README.md#justification-bar).

If `yarn compare:types` fails because of unrelated packages, keep the touched package's result in the handoff and add/fix a work-queue item for the unrelated drift. Do not close a review gate for a registered package when its own compare-types output is failing.
