# Issue tracker: summary and proposed solution

Date: 2026-11-28. Sums up the tracker research for open question 5 of the
spec. Detail is in the linked reports; the hands-on results below come from
spikes on the factory host and are not repeated in those reports.

## Conclusion

- **Proposed: Kaneo**, self-hosted, one instance for all projects. It is the
  smallest thing that gives the owner a good-looking board today and gives the
  control plane a real API, with nothing for us to build first.
- **Fallback: Backlog.md** in one tracker checkout per project, written only by
  the control plane. Pick it if files in git matter more than a ready board;
  the price is building our own board in the console.
- **Not chosen:** Plane (too heavy), Beads (not file-based any more, fixed
  terminal state, invasive), Scrumboy, 4ga Boards, Vikunja, Kanboard and the
  rest (below).
- **Confidence:** medium. Footprint, states and API were tested hands-on. Nobody
  has used any of these UIs for real work yet; the owner's look decides.

## Why Kaneo

| Need | Kaneo 2.50.0 (measured) |
|---|---|
| Looks | Linear-style: board, list, calendar, Gantt, backlog views |
| Footprint | 211 MiB idle, 2 containers (app, Postgres 16); Plane is ~2 GiB and 13 |
| Per-project states | 8 columns per project created over REST; a column is the state |
| Done and Cancelled | Both can be final (`isFinal`), the only light option where both are |
| Relations | Sub-tasks, blocks, related |
| Labels, priority, comments | Yes |
| Agent interface | REST with OpenAPI, API keys, MCP module, CLI |
| Licence, activity | MIT, ~9.9k stars, release 19 Nov 2026 |

How it fits the spec's model:

- **Project-local tasks, global ranking in the console.** Kaneo holds each
  project's tasks and states; the console keeps the CEO's cross-project order
  as its own state, as already decided.
- **One writer of record.** Agents never hold Kaneo keys. They ask the control
  plane ("move X to Reviewing", "comment on X"), which calls Kaneo. This keeps
  the rule that containers hold no tokens.
- **History.** The control plane logs each transition it makes (task, from,
  to, actor, time), so history does not depend on Kaneo's activity feed.

What it gives up:

- **No state groups**, only `isFinal`. The console maps states to
  backlog / started / done.
- **No trusted-header login.** Use its own login (or OIDC) behind Tailscale
  Serve; one owner account.
- **API keys limited to 100 requests a minute** by default. The limit is a
  server setting, so our instance can raise it.
- **Postgres, not SQLite**: backup is a `pg_dump`, not a file copy.
- **No modules or cycles**: labels plus dates, as in every light option.
- Labels are per workspace, not per project.

## Why Backlog.md is the fallback

Backlog.md 1.57.4 (MIT, 7.5k stars), tested hands-on:

- Tasks are markdown files with YAML frontmatter; all 8 states render as
  columns in its web and terminal boards.
- `task list --json` takes 0.06 s and carries parent, dependencies, labels,
  priority and readiness; `task view --json` adds comments.
- 12 parallel creates gave no duplicate IDs; a conflicting edit fails with
  "retry" instead of losing data.

Against Kaneo it loses:

- **Only the last state is final.** Done and Cancelled cannot both be; one
  becomes Done plus a label, or the console treats it as closed.
- **One board per repo, no login.** The cross-project board, and any board
  outside localhost, is ours to build in the console.
- **Files must stay out of the code worktrees.** On code branches every
  worktree holds its own copy of the board and IDs collide across branches.
  Hence one tracker checkout per project with the control plane as the only
  writer (see [file-trackers.md](file-trackers.md)).

## What practitioners do

Almost nobody running agents runs a tracker server. Most drive Beads or
markdown files (Backlog.md, kanban-md) through a CLI or MCP and look at a
separate, often home-made board. Orchestrators with a built-in board (Vibe
Kanban) are fading. See [agentic-boards.md](agentic-boards.md). We differ in
one way that matters: our console already is the single pane of glass, so a
server tracker behind the control plane costs us no extra surface.

## Everything evaluated

| Tool | Result | Why not chosen |
|---|---|---|
| Plane CE | ~2 GiB, 13 components | Too heavy; liked otherwise |
| Huly, OpenProject | 3.3 / 1.9 GiB | Heavy; no REST or global states |
| Vikunja, Kanboard | 57 / 54 MiB | Owner found the UIs ugly; no state groups |
| Scrumboy 3.45.0 | 14 MiB, 1 container | No comments; Cancelled can't be final; columns only over MCP |
| 4ga Boards 3.3.16 | 362 MiB, 3 containers | No relations between cards, no priority field |
| Beads 1.3.4 | Dolt database, not files | One terminal state; `bd init` rewrites hooks and agent files, turns telemetry on; fast schema churn |
| Beads + Bead Me Up, Scotty | Web board | 5 fixed columns; custom states not shown |
| Planka, Fizzy | — | Not OSI licences |
| It's a Plan | 6 services | Heavy |
| Others (Leantime, Redmine, Taiga, WeKan, Focalboard, Forgejo, git-bug, kanban-md, …) | — | See [light-trackers.md](light-trackers.md), [oss-issue-trackers.md](oss-issue-trackers.md), [pretty-trackers.md](pretty-trackers.md), [file-trackers.md](file-trackers.md) |

## Untested

- Every UI in a browser, including drag-and-drop. This is the owner's check.
- Kaneo: RAM under load, MCP, OIDC, upgrades, backup and restore, raising the
  rate limit.
- Backlog.md: editing in its web board, ID collisions with
  `checkActiveBranches` off.

## Next step

The owner looks at Kaneo (and Backlog.md's board) and picks. The pick then
answers open question 5 and updates requirements 44–46.
