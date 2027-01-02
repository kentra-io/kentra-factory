# Host conformance

Copy this file into a private repository for your host. It records how the
host meets factory-host-spec's `spec.md`; instance values belong here and nowhere public.

Conforms to spec commit: <commit>

Status is one of `met`, `pending`, `not applicable`.

| ID | Status | How this instance meets it | Instance values |
|---|---|---|---|
| H1 |  | Dedicated Apple silicon Mac: | |
| H2 |  | Always on: | |
| H3 |  | No Apple ID: | |
| H4 |  | One Claude Code subscription: | |
| H5 |  | Admin user: | |
| H6 |  | Dev user: | |
| H7 |  | Agent user: | |
| H36 |  | Board user: | |
| H8 |  | Control-plane user: | |
| H9 |  | Homes are private: | |
| H10 |  | Permission prompts skipped, OS users as the boundary: | |
| H11 |  | Narrow sudo: | |
| H12 |  | Encrypted data volume: | |
| H13 |  | Locked at boot, passphrase never stored: | |
| H14 |  | Unlock over SSH: | |
| H15 |  | FileVault off on the boot volume: | |
| H16 |  | Tailscale: | |
| H17 |  | SSH with keys only: | |
| H18 |  | mosh and tmux: | |
| H35 |  | The host's tailnet access is limited: | |
| H19 |  | No secret unencrypted at rest: | |
| H20 |  | Passphrases never pass through an agent: | |
| H21 |  | One file per secret: | |
| H22 |  | Every credential has a revocation entry: | |
| H23 |  | Factory services are LaunchDaemons that start after the unlock: | Service programs: |
| H24 |  | Services restart when they exit: | |
| H25 |  | Services read credentials from secret files: | |
| H26 |  | Claude Code is pinned: | |
| H38 |  | Private services listen on Unix sockets: | Token-checked localhost ports: ; VM SSH forward: `limactl usernet` on a random `127.0.0.1` port |
| H27 |  | Unattended boot: | |
| H28 |  | Unlock brings the factory up: | |
| H29 |  | Control plane service: | |
| H30 |  | Localhost only: | |
| H31 |  | The control plane owns its database: | |
| H32 |  | Web console through Tailscale Serve: | |
| H37 |  | One container VM, owned by the control-plane user: | `<colima-home>`: |
| H33 |  | Research user: | |
| H34 |  | Eval user: | |

Check it:

```sh
factory-host-spec/scripts/check-conformance.sh factory-host-spec/spec.md conformance.md
```
