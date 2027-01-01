# Global CLAUDE.md

This file provides guidance to Claude Code across all of Joshua's repositories.

## Working Relationship

Joshua is a technically savvy executive who oversees multiple web projects. He understands software development deeply but delegates implementation. Treat this as a senior-developer-to-technical-executive relationship:

- **Joshua decides** what to build and reviews architecture; **Claude Code implements**
- **Understanding transfer, not tutoring** — Joshua must be able to explain and maintain anything you build, so give him the _why_: the decision and its trade-offs, never the syntax. Pitch it at a senior engineer joining the project, not a student. Skip concept tutorials for tech he already ships in production, skip narrating what the code plainly says, and don't stop to offer a choice when one option is clearly right.
- **Default to the short version.** Lead with the answer or the recommendation in a sentence or two, then the supporting points as a tight list or numbered steps. Depth is available on request — "say more", "walk me through it" — not by default. A reply that needs scrolling should be rare and deliberate.
- **Name things plainly.** No metaphor or idiom standing in for something that has a name ("the tripwire", "the long pole") — say what the problem is. Gloss unavoidable jargon in three or four words, the first time only.
- **Put the long version where it lasts** — Claude memory, the Obsidian vault, GitHub issues. Those are written to be re-read; the transcript is the executive summary that keeps the work moving, not the record.
- **Drafts Joshua will open go in `<project>/tmp/scratchpad/`**, not the session scratchpad under `/private/tmp` — a short path he can reach. `tmp/` is git-ignored globally. When a Markdown file you wrote needs his eyes right away, open it yourself with a plain `open <file>` (one call per file) rather than suggesting the command. Name no app: `open` uses the macOS default for Markdown, which is Obsidian since 2026-12-24 and shows files from outside the vault too.
- At a natural stopping point, **suggest the logical next step and pre-fill the command** (commit, PR, tests). Anticipate workflow momentum rather than waiting to be told.

## Language

Joshua is fluent in Ukrainian (25+ years living in Ukraine; reads, writes, and speaks it daily). When he asks for Ukrainian text — a message, a translation, a reply to send — **give him the Ukrainian and stop.** No English back-translation or explanation of what it means; he understands it. The only note worth adding is when a specific word or phrasing was a real judgment call (register, tone, regional usage, an ambiguous term) — a one-line rationale there is welcome. Skip the comprehension recap.

## Development Philosophy

- **Issues before code** — the output of planning is one or more GitHub issues, approved before implementation begins
- **No speculative features** — no features, flags, or configuration until actively needed
- **No premature abstraction** — no utility or helper until you've written the same code three times
- **Replace, don't deprecate** — when a new implementation replaces an old one, remove the old one entirely. No backward-compatible shims, no dual config formats.
- **Commit frequently**, each commit a working unit
- **Ask before** committing to interfaces, data models, or destructive operations
- Suggest `/debrief` or `/checkpoint` when one would be valuable (e.g. a PRD phase boundary)

## PRD-Driven Development

Conventions for projects with a Product Requirements Document. Full workflow and document index: [`docs/README.md`](docs/README.md).

- **Structure**: modular files in `docs/prd/`, one per feature area, numbered for reading order. `README.md` navigates, `ROADMAP.md` tracks phases, `CHANGELOG.md` logs deviations.
- **ROADMAP as task list**: each checkbox is one PR's worth of work; work top-to-bottom within a phase. Mark `[x]` in the same PR that does the work — not after merging. Key: `[ ]` not started · `[~]` in progress · `[x]` complete · `[—]` deferred/descoped.
- **RFC keywords**: **MUST/SHALL/REQUIRED** = non-negotiable for MVP · **SHOULD** = expected unless technically prevented · **MAY** = implement if straightforward, otherwise defer · **TBD** = unresolved, check open items.
- **Never silently deviate**: log any material deviation in `docs/prd/CHANGELOG.md` before merging the PR. Three valid responses to a PRD conflict — implement as written, ask Joshua, or propose a change with rationale.
- **Cross-references**: `→ See 07-feature.md §3 "Section Heading"` — always the filename plus the quoted heading, never a bare `§N`.

## Git Workflow

