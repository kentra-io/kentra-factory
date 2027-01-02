# S1: Spring Boot behind Tailscale Serve on <host> (epic premise P1)

> Scrubbed copy of a private spike report. Instance values are placeholders, and the `probes/` files and setup steps it cites stay private.

## Conclusion

P1 holds on <host>: all seven items pass. Spring Boot
4.2.0 on embedded Tomcat 11.0.27 serves HTTP on a Unix socket and on no TCP
port, and `tailscale serve --https=443` at Tailscale 1.104.7 proxies to it.
From the MacBook, HTTPS on 443 answers with a certificate curl trusts, and
the app receives the owner's `Tailscale-User-Login`, `Tailscale-User-Name`
and `Tailscale-User-Profile-Pic`. From the tagged host itself the app
receives no identity. Forged identity headers never reach the app: from the
MacBook Serve replaces them with the owner's values, and from the host it
drops them. Serve's configuration survives a reboot, and the app waits
for the unlock, then starts from `start-factory-services` and answers again
from the MacBook as before.

From the MacBook, whose MagicDNS is off by the owner's choice, the requests
pinned the name to the hub's tailnet address with `curl --resolve
<host>.<tailnet>:443:<host-tailnet-ip>`. Only the DNS lookup was
skipped: curl sent the real name as SNI and checked the certificate against
it, without `-k`.

Run on 2026-12-22, host `<host>`: steps S1.1 to S1.3, S1.6, S1.8 and
the teardown S1.10 as `<dev-user>` on the mini; S1.7 as `<admin-user>` after the
reboot (10:37 CET) and before the unlock (10:44); S1.4, S1.5 and S1.9 from
the MacBook. Outputs: `probes/out/`, files `s1.1.txt` to
`s1.10.txt`.

## Items

The probe app is `probes/s1/`: `GET /` returns the three
`Tailscale-User-*` request headers, one per line, or `absent`. It runs as
the LaunchDaemon `<label-prefix>.s1-probe`, `UserName <dev-user>`, started by
`start-factory-services`, on `/Users/Shared/kentra-s1/app.sock`.

| # | Item | Result | Command | Output |
|---|---|---|---|---|
| 1 | Spring Boot serves HTTP on a Unix socket | pass | S1.2: `sudo -n /usr/local/libexec/start-factory-services`; `ls -l /Users/Shared/kentra-s1/app.sock`; `curl -sS --unix-socket /Users/Shared/kentra-s1/app.sock http://x/` | `state = running`, `runs = 1`, `pid = 7024`; `srw-rw-rw-  1 <dev-user>  wheel  0 Dec 22 00:38 /Users/Shared/kentra-s1/app.sock`; `Tailscale-User-Login: absent`, `Tailscale-User-Name: absent`, `Tailscale-User-Profile-Pic: absent` |
| 2 | `tailscale serve --https=443` proxies to it | pass | S1.3: `sudo /opt/homebrew/bin/tailscale serve --bg --https=443 unix:/Users/Shared/kentra-s1/app.sock; tailscale serve status`; then S1.4 | `https://<host>.<tailnet> (tailnet only)` / `\|-- / proxy unix:/Users/Shared/kentra-s1/app.sock`; S1.4 got the app's three lines through it |
| 3 | Serve's identity headers reach the app from the MacBook | pass | S1.4: `curl -sS -w 'http %{http_code} port %{remote_port} verify %{ssl_verify_result}\n' --resolve <host>.<tailnet>:443:<host-tailnet-ip> https://<host>.<tailnet>/` | `Tailscale-User-Login: <owner-login>`, `Tailscale-User-Name: <owner-name>`, `Tailscale-User-Profile-Pic: <owner-pic-url>` |
| 4 | A request from the tagged host itself carries no identity | pass | S1.6, as `<dev-user>`: `curl -sS https://<host>.<tailnet>/` | `Tailscale-User-Login: absent`, `Tailscale-User-Name: absent`, `Tailscale-User-Profile-Pic: absent` |
| 5 | HTTPS on 443 answers from the MacBook | pass | S1.4, as for item 3 | `http 200 port 443 verify 0` |
| 6 | Serve's configuration and the app survive a reboot | pass | S1.7, as `<admin-user>` before the unlock: `tailscale serve status; launchctl print system/<label-prefix>.s1-probe \| grep ...`; S1.8, as `<dev-user>` after it, the same plus `curl -sS https://<host>.<tailnet>/`; S1.9, from the MacBook, S1.4's command | S1.7: `https://<host>.<tailnet> (tailnet only)` / `\|-- / proxy unix:/Users/Shared/kentra-s1/app.sock`, `state = not running`, `runs = 0`. S1.8: the same configuration, `state = running`, `runs = 1`, `pid = 597`, three lines ending in `absent`. S1.9: identical to S1.4's file, ending `http 200 port 443 verify 0` |
| 7 | A forged `Tailscale-User-Login`, from the MacBook and from the host, never reaches the app | pass | S1.5: `curl -sS -H 'Tailscale-User-Login: forged@example.com' -H 'Tailscale-User-Name: Forged' -H 'Tailscale-User-Profile-Pic: https://example.com/forged.png' --resolve <host>.<tailnet>:443:<host-tailnet-ip> https://<host>.<tailnet>/`; S1.6, as `<dev-user>`, the same headers to the same URL | MacBook: the three values of item 3, no `forged` or `Forged`; host: `Tailscale-User-Login: absent`, `Tailscale-User-Name: absent`, `Tailscale-User-Profile-Pic: absent` |

