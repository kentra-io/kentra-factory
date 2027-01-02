---
title: Factory v1
type: epic
status: agreed
tier: standard
issue: .#m-0
planningLog: planning-log.jsonl
changes: [kentra-rpir#2026-11-30-state-cli-backlog]
---

This is the **Factory v1** epic: the high-level design of kentra-factory and
its breakdown into kentra-rpir changes (see Changes). It has no `plan.yaml`
of its own; each change has its spec and plan. It collects every decision
from the design sessions of 2026-11-26 to 2026-11-30. Each decision appears once. Items marked **(proposed)** came from
research or Claude, and the owner did not confirm them explicitly. Items
marked **(deferred)** were put off by the owner. The host contract itself lives
in [`factory-host-spec/spec.md`](../../../factory-host-spec/spec.md), cited as
H<n>; this spec only adds what the host spec does not cover.

## Problem

The owner wants a dedicated host that runs autonomous agents doing work for
them. It has to be driven remotely from their workstation (their own machine), and it has to watch
subscription usage and machine resources. On top of the host the owner wants:

- an organization of agents: a board (a CEO and directors) over projects;
- persistent agents that improve themselves within a fixed harness size;
- a second brain;
- dedicated workflows: documentation, code review, issue to PR, security
  audit, refactoring, and content pipelines (posts and short videos for now,
  built on the owner's existing content tooling).

The owner should spend their time on direction and feedback, not on operating
sessions.

Some of this exists already. The host is set up, and its contract is the host
spec (H1–H37), but the instance does not yet meet all of it. kentra-rpir is the
process each change runs through. The rest does not exist yet:

- the control plane: ledger, queue, admission, resources, API, console and CLI;
- the board;
- evals;
- memory;
- the issue tracker.

The design for these lived in a private `architecture.md` and in
conversation. Both drifted after 2026-11-27.

## Goals

1. The factory works through one organization's queue on one host and one
   Claude Code subscription. It stays under a weekly pace line and never gets
   in the way of the owner's own sessions.
2. A control plane on the host is the single pane of glass, showing the
   board, the projects, the tracker, sessions, usage and resources. The owner
   reaches it from a browser and agents reach it through an API and a CLI.
3. Every session, container and unit of spend traces back to a task in a
   project.
4. A board (a CEO and directors) sets the rules, ranks the work and improves
   the agents through evals. Project leads run kentra-rpir the way the owner
   does.
5. Agents' memory and the owner's second brain are one plain-Markdown vault
   that the owner opens in Obsidian.
6. Self-improvement replaces rules and skills rather than adding to them, so
   the harness stays at a fixed size.
7. Quality rests on gates the agents cannot edit.
8. The factory works one level above a kentra-rpir change, at the level of
   an epic (see Design, Product flow).

## Non-goals

- Supported setups other than one host on one Claude Code subscription:
  several subscriptions, API billing and clusters are out (README). The
  factory is built for a home-lab host; a VPS may work. Other setups could be
  supported later. The
  owner's separate customer subscription never goes on the host (H4).
- Driving sessions through Claude Remote Control or claude.ai/code. Both are
  rejected.
- Agent frameworks that own the loop: CrewAI, MetaGPT, ChatDev, AutoGen,
  Temporal and DBOS (see Design, Build or adopt).
- Backups beyond requirement 68: project repositories are backed up by
  their remotes, and nothing else on the host is.
- Phone control and unlocking from the phone **(deferred)** "until much later".
  If added, phone control goes through Telegram to a dedicated agent on the
  host, with a few verbs (status, queue, pause, answer a digest item);
  irreversible verbs are refused.
- A CEO shadow experiment, which compares the CEO against a fixed rule
  **(deferred)**. Rankings are logged so it can run later.
- Runtime management of roles and identities: they live in source config.
- Making general software-engineering principles a factory goal of their own
  **(deferred)**. Today they reach projects as the architecture director's
  rules.
- ADRs. Decisions live in kentra-rpir specs.
- Per-module glossaries (Matt Pocock's `GLOSSARY.md` idea) **(deferred)**:
  low priority while the domain is small.

## Premises

C2 spiked P1 to P3 and P5 to P7 on the host; the others have not been checked
there. Reports are in [`research/`](research/); the host reports are
scrubbed copies of the private instance's.

| # | Premise | Importance | Status | Evidence |
|---|---|---|---|---|
| P1 | Spring Boot can serve HTTP on a Unix socket (embedded Tomcat through a connector customizer, or Reactor Netty natively), and `tailscale serve` can proxy to it with Homebrew `tailscaled`. Serve's identity headers reach the app, its config survives a reboot, and requests from the host itself carry no user identity once the node is tagged. Serve answers HTTPS on 443 from the workstation. | critical | verified | [research/tailscale-serve-identity.md](research/tailscale-serve-identity.md): docs, a spike on the laptop; [research/s1-p1-serve-unix-socket.md](research/s1-p1-serve-unix-socket.md): all seven items pass on the host, Spring Boot 4.2.0 on a Unix socket behind Tailscale 1.104.7 Serve, from the workstation and across a reboot |
| P2 | Colima (`vz`) runs headless as a LaunchDaemon under the control-plane user, started after the unlock. It survives a lock and unlock of the data volume, and Testcontainers works through a per-task socket proxy. The one workspace mount performs acceptably. | critical | verified | [research/colima-fit.md](research/colima-fit.md): docs, a spike on the laptop; [research/s2-p2-colima-testcontainers.md](research/s2-p2-colima-testcontainers.md): all six items pass on the host; a proxy that filters only binds passes privileged containers, so the real proxy must refuse those too (H37); small-file work on the workspace mount is much slower than on the VM's disk |
| P3 | Per-task memory and CPU controls work on parent cgroups inside the Colima VM and can be changed live. | normal | verified | [research/colima-fit.md](research/colima-fit.md): observed for `docker update` on one container; [research/s3-p3-cgroup-limits.md](research/s3-p3-cgroup-limits.md): `memory.max` and `cpu.max` on a `cgroupfs` parent cap two containers and change live; writing them needs root in the VM, and `memory.max` binds only with `memory.swap.max` at 0 |
| P4 | Restish handles the springdoc OpenAPI description of the API (`oneOf`, nullable), picks up API changes, and can be configured per OS user. | normal | unverified | [research/openapi-native-cli.md](research/openapi-native-cli.md): spike against a sample spec |
| P5 | Subagents, Bash children and agent-team teammates inherit the session token from the environment. | critical | refuted | [research/s4-p5-session-token-inheritance.md](research/s4-p5-session-token-inheritance.md): at Claude Code 2.1.326 subagents work, Bash children do not see the token (Claude Code removes it), and agent teams cannot be turned on; a Bash command that needs the token reads it from its file (H25) |
| P6 | `rate_limits.seven_day` and `five_hour` reach the statusline in `--bg` sessions, and consecutive readings give usable deltas. | critical | refuted | [research/s5-p6-bg-rate-limits.md](research/s5-p6-bg-rate-limits.md): at Claude Code 2.1.326 `seven_day` reaches a `--bg` statusline, `five_hour` never appears in any session, and `seven_day` is a whole percentage that did not move over 133 readings, so it gives no per-session delta (homelab research on usage monitoring, private) |
| P7 | `claude daemon run` works under launchd with nobody logged in, and supervisor bug #72221 is absent from the pinned version. | critical | verified | [research/s6-p7-daemon-under-launchd.md](research/s6-p7-daemon-under-launchd.md): at Claude Code 2.1.326 all four items pass, on condition that the `claude` binary holds Full Disk Access and has its quarantine attribute cleared, both renewed on every upgrade (H23, H26) |
| P8 | `PreToolUse` and Stop hooks fire under `--dangerously-skip-permissions` (the oracle lock depends on this). | critical | unverified | — |
| P9 | The weekly-percentage cost of one task run as `--bg`, in tmux and as `-p` can be measured and compared. Whether `--bg`'s automatic draft PR can be turned off is still unknown. | normal | unverified | — |
| P10 | Backlog.md 1.57.4 holds one task per kentra-rpir change: the change lifecycle as columns, milestones as checklist items whose text kentra-rpir rewrites, and the main checkout's board showing the working copy at once. `backlog init --integration-mode none` writes only `backlog/config.yml`. | critical | verified | [research/backlogmd-rpir-spike.md](research/backlogmd-rpir-spike.md): spike on the laptop, source at commit 92be610; [research/tracker-choice.md](research/tracker-choice.md); untested: the board in a browser, an orchestrator writing to main while the owner has uncommitted work there, merging an integration branch into main while task files there are uncommitted, the factory host |
| P11 | promptfoo's Claude Agent SDK provider runs on the subscription's OAuth token. | normal | unverified | — |
| P12 | A `PreToolUse` hook on `Agent` refuses the orchestrator's milestone dispatch with a reason the model follows, under `--dangerously-skip-permissions`, and an outside process can put a message into a running or idle `--bg` session through the session's inbox socket, authenticated with its messaging token. | critical | verified | [research/session-push.md](research/session-push.md): experiments on Claude Code 2.1.332 on the workstation, official docs, changelog; untested: the factory host, a sender under another OS user, hour-long runs and compaction, delivery during a busy turn, a deny under a prompt pushing to continue |

## Requirements

### Process and repository

1. All work on the factory and its projects runs as kentra-rpir changes.
   kentra-rpir is extended, not replaced.
2. Every decision lives in a committed file: a kentra-rpir spec, a module spec
   or a host spec. A working note (`threads/`) is deleted only after its
   decisions are committed. The conversation is never the record.
3. Markdown in kentra-factory describes the current state only. History lives
   in git and in change folders. The one exception is the kentra-rpir change
   in flight, `2026-11-14-retro-learning-multi-repo`.
4. kentra-factory stays public, so nothing that identifies a private host
   instance goes in (CLAUDE.md). The private instance (homelab) conforms to
   the host spec through its own conformance file. Fresh reviewers check
   public specs for private details before they are committed, and research
   reports move into a change's `research/` only after a privacy scrub.
5. Anything that must run unattended runs on the host, never on the workstation,
   which sleeps.
6. The projects are `kafka-dq` and `kentra-academy`, each its own repository
   under `projects/`. Both are to be re-planned as kentra-rpir changes, with
   their earlier material as input.

### Organization and task model

7. The work structure is Organization → Project → Task. Every session except
   the CEO's runs in the scope of one task (see requirement 9).
8. The board is a project of its own, the **Board** project. Its sessions run
   in its tasks.
9. The CEO works outside tasks, because it ranks them. Its sessions are still
   named as tasks, so observability stays uniform.
10. Dev sessions are tracked too. When the tracker holds no task for the work,
   the task is `<project>/<rpir change slug>`.

### Control plane

11. `factory-control-plane` runs as one Spring Boot service on Java 25 LTS, on
    macOS, as the control-plane user's LaunchDaemon (H8, H29). It is not in a
    container.
12. The control plane is the only process that reads or writes its database
    (H31). Ledger entries, budgets and thresholds change only through it. The
    API is the contract; the database schema stays internal.
    - The control plane never reads another user's home. Sessions report
      themselves: the statusline script posts usage readings, hooks post
      session start and end, and OpenTelemetry carries token counts. A
      small launcher per OS user does what must run as that user: it pulls
      start, stop and respawn orders and messages for its sessions, and
      pushes `claude agents --json`. The details are settled in the
      control-plane change **(proposed; approved at this level)**.
13. It serves one API on two listeners (H30):
    - TCP on localhost, for agents, the CLI and scripts: every request needs a
      token, identity headers are ignored and the console UI is not served;
    - a Unix socket, reached only by Tailscale Serve, for the owner's browser.

    The engine never listens on the network. Agents reach it only through the
    API, with authentication and role checks.
    - Every private service on the host (the board's and the control
      plane's) listens on a Unix socket, whose file permissions decide which
      OS users connect. A localhost TCP port is allowed only when every
      request carries a token, like the API's listener (H38).
14. The owner is identified by the Tailscale Serve identity header (H32), with
    no login page, cookie or token. A request without the owner's identity is
    refused. The console stays off until H32's checks pass on a real host.
15. The API is described by OpenAPI. The CLI is Restish behind a `factory`
    wrapper that presets the localhost URL and sends the session token from
    the environment. Where Restish cannot use the API, the API changes.
16. The CLI is for agents and scripts. The owner uses the browser.
17. The console shows the board, projects, tasks and their tracker state,
    sessions, usage against the pace line, and resources.

### Agent identity and tokens

18. When the dispatcher starts a session, it mints, with that OS user's
    credential, a short-lived token
    scoped to that session's task and project and puts it in the session's
    environment. Subagents and child processes use the same token.
19. There are two token kinds:
    - a **project token** acts only on its own task;
    - a **board token** is the only kind that can manage the system.

    The API checks the kind on every call. Board tokens exist only under the
    board user (H36).
20. Limits come in two tiers.
    - **Hard rules** are the owner's: the account guards (requirements
      22–24) and any budget the owner fixes. No token kind can change them.
    - **Policy** is the board's, within the hard rules: budgets, allocations,
      resource weights and the queue order. A board token writes it.
    - Until the board change ships, the owner plays the CEO and writes the
      policy too. A CEO that wants a hard rule changed proposes it to the
      owner.
21. Tokens are never passed into containers: containers in the VM can reach
    host loopback ports, and the token is the only protection on the TCP
    listener. The socket proxy may strip tokens from container environments.
    Real secrets stay out of agent
    reach where possible: GitHub access uses short-lived GitHub App tokens
    minted by the dispatcher **(proposed)**.

### Budgets and admission

22. The account's weekly usage percentage is the only hard limit on spend. The
    pace line: `pace = elapsed fraction of the weekly window × 90%`.
    - Admit new background work while weekly % < pace.
    - After a stop, resume only when weekly % < pace − 2%.
    - The window starts at `resets_at`; nobody chooses it.
    - The 90% factor holds the last 10% of the week back for the owner.
23. No new background work starts while the 5-hour window is above 70%.
24. No new background session starts:
    - while all seats are taken (a concurrency cap);
    - while macOS reports memory pressure;
    - while the cold-start gate is full: at most two sessions start at once
      **(proposed)**.
25. Stopping means no new admissions, and running work pauses at its next
    milestone boundary. Nothing is killed mid-run. A plan or review session
    runs to the end of its stage.
    - A change is admitted once, when its orchestrator session starts. Each
      milestone dispatch passes the admission guards again.
    - The control plane pushes to running sessions; sessions do not poll it
      **(approved at this level; refined in the control-plane and board
      changes)**. A `PreToolUse` hook refuses the orchestrator's own
      `Agent` calls (those without an `agent_id`) while admission is closed,
      so running milestone leads finish and no new one starts. Messages,
      including "resume", go into the session through its inbox socket,
      with the session's messaging token, which also wakes an idle session
      (P12). The socket belongs to the session's OS user, so that user's
      launcher delivers the message (requirement 12).
    - Each factory session's system prompt names the control plane as
      authoritative, and the orchestrator's skill states the pause protocol;
      without that framing the model may acknowledge a message and not act
      on it.
    - The same channel carries the project lead's answers to the
      orchestrator (requirement 51).
26. The thresholds (90%, 2%, 70%) are starting values, and they are
    recalibrated weekly against the ledger.
27. Dev sessions take precedence. A dev session is one the owner started by
    hand.
    - It is counted, observed and monitored like any other session, but never
      queued or refused.
    - The owner's sessions on the workstation count toward the same account
      percentage and may push it over the pace line. They are never limited.
    - Background work runs on what dev leaves unused, and is turned down when
      dev needs room.
    - When dev still lacks resources, the workstation client that started it is
      notified.
    - How priority is enforced and how the notice reaches the workstation
      **(deferred)**.
28. The control plane reads usage from three sources:
    - every factory session's statusline script, which posts each
      `rate_limits` reading to the API (available only after the session's
      first response);
    - the Agent SDK `rate_limit_event`;
    - the undocumented OAuth usage endpoint, polled from one place at most
      every few minutes, and only when no session is running.
29. Spend per project, task and role is an estimate: `ccusage` prices each
    session's tokens from the local transcripts, giving each session a share
    of the measured weekly percentage. ccusage is for reporting, not
    enforcement. Fable is not part of budgeting; the owner may use it by hand
    for one work thread.

### Ledger, dispatch and watchdog

30. The ledger records, per session: task, project, session id, OS user,
    state, model, weekly and 5-hour readings at start and end, the ccusage
    share, and the owner's review minutes.
31. The dispatcher starts background sessions from the top of the queue while
    admission allows, and it stamps each one with its identity:
    - the token;
    - `OTEL_RESOURCE_ATTRIBUTES`;
    - its own Docker socket, set as `DOCKER_HOST`.

    Fixed allocations (each director's research tool) are admitted first,
    then the queue in the CEO's order **(proposed)**. They skip only the queue
    order; every admission guard still applies. A session or process
    with no stamp is attributed by its working directory, then its OS user;
    what remains goes into an "unattributed" bucket.
32. After the unlock, the factory resumes interrupted work from the ledger.
33. A watchdog reads the sessions (`claude agents --json --all` every 60
    seconds, pushed by each user's launcher, requirement 12) and alerts on any session that:
    - has been blocked too long;
    - reports working while its transcript has stopped growing;
    - is idle with subagents still in flight.

    Its remedies are stop, respawn and a supervisor restart. The command, the
    interval, the alerts and the remedies are all **(proposed)**.
34. The ledger rows link to session transcripts through a session index built
    from the transcript folders **(proposed)**.

### Resources and containers

35. The control plane monitors:
    - the host's CPU, memory, swap, macOS memory pressure and thermal state;
    - disk space per volume and per project;
    - processes, grouped by task, project and OS user;
    - containers.
36. Resource control lives in a `resources` module of the control plane.
    - Hard rules are deterministic: collect, enforce caps, apply weights.
    - Agents define signals. When a signal fires, the soft rules ask an agent
      (the CEO, or a later resource-steward role) for a reallocation
      decision, which changes policy; the controller applies it.
    - No agent sits in the control loop.
37. Builds and tests run on the host, as the session's OS user. Containers
    hold only their dependencies (Testcontainers, databases, brokers), and
    container limits are the lever for those. Claude Code sessions also run
    on the host, never in a container. Builds in containers would add
    overhead and are left for later, if they are needed. Control stays
    flexible: protect the host from breaking, without limiting work that
    does not need it.
38. Containers run in one shared Colima VM owned by the control-plane user
    (H37). It is used by project work, dev and the board, each for its
    dependencies. The VM's disk, with every image and Docker volume, lives
    on the encrypted data volume (H12, H37).
    - The VM's shared folder never includes board or control-plane folders,
      because any container can mount what it holds. Board work still uses
      containers for dependencies; it does not mount board files into them
      (H37).
39. Every container is attributed to a task. Each task has its own Docker
    socket proxy, which on create:
    - forces the labels `factory.org`, `factory.project`, `factory.task` and
      `factory.session`;
    - sets the cgroup parent `/factory/<project>/<task>`;
    - applies the task's default limits.

    The per-task proxy is **(proposed)**: the owner went ahead with it without
    approving it explicitly.
Requirements 40–42 are runtime rules from the Colima spike **(proposed)**.

40. The proxy allows only an allowlist of API calls and checks request bodies.
    It refuses escapes: `--privileged`, host network or PID, mounting the
    socket. It does not stop one project's containers from reaching another's.
    - It accepts a bind-mount source only under the requesting task user's
      own `work/<user>/` tree in the workspace (H37): inside the VM the
      control-plane user reads every tree, so the proxy, not the host's file
      modes, keeps one user's containers out of another's files.
41. When a task ends, the control plane removes its containers by label. Ryuk
    is turned off.
42. The controller never lowers a container's memory limit below its current
    use. The VM disk is trimmed regularly (`fstrim`).

### Issue tracker

43. Each project's tasks live in Backlog.md, in `backlog/` at the root of
    the project's repository. The tracker is the system of record for tasks.
    - A task is a **change** (one kentra-rpir change, in a software project)
      or a **general task**, with no change folder: board R&D, an eval run, a
      retro, a research crawl, a nightly memory job. kentra-rpir is used only
      for project work.
    - General tasks live in the Board project's backlog. Their columns and
      fields are settled in the board change **(deferred)**.
    - The tracker is project-local. The CEO's global ranking lives in the
      control plane.
    - The control plane keeps references to tasks, plus its own data:
      sessions, cost and state.
    - The task references its change folder; the change folder stays
      kentra-rpir's.
44. kentra-rpir ships the integration (`tracker: backlog` in
    `rpir/config.yaml`) and stays usable without it.
    - Setup runs `backlog init --integration-mode none`, so Backlog.md writes
      no agent instruction files and no hooks.
    - The columns are the change lifecycle: Backlog, Drafting, Agreed,
      Planned, Implementing, In review, Done. Done is the only final state;
      a cancelled change is Done with the label `cancelled`. `Draft` is
      reserved by Backlog.md and is not used.
    - Labels never stand in for states; `waiting:owner` is a flag next to the
      column and affects only admission. Other metadata is strings: `type`,
      labels such as `tier:standard` and `waiting:owner`, and references.
    - The project lead creates tasks. kentra-rpir's stages move them; the
      control plane reads a task's state to know the next step, and
      `waiting:owner` frees a seat.
45. kentra-rpir records a change's state with its own state CLI, which every
    stage and the implement orchestrator call instead of editing state files
    by hand. Session transcripts are no longer a source of state.
    - The source of truth is an event log in the change folder's `.local/`
      in the main checkout of the machine running the change, with a state
      file derived from it. Live progress never goes through git; other
      machines view it on that machine. The design is C1's spec,
      `kentra-rpir/rpir/changes/2026-11-30-state-cli-backlog/spec.md`.
    - Commits happen only at stage boundaries. Plan approval commits on
      main; from implement on, the change's status, spec and plan edits,
      impl-report and findings are committed on its integration branch,
      which is squash-merged as one merge request. A machine without the
      change's log reads its status from the pushed integration branch.
    - A machine working on a change holds a claim, a create-only ref
      `refs/rpir/claims/<change>` on the remote, taken when a stage starts
      and released when it ends, so a change picked up anywhere is never
      picked up again elsewhere. In a factory-managed repository
      (`factory: true`) a stage refuses to run without a claim, tracked mode
      and the Backlog.md tracker.
    - An epic is a change folder with `type: epic` listing its changes; a
      change names its epic with `epic: <repo>#<folder>`. With the tracker
      on, an epic is a Backlog.md milestone and a change's Backlog.md task
      lives on its epic's board.
    - With `tracker: backlog`, the state CLI also writes the change's task
      through the `backlog` CLI, on every state change: the column, and one
      checklist item per milestone whose text carries the milestone's status,
      checked when the milestone is done. The task is derived, so the state
      CLI can rewrite it from the state at any time.
    - Each project has one canonical checkout on the host. A change is
      usually planned in its main worktree, which is not a rule. Each change's
      integration worktree is nested under `<project root>/.worktrees/`, and
      the project lead merges it into main and supervises the merge.
    - Task files are edited only in the main worktree, never on a change
      branch, so change merges never conflict on them and the board shows
      every change's current state.
    - `backlog/` is tracked in git by default. Milestone updates stay
      uncommitted in the main worktree of the running machine; the task file
      is committed on its board's main at each stage boundary, in a commit
      holding only that file.
    - The control plane reads `backlog task list --json` per project, and the
      console shows it. The console's task view is read-only: agents change
      task state through kentra-rpir, never through a board UI. `backlog browser` serves an editable board with no login, which any
      agent on the host could reach, so it is for
      standalone kentra-rpir users and the owner's workstation; on the factory
      host the console is the only board view.

### Board

46. The board is the CEO plus the directors. It runs as its own OS user
    (H36).
    - A board member has a persistent identity: a folder holding memory, rules
      and a backlog.
    - Each wake-up is a fresh session, on a schedule or on an event. No board
      member is a long-running process.
    - The board's definitions are public and part of the factory, in
      `factory-board`: a collection of personas, rules packs and prompts. A
      new install picks the personas it instantiates from the collection
      **(proposed)**.
    - The board can read the project users' space, transcripts included, so
      it can run retros and kentra-rpir's improve commands as the owner does
      today. What it reads is untrusted (requirement 54). Refined in the
      board change.
    - The board's data (memory, backlogs, decision logs, rankings) stays on
      the host, in the board user's own repository, and is backed up to the
      workstation (requirement 68). The board's design is settled in the
      board change **(deferred)**.
47. The CEO ranks one global queue holding every director's and project
    lead's tasks.
    - It ranks the queue and sets budgets within the owner's hard rules
      (requirement 20). Each director prioritizes only its own backlog, so
      directors do not compete for the CEO's attention.
    - Its inputs are a ledger table built by scripts:
      - each item's estimate, from a task cost estimation tool built and
        evaluated with the board, corrected by its owner's measured
        estimate-to-actual ratio;
      - the item's age, used for aging so low items still run;
      - outcomes of earlier work;
      - the owner's stated priorities.
    - Owners write structured fields only. There are no pitches.
    - Every ranking is logged with its inputs.
    - The CEO cannot do project work. It writes only the ranking (through the
      control plane), its own folder and the project registry.
    - It aligns with the owner in a metered weekly conversation.
48. The first directors are architecture and product. Security, documentation,
    UI/UX and content follow when there is work for them and the ledger shows
    the board earns its share.
49. Each director owns:
    - a folder with a capped `MEMORY.md`;
    - a decision log;
    - a backlog;
    - a versioned rules pack: the owner's strong rules on top (only the owner
      changes them), the director's own policy below, published as a skill or
      as rules files that project leads load. Where possible, a policy
      becomes a code gate rather than a prompt.
50. Each director spends a fixed allocation on R&D: following the field,
    evaluating skills and tuning its agents.
    - R&D must deliver an eval-backed change or retire a skill whose gain is
      zero. R&D that delivers nothing shrinks.
    - The allocation changes on a rule (for example monthly), based on lagged
      signals agents cannot write. The CEO sets it within the owner's hard
      rules.
    - A director's work is general tasks (requirement 43): R&D, its research
      tool, eval runs, cost estimates, and retros on the functions it
      supervises.
51. Each project has one project lead, which merges product owner and tech
    lead. It stands in for the owner in kentra-rpir's stages, one level of
    abstraction above the process.
    - The owner sets a project's direction in high-level conversations, sets
      its architectural and UI/UX frameworks once, and reviews the product
      now and then as it is built.
    - The lead makes the lower-order decisions within those frameworks:
      solution design, abstractions and structure. It runs the plan stage,
      starts the change's orchestrator, solves the orchestrator's problems,
      makes its product and architecture decisions, and supervises the
      merge.
    - The orchestrator is the process-execution agent (kentra-rpir's
      implement). The lead and the orchestrator are separate sessions; how
      they talk is the channel of requirement 25.
    - Directors structure how each function is done in projects:
      architecture, product management, UI design and its process, code and
      product quality. Whether through personas (such as a product owner
      and tech lead split), conventions (such as a product roadmap or
      conversations with the owner) or otherwise is experimental, and the
      board tunes it **(deferred)**.
    - It decides features versus refactoring, starting from a fixed share of
      about 10% that it adjusts.
    - A case no rule covers goes as a question to the relevant director's
      inbox: no guessing, no meetings. Every consultation is a file.
    - It may split into a product owner and a tech lead once a project's
      backlog is big enough.
    - Precedence: the owner's written rules, then architecture on structure
      and product on scope, then the CEO, then the owner's ruling on the case.
    - Compliance is checked at kentra-rpir's joint review.
52. Project work is kentra-rpir changes. kentra-rpir's worktrees and
    integration branch are the merge queue. A worker that needs a file outside
    its milestone's scope files a scope request, enforced by a pre-commit
    hook, and every fleet agent has a "vent" tool that writes to the owning
    role's inbox **(proposed)**.
53. The owner's review time is the scarcest budget, and it is metered.
    Directors need different amounts of it. The owner talks mostly to the
    board, gives directors feedback directly, and gives ad hoc feedback on
    project results, code and non-code (design, budget allocation):
    - each director has a weekly review-minute budget;
    - requests come with options, a recommendation and evidence on one screen,
      in one weekly digest per director;
    - a request is asked only where the answer could change the decision, and
      comparisons are blind A-or-B;
    - the ledger tracks how often the owner agreed with each director, and
      more agreement earns more autonomy;
    - the owner labels 10–20 outputs once to calibrate a director's grader,
      which samples the owner less once agreement passes about 80%.
54. Any content that came from a project is treated as untrusted when it
    reaches the board: reports, vault notes, tracker comments and transcripts.
    How the board guards against it is settled in the board's design
    **(deferred)** (host spec, Not covered).

### Evals and self-improvement

55. Self-improvement replaces rules and skills and never grows them without
    bound.
    - At the cap, every addition is paired with a removal at least as large:
      the lowest value per token, archived, not deleted.
    - The owner accepts or rejects each pair.
    - Replacements are small edits.
56. A skill is evaluated only when it targets a measured pain. Pain comes from
    sources agents cannot write: retro findings, reverts and follow-up fixes,
    recurring review findings, ledger cost hotspots, vent entries and owner
    feedback.
    - Directors choose the skills for their teams by designing and running
      evals, not by reading or popularity, and present the evals to the
      owner.
    - Mainstream open-source candidates come first. Popularity only makes the
      shortlist; the eval decides.
    - A cheap screen comes first: three tasks with no skill.
    - Candidates are ranked by task frequency × pain cost ÷ eval cost, within
      a fixed number of evals per director per period, paid from its R&D
      allocation.
    - Every installed skill is re-evaluated on each model upgrade, and removed
      when its gain reaches zero.
57. Directors design cases, run trials and propose changes. The oracle stays
    outside their write access:
    - held-out cases under the eval user (H34);
    - a blind grader that runs after the agent exits, calibrated against the
      owner's labels;
    - pass thresholds fixed before the run;
    - each eval checked both ways, including an impossible case it must fail;
    - correctness as the gate, with efficiency only breaking ties.

    How held-out cases are produced while directors drive their own
    experiments (for example a deterministic script mining reverts, fixes
    and findings, plus the owner's labels) is settled in the evals change
    **(deferred)**. The owner does the labeling and the blind comparisons.

    An eval of fewer than about 20 tasks can only veto. Every owner label
    becomes a frozen eval case.
58. `factory-evals` is a standalone module. The board uses it but cannot
    write to it; changes go through the owner.
59. kentra-rpir's retro and fresh verifiers are part of the process, and
    retro findings feed the pain sources.
60. The bounded improve loop extends kentra-rpir's improve loop: a token
    budget per agent in `rpir/config.yaml`, usage counts per component tagged
    by the retro, and a per-agent regression suite of 20–50 real past
    failures **(proposed)**.

### Quality gates

Placing these inside kentra-rpir is **(proposed)**.

61. A per-project `prove` command: build, types, lint, tests and anti-slop
    lint **(proposed)**.
    - The implementer cannot edit it.
    - It runs from a Stop hook, and again at the merge gate outside the
      worktree.
    - It writes hashed receipts.
62. An oracle lock fails any test deletion, skip or weakening that has no
    waiver. Refactors get a "did it actually change" audit **(proposed)**.
63. A reviewer built from single-focus specialists:
    - it records dismissals, and requires proof for findings and dismissals
      alike;
    - a separate verifier checks each finding before it is posted;
    - it escalates after three rounds;
    - it sees the diff, the contract and the code, not the implementer's
      reasoning;
    - the number of reviewers scales with the size of the change;
    - it follows a "what not to flag" list and reports few findings;
    - how often its findings are addressed is tracked.
64. `policy.yml` tiers decide what may merge on green gates plus agent review
    (docs, tests, gated leaf code), and what needs the owner (shared
    infrastructure, auth, secrets, the harness, CEO or budget logic)
    **(proposed)**.

### Memory and knowledge

65. Memory is one git repository of plain Markdown, which the owner opens on
    the workstation as an Obsidian vault (Obsidian Git).
    - Layout: `org/`, `heads/<role>/`, `projects/<slug>/` and
      `agents/<slug>/`, each with a capped `MEMORY.md` that its owner
      rewrites rather than appends to.
    - Each folder has one writer. Shared pages change through dated inbox
      entries that one curator merges.
    - Promoted facts carry `source`, `author`, `valid_from` and
      `superseded_by`.
    - Promotion into always-loaded context goes through the eval gate.
    - Claude Code's auto memory is off for fleet agents.
    - A nightly job per role consolidates notes.
    - Sync is git only: no Obsidian Sync mixed with git, and no Syncthing or
      iCloud for agent-edited files.
66. Memory is a board capability, kept in `factory-board`. It becomes a
    `factory-memory` module only if real mechanism is adopted. Whether project
    leads also need memory is settled in the board change **(deferred)**. Memory research waits for the board
    design **(deferred)**: that design first writes what board memory must
    do, then re-checks the rejected options, Claude's memory tool and the
    Managed Agents memory beta.

### Research tool

67. Each director has a fixed allocation for a research tool: a scheduled
    crawl of recent industry sources (HN, Reddit through an archive, chosen
    YouTube channels, papers).
    - It produces a short digest. Each item enters the director's backlog or
      is dropped.
    - It runs as the research user (H33), with no credentials beyond a model
      token and no write access to any repo, and it writes plain text only.

### Backups

68. The workstation holds the backup. When it is awake it pulls, over SSH:
    - a ledger snapshot the control plane writes on a schedule (SQLite
      `VACUUM INTO`), so the control plane stays the only reader of its
      database **(proposed)**;
    - the board's data repository;
    - the vault.

## Layout

```
kentra-factory/
  factory-host-spec/         host contract (exists)
  factory-control-plane/
    spec.md                  module spec: the control plane as it is now
    console-service/         Spring Boot app, Spring Modulith modules:
                               ledger, queue, admission, dispatcher, watchdog,
                               resources, auth, api
    console-ui/              the web console
    cli/                     the `factory` wrapper around Restish, its config
  factory-board/             the persona collection (CEO and directors), the
                             init that instantiates chosen personas, memory
                             layout, rules packs, ranking prompts
  factory-evals/             harness, graders, scoring. Eval cases are the
                             organization's data on the host, not in this
                             repo; held-out cases are readable only by the
                             eval user
  rpir/changes/<date>-<slug>/  change folders
  projects/                  gitignored project clones
  homelab/                   gitignored private instance
```

The memory vault is a separate git repository. Its remote, a private GitHub
repository or a bare repository with a shared group, is **(deferred)** until
the foundations are done. kentra-rpir's gates and reviewer go into
kentra-rpir, and janitors are ordinary plugins **(proposed)**.

## Abstractions

- **Organization.** The one organization the host serves. It owns knowledge
  and resource allocation. There is exactly one per host.
- **Project.** A unit with objectives, holding tasks: a software repository
  under `projects/`, content or the Board project. It is identified by its
  slug, which also names its tracker project and its vault folder
  **(proposed)**.
- **Task.** One piece of work in a project, the unit of attribution. It is
  identified by `<project slug>/<Backlog.md id>`, with the Backlog.md prefix
  set to the project slug. It is a change (one kentra-rpir change) or a
  general task (requirement 43). Task replaces the earlier
  terms "backlog item" and "job". A dev task without one uses
  `<project>/<rpir change slug>`. Its state comes from the tracker, and the
  control plane adds sessions, cost and containers. Its stage is its tracker
  column; its attempts are its sessions in the ledger. "Hold" is the
  `waiting:owner` flag.
- **Session.** One Claude Code session, with its subagents, running in one
  task. It is identified by its Claude Code session id **(proposed)**. Kinds: background
  (admitted by the control plane) and dev (started by the owner).
- **Session token.** A short-lived token, minted per session, with its kind
  (project or board), task and project. It is checked on every API call.
- **Queue and order.** The control plane holds every queued task and the
  order someone wrote: the owner, through the console, until the board
  change ships, then the CEO agent through the same API.
  The core does not distinguish them.
- **Reading.** One usage sample: weekly %, 5-hour % and `resets_at`, with its
  source.
- **Pace line.** The admission threshold computed from the weekly window.
- **Seat.** A slot for a running background session. The concurrency cap is
  the number of seats.
- **Signal.** A condition defined by an agent over the resource data. When it
  fires, the soft rules ask an agent for a decision.
- **Workstation.** The owner's own machine, from which they drive the
  factory and which holds the backup. It sleeps, so nothing unattended runs
  on it.
- **Board member.** The CEO or a director. Identified by its role, with a
  vault folder and a backlog. Its sessions run in the Board project.
- **Project lead.** One per project. It runs kentra-rpir changes.
- **Socket proxy.** One per task, handed out by the dispatcher. It labels,
  limits and filters container requests.

## Design

### Process

- **kentra-rpir change specs hold the decisions.** A module spec (for
  example `factory-control-plane/spec.md`) describes the module as it is now.
  A change spec is the dated record of one piece of work; its Design section
  records each choice with the options not taken. Not taken: ADRs (the owner
  does not want to maintain them), and a separate decision log, which would
  repeat the Design sections.
- **Native Claude Code only:** CLAUDE.md, `.claude/skills/`, plugins through
  the catalog. No `AGENTS.md`, no `.agents/` and no `skills-lock.json` (the
  `npx skills` installer would recreate `.agents/`). kentra-rpir's skills
  still tell agents to look in AGENTS.md, because that text is about other
  people's repositories.
- **Claude does the setup itself** where it can. The owner handles only the
  gates: secrets, the sudo password, browser logins and GitHub admin actions.
  `gh` acts as a bot account that cannot archive, rename or create
  repositories; Claude never switches to the owner's account without
  permission. Claude leaves alone changes it did not make.
- **Working style:** decisions are brought to the owner one at a time, with
  plain-text explanations, not in dense batches of questions.
- **Docs state only checked facts.** Setup documents give the exact commands
  that ran, and independent agents fact-check and prose-review docs before
  they are committed.
- **Custom code is welcome** where it fits better than adopting a tool. The
  work is experimental, and the owner accepts that.
- **Research:** lookups run on Haiku, and spikes and synthesis on Opus.
  Research is wide and critical, and treats presenters' claims as sales.
  Sources include Reddit and Hacker News (through archives such as Arctic
  Shift and Algolia when blocked) and AI Engineer YouTube transcripts. Dex
  Horthy and John Kim are trusted authors. Research takes its time. Spikes
  run isolated, on localhost only, without touching the owner's workloads
  **(proposed)**.

### Product flow

- **Epics above changes.** A kentra-rpir change is a detailed design of a
  small piece of work. The owner works one level higher: planning with the
  owner is much less detailed, and produces a clear high-level picture of
  the product's roadmap, priorities and goals. From that idea alone, agents
  build the product autonomously: the project lead breaks it into
  kentra-rpir changes, plans, builds and merges them, and the owner reviews
  the product now and then (requirement 51).
- Whether this becomes a module of kentra-rpir or lives in the factory is
  open **(deferred)**.

### Modules and naming

- Reusable modules are their own repositories, included as submodules:
  kentra-rpir, milestoned-plan-dag, kentra-skills and the catalog.
  `factory-*` modules are directories in this repo, released with the
  factory. Mechanism that is reusable outside kentra stays neutral and MIT;
  the `kentra-` prefix marks kentra's own process.
- **"Change" stays kentra-rpir's word** for one spec-and-plan unit of work;
  **"task" is the factory's word** for anything queued. A change is one kind
  of task. Not taken: renaming kentra-rpir's change to task (it collides
  with Claude Code's task tools, and a change is bigger than a tracker
  task).
- Planned modules: `factory-control-plane`, `factory-board` and
  `factory-evals`. Not taken:
  - a separate control-plane repository with four submodules (engine, CLI,
    service, UI);
  - the names `agent-controls`, `factory-controls`, `kentra-controls`,
    `kentra-factory-controls`, `kentra-board`, `agents`, `foreman`,
    `paceline`, `session-ledger` and `hub`.
- `factory-evals` is standalone, so the board cannot write the oracle.

### Control plane

- **One process.** `console-service` is a single Spring Boot application
  built as a Spring Modulith. The engine (ledger, queue, admission,
  dispatcher, watchdog), the resources module, auth and the API are modules
  inside it, so the interface is separated from the internal processes by
  module boundaries. Not taken:
  - two processes under two OS users;
  - a CLI writing SQLite directly. A daemon gives the ledger one writer and
    one admission loop, which makes concurrency simple.
- **Java 25 LTS, Spring Boot.** The owner knows Java deeply and reviews it
  most easily. Not taken: Go (proposed for the control plane, and chosen by
  the owner for the CLI, then reversed in favour of Java and Restish), and
  shell scripts over SQLite. Pins: Java 25, the minimum and current LTS; Spring Boot,
  the newest compatible version (H29 and its dependency table).
- **Every Java app is hexagonal, by `kentra-skills:java-hexagonal`**
  (kentra-skills 0.4.0 or later). Today the control plane is the only one.
  - Each Spring Modulith module is a hexagon. Modules sit at the top of the
    package tree and layers inside each (`…ledger.domain`,
    `…ledger.application.in`), which departs from the skill's layer-first
    layout files; its layer rules hold unchanged.
  - Only the domain is framework-free. Spring may run the whole
    application layer: adapters and the composition root.
  - Unit and domain-with-fakes tests run without Spring. Integration tests
    boot the Spring context against Testcontainers dependencies, with no
    mocked beans. `ApplicationModules.verify()` and ArchUnit check the
    module boundaries and layers.
  - A throwaway spike probe is exempt.
- **SQLite.** It holds the ledger, and **(proposed)** the downsampled
  resource time series.
  The plan is to migrate if it grows complex. Not taken: Postgres.
- **Roles live in source config:** a fixed map from OS user or login to role.
  Changing a role means a rebuild and restart. Roles are split between the
  owner (the browser) and the board and agent users (on the host). Agents
  other than the board may use the API later.
- **The control plane, not the board, holds the queue and order.** The core
  knows projects, tasks and an order someone writes, and nothing about CEOs or
  directors, so the CEO can replace the owner as the order's writer with no
  change to the core **(proposed boundary)**.
- **Usage metering** sums the deltas between consecutive readings, so a
  weekly reset mid-task is handled. A per-task delta is exact only for a solo
  run. Otherwise it is apportioned by ccusage shares, and the cost table per
  task kind is built from solo runs **(proposed)**.
- **Session kinds** for background work: `--bg` or named tmux windows for
  long work, and `claude -p --max-turns --max-budget-usd` for short capped
  jobs. Which is the default waits on P9 **(proposed)**. The base is Claude
  Code's native background sessions: per-user `claude daemon run` under
  launchd, `claude agents --json`, `attach`, `respawn` and `stop`. After the
  unlock, a "fleet up" step runs `respawn --all` and re-dispatches unfinished
  work **(proposed; rests on P7)**.

### API and CLI

- **OpenAPI from the service (springdoc), and Restish as the CLI.** Restish
  turns operations into commands at about 29 ms per call. The `factory`
  wrapper is ours, so Restish can later be swapped without changing callers.
  Not taken:
  - a Go client;
  - a plain JVM CLI (480–640 ms per call);
  - a generated Java CLI. A GraalVM native build with openapi-generator and
    picocli (about 14 ms per call) is the fallback, if agents need
    hand-shaped commands or a versioned binary.
- **No MCP server in the first control-plane change.** Agents use the CLI.
  MCP is added later if a client needs it.

### Authentication

- **The owner logs in through Tailscale Serve.** It proxies to the Unix
  socket, and the app trusts `Tailscale-User-Login` only on that socket.
  Preconditions:
  - the host node is tagged;
  - HTTPS certificates and MagicDNS are on;
  - agent and dev users are never admin or the tailscaled operator;
  - Tailscale is 1.104.4 or newer (H16, H32, H35).

  Not taken:
  - SSH-identity tokens with a one-time browser URL (too complex);
  - SSH-signature verification;
  - listening on the Tailscale address with `tailscale whois`, which couples
    the design too tightly to Tailscale.

  The owner's fallback, if Serve misbehaves: a script fetches a long-lived
  token over SSH and sets an HttpOnly cookie.
- **If Spring cannot serve the socket** (P1), a small auth process listens
  on the socket instead, and the app redirects requests that have no identity
  to it. The alternative is Jetty 12's `UnixDomainServerConnector` inside
  Spring **(proposed)**; both are to be explored.
- **Auth is a component inside console-service,** split out only if a
  second service needs it.
- **Per-session attribution (option B).** Not taken: one long-lived token per
  OS user (option A), and a no-token peer-credential socket, which works
  neither over HTTP nor from containers. The agent's role is left out of the
  identity for now and can be added later. How dev sessions get a token is
  open: a `factory session start <task>` wrapper, or a long-lived dev token.
- **Two token kinds are the security boundary inside the control plane.**
  The board runs as its own OS user, because on macOS a process can read the
  environment of another process of the same user (`ps eww` showed a test
  secret). Accepted risk: all project sessions share the agent user, so one
  task's session can read another's token. That weakens attribution between
  tasks, not the board boundary. A retro checks whether agents game
  attribution.

### Resources

- **Controller versus agent.** The agent decides rarely; the controller acts
  constantly. The CEO's priorities become per-project weights. No separate
  resource-admin agent sits in the loop. Details are refined later.
- **The levers** are CPU weight (work-conserving), memory reservation (soft)
  and memory limit (hard). They are changed live, per container or on
  per-project and per-task parent cgroups. The VM's memory size is the hard
  wall that protects macOS **(proposed)**.
- **Lever order:** v1 observes everything and gates admission on memory
  pressure and on the budgets of requirement 20. Next come default Docker limits in source config, then
  intervention by the watchdog **(proposed)**.
- **Collectors:** OSHI for the host and the Docker API (`stats`, `events`,
  `system df`) for containers. They sample every 15–30 seconds, into the same
  SQLite file, downsampled. Not taken: Prometheus, node_exporter, cAdvisor,
  Beszel and Netdata, which bring a second UI and no per-project attribution
  **(proposed)**.
- **Labels alone don't hold.** Builds, Testcontainers and `docker compose`
  start containers without them, so a proxy forces them **(proposed)**.

### Containers

- **One shared Colima VM.** Docker is for development, mainly dependencies in
  Testcontainers, "at least for now". The board must be able to run Docker.
  Containers of different projects and of the board can reach each other; the
  board keeps nothing sensitive in containers. Not taken:
  - two VMs, one for projects and one for the board;
  - other runtimes: Docker Desktop and Rancher Desktop (GUI apps), OrbStack
    (proprietary), Apple `container` (no confirmed Docker API).

  Podman is the fallback if Colima fails the headless test (P2).
- **Layering.** The host spec says what must be true (H37). The instance
  makes it true. The control plane manages it at run time: proxies, labels,
  limits and monitoring.
- **Proxy hardening.** The prototype proxy was bypassed by a URL-encoded path
  and by mounting the Docker socket, hence the allowlist and body checks
  (requirement 40).

### Issue tracker

- **Chosen: Backlog.md, shipped with kentra-rpir** (requirements 43–45). It is
  plain markdown in the project's repository, MIT, with a CLI, MCP, JSON
  output, and a web board for standalone kentra-rpir users. It has no custom
  fields; strings in labels and references cover today's needs. kentra-rpir
  adapts to Backlog.md rather than forking it.
- **Milestones as a checklist**, not child tasks. A child task is a full task
  with its own card and shares the project's one list of states. A checklist
  adds no cards, and the card shows "done of total".
- **Edited on main only.** The board takes a branch's copy of a task only
  when the branch has it in a later state, and the rule is not configurable.
  Branches editing one task also conflict. Editing on main avoids both.
- **kentra-rpir owns the state; Backlog.md shows it.** The state CLI writes
  the task as a projection of the change's state, so a lost working-copy edit
  is rewritten rather than lost, and standalone users without the tracker
  keep the same state. Not taken: Backlog.md as the record, with stages
  editing tasks directly (state would split between the task and the change
  folder again).
- **Uncommitted between stages.** Committing every phase change would add a
  commit on main per milestone event. Not taken: committing at every stage
  end; keeping `backlog/` gitignored (standalone users would lose tasks in
  their history).
- **Not taken** (see [research/tracker-choice.md](research/tracker-choice.md)):
  - Plane (about 2 GiB, 13 components);
  - Kaneo (a server with Postgres; agents would need API keys);
  - Beads (about 52 MB of Go source, over 1,000 open issues, reported bugs;
    setup writes agent files and hooks);
  - kentra-rpir's own format grown into a tracker (all ours to build);
  - Vikunja, Kanboard, Huly, OpenProject, Scrumboy, 4ga Boards and others.

### Board

- **Persistent identity, ephemeral sessions**, borrowed from Gas Town.
  Projects get ordinary Claude Code plugins (kentra-rpir, kentra-skills, the
  catalog).
- **The CEO sets budgets, within the owner's hard rules** (requirement 20);
  the owner plays the CEO until the board change ships. The CEO decides by
  need, ROI and priority. Enforcement is strict and in code; the allocation decision is
  flexible. Research showed that agents do not adapt their behaviour to a
  stated budget, so budgets are not given to sessions through prompts.
- **No pitches and no board meetings.** Each owner decides their own
  priorities and effects are measured. Harmony over competition holds by
  structure: each director prioritizes only its own backlog, the CEO
  ranks across them, and directors share organization metrics. Directors' prompts also put the organization's goals first.
- **ROI uses only signals agents cannot write:** work merged and kept,
  reverts, the owner's 1–5 ratings of outcomes and eval gains on frozen cases.
  Past R&D is judged on ROI, and good ROI earns a larger allocation.
  Allocations are logged with their inputs and reasoning, and the model is
  pinned.
- **Until the board change ships, the owner writes the order** through the
  console; the CEO agent then writes it through the same API.

### Build or adopt

| Option | Verdict | Why |
|---|---|---|
| Claude Code native (`agents --json`, `--bg`, `daemon run`, `respawn`, hooks, OTel) | Adopt as the base | Sees every session of a user |
| kentra-rpir | Adopt and extend | DAG, worktrees, fresh verifiers, retro |
| ccusage | Adopt for reporting | Attribution from local transcripts |
| `claude plugin eval`, skill-creator, promptfoo, `inspect_swe` | Adopt for evals | Paired runs; the significance test is ours |
| Anti-slop lint rules, mutation testing | Adopt as gates | Deterministic and cheap |
| `/code-review`, `/security-review` | Adopt as one specialist each | Available on the plan |
| Spring Boot, Spring Modulith, Restish, Colima, Tailscale Serve | Adopt | See above |
| Paperclip | Borrow the model | Spend ledger at company, agent and project level; heartbeats; board approval; budget check before dispatch |
| Gas Town | Borrow | Persistent identity, a stuck-worker witness, the CEO blocked from project work |
| Sashiko, Cloudflare, Anthropic review designs | Borrow | Quality gates |
| CloudCLI | Borrow the session index | At most a transcript viewer for dev |
| agent-deck | Fallback | If a session view is needed |
| Orca, Superset, Conductor, Claude Squad | Skip | Duplicate the control plane or see only their own sessions |
| CrewAI, MetaGPT, ChatDev, AutoGen, Temporal, DBOS | Skip | Own the agent loop through API keys; none models subscription budgets. Revisit Temporal for long retry-heavy pipelines |
| Hermes Agent, OpenClaw, pi | Skip | Risky defaults or no fit |
| Langfuse, mem0, Letta, Graphiti/Zep, basic-memory, vendor memory | Skip | No shown advantage over files. Re-checked when the board's memory design is written |
| Go for the control plane or CLI | Skip | Java chosen |
| A sandbox | Not now | If one is added, it is open source and chosen by fresh research |

LangGraph was not evaluated, CrewAI was judged from its docs only, and phobos
could not be read. CloudCLI (AGPL-3.0) gets a re-look if its issue #1536 is
fixed.

### Dependencies

Versions are the ones tested; each pin is a minimum, and each change pins the
exact version in its own build.

| Dependency | Tested at | Installed by |
|---|---|---|
| Java | 25 LTS | the host's setup |
| Spring Boot, Spring Modulith | the change that builds the control plane picks the current release | its build |
| Restish | the control-plane change picks it | the host's setup |
| Colima | the host spike picks it | the host's setup (H37) |
| ccusage | the control-plane change picks it | the host's setup |
| Tailscale | 1.104.4 | the host's setup |
| Backlog.md | 1.57.4 | not by kentra-rpir: a plugin cannot install it. kentra-rpir checks for the `backlog` binary and prints the install command (`npm i -g backlog.md`) |

### Accepted risks

- The work is experimental.
- Using the subscription login with tools outside Claude Code (a soft rule
  of the terms).
- Research-preview features (supervisor, agent view) change between releases.
  Pinning (H26), the premises and the watchdog contain this.
- The quota moves between releases, so the pace line is recalibrated weekly.
- Backups lag. A drive failure or theft loses unpushed work and whatever
  changed since the workstation last pulled the backup.
- Every role runs the same model family. Deterministic oracles and the
  owner's labels are the only independent checks.
- Slow decay: no gate catches maintainability erosion. The owner reads trunk
  code periodically.
- Nothing runs after a boot until the owner unlocks the data volume (H27,
  H28).
- All project sessions share one OS user (see Authentication). A separate OS
  user is not a strong sandbox either: `/tmp`, the network and
  world-readable files stay shared.
- Containers of different projects can reach each other.
- Builds on the host are not capped: macOS has no cgroups, so the
  memory-pressure gate and the watchdog are the only guards.

## Changes

Factory v1 is built as these kentra-rpir changes. Each one gets its own spec
and plan; the milestones below are a first cut that its plan stage
revises.
Requirements 1–4 are standing rules checked at every review. Requirement 6
(re-planning kafka-dq and kentra-academy) is factory work, run as project
changes once C1 has landed.

| # | Change | Repo | Requirements | Depends on |
|---|---|---|---|---|
| C1 | kentra-rpir state CLI, stage flow, claims and Backlog.md adapter (`rpir/changes/2026-11-30-state-cli-backlog`) | kentra-rpir | 43–45 | kentra-rpir 0.7.2 (released) |
| C2 | Host readiness and fleet spikes | homelab (revises its draft `2026-11-26-agent-homelab-foundation`), factory-host-spec | 5, 38, the pending H-rules, the new host rules (13, 38) | — |
| C3 | Control-plane core | `factory-control-plane` | 7, 9–12, 13 (TCP), 15, 16, 18–34, 35 (host and processes), 36 (hard rules) | C1; C2's reports on P5–P7 |
| C4 | Console and owner auth | `factory-control-plane` | 13 (socket), 14, 17 | C3 milestone 1; C2's report on P1 |
| C5 | Per-task containers for dependencies | `factory-control-plane` (`resources`) | 21, 35 (containers), 37, 39–42 | C3's dispatcher; C2's reports on P2, P3 |
| C6 | Gates and reviewer | kentra-rpir | 59, 61–64 | C1 (same repo, run after it) |
| C7 | Project lead and the epic flow | kentra-rpir or the factory (decided in its plan) | 51, 52, Product flow | C3 (push to sessions), C6 |
| C8 | Board v1 and vault | `factory-board`, a vault repo | 8, 36 (signals), 46–50, 53, 54, 65, 66, 68 | C3, C6, C7 |
| C9 | Evals, R&D and bounded improvement | `factory-evals`, kentra-rpir | 55–60, 67 | C8, C6 |

**First-cut milestones.**

- **C1:** the state CLI and its state file; the stages, the orchestrator and
  the graph pane switch to it; the Backlog.md adapter (setup, projection,
  commit points); tests, docs, and turning it on in kentra-factory with
  cards for C2–C9. Spiked inside: merging into main with uncommitted task
  files, the board in a browser.
- **C2:** users and sudo (removing the temporary sudo rule); Claude Code
  login and `claude daemon run` under launchd, spiking P5–P7; Colima
  as a LaunchDaemon after the unlock, surviving a lock and unlock (P2, P3);
  tagging the node, the tailnet policy and Serve to a Unix socket (P1);
  conformance green and the host-spec amendments the spikes force.
- **C3:** Spring Boot and Modulith skeleton, SQLite ledger, OpenAPI and the
  `factory` wrapper (P4); the project and task registry reading
  `backlog task list --json`; session tokens and role checks; usage
  readings, the pace line and ccusage shares, then a P9 spike once those
  readings exist; the dispatcher, the queue,
  the per-user launcher and the message channel; the watchdog and session
  index; host and process observation with the memory-pressure gate.
- **C4:** the Unix-socket listener that trusts the identity header only
  there (or the small auth-process fallback); the console views; the H32
  checks on the host gate turning it on. If P1 verifies cleanly, C4 may fold
  into C3.
- **C5:** the per-task socket proxy with its allowlist and body checks;
  labels, cgroup parent and default limits; cleanup by label with Ryuk off,
  and `fstrim`; container collectors in the ledger.
- **C6:** the per-project `prove` with receipts; the oracle lock and the
  refactor audit; the specialist reviewer with its finding verifier;
  `policy.yml` tiers; dogfooding on a C3 milestone. P8 is spiked early.
- **C7, C8, C9** are cut in their own plan stages: they depend on what C3
  and C6 deliver. C9 spikes P11 early, since a refutation changes the eval
  harness.

**Order.**

```
Wave 1:  C1 (workstation)          ||  C2 (host, owner gates)
Wave 2:  C3                        ||  C6
Wave 3:  C4  ||  C5  ||  C7
Wave 4:  C8
Wave 5:  C9
```

The owner's review time, more than seats, limits how many changes run at
once.

**Questions moved into changes.**

- C3: the dev-session token (a `factory session start <task>` wrapper, or a
  long-lived dev token); the per-user launcher and the message channel in
  detail.
- C4: whether live attach to host sessions from the workstation is still
  needed, and how (SSH and tmux, or the console); the console UI's
  technology (`console-ui/`).
- C8: the board's design, memory research, general tasks' columns.
- C9: how held-out eval cases are produced while directors drive their
  experiments.
- Deferred with the phone: which OS user sends the reboot notice and runs
  the phone daemon.
- A later content change: content pipelines (headless DaVinci Resolve, TTS).

## Open questions

None.

<!-- writer-gaps: technical gaps the review found and fixed, one per line -->