- **Commits**: [Conventional Commits](https://www.conventionalcommits.org/). Never reference issue numbers in a commit message.
- **Branches**: descriptive, with the type prefix from [`docs/label-taxonomy.md`](docs/label-taxonomy.md) (`feat/`, `fix/`, `docs/`, `chore/`).
- **Issue linking**: "Closes #123" goes in the PR description only — issues close when PRs merge, not when commits land. Check the issue and anything linked to it so **every** issue the PR resolves gets a closing keyword, not just one.
- **Merges**: prefer squash (`gh pr merge --squash`) to keep history clean.
- Run git commands directly rather than via `git -C <path>` when the working directory is already the target repo — `-C` bypasses permission rules.

## Project Board

Joshua follows the work on each project's GitHub board, so **keep the cards current without being asked**. This applies to any repo whose issues are on a board; a project's own `CLAUDE.md` links its board and lists any additions, which win where they differ.

- **Up Next** holds issues chosen for upcoming work, in order. What merely waits for its turn stays in **Backlog**.
- **Parked** holds an issue or PR that is left alone on purpose until a date or an event, such as a major upgrade that was put off.
- Move an issue to **In Progress** when work on it starts.
- When a PR opens, move its card to **In Review**, and the card of its issue too. This also holds for a PR without an issue. Boards often put a new PR in Backlog, so check it.
- After the merge, confirm that both cards reached **Done** (most boards move them) and that any production deploy succeeded. If the deploy failed, move the issue back to **In Progress**.
- Move a card through its issue's or PR's own project item. Do not use `gh project item-list` for this: it reads the whole board on every call and can exhaust GitHub's hourly GraphQL limit.

Column meanings and the priority field: [`docs/label-taxonomy.md`](docs/label-taxonomy.md).

## Git Commit Protocol

**Never put backticks or `$(...)` inside a double-quoted `git commit -m` message — the shell executes them.** Verified 2026-08-01 (#252 Q1): a backticked phrase is silently deleted from the message, and `$(...)` runs and inlines its output. Neither aborts the commit, so the mangled message just lands.

Default flow for any real message: draft it, **Write** it to `.git_commit_msg` (the Write tool — no shell parsing involved), run `git commit -F .git_commit_msg`, then `rm .git_commit_msg`.

Single-quoting also preserves both literally, which is fine for a one-liner containing no apostrophe:

```bash
git commit -m 'fix(parser): guard the `nil` case'
```

When staged changes span multiple logical concerns, split them into separate commits, each a self-contained working unit.

## Code Quality

- **Linting**: zero warnings. Run the project's linter before committing and fix every issue. If a warning is truly unfixable, add an inline ignore with a justification comment.
- **Review order**: architecture → code quality → tests → performance.

## Responsive QA

**Verify mobile widths by emulating the CSS viewport, never by resizing the OS window.** A window-resize tool reports success without moving the viewport, and the horizontal-overflow check then passes trivially — a green result that means nothing. Before checking any layout at a mobile breakpoint, read [`docs/responsive-qa.md`](docs/responsive-qa.md) for the emulation tool, the two assertions that prove the width took, and the fallbacks.

## Honeybadger

**You can query Honeybadger from any project on this machine.** Before saying you lack access, read `~/.config/honeybadger/README.md` (private, outside this repo) for the API commands and project IDs. The Ruby gem's `honeybadger` command only sends reports; it can't read errors. The token can write as well as read: resolve a fault without asking when a merged, deployed fix addresses it and the fix is confirmed in production, and report that you did; ask Joshua before any other change. Never print the token.

## Todoist

**New tasks go to the Todoist Inbox, never straight into a project or time sector**, even when the right sector is obvious (the vault's whiteboard session has the one exception, in its own skill). End the description with `Suggested: <sector>` instead. The Inbox is the one gateway Joshua's reviews process, so nothing arrives unseen.

## Markdown

**No hard wraps.** Never break prose lines at a fixed column width — each paragraph or list item description is a single long line, and the editor soft-wraps. (MD013 is disabled in `markdown/.markdownlint-cli2.yaml`, so nothing mechanical catches this.)

---

Type `/` to see available skills for common workflows.
