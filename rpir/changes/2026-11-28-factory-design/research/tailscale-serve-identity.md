# Authenticating the console by Tailscale Serve identity headers

Researched 2026-11-28. Tailnet name, Tailscale IPs, logins, user names and machine names are masked.
"The mini" is the console host. "The MacBook" is the owner's laptop.

## Conclusion

- **Answer:** The mechanism works, but the design as proposed is not safe.
  Serve deletes any client-sent `Tailscale-User-*` headers and sets its own from WhoIs, so the headers cannot be forged through Serve.
  This held on 1.104.7, over Serve's plain-HTTP listener.
  Two holes remain.
  First, the console listens on localhost behind Serve, so any local account on the mini (agent, dev) can connect to it directly and send any login it likes. This was observed.
  Second, the identity belongs to the user, not the device. The mini is owned by the same user as the MacBook, so a request from the mini to its own Serve URL would very likely arrive as the owner. This is inferred from the MacBook's self-request.
  It is safe only under these conditions:
  (1) The backend is reachable only through Serve. Use a unix socket that only the console's own user and root can open, and point Serve at it.
  (2) The console rejects requests whose `X-Forwarded-For` is the mini's own Tailscale IP, or the mini is tagged. Do both if possible.
  (3) Tailnet HTTPS certificates are enabled.
  (4) agent and dev stay out of the macOS `admin` group and are never the tailscaled operator.
  (5) tailscaled stays at 1.104.4 or newer, for TS-2026-016. The tested nodes ran 1.104.7.
  On the mini, the owner must run once with sudo: `sudo tailscale serve --bg --https=443 unix:<console socket path>`. Serving a unix socket needs root.
  The alternative is `sudo tailscale set --operator=<owner-user>` and then running serve as that user. Never make agent or dev the operator.
  In the admin console, the owner must enable MagicDNS and HTTPS certificates. Tagging the mini is optional.
- **Verdict:** partly verified
- **Confidence:** medium. High for the header stripping and the localhost bypass, which were observed twice. Low for TLS and for anything about Serve on the mini.
- **Rests on:** two observed runs on Tailscale 1.104.7 on both nodes (the spike, and an independent re-run by an advisor). A reading of `ipn/ipnlocal/serve.go` at v1.104.7 during the spike, and of `main` in a lookup. Official Tailscale docs: the Serve feature page and identity headers, validated Jan 2026; the serve CLI reference, Jan 2026; Enabling HTTPS, Dec 2025; the Tailscaled-on-macOS wiki, Aug 2025; the security bulletins, Oct 2026.
- **Untested:** Serve was never run on the mini. Everything about Serve on the open-source macOS tailscaled is inferred: the self-request identity, socket permissions, and `--bg` persistence across reboot. The real direction, MacBook to the mini, was not tested; only the mirror direction was. HTTPS on 443 and certificate validity were not tested, because tailnet HTTPS is off. These came from source only: tagged-node behaviour, the unix-socket backend, and the rule that the `admin` group can write serve config on darwin. The Spring Boot side was not tested at all.

## Findings

1. **Serve strips and re-sets identity headers.** Observed. Forged `Tailscale-User-Login` (mixed case and lowercase), `-Name`, `-Profile-Pic`, `Tailscale-Headers-Info`, `Tailscale-App-Capabilities` and `X-Forwarded-For` were each replaced or removed. One copy of each identity header remained. The source agrees: `addTailscaleIdentityHeaders` deletes the variants case-insensitively, treating `_` as `-`, then sets them from WhoIs. The docs say the same.
2. **Identity is per user, not per device.** Observed. The mini and the MacBook produce identical identity headers. Only `X-Forwarded-For` tells them apart.
3. **A self-request carries the owner's identity.** Observed on the MacBook, inferred for the mini. A request from the MacBook to its own Serve URL got the owner's identity, with `X-Forwarded-For` set to the MacBook's own IP. The mini is owned by the same user and is untagged.
4. **The localhost backend can be bypassed.** Observed. A direct request to `127.0.0.1:<port>` with `Tailscale-User-Login: attacker@...` reached the backend unchanged. The docs warn about this. This is the most serious finding.
5. **Tagged nodes get no identity headers.** From source and docs. Not observed.
6. **Funnel traffic gets no identity headers.** From source and docs. Funnel requests carry only `Tailscale-Funnel-Request: ?1`.
7. **Headers are set only on the HTTP(S) proxy path.** From source. TCP forwarding sets none. The identity code is the same for HTTP and HTTPS.
8. **Serve over HTTPS needs tailnet HTTPS enabled.** Observed: with it off, `tailscale serve --https=443` answered "Serve is not enabled on your tailnet". Enabling it is a tailnet admin action, and it publishes machine names to the public CT log.
9. **Mini permissions.** Observed: tailscaled runs as root, a non-admin user can read `serve status`. From source only: writing serve config needs uid 0, the operator, or the macOS `admin` group. Otherwise the daemon answers 403 "serve config denied".
10. **Version.** TS-2026-016 (unix backends could reach the tailscaled LocalAPI socket) is fixed in 1.104.4. TS-2026-005 limits unix socket proxy targets to root, fixed in 1.98.9. Note that `/var/run/tailscaled.socket` is mode 0666, so any local user can query the LocalAPI read-only.

## Spike

Scripts `echo.py` (an echo backend on `127.0.0.1:8787`) and `probe.sh` (a masked curl) are kept in a spike workdir outside this repo.
Serve ran on the MacBook with `--http=8443`, because HTTPS is off.
Probes ran from the mini over ssh, and locally on the MacBook.

