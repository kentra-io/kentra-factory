---
title: Factory design
type: feature
status: draft
tier: standard
issue:
planningLog: planning-log.jsonl
---

This is the high-level design of kentra-factory. It collects every decision
from the design sessions of 2026-11-26 to 2026-11-28, so plans can be cut from
it later. Each decision appears once. Items marked **(proposed)** came from
research or Claude, and the owner did not confirm them explicitly. Items
marked **(deferred)** were put off by the owner. The host contract itself lives
in [`factory-host-spec/spec.md`](../../../factory-host-spec/spec.md), cited as
H<n>; this spec only adds what the host spec does not cover.

## Problem

The owner wants a dedicated host that runs autonomous agents doing work for
them. It has to be driven remotely from their laptop, and it has to watch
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
- Backups. The data counts as disposable (see Open questions for the one
  proposed exception).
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

## Premises

None of these has been checked on the host yet. Reports are in
[`research/`](research/).

| # | Premise | Importance | Status | Evidence |
|---|---|---|---|---|
| P1 | Spring Boot can serve HTTP on a Unix socket (Jetty 12 `UnixDomainServerConnector`; Tomcat cannot), and `tailscale serve` can proxy to it with Homebrew `tailscaled`. Serve's identity headers reach the app, its config survives a reboot, and requests from the host itself carry no user identity once the node is tagged. Serve answers HTTPS on 443 from the laptop. | critical | unverified | [research/tailscale-serve-identity.md](research/tailscale-serve-identity.md): docs, a spike on the laptop; untested: the host, laptop-to-host, a reboot |
| P2 | Colima (`vz`) runs headless as a LaunchDaemon under the control-plane user, started after the unlock. It survives a lock and unlock of the data volume, and Testcontainers works through a per-task socket proxy. The one workspace mount performs acceptably. | critical | unverified | [research/colima-fit.md](research/colima-fit.md): docs, a spike on the laptop; untested: the host, launchd, lock and unlock |
| P3 | Per-task memory and CPU controls work on parent cgroups inside the Colima VM and can be changed live. | normal | unverified | [research/colima-fit.md](research/colima-fit.md): observed for `docker update` on one container; untested: parent cgroups |
| P4 | Restish handles the springdoc OpenAPI description of the API (`oneOf`, nullable), picks up API changes, and can be configured per OS user. | normal | unverified | [research/openapi-native-cli.md](research/openapi-native-cli.md): spike against a sample spec |
| P5 | Subagents, Bash children and agent-team teammates inherit the session token from the environment. | critical | unverified | — |
| P6 | `rate_limits.seven_day` and `five_hour` reach the statusline in `--bg` sessions, and consecutive readings give usable deltas. | critical | unverified | — (homelab research on usage monitoring, private) |
| P7 | `claude daemon run` works under launchd with nobody logged in, and supervisor bug #72221 is absent from the pinned version. | critical | unverified | — |
| P8 | `PreToolUse` and Stop hooks fire under `--dangerously-skip-permissions` (the oracle lock depends on this). | critical | unverified | — |
| P9 | The weekly-percentage cost of one task run as `--bg`, in tmux and as `-p` can be measured and compared. Whether `--bg`'s automatic draft PR can be turned off is still unknown. | normal | unverified | — |
| P10 | The tracker chosen supports custom per-project states and an API the control plane can drive, at the measured idle footprint. | normal | unverified | [research/oss-issue-trackers.md](research/oss-issue-trackers.md), [research/light-trackers.md](research/light-trackers.md): POCs on the laptop; untested: RAM under load, trusted-header login, Kanboard task links, community MCP servers |
| P11 | promptfoo's Claude Agent SDK provider runs on the subscription's OAuth token. | normal | unverified | — |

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
4. Every module of kentra-factory has a `GLOSSARY.md` of its terms. Decisions stay
   in specs, never in a glossary.
