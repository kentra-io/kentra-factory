# Beads and file-based trackers for the factory

## Conclusion

**Answer.** Beads was evaluated hands-on (bd 1.3.4, in the spike folder). It is not a file-based tracker. Since its move to Dolt, the source of truth is a binary embedded Dolt database in `.beads/embeddeddolt/`, which is gitignored. JSONL is only an export. It works well for many agents on one host. It fits our state model poorly, and it is invasive to install. Of the tools checked, Backlog.md (MIT, v1.57.4 released 22 Nov) comes closest to the headless, file-based tracker the owner describes. Choosing a format still leaves the main design question open, which is where the files live and who writes them. Two answers hold up:
- Option A (recommended): one tracker checkout per project, outside the code worktrees, with the control plane as its only writer.
- Option B (the alternative): Beads in server mode, read over SQL.

**Verdict.**
- **Do not adopt Beads in embedded mode as the factory tracker.** Keep Beads server mode (Option B) as the fallback if the owner later accepts a database in place of files.
- **Adopt the Backlog.md file format, conditionally.** Store one task per Markdown file with YAML frontmatter, and keep statuses in `backlog/config.yml`. Keep the files out of the code worktrees and send every write through the control plane. This depends on a Backlog.md spike that matches the Beads spike, which has not been run.
- **Do not use git-bug, ticket or tkt.** Each one fails a hard requirement (see the table).

**Confidence.** Medium.
- High for the Beads findings, which come from the hands-on spike.
- Medium-low for Backlog.md: README and release notes only, no hands-on test.
- Medium for the design implications, which are reasoned rather than tested.

**Rests on:**
- Spike results for Beads: storage, state categories, worktree sharing, the clone conflict test, footprint and `bd init` side effects.
- The Backlog.md README and release notes:
  - "every task is a plain `.md` file"
  - "Read commands support stable, versioned JSON"
  - `task list --json --watch`
  - v1.57.2 per-record write locks
  - v1.55.0 `backlog doctor --fix` for duplicate IDs
  - v1.56.0 "uses the last configured status" as the completion status
- git-bug releases: v0.12.0 on 2026-11-07. Open and closed are the only statuses mentioned, and `--format=json` exists.

**Untested:**
- Backlog.md hands-on: concurrent CLI writers, ID allocation across branches and worktrees, custom-status round trip, comments, parent/child, JSON shape.
- Beads server mode, `bd serve`, `--stealth`, compaction and upgrades. The 1.4 upgrade is a one-way schema migration.
- Any tracker running inside a token-less container.

## Comparison

| Requirement | Beads 1.3.4 (spiked) | Backlog.md 1.57.4 (docs only) | git-bug 0.12.0 (docs only) | tkt (smileynet) / ticket (wedow) |
|---|---|---|---|---|
| Storage | Embedded Dolt DB, binary, gitignored. Not files. | Markdown + YAML frontmatter, one file per task, in `backlog/` | Git objects in refs. No files in the tree. | Markdown + frontmatter in `.tickets/` |
| Custom workflow states per project | Yes (`status.custom`, categories active, wip, done, frozen). But a custom done status is not terminal: it still blocks dependents and leaves `closed_at` null. Only `closed` is terminal, so Done and Cancelled can't both be real states. | Yes, in `config.yml`. The last status is treated as Done. Unknown whether Cancelled can be a second terminal state. | No (open or closed) | Fixed sets. tkt has backlog, open, in-progress, done, cancelled. ticket has open, in_progress, closed. |
| Labels | Yes (flat) | Yes | Yes | Partial |
| Priorities | Yes | Yes | No (labels only) | Yes |
| Parent/child | Yes (`--parent`, ids like `x.1`) | Subtasks, unverified | No | ticket: epic type. tkt: unclear. |
| Blocking | Yes (`blocks`, `related`, more) | Dependencies ("waits on") | No | Yes (`blocked_by` or deps) |
| Comments | Yes, but `show --json` omits the bodies | Unverified | Yes | Unverified |
| Machine interface | CLI `--json`. Embedded mode has no SQL and no HTTP. Server mode adds SQL and experimental HTTP. | CLI JSON ("stable, versioned"), `--watch`, MCP, REST/browser UI. Files are readable directly. | CLI JSON, GraphQL | CLI JSON (tkt JSONL; ticket needs jq) |
| Concurrent writes | Same host: worktrees share one DB under a lock. The spike had 3 writers, 0 errors, 0 duplicates. Across clones: top-level hash ids are safe, but sequential child ids collide, and `--strategy theirs` silently dropped an issue. | Per-record locks (1.57.2). Cross-branch ID checks. Duplicate IDs are repaired after the fact by `doctor --fix`, so collisions can happen. | Git-native merge of operation logs (by design) | tkt: race-safe IDs, `tkt rebase` on collision. ticket: none described. |
| Transition history | Every write is a Dolt commit. `bd history --json` gives snapshots. The events journal is optional, kept 7 days, and not synced. | Git log of each file, but only once committed | Operation log per bug | Git log |
| Maintained in 2026 | Very active. 1.4.0-rc on 20 Nov, schema v74, frequent breaking migrations. | Active (22 Nov release) | Active (7 Nov) | Small projects. ticket has 66 commits. |
| Licence | MIT | MIT | GPLv3+ | MIT |
| Footprint and intrusion | 138 MB binary, about 145 MB RSS and 0.4 s per call. `bd init` makes commits, sets `core.hooksPath`, writes agent files (`CLAUDE.md`, `AGENTS.md`, `.codex`, `.cursor`) and turns telemetry on. | Node/Bun CLI. Footprint not measured. | Single Go binary | Tiny |

