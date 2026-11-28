# Issue tracker: top 3 for a tracker shipped with kentra-rpir

**Decided (2026-11-28): Backlog.md**, shipped with kentra-rpir, tasks edited
on the main checkout only, milestones as a checklist. The owner dropped Beads
for its bloat and bugs, accepted one final state and string metadata, and
chose to adapt kentra-rpir rather than fork. The spike is in
[backlogmd-rpir-spike.md](backlogmd-rpir-spike.md). The ranking below is the
step before that decision.

Date: 2026-11-28. Replaces the earlier summary in this file, which assumed the
control plane was the only writer. Evidence is in the linked reports, the
spikes on the factory host, and a source check of each tool at its latest
release (Beads v1.3.4, Backlog.md 1.57.4 at commit 92be610, Kaneo v2.50.0,
kentra-rpir 0.7.1).

## Criteria

- **kentra-rpir ships with a tracker.** Standalone kentra-rpir users get it
  too, so it must install with the plugin's own tooling (no server), carry an
  MIT-compatible licence, and leave a user's repo tidy.
- **A task is one change: one milestoned-plan-dag.** The project lead (product
  owner and tech lead in one, for now) creates it in the project.
- **Agents write it themselves**, from the project context: worktrees on the
  host and agents in containers. No path through the control plane.
- **Simplicity and elasticity** come first: few moving parts, and room for
  kentra-rpir to add metadata later, by schema plus migration if needed.
- **Plus:** plan progress (milestones) is visible on the board.
- **Not a factor:** CLI latency (a task takes about 15 minutes), storage format,
  upstream schema churn (we can migrate).
- **Still a factor:** reported bugs and bloat.

## Conclusion

1. **Beads**: the best fit. A change maps onto it directly: the change is an
   epic, each milestone a child issue, and the plan's `depends-on` edges are
   Beads `blocks` links, so `bd ready` lists the milestones that can start.
   It has typed, schema-checked metadata for kentra-rpir's own fields. Every
   worktree of a project writes one shared database, so a lead's progress is
   on the board the moment it is written. It is also what most agent builders
   already use. Its costs: a reputation for bugs and bloat, a setup that
   writes files into the user's repo, and an open question about containers.
2. **kentra-rpir's own format, grown into a tracker**: the simplest fit. The
   change folder already is the task and the spec's `status` already is its
   state, so nothing else is installed and nothing can drift. Its cost is that
   we build and maintain the board, the backlog, priority, labels and
   relations.
3. **Backlog.md**: the plainest fit, with a board standalone users get for
   free. It is the weakest on both main criteria. Custom metadata is not
   supported through its CLI, MCP or JSON. A state change made in a worktree
   is a file edit on that branch, which reaches the main board only through a
   merge or its cross-branch scan.

Out: **Kaneo**, the best UI tested. A server cannot ship inside a plugin, and
agents writing it themselves would need API keys, which containers do not
hold (requirement 20).

**Recommendation:** Beads, behind a thin kentra-rpir adapter so pick 2 stays
possible. Spike the untested points below first. If Beads fails them, take
pick 2.

**Confidence:** medium. The metadata and worktree findings come from source
and the spike. Containers, a clean setup and the day-to-day bug rate are
untested.

## 1. Beads

**How kentra-rpir would use it.**

- `bd init` once per project.
- Plan creates the epic for a change. Its metadata carries the change folder
  and tier.
- Plan approval creates one child issue per milestone, with `blocks` links
  from `depends-on`.
- Implement moves each milestone issue as its lead and verifier report.
  Review closes the epic.
- The console reads `bd list --json` per project.

Upsides:

- **Elastic metadata, with a schema.**
  - Each issue has a `metadata` JSON field, set with `--metadata` or
    `--set-metadata` / `--unset-metadata`. Each change is recorded as an
    update event with the actor.
  - An optional schema in config (`validation.metadata.fields`: string, int,
    float, bool or enum, with required, min and max) is checked in `warn` or
    `error` mode. Adding a field is a config change.
  - Beads' docs name metadata as the extension point for "orchestrator, team
    workflow" data.
