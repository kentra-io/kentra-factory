# kentra-factory

The umbrella repo for kentra's agent software factory: Claude Code as the
runtime, kentra-rpir as the process every change runs through, and the modules
that let a fleet of agents work on projects under budgets.
Agent-facing conventions are in [`CLAUDE.md`](./CLAUDE.md).

## What it is built for

One dedicated host running the whole factory on **one Claude Code
subscription**. The host is built for a home lab (a Mac mini); a VPS can work.
Every budget rule assumes a single subscription: the factory paces itself
against that account's weekly and 5-hour usage and leaves room for the owner's
own sessions. Other setups, such as several subscriptions, API billing or a
cluster, are not supported. The design is tailored to this one case.

## Modules

| Module | What it is | Version |
|---|---|---|
| [`kentra-rpir`](./kentra-rpir/) | Claude Code plugin: one change runs plan, implement and review, with parallel verified milestones in worktrees and a retro read from the session transcripts. Process: [`kentra-rpir/docs/process.md`](./kentra-rpir/docs/process.md) | 0.10.0 |
| [`milestoned-plan-dag`](./milestoned-plan-dag/) | YAML plan format (a DAG of verifiable milestones), its Go CLI and its authoring skill | 0.5.1 |
| [`kentra-skills`](./kentra-skills/) | Architecture skills: `java-hexagonal`, `testcontainers-java`, `subagent-workflow` | |
| [`kentra-agentic-plugins`](./kentra-agentic-plugins/) | The plugin catalog: one `marketplace.json` listing each plugin by its repo | |
| [`factory-host-spec`](./factory-host-spec/) | Specification of the dedicated host: OS users and their boundaries, the encrypted data volume and its SSH unlock, remote access, secrets, services and restart behaviour. A private instance proves it conforms with `scripts/check-conformance.sh` | |

Planned, not started, each a `factory-*` directory here:
`factory-control-plane` (a Spring Boot service with the ledger, queue,
usage-based admission, watchdog and resource monitoring, plus the web console,
an API and a CLI: Restish behind a `factory` wrapper, so the API stays
Restish-compatible), `factory-board` (the CEO and director agents) and
`factory-evals` (holdout cases, graders and scoring).

## Projects

`projects/` holds clones of the projects the factory works on. It is
gitignored; each project is its own repository.

| Project | State |
|---|---|
| `kafka-dq` | Rule-evaluation engine with a Confluent Data Quality Rules adapter; planned, no code |
| `kentra-academy` | Self-paced learning platform; product spec written, walking-skeleton spec drafted |

## Setup

```bash
git clone --recurse-submodules https://github.com/kentra-io/kentra-factory.git
brew install kentra-io/tap/milestoned-plan-dag
```

In Claude Code, register the catalog once and install the plugins from it:

```
/plugin marketplace add kentra-io/kentra-agentic-plugins
/plugin install kentra-rpir@kentra-agentic-plugins
```