5. kentra-factory stays public, so nothing that identifies a private host
   instance goes in (CLAUDE.md). The private instance (homelab) conforms to
   the host spec through its own conformance file. Fresh reviewers check
   public specs for private details before they are committed, and research
   reports move into a change's `research/` only after a privacy scrub.
6. Anything that must run unattended runs on the host, never on the laptop,
   which sleeps.
7. The projects are `kafka-dq` and `kentra-academy`, each its own repository
   under `projects/`. Both are to be re-planned as kentra-rpir changes, with
   their earlier material as input **(proposed)**.

### Organization and task model

8. The work structure is Organization → Project → Task. Every session except
   the CEO's runs in the scope of one task (see requirement 10).
9. The board is a project of its own, the **Board** project. Its sessions run
   in its tasks.
10. The CEO works outside tasks, because it ranks them. Its sessions are still
   named as tasks, so observability stays uniform.
11. Dev sessions are tracked too. When the tracker holds no task for the work,
   the task is `<project>/<rpir change slug>`.

### Control plane

12. `factory-control-plane` runs as one Spring Boot service on Java 25 LTS, on
    macOS, as the control-plane user's LaunchDaemon (H8, H29). It is not in a
    container.
13. The control plane is the only process that reads or writes its database
    (H31). Ledger entries, budgets and thresholds change only through it. The
    API is the contract; the database schema stays internal.
14. It serves one API on two listeners (H30):
    - TCP on localhost, for agents, the CLI and scripts: every request needs a
      token, identity headers are ignored and the console UI is not served;
    - a Unix socket, reached only by Tailscale Serve, for the owner's browser.

    The engine never listens on the network. Agents reach it only through the
    API, with authentication and role checks.
15. The owner is identified by the Tailscale Serve identity header (H32), with
    no login page, cookie or token. A request without the owner's identity is
    refused. The console stays off until H32's checks pass on a real host.
16. The API is described by OpenAPI. The CLI is Restish behind a `factory`
    wrapper that presets the localhost URL and sends the session token from
    the environment. Where Restish cannot use the API, the API changes.
17. The CLI is for agents and scripts. The owner uses the browser.
18. The console shows the board, projects, tasks and their tracker state,
    sessions, usage against the pace line, and resources.

### Agent identity and tokens

19. When the dispatcher starts a session, it mints, with that OS user's
    credential, a short-lived token
    scoped to that session's task and project and puts it in the session's
    environment. Subagents and child processes use the same token.
20. There are two token kinds:
    - a **project token** acts only on its own task;
    - a **board token** is the only kind that can manage the system.

    The API checks the kind on every call. Board tokens exist only under the
    board user (H36).
21. The board can rank the queue and read spend. No token kind lets it change
    limits, thresholds or budgets: only the owner can.
22. Tokens are never passed into containers: containers in the VM can reach
    host loopback ports, and the token is the only protection on the TCP
    listener. The socket proxy may strip tokens from container environments.
    Real secrets stay out of agent
    reach where possible: GitHub access uses short-lived GitHub App tokens
    minted by the dispatcher **(proposed)**.

### Budgets and admission

23. The account's weekly usage percentage is the only hard limit on spend. The
    pace line: `pace = elapsed fraction of the weekly window × 90%`.
    - Admit new background work while weekly % < pace.
    - After a stop, resume only when weekly % < pace − 2%.
    - The window starts at `resets_at`; nobody chooses it.
    - The last 10% of the week is held back for the owner.
24. No new background work starts while the 5-hour window is above 70%.
25. No new background session starts:
    - while all seats are taken (a concurrency cap);
    - while macOS reports memory pressure;
    - while the cold-start gate is full: at most two sessions start at once
      **(proposed)**.
26. Stopping means no new admissions, and running work pauses at its next
    milestone boundary. Nothing is killed mid-run.
27. The thresholds (90%, 2%, 70%) are starting values, and they are
    recalibrated weekly against the ledger.
