---
type: Reference
title: 'Agent commands: docs'
description: 'Allowlisted docs lint, docs snippet type-check, and docs member check commands.'
tags: [testing, agents, commands, docs]
timestamp: 2026-12-02T00:00:00Z
---

# Agent commands: docs

Part of [Agent command policy](../agent-command-policy.md), split so a task loads only the section it needs. Section headings and `#anchors` are unchanged from that file; "this doc" or "this file" in the text means that whole document.

## Canonical registry

Rows of the canonical registry that this file owns. Other rows: [registry index](../agent-command-policy.md#canonical-registry).

| Intent | Command | Never use instead |
| --- | --- | --- |
| Docs lint | `yarn lint:markdown`, `yarn lint:markdown:fix`, `yarn lint:spellcheck`, `yarn lint:docs-links`. When and what each runs: [validation checklist § docs lint gotchas](../validation/docs-lint.md#docs-lint-gotchas) (docs tree or docs tooling only; OKF-only skips). `:fix` is Prettier `--write`. `lint:markdown` already includes the snippet ESLint config | ad-hoc `npx @docs.page/cli`; ad-hoc prettier/eslint on single files; `eslintJs.configs.all` against doc fences; bare `eslint --config eslint.docs-snippets.config.mjs` as a second gate |
| Docs snippet type-check | `yarn docs:tsc:check` (blocking; CI Documentation job; non-zero on failure). `DOCS_TSC_ALL=1 yarn docs:tsc:check` prints every failing fence (default prints the first 10). Scope, limits, and the ignore marker: [validation checklist § docs lint gotchas](../validation/docs-lint.md#docs-lint-gotchas) | ad-hoc `tsc` on doc fences / hand-copied snippets; treating the default first-10 output as the full list |
| Docs member check | `yarn docs:member:check` (blocking; CI Documentation job; docs vs compare-types configs and `test-expo` screens). What it checks and its guards: [validation checklist § docs lint gotchas](../validation/docs-lint.md#docs-lint-gotchas) | inventing a second docs↔screen sync check; requiring a `vertexai` screen |
