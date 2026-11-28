# Backlog.md as the kentra-rpir change tracker: spike

Backlog.md 1.57.4 (local install from `../backlogmd-poc`), source commit 92be610. Throwaway repo: `demo/` (git, branch `main`, task prefix `rpir`).

- Board: http://127.0.0.1:8106 (main checkout of `demo/`, bound to 127.0.0.1). Pid in `server.pid`, log `server.log`.
- Start `./start.sh`, stop `./stop.sh` (kills the node wrapper and the child server). The server on 8104 was not touched.
- Demo: 8 changes in `backlog/tasks`, one per row of the state list (Backlog, Drafting, Agreed, Planned, Implementing, In review, Done, Done+`cancelled`). RPIR-4 is the Implementing one: 5 milestone checklist items (2 merged, M3 verifying, M4 implementing, M5 waiting) plus two child tasks RPIR-4.1 and RPIR-4.2. Each change has `rpir/changes/<slug>/spec.md` (stub) and, for four of them, a `plan.yaml` copied from `kentra-rpir/docs/changes/` (RPIR-4 has the 5-milestone process-redesign plan, RPIR-5 the 6-milestone graph-pane plan). Spec/plan paths are in the task's `references` and `documentation`.
- Config edits made by hand in `demo/backlog/config.yml`: `statuses`, `default_status: Backlog`. `.worktrees/` is in `.gitignore`. All demo-state worktrees and test branches were deleted afterwards; `main` has no other branch (a leftover branch with a more advanced status would override the board, see Q3).

## Answers (commands and results were run in `demo/`; `B` is the backlog binary)

### 1. In-place checklist edits

- Add: `task edit ID --ac "text"` (appends). Check / uncheck: `--check-ac N`, `--uncheck-ac N` (1-based, repeatable). Remove: `--remove-ac N`.
- There is NO flag to change the text of one item in place. The only text edit is replace-all: `--acceptance-criteria "t1" --acceptance-criteria "t2" ...`. It keeps positions, and an item whose trimmed text is unchanged keeps its check; an item whose text changed loses its check. It cannot be combined with `--check-ac` in the same call (`Cannot combine --acceptance-criteria with --ac, --remove-ac, --check-ac, or --uncheck-ac`).
- Result: the milestone status can live in the item text and the item keeps its position, if the writer re-sends all items on each change. Checked item = merged; the text of a checked item never needs to change, so `merged` is written in the same call that is followed by a separate `--check-ac N`.

```
$ B task edit RPIR-4 --acceptance-criteria "M1 research-pool: merged" ... "M3 milestone-leads: fixing" ... --plain
- [x] #1 M1 research-pool: merged
- [x] #2 M2 planning-stage: merged
- [ ] #3 M3 milestone-leads: fixing
$ ... "M1 research-pool: merged (fixed)" ...   # a checked item with new text
- [ ] #1 M1 research-pool: merged (fixed)       # check lost
```

Stored as `- [x] #1 text` between `<!-- AC:BEGIN -->` / `<!-- AC:END -->` in the task file, so a direct file edit (sed) is also possible.

### 2. Editing the task in the integration worktree from the project root

- `-C` and `--cwd` do not exist (`--cwd` is only a flag of `mcp start`). The env var `BACKLOG_CWD` works for every command (the CLI help of `init` says so, `src/cli.ts` `resolveRuntimeCwd`). `cd <worktree>` also works.
- Run: `BACKLOG_CWD=$PWD/.worktrees/2026-11-24-process-redesign B task edit RPIR-4 --acceptance-criteria ... --plain`
- After: `git status --short` in main printed nothing; in the worktree ` M "backlog/tasks/rpir-4 - Process-redesign.md"`, diff `-M3 ...verifying` / `+M3 ...fixing`, `updated_date` bumped.

### 3. Does main's board see the branch state?

Checked through the browser API on 8106 (`/api/tasks`), `checkActiveBranches: true`.

- Uncommitted edit in the integration worktree (status In review, M3 checked): not seen. Main kept `Implementing`, 2 checked.
- Committed on `rpir/<slug>`: seen, but only when the branch status is further along than main's. The default strategy is `most_progressed` (`core/task-loader.ts`, `chooseHydrationCandidates`): it compares the position in the `statuses` list, not the date. It is not configurable: the config parser (`file-system/operations.ts`) has no key for `taskResolutionStrategy`.
  - Commit changing only the checklist text, status equal on both sides (Implementing): main's version wins, change invisible.
  - Commit changing status to In review plus a check: board shows the branch version whole (status In review, `M3 ...: fixing`, 3 checked).
  - Consequences: (a) milestone progress during Implementing is invisible on main's board until the branch moves to a later status, or the branch is merged; (b) if the owner drags the card back on main (e.g. In review to Implementing), the branch still wins and the card jumps back; (c) the board shows the whole task from one branch, no field merge.
- `task list --json`, `task view` and `board export` on main read only the working copy of main; only the web server / board code reads the other branches. `board export` ignores acceptance criteria anyway.
- Side effect: `backlog board export` with no file name writes `Backlog.md` into the project root.

### 4. Milestone worktree branched from the integration branch