28. Dev sessions take precedence. A dev session is one the owner started by
    hand.
    - It is counted, observed and monitored like any other session, but never
      queued or refused.
    - The owner's sessions on the laptop count toward the same account
      percentage and may push it over the pace line. They are never limited.
    - Background work runs on what dev leaves unused, and is turned down when
      dev needs room.
    - When dev still lacks resources, the laptop client that started it is
      notified.
    - How priority is enforced and how the notice reaches the laptop
      **(deferred)**.
29. The control plane reads usage from three sources:
    - every factory session's statusline script, which writes a snapshot
      file of `rate_limits` (available only after the session's first
      response);
    - the Agent SDK `rate_limit_event`;
    - the undocumented OAuth usage endpoint, polled from one place at most
      every few minutes, and only when no session is running.
30. Spend per project, task and role is an estimate: `ccusage` prices each
    session's tokens from the local transcripts, giving each session a share
    of the measured weekly percentage. ccusage is for reporting, not
    enforcement. Fable is not part of budgeting; the owner may use it by hand
    for one work thread.

### Ledger, dispatch and watchdog

31. The ledger records, per session: task, project, session id, OS user,
    state, model, weekly and 5-hour readings at start and end, the ccusage
    share, and the owner's review minutes.
32. The dispatcher starts background sessions from the top of the queue while
    admission allows, and it stamps each one with its identity:
    - the token;
    - `OTEL_RESOURCE_ATTRIBUTES`;
    - its own Docker socket, set as `DOCKER_HOST`.

    Fixed allocations (each director's research tool) are admitted first,
    then the queue in the CEO's order **(proposed)**. A session or process
    with no stamp is attributed by its working directory, then its OS user;
    what remains goes into an "unattributed" bucket.
33. After the unlock, the factory resumes interrupted work from the ledger.
34. A watchdog polls the sessions (`claude agents --json --all` every 60
    seconds) and alerts on any session that:
    - has been blocked too long;
    - reports working while its transcript has stopped growing;
    - is idle with subagents still in flight.

    Its remedies are stop, respawn and a supervisor restart. The command, the
    interval, the alerts and the remedies are all **(proposed)**.
35. The ledger rows link to session transcripts through a session index built
    from the transcript folders **(proposed)**.

### Resources and containers

36. The control plane monitors:
    - the host's CPU, memory, swap, macOS memory pressure and thermal state;
    - disk space per volume and per project;
    - processes, grouped by task, project and OS user;
    - containers.
37. Resource control lives in a `resources` module of the control plane.
    - Hard rules are deterministic: collect, enforce caps, apply weights.
    - Agents define signals. When a signal fires, the soft rules ask an agent
      (the CEO, or a later resource-steward role) for a reallocation
      decision, which changes policy; the controller applies it.
    - No agent sits in the control loop.
38. Workloads almost always run in containers, and container limits are the lever. Control
    stays flexible: protect the host from breaking, without limiting work
    that does not need it.
39. Containers run in one shared Colima VM owned by the control-plane user
    (H37). It is used by project work, dev and the board, which runs its R&D
    in containers.
40. Every container is attributed to a task. Each task has its own Docker
    socket proxy, which on create:
    - forces the labels `factory.org`, `factory.project`, `factory.task` and
      `factory.session`;
    - sets the cgroup parent `/factory/<project>/<task>`;
    - applies the task's default limits.

    The per-task proxy is **(proposed)**: the owner went ahead with it without
    approving it explicitly.
Requirements 41–43 are runtime rules from the Colima spike **(proposed)**.

41. The proxy allows only an allowlist of API calls and checks request bodies.
    It refuses escapes: `--privileged`, host network or PID, mounting the
    socket. It does not stop one project's containers from reaching another's.
42. When a task ends, the control plane removes its containers by label. Ryuk
    is turned off.
43. The controller never lowers a container's memory limit below its current
    use. The VM disk is trimmed regularly (`fstrim`).

### Issue tracker

44. Each project's tasks live in a self-hosted, open-source issue tracker on
    the host. The tracker is the system of record for tasks.
    - The tracker is project-local. The CEO's global ranking lives in the
      control plane.
    - The control plane keeps references to tracker tasks, plus its own data:
      sessions, cost and state.
    - kentra-rpir change folders stay file-based and are linked from their
      task.
45. The tracker has custom per-project workflow states. Labels never stand in
    for states: a task could carry two, and transitions would go unrecorded.
    The control plane reads a task's state to know its stage, which decides
    the next kentra-rpir step; for example, "Waiting on owner" frees a seat.
46. Where the tracker has no state groups, the control plane maps states to
    groups: backlog, started, done and cancelled.

### Board

47. The board is the CEO plus the directors. It runs as its own OS user
    (H36).
    - A board member has a persistent identity: a folder holding memory, rules
      and a backlog.
    - Each wake-up is a fresh session, on a schedule or on an event. No board
      member is a long-running process.
48. The CEO ranks one global queue holding every director's and project
    lead's tasks.
    - It ranks; it does not decide yes or no or split budgets.
    - Its inputs are a ledger table built by scripts:
      - each item's estimate, corrected by its owner's measured
        estimate-to-actual ratio;
      - the item's age, used for aging so low items still run;
      - outcomes of earlier work;
      - the owner's stated priorities.
    - Owners write structured fields only. There are no pitches.
    - Every ranking is logged with its inputs.
    - The CEO cannot do project work. It writes only the ranking (through the
      control plane), its own folder and the project registry.
    - It aligns with the owner in a metered weekly conversation.
49. The first directors are architecture and product. Security, documentation,
    UI/UX and content follow when there is work for them and the ledger shows
    the board earns its share.
50. Each director owns:
    - a folder with a capped `MEMORY.md`;
    - a decision log;
    - a backlog;
    - a versioned rules pack: the owner's strong rules on top (only the owner
      changes them), the director's own policy below, published as a skill or
      as rules files that project leads load. Where possible, a policy
      becomes a code gate rather than a prompt.
