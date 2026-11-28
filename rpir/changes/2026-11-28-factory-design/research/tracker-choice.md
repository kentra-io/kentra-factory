# Issue tracker: summary and proposed solution

Date: 2026-11-28. Sums up the tracker research for open question 5 of the
spec. Detail is in the linked reports; the hands-on results below come from
spikes on the factory host and are not repeated in those reports.

## Conclusion

- **Premise that decides it:** the console is a view over what agents use,
  not an editing board. Agents change tasks through the control plane; the
  owner acts through a few console buttons (rank, answer "Waiting on owner",
  add a task). A tracker's own UI is then a bonus, not a requirement.
- **Proposed: Backlog.md** in one tracker checkout per project, written only by
  the control plane. Under the premise it needs the least running: no server,
  database, login or backup, history from git, and fast JSON for the console's
  read-only view. It is also the pattern most agent builders use.
- **Fallback: Kaneo**, self-hosted, one instance for all projects. Pick it if
  we want a ready, good-looking board after all, or both Done and Cancelled as
  final states, at the cost of a server with Postgres and its own login.
- **Not chosen:** Plane (too heavy), Beads (a database, not files;
  breaking schema changes; reported bugs), Scrumboy, 4ga Boards, Vikunja, Kanboard and the
  rest (below).
- **Confidence:** medium. Footprint, states, JSON output and concurrency were
  tested hands-on. The read-only view is not built, and the owner has not yet
  looked at either UI.

## Kaneo, the fallback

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

## Backlog.md, the proposal

Backlog.md 1.57.4 (MIT, 7.5k stars), tested hands-on:

- Tasks are markdown files with YAML frontmatter; all 8 states render as
  columns in its web and terminal boards.
- `task list --json` takes 0.06 s and carries parent, dependencies, labels,
  priority and readiness; `task view --json` adds comments.
- 12 parallel creates gave no duplicate IDs; a conflicting edit fails with
  "retry" instead of losing data.

What it gives up, and how the design absorbs it:

- **Only the last state is final.** Done and Cancelled cannot both be; the
  control plane, which computes readiness itself, treats Cancelled as closed.
- **One board per repo, no login.** The console's read-only view covers all
  projects; Backlog.md's own board stays on localhost for quick looks.
- **Files must stay out of the code worktrees.** On code branches every
  worktree holds its own copy of the board and IDs collide across branches.
  Hence one tracker checkout per project with the control plane as the only
  writer (see [file-trackers.md](file-trackers.md)).

## What practitioners do

Almost nobody running agents runs a tracker server. Most drive Beads or
markdown files (Backlog.md, kanban-md) through a CLI or MCP and look at a
separate, often home-made board. Orchestrators with a built-in board (Vibe
Kanban) are fading. See [agentic-boards.md](agentic-boards.md). We differ in
one way only: our console is the single pane of glass, so the separate board
is ours, as a read-only view.

## Everything evaluated

| Tool | Result | Why not chosen |
|---|---|---|
| Plane CE | ~2 GiB, 13 components | Too heavy; liked otherwise |
| Huly, OpenProject | 3.3 / 1.9 GiB | Heavy; no REST or global states |
| Vikunja, Kanboard | 57 / 54 MiB | Owner found the UIs ugly; no state groups |
| Scrumboy 3.45.0 | 14 MiB, 1 container | No comments; Cancelled can't be final; columns only over MCP |
| 4ga Boards 3.3.16 | 362 MiB, 3 containers | No relations between cards, no priority field |
| Beads 1.3.4 | Dolt database, not files; best concurrency on one host; most popular | Not files, against the owner's preference; frequent breaking schema migrations (1.4 is one-way); bugs and bloat reported on HN; 0.4 s and ~145 MB per call against 0.06 s. Its single terminal state (`closed`) is the same limit Backlog.md has. `bd init` rewrites hooks, writes agent files and turns telemetry on, which a separate tracker checkout would contain |
| Beads + Bead Me Up, Scotty | Web board | 5 fixed columns; custom states not shown. Moot if the console is the view |
| Planka, Fizzy | — | Not OSI licences |
| It's a Plan | 6 services | Heavy |
| Others (Leantime, Redmine, Taiga, WeKan, Focalboard, Forgejo, git-bug, kanban-md, …) | — | See [light-trackers.md](light-trackers.md), [oss-issue-trackers.md](oss-issue-trackers.md), [pretty-trackers.md](pretty-trackers.md), [file-trackers.md](file-trackers.md) |

## Untested

- Every UI in a browser, including drag-and-drop. This is the owner's check.
- Kaneo: RAM under load, MCP, OIDC, upgrades, backup and restore, raising the
  rate limit.
- Backlog.md: editing in its web board, ID collisions with
  `checkActiveBranches` off, the control plane as sole writer in practice.

## Next step

The owner looks at Backlog.md's board and Kaneo and picks. The pick then
answers open question 5 and updates requirements 44–46.