- Edit and commit on `rpir/<slug>-m4` (check M4, status equal to the integration branch): main's board showed it (M4 checked). Uncommitted: not shown.
- Among several branches with the same advanced status the newest one wins, whole. After a later commit on the integration branch the board showed the integration version (M4 unchecked again). So concurrent edits from two branches make the card flip between them.
- Merging the milestone branch into the integration branch CONFLICTED (`CONFLICT (content)` in the task file), although the two edits touched different checklist lines: the lines are adjacent, and `updated_date` changes in both. Confirms the design: only the integration worktree edits the task.

### 5. Merge of the integration branch into main with `--no-ff`

- Main got an unrelated commit (README) and a commit moving RPIR-2 to Planned on main. `git merge --no-ff rpir/<slug>`: "Merge made by the 'ort' strategy", no conflict (different task files).
- Trial with a commit on main that touched RPIR-4 itself (owner moved it to Done): `CONFLICT (content)` on the task file (status line and `updated_date`). The trial was aborted. So a task touched on both sides conflicts, as with any text file.

### 6. ID allocation, main and worktree

- No collision. `Core.generateNextId` scans the task files of every sibling worktree (`git worktree list`) as well as the other branches (`core/backlog.ts` around line 2012: "worktrees share the task ID namespace"). Uncommitted files in another worktree count.
- One simultaneous pair: RPIR-8 (worktree) and RPIR-9 (main). Sequential: main RPIR-10, worktree RPIR-11 (sees main's uncommitted 9 and 10), main RPIR-12. 12 parallel creates, 6 in each place: 13 to 24, all distinct, `backlog doctor` clean. The files were then committed and merged without a conflict (different file names).
- Not tested: a race that starts in the same millisecond (the same-checkout case was tested in the earlier POC).

### 7. Child tasks on the board

`task create "..." -p RPIR-4 -s Implementing` gives RPIR-4.1 (file `rpir-4.1 - ...md`, field `parent_task_id`). Both:

- Own card: `/api/tasks` lists RPIR-4.1 and RPIR-4.2 as separate tasks with `parentTaskId: RPIR-4` and their own status; the board code (`web/components/Board.tsx`, `TaskColumn.tsx`) has no filter on `parentTaskId`, so every child is a card in the column of its own status. Its card shows the parent link before the ID (`TaskCard.tsx` line ~222).
- Parent progress bar: the parent's card ends in a `SubtaskBar` (`TaskCard.tsx` line ~271), counting direct children whose status is the last status in the list (Done); it opens to a list of the children rows.
- Only the Tasks list page nests children under the parent (`TaskList.tsx`, `isTopLevel`). I read the code and the API; I did not screenshot the page.

### 8. Acceptance-criteria progress

- Yes: the card header has a progress ring plus `done/total` in mono (`AcceptanceCriteriaProgress.tsx`, `density="card"`); no ring when the task has no criteria.
- `task list --json` (top level `schemaVersion`, `kind`, `tasks[]`): per task `acceptanceCriteriaCompleted` and `acceptanceCriteriaCount`. RPIR-4: `2` and `5`. It has no item text. Item text and checks are in `GET /api/tasks` (`acceptanceCriteriaItems[]` with `index`, `text`, `checked`) and in the task file.

### 9. Awkward points for "standalone kentra-rpir + optional Backlog.md"

- `backlog init` writes only `backlog/config.yml` (with `--integration-mode none`). It makes no commit (`auto_commit: false`) and installs no git hooks (`.git/hooks` has only samples). No file in `~`. Without `--integration-mode none`, default `backlog init --defaults` also writes `AGENTS.md` (24 lines, "BACKLOG.MD GUIDELINES" block, tells agents to run `backlog instructions overview` at the start of every conversation); with `--agent-instructions claude` it writes `CLAUDE.md` (also 24 lines). The factory has no AGENTS.md rule, so the integration must always pass `--integration-mode none` (verified: no AGENTS.md, no CLAUDE.md then).
- `init` warns about no git remote (`remote_operations: true`) on every command until `remote_operations: false` is set; with `check_active_branches: true` and remote operations on, board reads also run git against remotes.
- Status `Draft` is reserved: `task create -s Draft` and `task edit -s Draft` move the task to `backlog/drafts/` and renumber it (RPIR-1 became DRAFT-2, the id changed, the file moved). Draft items do not show as cards on the board and are not in `/api/tasks`. The demo uses `Drafting` instead. Use a different name for the state in the rpir state list.
- Statuses, types and labels are set by editing `config.yml` (the server reloads it without a restart). The last status is the only terminal one, so Cancelled has to stay `Done` + label `cancelled`, as in the model.
- Whole-task conflicts: the task file is the unit of merge and of branch resolution. `updated_date` changes on every edit, so two writers always collide on that line if they touch the same task on different branches.
- No in-place edit of one checklist item's text (Q1); the writer must re-send all items. Parallel edits of one task in the same checkout: one wins, the others exit 1 with "is being modified by another process" (earlier POC), so a retry is required.
- Branch visibility needs the branch to be more progressed than main (Q3): the board is not a live view of the integration worktree. For a live "implementing / verifying" board, the milestone status would have to be committed on main, or shown from kentra-rpir's own state (the Claude Code graph) instead.
- `task create`/`edit` need `--plain` in scripts. Task files names are `rpir-4 - Title.md`, so a title change renames the file (and changes the path across branches).
- Nothing in the web server has authentication; keep it on 127.0.0.1.