Verdict: verified

### Notes on the items

- Item 1: without Serve in front, the app does echo forged headers: in the
  preparation run as `<dev-user>` on 2026-12-13 a forged request over the socket
  returned `forged@example.com`
  (`probes/s1/pre-sitting.txt`). Item 7's result
  is therefore Serve's doing. Anyone who can open the socket can still
  forge identity, so the console's socket must be closed to every user
  but Serve's path (H30); the probe's `srw-rw-rw-` is not.
- Item 1: S1.2's `grep` also matched two nested `state = active` lines from
  `launchctl print`, below the job's own `state = running`.
- Item 3: the profile picture URL is cut here; the full value is in
  `probes/out/s1.4.txt`.
- Item 6: before the unlock the probe's `runs = 0` shows launchd did not
  start it at boot; `runs = 1` after the unlock is the one start by
  `start-factory-services`.

## Method

- S1.4, S1.5 and S1.9 ran on the MacBook; their output is in
  `probes/out/`. Every other step ran on the mini and
  teed to `/Users/Shared/kentra-spikes/`.
- `--resolve` gives curl the address for one host and port, so curl opens
  the TLS connection to `<host-tailnet-ip>:443` with SNI
  `<host>.<tailnet>` and verifies the certificate for that name;
  `verify 0` is curl's `ssl_verify_result` for a verified chain.
- The MacBook's Tailscale listed `<host>` as `active; direct` before
  S1.4.

## Cleanup

Run on 2026-12-22 after item 6, as `<dev-user>`.

- S1.10 (`tailscale serve reset`, bootout and removal of the LaunchDaemon):
  `No serve config` (H32 off); `app.jar` and `app.log`, no `app.sock`. Its
  `launchctl print system` still listed `<label-prefix>.s1-probe` with pid
  597, because it ran before the bootout had stopped the app; a second
  listing moments later showed only `<label-prefix>.colima` and
  `<label-prefix>.s6-daemon`, and `pgrep -u <dev-user> java` found nothing.
  setup.md's S1.10 now waits 3 seconds before the listing.
- S1.11 (`rm -rf /Users/Shared/kentra-s1`): `/Users/Shared/kentra-s2`,
  `/Users/Shared/kentra-spike-jdk` and `/Users/Shared/kentra-spikes` remain,
  and no `kentra-s1`. The JDK stays for S2, whose teardown removes it.

S1.10's output (`probes/out/s1.10.txt`):

```text
No serve config
		     594      - 	<label-prefix>.colima
		       0      ? 	<label-prefix>.s6-daemon
		     597      - 	<label-prefix>.s1-probe
app.jar
app.log
```

At the end of every spike, S0.3 on 2027-01-02 at 12:13:35 CET shows Serve
still off, no S1 job in the system domain and no `kentra-s1` directory
(`probes/out/s0.3.txt`):

```text
$ kc launchctl print system | grep <label-prefix>
		    7451      0 	<label-prefix>.colima
$ launchctl print system | grep io.kentra
		    7451      0 	<label-prefix>.colima
$ kd ps -a
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES
$ tailscale serve status
No serve config
$ ls -d /Users/Shared/kentra-*
/Users/Shared/kentra-spikes
$ sudo ls -A /Volumes/data/work/<agent-user>
end
```

## Amendments

- H32 (Web console through Tailscale Serve), Why: replace "These premises
  come from Tailscale's documented behaviour and are not yet tested on a
  host." with "Tested on <host> with Tailscale 1.104.7: Serve proxies
  HTTPS on 443 to a Unix socket, adds the owner's `Tailscale-User-Login`
  to requests from the owner's device, adds none to requests from the tagged
  host, and replaces or drops a forged `Tailscale-User-*` header from either.
  Serve's configuration survives a reboot, and an app behind it that starts
  after the unlock is reached again without changing Serve."
- H32, Verify: add the forged-header check from the laptop, `curl -sS -H
  'Tailscale-User-Login: forged@example.com' https://<host>.<tailnet>/`,
  expected to show the owner's identity or a refusal and never the forged
  value. With MagicDNS off on the laptop, add `--resolve
  <host>.<tailnet>:443:<host-tailnet-ip>`.