- **The plan maps onto it with no glue model.** Epics, parent/child and
  `blocks` already exist, and `bd ready` already computes what can start.
  Custom statuses can mirror kentra-rpir's milestone states.
- **Live progress from worktrees.** Worktrees find the main repo's database
  through the git common directory. In the spike, three writers at once gave
  0 errors and 0 duplicate ids. This also replaces today's machine-local
  `.local/implement-state.json` as the source for a view.
- **Built for agents:** `bd ready --claim` claims atomically, there is an MCP
  server, and `external_ref` links outside systems.
- **History:** every write is a Dolt commit, and update events carry the actor.
- **Popular**, so many standalone users already have it: about 29k stars, MIT,
  `brew install beads`. Most of the setups in the November 2026 "agentic
  setup" thread on HN track work with it.

Downsides:

- **Bugs and bloat reported on HN.** Minimal clones exist because of it.
- **Setup writes into the user's repo.** `bd init` made commits, set
  `core.hooksPath`, wrote agent files (`CLAUDE.md`, `AGENTS.md`, Codex and
  Cursor) and turned telemetry on. A plugin that does this to its users needs
  a clean setup path. `AGENTS.md` also breaks this repo's rule of native
  Claude Code only.
- **Containers are untested.** The database lives in the main checkout's
  `.beads/`. A container agent needs that path mounted, and embedded mode is
  single-writer through a file lock. Whether that lock holds across the Colima
  VM's file sharing is unknown. Server mode (one Dolt SQL server) is the
  alternative, at the cost of a running service.
- **One terminal state.** Only `closed` is terminal, so Done and Cancelled are
  both `closed`, told apart by a reason or a metadata field.
- **Not in the git tree.** Issues travel with `bd dolt push` to
  `refs/dolt/data` on the same remote. A standalone user who expects tasks in
  their commits does not get that.
- **A dependency kentra-rpir does not control**, with a one-way schema
  migration coming in 1.4.
- Comment bodies are missing from `show --json`.

## 2. kentra-rpir's own format, grown into a tracker

**How it would work.**

- The change folder is the task. Its state is the spec's `status`: `draft`,
  `agreed`, `planned`, `implementing`, `in-review` or `done`.
- Milestone progress becomes a committed file in the change folder, in place
  of today's machine-local state.
- A CLI (`rpir list --json`, `rpir board`) feeds the console and a local board.

Upsides:

- **One record.** The plan and its tracking cannot drift apart, because they
  are the same files.
- **No dependency.** Nothing to install or keep compatible, and nothing to put
  in a container image.
- **Already written by the agents** that do the work: plan sets `planned`,
  implement sets `implementing` and `in-review`, review sets `done`.
- **Milestone states already exist:** `waiting`, `ready`, `implementing`,
  `implemented`, `verifying`, `verified`, `failed`, `fixing`, `passed`,
  `merged` and `stuck`. kentra-rpir already draws them as a live graph pane in
  Claude Code (`hooks/register.tsx`).
- **Elastic by construction.** kentra-rpir owns the schema, and adding a field
  is a template change plus a migration.

Downsides:

- **We build and maintain it all:**
  - a backlog of items with no spec yet;
  - priority, labels and relations between changes;
  - the CLI and the boards.
- **Concurrent writes are ours to solve.** `implementing` is committed on the
  change's integration branch, not on main. Milestone state written from
  worktrees has the same branch problem as Backlog.md unless it lives
  somewhere shared.
- Every new tracking need becomes a kentra-rpir change that standalone users
  also receive.

## 3. Backlog.md

**How it would work.** `backlog/` in each project repo, one task per change,
linked to the spec with `--doc`, with milestones as subtasks. Agents edit
tasks with the CLI or MCP from their worktree.

