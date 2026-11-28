# kentra-factory

The umbrella repo of the agent software factory. It holds no code of its own:
each module is a separate repository included as a git submodule, and each
project the factory works on is a clone under `projects/`. The module list and
versions are in [`README.md`](./README.md).

## Modules are separate repositories

- Every reusable module lives in its own repo, added here as a submodule. This
  repo wraps modules; it never absorbs their code. Work on a module happens in
  its own repo, which is where its changes, tests and releases live.
- **Neutral mechanism, branded methodology.** A module that is reusable outside
  kentra stays unbranded and MIT (`milestoned-plan-dag`). The `kentra-` prefix
  marks kentra's own process and composition (`kentra-rpir`, the catalog).
- A module ships its own spec, tests and release process.
  `milestoned-plan-dag` is the reference shape.
- After a module's commit is pushed, bump its submodule pointer here in a
  separate commit.

## Projects

`projects/` is gitignored. Each project under it (`kafka-dq`,
`kentra-academy`) is its own repository with its own `CLAUDE.md`; nothing from
`projects/` is committed here.

## Native Claude Code

The factory builds on Claude Code only: instructions in `CLAUDE.md`, skills in
`.claude/skills/`, plugins through the catalog. There is no `AGENTS.md` and no
`.agents/` directory.

## Glossary guard

- **SDD** here means spec-driven development. Obra Superpowers uses "SDD" for
  subagent-driven development, a different thing.

## This repo is not run through kentra-rpir

There is no change folder here. Changes to a module run through kentra-rpir in
that module's repo.
