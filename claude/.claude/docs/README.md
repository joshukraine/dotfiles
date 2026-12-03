# Shared Documentation Index

Entry point for all cross-project documentation, workflows, and templates under `~/.claude/docs/`.

## PRD Workflow

Everything related to spec-driven (PRD-based) development lives in `prd-workflow/`.

| Document | Purpose | Consult When... |
| --- | --- | --- |
| [`prd-workflow/spec-driven-development.md`](prd-workflow/spec-driven-development.md) | Handbook: deviation tracking, checkpoints, document lifecycle, skill map | Implementing against a PRD, handling a deviation, running a phase boundary sync |
| [`prd-workflow/prd-authoring-guide.md`](prd-workflow/prd-authoring-guide.md) | How to write a PRD through structured brainstorming | Starting a new project, planning a major feature area |
| [`prd-workflow/templates/`](prd-workflow/templates/) | Starter files for new projects (`CLAUDE.md`, `docs/prd/` scaffolding) | Running `/bootstrap-prd` to scaffold a new project |

## Standalone References

| Document | Purpose | Consult When... |
| --- | --- | --- |
| [`label-taxonomy.md`](label-taxonomy.md) | Unified vocabulary for commits, branches, issues, and project boards | Naming a branch, choosing a commit type, setting up GitHub labels |
| [`model-selection-strategy.md`](model-selection-strategy.md) | Per-issue `model:` label convention — the tiering heuristic, the runbook to adopt it in a repo, and how the autopilot skills consume it | Triaging issues for model tier, adopting the convention in a new repo, changing how autopilot picks a build model |
| [`responsive-qa.md`](responsive-qa.md) | Verifying a layout at a mobile breakpoint so the result is trustworthy — viewport emulation vs. window resizing, the two assertions that prove the width took, and the fallbacks | **Before** checking any layout at a mobile width through a browser-automation MCP |

## Config Trim Initiative (Aug 2026)

Archive of the always-loaded-config ablation tracked in joshukraine/dotfiles#252, closed 2026-12-03 with nothing re-added. Neither file is live any more; both are kept as the record of what was cut and why.

| Document | Purpose | Consult When... |
| --- | --- | --- |
| [`attic-2026-08.md`](attic-2026-08.md) | Text quarantined out of the global `CLAUDE.md`, with the reason for each cut | Wondering why something is no longer in the global file, or considering adding a similar line |
| [`stumble-log.md`](stumble-log.md) | The record of the observation window (2026-08-01 to 2026-10-16) and its three entries | Checking what evidence the "re-add nothing" result rests on |

## Skills

Custom skills live in `~/.claude/skills/`. See the spec-driven development handbook — [`spec-driven-development.md`](prd-workflow/spec-driven-development.md) §7 "Skills in the Development Cycle" — for a full skill map and lifecycle stage guidance.