| Header | mini to MacBook | mini to MacBook, forged | MacBook self | MacBook self, forged |
|---|---|---|---|---|
| Tailscale-User-Login | owner | owner (forged replaced) | owner | owner (replaced) |
| Tailscale-User-Name | owner | owner (replaced) | owner | owner (replaced) |
| Tailscale-User-Profile-Pic | owner's URL | owner's URL (replaced) | same | same |
| Tailscale-Headers-Info | serve-headers link | same (replaced) | same | same |
| Tailscale-App-Capabilities | absent | absent (stripped) | absent | n/a |
| lowercase duplicate login | n/a | one value remains | n/a | n/a |
| X-Forwarded-For | mini's IP | mini's IP (forged replaced) | MacBook's IP | same |
| direct to backend, forged | | forged value arrives unchanged | | |

The backend always saw the client as 127.0.0.1.
An advisor re-ran the same checks and added forged Profile-Pic and Headers-Info. The results matched.
Cleanup was verified on both nodes: no serve config, no listener, and no echo process.
The mini's Tailscale config was not changed and no sudo was used.
Bare `tailscale serve status` output prints the machine name, so mask it before sharing.

## Design implications for the console

- **Binding.** Do not listen on loopback TCP for the owner path. Any local user can reach loopback.
  Run the console as its own macOS user, not agent or dev.
  Listen on a unix socket in a directory only that user can enter. The socket should be mode 0600 or 0660, owned by the console user. Serve runs as root and can still open it.
  Then run `sudo tailscale serve --bg --https=443 unix:<path>`.
  Embedded Tomcat needs a connector customizer for unix sockets, because Spring Boot has no property for it. Reactor Netty supports unix sockets natively. This is untested.
- **Trusted headers.** Trust only `Tailscale-User-Login`, and only on the Serve-facing listener.
  Use `Tailscale-User-Name` for display only.
  Ignore `Tailscale-App-Capabilities` unless app capabilities are configured.
  Reject the request if the login is missing, which covers tagged and Funnel sources.
  Reject it if `X-Forwarded-For` is the mini's own Tailscale IP. This is sound only once the backend is reachable through Serve alone.
  Never enable Funnel on this Serve.
- **Roles.** Map exact login strings to roles in source config. The owner's login maps to OWNER. Deny everything else by default.
  The owner's real login is personal data in a public repo. Keep it in a gitignored or host-local file and commit only a placeholder.
- **Tagging.** Tagging the mini makes self-requests arrive with no identity. That closes hole 2 at the Tailscale layer, but not hole 1. It is untested.
  The MacBook stays user-owned, so the owner keeps identity headers.
- **Agents.** Agents use a separate loopback port with per-agent token files. Each file is readable only by its agent's user.
  That listener must ignore all `Tailscale-*` headers, and it must never grant the OWNER role.
  agent and dev stay out of `admin` and are never the operator, because either would let them rewrite serve config.
- **Fallback if Serve is unusable.** Skip header trust entirely.
  Bind the console to the mini's Tailscale IP only, and serve TLS with a cert from `tailscale cert`.
  For each connection, ask LocalAPI WhoIs about the TCP peer address. The TCP peer address cannot be forged.
  Reject the mini's own IP, then map the returned login to a role as above.
  This needs HTTPS certificates too, unless plain HTTP over WireGuard is accepted. It is inferred and untested.
- **Before go-live.** Enable tailnet HTTPS.
  Re-run the forged-header probe against `--https=443` on the mini, from the MacBook.
  Run a direct-socket test as agent and as dev, and expect permission denied.
  Run a self-request from the mini, and expect 403.

## Sources

- Tailscale, "Tailscale Serve" feature page and identity headers, official docs, validated Jan 20 and Jan 26, 2026. https://tailscale.com/docs/features/tailscale-serve , https://tailscale.com/s/serve-headers , https://tailscale.com/kb/1312/serve
- Tailscale, "tailscale serve" CLI reference, official docs, validated Jan 26, 2026. https://tailscale.com/docs/reference/tailscale-cli/serve
- Tailscale, "Enabling HTTPS", official docs, validated Dec 10, 2025. https://tailscale.com/docs/how-to/set-up-https-certificates
- Tailscale, "Troubleshoot Linux operator permission", official docs, validated Feb 18, 2026. It is Linux-titled and its fit for macOS is not stated. https://tailscale.com/docs/reference/troubleshooting/linux/linux-operator-permission
- Tailscale wiki, "Tailscaled on macOS", last edited Aug 26, 2025. It does not mention Serve. https://github.com/tailscale/tailscale/wiki/Tailscaled-on-macOS
- Tailscale security bulletins TS-2026-016 (Oct 26, 2026) and TS-2026-005 (Jun 3, 2026), official. The lookup reached them through https://tailscale.com/s/stateful-docker ; the canonical page is https://tailscale.com/security-bulletins
- Source code, tailscale/tailscale `ipn/ipnlocal/serve.go`: `addTailscaleIdentityHeaders`, `addAppCapabilitiesHeader`, `delHeaderVariants`. Read at tag v1.104.7 during the spike, and at `main` by a lookup. https://github.com/tailscale/tailscale/blob/main/ipn/ipnlocal/serve.go
- Spike and advisor re-run, observed 2026-11-28, on Tailscale 1.104.7: the MacBook GUI app, and the mini's Homebrew tailscaled as a root LaunchDaemon.