Some of these tools fail a hard requirement:
- **git-bug** has no custom states, no relations and no priorities.
- **ticket** has fixed states and no concurrency story.
- **tkt** has a fixed state set and unclear support for parent/child and comments.

## Implications for the factory design

**The tracker files should not live in the code worktrees.** If tasks sit in `backlog/` on each branch, every worktree holds its own copy of the board. A state change is only visible after a merge, IDs are allocated per branch and collide, and merges create conflicts in task files. Beads avoids this only because it ignores git and points every worktree at the main repo's database. That breaks branch isolation, which is fine for a tracker. The same idea works with files:

- **Option A (recommended): one tracker checkout per project, outside the code worktrees.** This can be a separate tracker repo per project, or an orphan `tracker` branch checked out once in a fixed location (the bodega pattern). The control plane is the only writer. It runs the Backlog.md CLI, or writes the files itself, and commits each change. That commit log is the transition history, with the actor in the commit message. With a single writer, there are no concurrent-write, lock or ID-collision problems at all.
- **Option B: Beads in server mode.** One `dolt sql-server` on the host serves each project as a database. The console reads and writes it over SQL, and containers reach it over the network without git tokens. This was not tested. It inherits the Done/Cancelled limitation, the schema churn and the invasive init. Use it only if the owner accepts a database over files.

**Agents in token-less containers should not write tracker files.** They should call one control-plane endpoint, for example "move task X to Reviewing" or "comment on X". The control plane validates the transition against that project's states and commits the change. This needs no git token, no mount of the tracker, and no tracker binary in the image. Host-side agents can use the same endpoint, or the Backlog.md MCP server pointed at the tracker checkout. Using the endpoint everywhere keeps one writer.

**Concurrent worktrees** do not touch the tracker under Option A. A worktree refers to its task by ID, for example in the branch name or a commit trailer, and never edits the board.

**How the console reads, writes and ranks:**
- **Reading:** the console reads every project's tracker directory directly by parsing frontmatter, or runs `backlog task list --json` per project. Direct parsing is cheap. Calling the CLI keeps us on the "stable, versioned" JSON contract rather than on an undocumented file layout.
- **Writing:** writes go through the same single writer.
- **Global ranking:** this is control-plane state, not tracker state. Keep it as a file the console owns: an ordered list of `project:id` references. A project tracker holds only its own priority and its `Ranked` state.
- **Cross-project task links:** use the same `project:id` form, stored as a label or a frontmatter field. Neither Beads nor Backlog.md supports cross-project links natively.

**Transitions history:** with one writer that commits each change, `git log -p` on a task file gives every state change with a timestamp. The console should also append a structured event (task, from, to, actor, time) to its own log, so the timeline can be queried without diffing frontmatter. Beads' `bd history` gives full snapshots with no diff and no actor. Its events journal does record the actor, but it expires after 7 days and is not synced.

**What we would have to build:**
1. The control-plane write endpoint: transition validation against each project's states, comments, relations, commit per change, and the event log.
2. The console UI: board per project, a cross-project view, and global ranking.
3. A thin reader across the tracker checkouts.
4. Per-project state config: generate `config.yml` from the factory's project template.
5. A decision on Cancelled. If Backlog.md allows only one terminal status, Cancelled becomes either a non-final status the console treats as closed, or Done plus a `cancelled` label. Beads has the same limitation (closed plus a reason).

**Weaknesses, stated plainly:**
- Option A makes the control plane a single point of failure for task writes. Agents can't update tasks while it is down.
- Backlog.md's file layout is not a documented contract. Writing files directly risks breaking on upgrade, so prefer the CLI for writes.
- Backlog.md's duplicate-ID repair suggests multi-writer use does produce collisions. Option A sidesteps that, but only if the single-writer rule actually holds.
- If we later want task files on the code branches, for example so a PR carries its own task update, all the merge problems come back.

**Next step:** run a Backlog.md spike like the Beads one. Check:
- the 8 custom states and whether there can be two terminal ones
- parent/child and comments in the JSON output
- CLI behaviour with `checkActiveBranches` off and a dedicated tracker checkout
- the cost of a CLI call and of a direct parse across several projects

I did not run Backlog.md or Beads server mode. Every Backlog.md row comes from its README and release notes. Beads 1.4 is a one-way schema migration, so do not run it against any data we want to keep.