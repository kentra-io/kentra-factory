# Kanban board plus metadata for an agent software factory: what practitioners use

## 1. Conclusion

**What practitioners actually use.** Nobody on HN runs a "real" tracker server for their agents. They use three patterns, and one of them dominates:

1. **A tracker that agents drive through a CLI or MCP server, with the human board as a separate viewer.** This is the dominant pattern. Either the tasks are markdown files in the repo (Backlog.md, kanban-md, CCPM) or they sit in a small local database (Beads on Dolt). Agents call the CLI or MCP server. The human gets a TUI or a localhost web board, often built by somebody else. The setups people describe in the Nov 2026 "Ask HN: What's your current AI agentic setup?" thread (573 pts) are mostly "custom orchestration + Beads cli for task tracking" ([HN 50366117](https://news.ycombinator.com/item?id=50366117)). In another thread a commenter says a whole product is "3 simple prompts + beads" ([HN 50294500](https://news.ycombinator.com/item?id=50294500)).
2. **An orchestrator with a board built in**, where each card is an agent in its own worktree: Vibe Kanban, Cline Kanban, OpenKanban. It was popular in 2025. Its flagship, Vibe Kanban, is now sunsetting ([README](https://github.com/BloopAI/vibe-kanban); [HN 48241393](https://news.ycombinator.com/item?id=48241393)). These tools overlap with our control plane.
3. **An existing SaaS tracker plus MCP** (Linear, GitHub Issues/Projects). The reason given is to avoid "two sources of truth" when a team already plans there ([dev.to roundup, 2026-11-27](https://dev.to/backmeupplz/best-kanban-boards-for-ai-coding-agents-in-2026-2h1c)). That reason does not apply to a single owner.

**Best candidates for this owner.**

| # | Candidate | Why | What it gives up |
|---|-----------|-----|------------------|
| 1 | **Beads plus a community web board** (beads-ui, or Bead Me Up, Scotty) | Most popular by far (29.2k stars, MIT, pushed 2026-11-28, v1.3.4 on 2026-11-04). It has all the metadata natively: priority, labels, parent-child, blocks, comments, `bd ready`, and custom statuses through `status.custom`. Dolt server mode gives many concurrent writers. | The board is third-party and small (beads-ui 779 stars, last release Aug 2026; Bead Me Up, Scotty 181 stars). It brings a Dolt runtime. HN calls it "a good idea with a bad implementation… strange bugs" ([HN 46458936](https://news.ycombinator.com/item?id=46458936)), and its 1.x release pace has been rapid. |
| 2 | **Backlog.md** | One package covers CLI, MCP, TUI board and a localhost web board with drag-and-drop (7.5k stars, MIT, v1.57.4 on 2026-11-22). Tasks are plain markdown in git. It has dependencies, milestones, comments, priority, labels and configurable statuses. HN sentiment is warm ([HN 44483530](https://news.ycombinator.com/item?id=44483530), [46510526](https://news.ycombinator.com/item?id=46510526), [49996259](https://news.ycombinator.com/item?id=49996259)). | Each repo has its own board. There is no cross-project view: the one wrapper that adds it, Centrale, has 1 point ([HN 49659363](https://news.ycombinator.com/item?id=49659363)). Concurrent agents on separate branches or machines are "slower and more conflict-prone" than an HTTP endpoint ([dev.to](https://dev.to/backmeupplz/best-kanban-boards-for-ai-coding-agents-in-2026-2h1c)). Its own backlog still has an open task to make custom statuses work in the board and milestone views (back-812). |
| 3 | **kanban-md** | A single binary over markdown files. It has claim leases that expire, so agents do not pick the same work, plus a TUI and JSON output (235 stars, MIT, v0.39.0 on 2026-10-05). | Small project, TUI only (no web board), and HN notes the human UX is unclear ([HN 46957653](https://news.ycombinator.com/item?id=46957653)). |

**Not recommended:**
- **Vibe Kanban:** sunsetting, and forks are costly to maintain ([HN 49159341](https://news.ycombinator.com/item?id=49159341)).
- **Taskmaster:** no commits since 2026-04-28, and licensed MIT with Commons Clause.
- **CCPM:** no board, and its README contradicts itself on whether local files or GitHub Issues are the source of truth.

**Confidence:** medium-high on the patterns and popularity, medium on the ranking for this owner.

**Rests on:**
- HN threads from Algolia (only fragments of the threads were read).
- READMEs, checked directly with `gh api` for stars, licence, last push and release: Backlog.md, Beads, Vibe Kanban, Cline Kanban, Taskmaster, CCPM, kanban-md, beads-ui, Foolery, Trekker, OpenKanban.
- Beads `docs/cli-reference/statuses.md` and `docs/community-tools.md`.

**Untested:**
- Whether Backlog.md's web board renders custom statuses as columns today (back-812 suggests not everywhere).
- How the Beads web UIs handle custom statuses (beads-ui shows only fixed Blocked / Ready / In progress / Closed columns).
- Beads behaviour with many concurrent agents. Gas Town users report `bd version` overhead at 17+ sessions ([HN 46734302](https://news.ycombinator.com/item?id=46734302)).
- The Thoughtworks Radar claim that Beads syncs with Linear and Jira. The README mentions only GitHub sync.

## 2. Patterns observed

**A. Files in the repo, agents through a CLI or MCP server, a localhost board for the human**
- Tools: Backlog.md, kanban-md, CCPM, and homemade `tasks.md` scripts ([HN 44489768](https://news.ycombinator.com/item?id=44489768)).
- Sentiment is positive. People like having tasks under version control and next to the code. Finished tasks become "a knowledge store that the git history doesn't handle" ([HN 49996259](https://news.ycombinator.com/item?id=49996259)), and markdown in VS Code was preferred over a full harness ([HN 47307169](https://news.ycombinator.com/item?id=47307169)).
- Weakness: coordination across many branches or machines.

**B. A graph tracker in a local database, a CLI for agents, and a board from a third party**
- Beads is the hub. Its community list has about six web UIs and six TUIs: beads-ui, Bead Me Up, Scotty, bd-board, beads-web, b9s, BeadBoard, Foolery ([HN 47075901](https://news.ycombinator.com/item?id=47075901)).
- It has the most mindshare, the Gas Town association, and a Thoughtworks Radar entry.
- Sentiment is mixed. People use it widely and complain about bloat and bugs. Minimal clones exist because of that: Trekker ([HN 46709872](https://news.ycombinator.com/item?id=46709872)), and "I replaced Beads with a faster, simpler Markdown tracker" ([HN 46487580](https://news.ycombinator.com/item?id=46487580)).

**C. An orchestrator with a built-in board (card = agent + worktree)**
- Tools: Vibe Kanban ([HN 44533004](https://news.ycombinator.com/item?id=44533004), 195 pts), Cline Kanban (research preview), OpenKanban, and a new desktop app ([HN 48239413](https://news.ycombinator.com/item?id=48239413)).
- Complaints: GitHub auth scope, too many worktree folders, and the vendor shutting down. The board and the runner are fused, which duplicates our control plane.

**D. A SaaS tracker plus MCP**
- Linear and GitHub Projects come up for teams. For solo users the main complaint is tool sprawl ([HN 47953409](https://news.ycombinator.com/item?id=47953409)).
- Claude Code Agent Teams has a built-in shared task list with claiming ([MindStudio](https://www.mindstudio.ai/blog/claude-code-agent-teams-parallel-collaboration), snippet only). That list lasts one session and is not a backlog.

## 3. Candidate tools

| Tool | Stars | Last push / release | Licence | Storage | Board UI | Custom states | Agent interface | Footprint | Fit |
|---|---|---|---|---|---|---|---|---|---|
| Beads (gastownhall/beads) | 29.2k | 2026-11-28 / v1.3.4 2026-11-04 | MIT | Dolt (embedded, or a server for many writers); JSONL export | None of its own; community web/TUI | Yes (`status.custom` with categories) | CLI, beads-mcp, `bd setup` for Claude/Codex | Go binary plus Dolt | High on metadata; board is third-party |
| beads-ui | 779 | v0.12.6 2026-08-11 | MIT | via `bd` CLI | Web: issues, epics, board (fixed 4 columns); multi-workspace | Not shown | n/a (viewer/editor) | npm | Human board for Beads |
| Bead Me Up, Scotty | 181 | 2026-11-16 | MIT | via `bd` CLI | Web, multi-project, drag-and-drop, dependency graph | Not checked | n/a | Node/Next | Human board for Beads |
| Backlog.md | 7.5k | v1.57.4 2026-11-22 | MIT | Markdown files in repo (`--no-git` possible) | TUI plus localhost web, drag-and-drop | Configurable (board view partly open, back-812) | CLI, MCP | npm/bun binary | High; per repo, no cross-project view |
| kanban-md | 235 | v0.39.0 2026-10-05 | MIT | Markdown files | TUI only | Yes (columns) | CLI, JSON, skills, claim leases | Single binary | Medium |
| Vibe Kanban | 28.8k | pushed 2026-11-28 / v0.1.46 2026-11-15, but README says sunsetting | Apache-2.0 | local app DB (not named) | Web | Not checked | MCP; runs agents itself | npx app | Low (sunsetting, overlaps control plane) |
| Cline Kanban | 1.4k | 2026-11-13 | Apache-2.0 | not stated | Web | Not checked | Runs agents per card | npx | Low (research preview, orchestrator) |
| Taskmaster | 28.6k | 2026-04-28 | MIT + Commons Clause | `.taskmaster/` files | None | Tags | CLI, MCP | npm | Low (stale) |
| CCPM | 8.5k | 2026-11-04 | MIT | `.claude/epics/` markdown plus GitHub Issues | None | No | Skills | Skill files | Low |
| Trekker | 88 | 2026-10-30 | MIT | not checked | not checked | not checked | CLI | small | Low (minimal Beads clone) |
| OpenKanban | 156 | 2026-06-12 | AGPL-3.0 | config JSON | TUI | not checked | Runs agents per ticket | Go | Low |
| agent-kanban (nerkoman) | 5 | 2026-09-25 | MIT | SQLite, FastAPI | Web, 9 columns | Fixed set | MCP (16 tools), REST/OpenAPI | Python | Shape is right, project too small |

## 4. What it means for us

- **The popular agent trackers do not ship the board.** Beads, the most popular, has none, and a whole set of third-party viewers has grown around `bd list --json` and `bd events`. Backlog.md is the exception: its web board is local-only and per repo.
- **A thin board over the tracker's CLI or JSON is the norm.** For a multi-project console it is exactly what Beads users build: beads-ui, Bead Me Up, Scotty and beads-web are all multi-project boards over `bd`.
- **Suggested path:**
  - Keep Beads as the store if the spike holds. It already has every field the owner listed, including custom statuses as columns.
  - Use Bead Me Up, Scotty or beads-ui as the board for now.
  - Build our own board in the console only if their fixed columns or the projects they track fall short.
  - Fallback if Beads' runtime or bugs fail the spike: Backlog.md. It gives a better out-of-the-box board but needs a small cross-project layer.

I did not read full HN threads (fragments only) and did not run any tool. The biggest risk is that the Beads web boards are one-person projects with fixed columns, so a custom-status board may end up being ours to build anyway.