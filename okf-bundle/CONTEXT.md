---
type: Reference
title: okf-bundle structure
description: 'How the knowledge bundle is laid out, where a new fact goes, how to move text without breaking #anchors, and where the layout deliberately departs from ICM defaults.'
tags: [okf, structure, routes, documentation]
timestamp: 2026-12-04T00:00:00Z
---

# okf-bundle structure

The bundle is the factory shelf for changing this repo: stable reference that agents load per task. The root `AGENTS.md` routes by change type to [routes/](routes/index.md); each route names the shelf files and commands for that change. [index.md](index.md) is the OKF catalog of every topic. Policy for what may be written here: [documentation-policy.md](documentation-policy.md).

## Layout

| Path | Job |
| --- | --- |
| `index.md` | OKF catalog (`okf_version`), one line per topic owner |
| `routes/` | One file per change type: work type, tier, files per step, exact commands, what that diff does not need. Routes link to owners and hold no rules |
| `testing/` | Testing owners. `testing/index.md` lists every file |
| `testing/commands/`, `authoring/`, `validation/`, `e2e/`, `code-coverage/` | Task-sized sections of `agent-command-policy.md`, `change-authoring-workflow.md`, `validation-checklist.md`, `running-e2e.md`, `coverage-design.md` |
| `ci-workflows/`, `monorepo-tooling/`, `new-architecture/`, `packages/<pkg>/` | Area owners, each with an `index.md` |
| `ci-workflows/ios/`, `new-architecture/decisions/` | Task-sized sections of `ci-workflows/ios.md` and `new-architecture/architecture-decisions.md` (the ADR catalog keeps a one-line decision index) |
| `**/*work-queue.md` | Grandfathered ephemeral queues; never create new ones ([work-queue documents](documentation-policy.md#work-queue-documents)) |

## Writing here

- Every file starts with frontmatter (`type`, `title`, `description`, `tags`, `timestamp`); quote a value that contains `: `. The first heading names the file.
- One home per fact: link to the owner instead of copying. Add new topics to `index.md` (and `testing/index.md` for testing).
- Keep a file small enough that one route step loads it with its siblings in under about 8,000 tokens; split by section rather than trimming rules ([Efficiency](documentation-policy.md#efficiency)).
- Moving a section: move it verbatim, keep its heading text, and leave an `<a id="...">` for each of its anchors in the old file's anchor list, pointing at the new file. Files outside the bundle (code comments, CI, `CONTRIBUTING.md`, private skills) link to old paths and anchors.
- New text after a frozen review needs another `independent-review` ([OKF update contract](documentation-policy.md#okf-update-contract)).

## Check

The [OKF bundle review](testing/validation/okf-review.md#okf-bundle-review) during frozen `independent-review` is the check for this tree: canonical location, DRY, Efficiency, link hygiene, Durability.

## Where this layout departs from ICM defaults

Kept on purpose, OKF conventions win where they conflict:

- **Catalogs are `index.md`, not `CONTEXT.md`.** OKF names folder catalogs `index.md`. Folders here are shelves of reference, not pipeline stages, so they have no Inputs / Process / Outputs contracts; the change authoring loop is the pipeline and lives in `testing/authoring/`.
- **`index.md` uses bundle-root links (`/testing/...`).** That is the existing OKF catalog style. A link checker must resolve a leading `/` against `okf-bundle/`, not the filesystem root.
- **Old paths stay as catalogs.** `agent-command-policy.md`, `change-authoring-workflow.md`, `validation-checklist.md`, `running-e2e.md`, `coverage-design.md`, `ci-workflows/ios.md` and `new-architecture/architecture-decisions.md` keep their intro, any agent rule, a file list, and an `<a id>` for every old anchor, instead of an `index.md` inside each new subfolder. External referrers keep working and each subfolder still has one catalog (its sibling file).
- **`AGENTS.md` keeps a few repo-wide rules** (command allowlist, change authoring evidence, public vs ephemeral, PR scope) as one-line links. It is the only file every agent is sure to load.
- **`testing/commands/constraints.md` restates other command rows** as one plain-text block for pasting into prompts. It predates this layout; each line's owner is a registry or trap section in `testing/commands/`.
- **`testing/code-coverage/`**, not `coverage/`: the repo `.gitignore` ignores every folder named `coverage`.