Upsides:

- Plain markdown with YAML frontmatter, committed with the code. No server, no
  database.
- **A board standalone users get for free:** per-project states as columns,
  web and terminal.
- A shared id namespace: new ids skip ids used in sibling worktrees and, with
  `checkActiveBranches`, in recent branches.
- Edits are locked per file, so a clash fails with "retry" and loses nothing.
- MIT, active (1.57.4 on 22 Nov), about 7.5k stars; kept warmly on HN.

Downsides:

- **No custom metadata through the tool.**
  - The task type is a fixed list of fields. The MCP edit schema rejects
    unknown fields, the CLI has no flag for them, and JSON output omits them.
  - Hand-edited keys survive a CLI edit by code path, but the docs promise
    that only for documents and decisions, and its agent instructions forbid
    editing task files by hand.
  - kentra-rpir's fields would stay in the spec, which splits the record.
- **A state change is a file edit on the agent's branch.** The main board sees
  it only through the cross-branch scan (branches active in the last 30 days)
  or after the merge. Two branches editing one task conflict in git, which is
  untested.
- `autoCommit` is off by default, so someone commits each change.
- Only the last state is terminal, so Done and Cancelled cannot both be.
- Node runtime, about 100 MB installed. No login on its web server.

## Kaneo, out

- **For it:**
  - The best UI tested, at 211 MiB idle, MIT.
  - Per-project typed custom fields (text, number, date, dropdown, boolean,
    multiselect) over REST and MCP.
  - Sub-tasks, blocks and related links; external links including pull
    requests.
  - Outgoing webhooks.
- **Against it:**
  - It is a server with Postgres, which a plugin cannot ship.
  - Agents would need API keys.
  - The rate limit is hard-coded at 100 requests a minute per key. The earlier
    version of this file said a setting could raise it, which was wrong.

## Everything evaluated

| Tool | Outcome | Main reason |
|---|---|---|
| Beads 1.3.4 | **Pick 1** | Plan maps to epic and blocks; metadata with schema; shared database across worktrees |
| kentra-rpir's own format | **Pick 2** | Already the record; all ours to build |
| Backlog.md 1.57.4 | **Pick 3** | Free board, files in git; no custom metadata; branch-local edits |
| Kaneo 2.50.0 | Out | A server; tokens in containers |
| Plane CE | Out | About 2 GiB, 13 components |
| Huly, OpenProject | Out | Heavy; no REST; global states |
| Vikunja, Kanboard | Out | No state groups; UI rejected |
| Scrumboy, 4ga Boards | Out | No comments, or no relations |
| Planka, Fizzy | Out | Not OSI licences |
| It's a Plan, Taiga | Out | Several services |
| kanban-md, git-bug, ticket, tkt | Out | Small, or fixed states |

Details: [oss-issue-trackers.md](oss-issue-trackers.md),
[light-trackers.md](light-trackers.md),
[pretty-trackers.md](pretty-trackers.md),
[file-trackers.md](file-trackers.md),
[agentic-boards.md](agentic-boards.md). Those reports answered earlier
criteria and disagree with this file where the criteria changed; this file is
the current position.

## Untested: spike these next

1. **A clean setup.** Which `bd init` side effects (hooks, agent files,
   telemetry, commits) can be turned off, for example with `--stealth`, so
   kentra-rpir can initialise Beads in a user's repo without them.
2. **Beads from a container.** Mount a worktree into a Colima container and
   run `bd update` from inside while a host agent writes. Does the embedded
   lock hold across the VM's file sharing, or is server mode needed?
3. **The plan mapping.** Create an epic, milestone children and `blocks`
   edges from a real `plan.yaml`; check `bd ready`; add a `change` metadata
   field in `error` mode; migrate it onto existing issues.
4. **The board.** Does any Beads board show custom statuses (Scotty does not),
   or is the console's view the only one?
