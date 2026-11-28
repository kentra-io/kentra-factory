# kentra-factory

The umbrella repo for kentra's agent software factory: Claude Code as the
runtime, kentra-rpir as the process every change runs through, and the modules
that let a fleet of agents on a dedicated Mac mini work on projects under
budgets. Each module is its own repository, included here as a git submodule.
Agent-facing conventions are in [`CLAUDE.md`](./CLAUDE.md).

## Modules

| Module | What it is | Version |
|---|---|---|
| [`kentra-rpir`](./kentra-rpir/) | Claude Code plugin: one change runs plan, implement and review, with parallel verified milestones in worktrees and a retro read from the session transcripts. Process: [`kentra-rpir/docs/process.md`](./kentra-rpir/docs/process.md) | 0.7.1 |
| [`milestoned-plan-dag`](./milestoned-plan-dag/) | YAML plan format (a DAG of verifiable milestones), its Go CLI and its authoring skill | 0.5.0 |
| [`kentra-skills`](./kentra-skills/) | Architecture skills: `java-hexagonal`, `testcontainers-java`, `subagent-workflow` | |
| [`kentra-agentic-plugins`](./kentra-agentic-plugins/) | The plugin catalog: one `marketplace.json` listing each plugin by its repo | |

Planned, not started: `controls` (the factory's ledger, queue, usage-based
admission and watchdog) and `board` (the CEO and director agents). The factory
design is `homelab/docs/architecture.md`. `homelab/` is a private repository
(`kentra-io/homelab`), cloned here but gitignored; it also documents the Mac
mini.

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
