# kentra-factory

The umbrella repo of the agent software factory. It holds two kinds of
module, listed with their versions in [`README.md`](./README.md), and each
project the factory works on is a clone under `projects/`.

## Modules

- **Reusable modules are separate repositories,** included here as git
  submodules: `kentra-rpir`, `milestoned-plan-dag`, `kentra-skills` and the
  catalog. Work on one happens in its own repo, where its changes, tests and
  releases live. After its commit is pushed, bump the submodule pointer here
  in a separate commit.
- **`factory-*` modules are directories in this repo.** They are coupled to
  the factory and released with it: `factory-host-spec` now, the control plane,
  board and evals later.
- **Neutral mechanism, branded methodology.** A module reusable outside kentra
  stays unbranded and MIT (`milestoned-plan-dag`). The `kentra-` prefix marks
  kentra's own process and composition (`kentra-rpir`, the catalog).
- Every module ships its own spec and tests. `milestoned-plan-dag` is the
  reference shape for a released tool.

## Public repository

This repo is public. Nothing that identifies a private host instance goes in:
no usernames, hostnames, tailnet names, addresses or home paths. A private
instance lives in a gitignored directory and conforms to `factory-host-spec`
through its own conformance file.

## Keep the nightly scan alive

GitHub disables this repo's scheduled workflows after 60 days without repository
activity. At the start of a session, run
`git fetch -q origin main && git log -1 --format=%cr FETCH_HEAD`. When the last
commit is more than 30 days old, open your first reply by telling the user its
age and reminding them to push something, such as a submodule bump.

## Projects

`projects/` is gitignored. Each project under it (`kafka-dq`,
`kentra-academy`) is its own repository with its own `CLAUDE.md`; nothing from
`projects/` is committed here.

## Native Claude Code

The factory builds on Claude Code only: instructions in `CLAUDE.md`, skills in
`.claude/skills/`, plugins through the catalog. There is no `AGENTS.md` and no
`.agents/` directory.