51. Each director spends a fixed allocation on R&D: following the field,
    evaluating skills and tuning its agents.
    - R&D must deliver an eval-backed change or retire a skill whose gain is
      zero. R&D that delivers nothing shrinks.
    - The allocation changes on a rule (for example monthly), based on lagged
      signals agents cannot write. The CEO proposes and the owner confirms.
52. Each project has one project lead, which merges product owner and tech
    lead.
    - It runs kentra-rpir the way the owner does: plan, implement, review and
      retro. Intent questions go to the product director or the owner; the
      lead answers only questions of fact.
    - It decides features versus refactoring, starting from a fixed share of
      about 10% that it adjusts.
    - A case no rule covers goes as a question to the relevant director's
      inbox: no guessing, no meetings. Every consultation is a file.
    - Only the product side talks to the owner about features.
    - It may split into a product owner and a tech lead once a project's
      backlog is big enough.
    - Precedence: the owner's rules, then architecture on structure and
      product on scope, then the CEO, then the owner.
    - Compliance is checked at kentra-rpir's joint review.
53. Project work is kentra-rpir changes. kentra-rpir's worktrees and
    integration branch are the merge queue. A worker that needs a file outside
    its milestone's scope files a scope request, enforced by a pre-commit
    hook, and every fleet agent has a "vent" tool that writes to the owning
    role's inbox **(proposed)**.
54. The owner's review time is the scarcest budget, and it is metered.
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
55. Any content that came from a project is treated as untrusted when it
    reaches the board: reports, vault notes, tracker comments and transcripts.
    How the board guards against it is settled in the board's design
    **(deferred)** (host spec, Not covered).

### Evals and self-improvement

56. Self-improvement replaces rules and skills and never grows them without
    bound.
    - At the cap, every addition is paired with a removal at least as large:
      the lowest value per token, archived, not deleted.
    - The owner accepts or rejects each pair.
    - Replacements are small edits.
