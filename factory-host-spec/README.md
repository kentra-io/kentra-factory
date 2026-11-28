# factory-host-spec

A specification of the host that runs kentra-factory: one dedicated Mac on one
Claude Code subscription, with agents that skip permission prompts and OS users
as the security boundary.

It is for anyone with a dedicated machine for the factory. It targets a
home-lab Mac (macOS, Apple silicon). A VPS may work but is not the target.

| File | What it is |
|---|---|
| [spec.md](spec.md) | The requirements, each with a stable ID (`H1`, `H2`, ...) and a check |
| [setup.md](setup.md) | A runbook that takes a new Mac to a conforming host |
| [conformance.template.md](conformance.template.md) | The table a host fills in, one row per requirement |
| [scripts/check-conformance.sh](scripts/check-conformance.sh) | Checks a conformance file against the spec |

## How to use it

1. Implement the requirements in [spec.md](spec.md), following
   [setup.md](setup.md) or your own procedure.
2. Copy [conformance.template.md](conformance.template.md) into a private
   repository for your host. Fill in every row and the spec commit it conforms
   to. Instance values (usernames, hostnames, volume UUIDs) stay in that
   private file, never here.
3. Run the check after every change to either file:

   ```sh
   scripts/check-conformance.sh spec.md /path/to/private/conformance.md
   ```

   It exits 1 and lists the IDs that are missing, unknown or have no status.

Requirement IDs are never renumbered. A retired requirement keeps its ID with
`Status: retired`.

The check's self-test is `scripts/check-conformance.test.sh`. It needs a POSIX
`sh`; run it under `dash` as well (`SH=dash`) and lint with `shellcheck` if
you have them.