57. A skill is evaluated only when it targets a measured pain. Pain comes from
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
58. Directors design cases, run trials and propose changes. The oracle stays
    outside their write access:
    - held-out cases under the eval user (H34);
    - a blind grader that runs after the agent exits, calibrated against the
      owner's labels;
    - pass thresholds fixed before the run;
    - each eval checked both ways, including an impossible case it must fail;
    - correctness as the gate, with efficiency only breaking ties.

    An eval of fewer than about 20 tasks can only veto. Every owner label
    becomes a frozen eval case.
59. `factory-evals` is a standalone module. The board uses it but cannot
    write to it; changes go through the owner.
60. kentra-rpir's retro and fresh verifiers are part of the process, and
    retro findings feed the pain sources.
61. The bounded improve loop extends kentra-rpir's improve loop: a token
    budget per agent in `rpir/config.yaml`, usage counts per component tagged
    by the retro, and a per-agent regression suite of 20–50 real past
    failures **(proposed)**.

### Quality gates

Placing these inside kentra-rpir is **(proposed)**.

62. A per-project `prove` command: build, types, lint, tests and anti-slop
    lint **(proposed)**.
    - The implementer cannot edit it.
    - It runs from a Stop hook, and again at the merge gate outside the
      worktree.
    - It writes hashed receipts.
63. An oracle lock fails any test deletion, skip or weakening that has no
    waiver. Refactors get a "did it actually change" audit **(proposed)**.
64. A reviewer built from single-focus specialists:
    - it records dismissals, and requires proof for findings and dismissals
      alike;
    - a separate verifier checks each finding before it is posted;
    - it escalates after three rounds;
    - it sees the diff, the contract and the code, not the implementer's
      reasoning;
    - the number of reviewers scales with the size of the change;
    - it follows a "what not to flag" list and reports few findings;
    - how often its findings are addressed is tracked.
65. `policy.yml` tiers decide what may merge on green gates plus agent review
    (docs, tests, gated leaf code), and what needs the owner (shared
    infrastructure, auth, secrets, the harness, CEO or budget logic)
    **(proposed)**.

### Memory and knowledge

66. Memory is one git repository of plain Markdown, which the owner opens on
    the laptop as an Obsidian vault (Obsidian Git).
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
67. Memory is a board capability, kept in `factory-board`. It becomes a
    `factory-memory` module only if real mechanism is adopted. Whether project
    leads also need memory is open. Memory research waits for the board
    design **(deferred)**: that design first writes what board memory must
    do, then re-checks the rejected options, Claude's memory tool and the
    Managed Agents memory beta.

### Research tool

68. Each director has a fixed allocation for a research tool: a scheduled
    crawl of recent industry sources (HN, Reddit through an archive, chosen
    YouTube channels, papers).
    - It produces a short digest. Each item enters the director's backlog or
      is dropped.
    - It runs as the research user (H33), with no credentials beyond a model
      token and no write access to any repo, and it writes plain text only.

## Layout

```
kentra-factory/
  factory-host-spec/         host contract (exists; gets a GLOSSARY.md)
  factory-control-plane/
    spec.md                  module spec: the control plane as it is now
    GLOSSARY.md
    console-service/         Spring Boot app, Spring Modulith modules:
                               ledger, queue, admission, dispatcher, watchdog,
                               resources, auth, api
    console-ui/              the web console
    cli/                     the `factory` wrapper around Restish, its config
  factory-board/
    GLOSSARY.md
                             CEO and director definitions, memory layout,
                             rules packs, ranking prompts
  factory-evals/
    GLOSSARY.md
                             holdout cases, graders, scoring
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
  identified by its tracker key **(proposed)**. Task replaces the earlier
  terms "backlog item" and "job". A dev task without one uses
  `<project>/<rpir change slug>`. Its state comes from the tracker, and the
  control plane adds sessions, cost and containers. Whether a task has
  attempts or stages under it is open.
- **Session.** One Claude Code session, with its subagents, running in one
  task. It is identified by its Claude Code session id **(proposed)**. Kinds: background
  (admitted by the control plane) and dev (started by the owner).
- **Session token.** A short-lived token, minted per session, with its kind
  (project or board), task and project. It is checked on every API call.
- **Queue and order.** The control plane holds every queued task and the
  order someone wrote: the owner by hand or the CEO agent (Open question 2).
  The core does not distinguish them.
- **Reading, Pace line, Seat** are **(proposed)** terms (Open question 6).
- **Reading.** One usage sample: weekly %, 5-hour % and `resets_at`, with its
  source.
- **Pace line.** The admission threshold computed from the weekly window.
- **Seat.** A slot for a running background session. The concurrency cap is
  the number of seats.
- **Signal.** A condition defined by an agent over the resource data. When it
  fires, the soft rules ask an agent for a decision.
- **Board member.** The CEO or a director. Identified by its role, with a
  vault folder and a backlog. Its sessions run in the Board project.
- **Project lead.** One per project. It runs kentra-rpir changes.
- **Socket proxy.** One per task, handed out by the dispatcher. It labels,
  limits and filters container requests.

## Design

### Process

- **kentra-rpir change specs hold the decisions.** A module spec (for
  example `factory-control-plane/spec.md`) describes the module as it is now.
  A change spec is the dated record of one piece of work. Not taken: ADRs (the
  owner does not want to maintain them). Whether a separate decision log is
  kept as well is open (Open question 13).
- **A glossary per module** follows the format of Matt Pocock's
  domain-modeling skill without its ADR half: one or two sentences per term,
  an `_Avoid_:` line and bold cross-references. Each term has one home, and
  each module's CLAUDE.md imports its glossary. Written by hand now; automated
  in kentra-rpir if a retro shows it pays off. A `GLOSSARY-MAP.md` at the
  umbrella root lists where each term lives, each glossary is capped at
  about 60 terms, and retros flag drift **(proposed details)**.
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

### Modules and naming

- Reusable modules are their own repositories, included as submodules:
  kentra-rpir, milestoned-plan-dag, kentra-skills and the catalog.
  `factory-*` modules are directories in this repo, released with the
  factory. Mechanism that is reusable outside kentra stays neutral and MIT;
  the `kentra-` prefix marks kentra's own process.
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
- **Lever order:** v1 gates admission on memory pressure and per-project
  budgets. Next come default Docker limits in source config, then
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
  (requirement 41).

### Issue tracker

- **Shortlist: Plane, Vikunja, Kanboard.** POCs on the laptop hold the same
  example data.

  | | Idle RAM | Components | States | Missing |
  |---|---|---|---|---|
  | Plane | ~2.0 GiB | 13 | Per project, with state groups | Nothing functional; footprint |
  | Vikunja | 57 MiB | 1 | Kanban buckets; one done bucket | State field, state groups, modules, cycles |
  | Kanboard | 54 MiB | 1 | Columns per project | State groups, real sub-issues, REST (JSON-RPC only); has a possible proxy-header login |

  The research recommends Vikunja, with Kanboard as the fallback. Plane is
  worth it only if its UI and state groups are worth about 40× the memory.
  Plane cannot be slimmed below about 1 GB; the owner judged it the best fit
  so far but too heavy. The choice is open.
- **Ruled out:**
  - Linear (proprietary, hosted);
  - Huly (about 3.3 GiB, no REST API);
  - OpenProject (global states, editable only from the Rails console; its MCP
    server needs the paid edition);
  - GitHub Issues as the long-term tracker;
  - labels as states;
  - a global rank in the tracker (none of them has one).

  Kept in reserve: the Board project holds copies of tasks that reference the
  real ones. Its cost is duplicated state.

### Board

- **Persistent identity, ephemeral sessions**, borrowed from Gas Town.
  Projects get ordinary Claude Code plugins (kentra-rpir, kentra-skills, the
  catalog).
- **The owner does not set budgets.** The CEO decides priorities by need, ROI
  and priority. Enforcement is strict and in code; the allocation decision is
  flexible. Research showed that agents do not adapt their behaviour to a
  stated budget, so budgets are not given to sessions through prompts.
- **No pitches and no board meetings.** Each owner decides their own
  priorities and effects are measured. Harmony over competition holds by
  structure: there is no pool to fight over, the CEO ranks rather than
  funds, and directors share organization metrics. Directors' prompts also put the organization's goals first.
- **ROI uses only signals agents cannot write:** work merged and kept,
  reverts, the owner's 1–5 ratings of outcomes and eval gains on frozen cases.
  Past R&D is judged on ROI, and good ROI earns a larger allocation.
  Allocations are logged with their inputs and reasoning, and the model is
  pinned.
- **Who runs the CEO in v1 is open** (see Open questions).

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

### Accepted risks

- The work is experimental.
- Using the subscription login with tools outside Claude Code (a soft rule
  of the terms).
- Research-preview features (supervisor, agent view) change between releases.
  Pinning (H26), the premises and the watchdog contain this.
- The quota moves between releases, so the pace line is recalibrated weekly.
- No backups. A drive failure or theft loses unpushed work, the ledger and
  agent state.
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

## Open questions

These are the owner's to settle before `status: agreed`.

1. **How this spec becomes plans.** Either it stays the umbrella design and
   each area gets its own change and plan (the earlier proposal: 1 the
   control-plane core, 2 gates and the reviewer, 3 vault and board v1,
   4 evals and improvement, 5 janitors and phone, 6 more directors and
   content), or this change gets one plan. Each spec would have 4–7
   milestones, each ending in something usable; specs 1 and 2 are
   independent, and spec 3 needs both. A spike change on the host for P1–P9
   may come first.
2. **Who runs the CEO in v1:** the owner writes the order by hand and the CEO
   agent comes later, or a CEO agent from the start.
3. **Live attach from the laptop.** Is attaching to and typing into host
   sessions from the laptop still required? If so: over SSH and tmux, or
   through the console or MCP?
4. **MCP access to the control plane.** The owner asked for "http and mcp".
   Is MCP in scope for the first control-plane change?
5. **The tracker:** Plane, Vikunja or Kanboard. Also: stop the Huly and
   OpenProject POCs (about 5 GiB together)? Add a Forgejo POC?
6. **Glossary terms.** Which terms from the earlier draft survive the Task
   model: Attempt, Seat, Window, Reading, Pace line, Hold, Share, Supervisor?
   And does a task have attempts or stages?
7. **The dev-session token:** a `factory session start <task>` wrapper, or a
   long-lived dev token.
8. **The reboot notice and the phone daemon:** which OS user sends them, with
   which token kind. The admin user holds no tokens (H5).
9. **Resources v1 scope:** observe only, or observe plus admission gating
   (proposed: both).
10. **Backup exception:** a snapshot of the vault and ledger that agents
    cannot write, since one agent's mass deletion would sync to the laptop
    clone.
11. **Two host rules** proposed but not adopted:
    - the board and control plane open no unauthenticated localhost TCP port,
      and user-private services use Unix sockets;
    - the VM's workspace mount never includes board or control-plane
      directories.
12. **The host spec's H13 versus the instance.** The private instance
    deviates from H13 on purpose. Either record a permanent deviation in its
    conformance file, or bring the instance into line.
13. **Decision log.** The owner approved a decision log at
    `factory-control-plane/decisions.md` (what, why, rejected options) after
    ruling out ADRs. Is it a separate file, or does this spec's Design
    section replace it?
14. **kentra-rpir tracker linkage.** Once the tracker is chosen, do
    kentra-factory's changes link to tracker issues (`tracker:` in
    `rpir/config.yaml`, `issue:` in the front matter)?
15. **The private architecture document,** once this spec is agreed: retire
    it to a pointer, rewrite it, or keep it as private history.
16. **Where repos and worktrees live on the data volume.** For now they sit
    in each user's home. The choice fixes H37's one workspace mount.
17. **The catalog:** does `kentra-agentic-plugins` also drop AGENTS.md for
    CLAUDE.md?
18. **Content pipelines** (headless DaVinci Resolve, TTS) are not researched
    yet.

<!-- writer-gaps: technical gaps the review found and fixed, one per line -->
