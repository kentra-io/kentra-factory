# S6: Claude Code daemon under launchd on <host> (epic premise P7)

> Scrubbed copy of a private spike report. Instance values are placeholders, and the `probes/` files and setup steps it cites stay private.

## Conclusion

P7 is verified on <host> with Claude Code 2.1.326, on the host as
this change configures it: all four items pass, items 1, 2 and 4 in run 3
and item 3 in run 4. That configuration adds two conditions to a Homebrew
Cask install, which the owner accepted as standard on the hub: the
`claude` binary holds Full Disk Access, and its `com.apple.quarantine`
attribute is cleared. P7 holds only under those two conditions. The
minimal install fails: in run 1 every `--bg` session crashed before init
(item 2), and in run 2 the LaunchDaemon did not start after the reboot
and the unlock (item 3).

Run 3, with both conditions, nobody logged in and no reboot: the
LaunchDaemon started from `start-factory-services`; a `--bg` session as
`<agent-user>` ran through it in `/Volumes/data/work/<agent-user>/s6probe` to `idle
done`; and bug #72221 was absent, with two sessions working at once for
three minutes on one daemon pid and no `daemon start` or `cause=signal`
line.

Run 4, with both conditions, rebooted the host at 12:46 CET on
2027-01-02. Before the unlock the LaunchDaemon waited (`state = not
running`, `runs = 0`, console `root`, `data` locked). The owner's unlock
ran `start-factory-services`, which started it at 12:50:59 with nobody
logged in: at 12:51:56 `launchctl print` showed `state = running`, `runs =
1`, `pid = 606`, `last exit code = (never exited)`, and a `--bg` session
as `<agent-user>` ran through pid 606 to `idle done` with `S6_42` in its log and
no transient daemon. `syspolicyd` evaluated the binary, the same path hash
and team `Q6L2SF6YDW` it denied in run 2, with `GK evaluateScanResult: 2`
and logged no `Denying` line; `tccd` answered the session's Full Disk
Access requests with `authValue=2`.

Run 1's cause is macOS privacy control (TCC). `/Volumes/data` is an
external drive, so access outside `<agent-user>`'s home needs the Removable
Volumes grant (`kTCCServiceSystemPolicyRemovableVolumes`) or Full Disk
Access. Under launchd the responsible process is the `claude` binary
itself, and with nobody logged in there is no per-user `tccd` to ask, so
the system `tccd` refused, the session's `process.chdir` failed, and the
session exited `exit 1 before init`. In run 3 `tccd` answered the daemon's
Full Disk Access requests with `authValue=2` and logged no refusal.

Run 2's cause is Gatekeeper: launchd logged `OS_REASON_EXEC | Gatekeeper
policy blocked execution` 58 ms after `start-factory-services` started the
job, and `syspolicyd` logged `Denying, eval requires a prompt but there is
no logged in user` for Anthropic's team `Q6L2SF6YDW`, on a binary carrying
Homebrew Cask's quarantine attribute. Why the same binary ran under
launchd in run 1, also with nobody logged in, is not known. In run 3
`syspolicyd` logged no evaluation naming that team; in run 4, after the
reboot and with the attribute cleared, it evaluated the binary and
allowed it. The two post-reboot runs, both with the grant, differ only in
the attribute, so run 2's denial hinged on it.

Both are conditions for the spec's C3 to C5. They belong to the versioned
path `/opt/homebrew/Caskroom/claude-code/<version>/claude`, so every Claude
Code install or upgrade clears the attribute and renews the grant for the
new path (Amendments, H23 and H26).
Homebrew 7.0.21 on the host has no `--no-quarantine` option; no install
was tested.

Separately, sessions started with the `claude setup-token` token bill the
Claude subscription, per Claude Code's documentation, although their
welcome screen read "API Usage Billing"; see Billing.

Runs on host `<host>`, Claude Code `2.1.326`: run 1 on 2026-12-22,
00:39 to 00:55 CET, as `<dev-user>` (S6.1, S6.2, S6.5) and `<agent-user>` (S6.3, S6.4);
run 2 on 2026-12-22, S6.6 as `<admin-user>` after the reboot (10:37) and
before the unlock (10:44), S6.7, the rerun and the teardown from 10:45 to
10:53; run 3 on 2027-01-02, 12:16 to 12:24 CET, S6.11 and S6.12, then S6.1
to S6.5 and S6.8 to S6.10 as the same users; run 4 on 2027-01-02, S6.1
and S6.2 from 12:45 CET, the reboot at 12:46, S6.6 at 12:49 before the
unlock, S6.7 from 12:51:56 after it, then S6.8 to S6.10 and S0.3 to
12:53:51. Outputs:
`probes/out/`, files `s6.1.txt` to `s6.10.txt`, run 2's
`s6.3b.txt`, `s6.4b.txt`, `s6.5.1b.txt` and `s6.5.2b.txt`, run 3's
`s6.11.txt`, `s6.12.txt`, `s6-setup-c.txt`, `s6.1c.txt` to `s6.5.2c.txt`,
`s6.8c.txt` to `s6.10c.txt` and `s0.3c.txt`, run 4's `s6-setup-d.txt`,
`s6.1d.txt`, `s6.2d.txt`, `s6-reboot-d.txt`, `s6.6d.txt`, `s6.7d.txt`,
`s6-tcc-log-d.txt`, `s6.8d.txt` to `s6.10d.txt` and `s0.3d.txt`,
`s6-daemon-exit.txt`, `s6-tcc-probe.txt`, `s6-tcc-log.txt`,
`s6-tcc-log-b.txt`, `s6-tcc-log-c.txt` and `s6-auth-status.txt`.

## Items

The LaunchDaemon `<label-prefix>.s6-daemon`, `UserName <agent-user>`, no
`RunAtLoad`, runs `probes/s6/run-daemon.sh`, which
reads `~/secrets/claude-oauth-token` into `CLAUDE_CODE_OAUTH_TOKEN` and
`exec`s `/opt/homebrew/bin/claude daemon run`. `start-factory-services`
starts it (S6.2: `pid = 7115` in run 1, `pid = 8168` in run 3, `pid =
9369` in run 4 before the reboot; at the unlock in run 4, `pid = 606`).

The four runs: run 1, the minimal install, overnight with nobody logged
in; run 2, after the owner's Full Disk Access grant, the reboot and the
unlock; run 3, with the grant and the quarantine attribute cleared, nobody
logged in, no reboot; run 4, with both conditions, a reboot and the
owner's unlock, nobody logged in. The Result column is that of runs 3 and
4, the host as this change configures it.

| # | Item | Result | Command | Output |
|---|---|---|---|---|
| 1 | `claude daemon run` starts and stays up as a LaunchDaemon with `UserName <agent-user>` and nobody logged in at the screen | pass | S6.2: `sudo -n /usr/local/libexec/start-factory-services; sleep 5; launchctl print system/<label-prefix>.s6-daemon \| grep ...; stat -f%Su /dev/console`; S6.3 and S6.4 as `<agent-user>`: `claude daemon status` | Run 3: S6.2 `state = running`, `runs = 1`, `pid = 8168`, `root`; S6.3 at 12:17:50 `console user: root`, `pid:     8168`, `origin:  foreground`, `last exit code = (never exited)`; S6.4 `daemon pid=8168` on every line to 12:22:51. Run 1: pass, `pid = 7115`, up from 00:39 to 00:46:54. Run 2: no daemon (item 3) |
| 2 | A `--bg` session started as `<agent-user>` runs through that daemon | pass | S6.3: `sh ~/s6probe/session-check.sh /Volumes/data/work/<agent-user>/s6probe` | Run 3: `session: b1b7e321`, then `b1b7e321 idle done`, `S6_42 lines in its log: 1`, `pid:     8168` after the session, `none` under `transient daemons`; no `Refusing` line in the log. Run 1: fail, `bf87fa53 - failed`, `S6_42 lines in its log: 0`, `bg settled ce5c45a6 (crashed): exit 1 before init`. Run 2: not through the LaunchDaemon; a transient daemon without the token, session `idle blocked` at `Not logged in` |
| 3 | The daemon comes back after a reboot and the unlock, from `start-factory-services`, with nobody logged in | pass | S6.6, as `<admin-user>` before the unlock: `launchctl print system/<label-prefix>.s6-daemon \| grep ...; stat -f%Su /dev/console`; S6.7, as `<agent-user>` after it: `sh ~/s6probe/session-check.sh /Volumes/data/work/<agent-user>/s6probe`; then `log show` for the daemon's pid | Run 4: S6.6 at 12:49:28, `state = not running`, `runs = 0`, `root`, `data` `Locked: Yes`; S6.7 at 12:51:56, `console user: root`, `state = running`, `runs = 1`, `pid = 606`, `last exit code = (never exited)`, `uptime:  56s`, `origin:  foreground`, session `80256f56 idle done`, `S6_42 lines in its log: 1`, `pid:     606` after the session, `none` under `transient daemons`. Unified log 12:50 to 12:53:30: `GK evaluateScanResult: 2, PST: (path: 49ce757c78237f34), (team: Q6L2SF6YDW)` at 12:50:59.647; no `Denying`, `Refusing` or `Gatekeeper policy blocked` line. Run 3: not run, no reboot. Run 2: fail. S6.6: `state = not running`, `runs = 0`, `root`. Unified log, 10:44:22: `Successfully spawned run-daemon.sh[600] because non-ipc demand`, `Denying, eval requires a prompt but there is no logged in user: PST: (path: 49ce757c78237f34), (team: Q6L2SF6YDW)`, `exited with exit reason (namespace: 9 code: 0x8) - OS_REASON_EXEC \| Gatekeeper policy blocked execution, ran for 58ms`; `runs = 2` after a `kickstart` refused the same way at 10:45:56 |
| 4 | Bug #72221 (concurrent `--bg` sessions make transient daemons signal each other down) is absent at 2.1.326 | pass | S6.4: `sh ~/s6probe/repro-72221.sh /Volumes/data/work/<agent-user>/s6probe` | Run 3: `5755b1d0=busy/working cee3abf7=busy/working` from 12:18:53 to 12:21:49, both `idle/done` from 12:21:59; `daemon pid=8168` on every line; `daemon start or cause=signal lines: 0`; no `dead workers:` line; `none` under `transient daemons`. Runs 1 and 2: not exercised, the sessions crashed (run 1) or sat blocked (run 2) |

Verdict: verified

It holds under the two conditions above, Full Disk Access for the
`claude` binary and its quarantine attribute cleared; the minimal install
failed items 2 (run 1) and 3 (run 2).

### Notes on the items

Notes on runs 1, 2 and 4 name their run; the rest are run 3's.

- Item 2, run 1: the first S6.3 run also stopped at a probe bug: `claude agents
  --json` has no `status` key (`KeyError: 'status'`); the probe now reads it
  with `a.get`. The rerun is after `-- rerun after probe fix (status key)` in
  `probes/out/s6.3.txt`. Every session the daemon
  claimed in this sitting settled `failed`: `8efd0018`, `c3a8d767`,
  `bf87fa53`, `ce5c45a6`, `27f41d3a`. The four `done` sessions in the list
  are earlier ones: `6925a9d3`, `964f8453` and `cb8f8530` appear in the
  2026-12-13 dry run (`probes/s6/pre-sitting.txt`);
  `89ccd410` is in no committed output.
- Item 2, run 1, the crash frame: `chunk-qvaw5eph.js:7:22053` is `process.chdir(e)`
  in the session's working-directory setter, called from the spare-claim
  path `ghr` at `chunk-nqhr323r.js:6:377`, read from
  `/opt/homebrew/Caskroom/claude-code/2.1.326/claude`
  (`probes/out/s6-tcc-log.txt`, last line).
- Item 2, run 1, the refusal: the unified log records, at each crash time
  (00:39:14, 00:41:48, 00:42:44), `user tccd unavailable, forwarding ... to
  system tccd (function=TCCAccessRequest,
  service=kTCCServiceSystemPolicyRemovableVolumes)`, then `Refusing
  TCCAccessRequest for service kTCCServiceSystemPolicyRemovableVolumes from
  client Sub:{/opt/homebrew/Caskroom/claude-code/2.1.326/claude}Resp:{TCCDProcess:
  identifier=com.anthropic.claude-code, pid=7115, auid=<uid>, euid=<uid>,
  responsible_path=/opt/homebrew/Caskroom/claude-code/2.1.326/claude, ...`.
- Item 2, run 1, the reproduction without Claude Code: a one-shot LaunchDaemon,
  `probes/s6/<label-prefix>.s6-tcc-probe.plist`,
  `UserName <agent-user>`, running `/bin/sh`, printed `cd work: ok`, `ls:
  /Volumes/data/work/<agent-user>: Operation not permitted`, `cd home: ok`, `ls
  home: ok` (`probes/out/s6-tcc-probe.txt`).
  The kernel logged `System Policy: ls(50297) deny(1) file-read-data
  /Volumes/data/work/<agent-user>`, and `tccd` answered `Platform binary prompting
  is 'Deny' because: is Platform Binary` for Full Disk Access and
  `authValue=0` for Removable Volumes.
- Item 2, why the 2026-12-13 dry run worked: the wrapper ran in tmux over
  SSH, so the responsible process was `sshd-keygen-wrapper`, which has Full
  Disk Access (setup.md step S6.3, Cause).
- Item 2, the environment ruled out (setup.md step S6.3, Cause): the daemon
  already has `HOME`, `PATH`, `USER`, `LOGNAME`, `SHELL` and `TMPDIR`, which
  launchd sets for `UserName`; against a login shell only `LANG` and `TERM`
  are missing.
- Item 2, run 2, after the grant, 10:47 to 10:53
  (`probes/out/s6.3b.txt`): with no LaunchDaemon,
  `claude --bg` started a transient daemon, pid 1031, `origin:  transient`,
  started on demand by `claude --bg` pid 1025. The probe's client runs
  without the token, so that daemon had none: session `c0049290` ended
  `idle blocked`, its screen `Not logged in · Please run /login`, and
  `S6_42 lines in its log: 0`. The claim into the probe tree did not crash:
  this daemon's responsible process is the SSH session's, as in the
  2026-12-13 dry run. The unified log from 10:44 to 10:53 holds no
  `RemovableVolumes` refusal (`probes/out/s6-tcc-log-b.txt`).
  The rerun therefore says nothing about the grant.
- Item 3, run 2, the cause: `start-factory-services` ran at the unlock, and
  launchd spawned the job, pid 600, at 10:44:22.180. `syspolicyd` evaluated
  the `claude` binary, `GK evaluateScanResult: 0, ... (team: Q6L2SF6YDW)`,
  and denied it for want of a logged-in user to prompt; launchd removed the
  service at 10:44:22.231. It is neither an idle exit nor a crash: `claude`
  never ran, and `daemon.out` stayed empty, last written at 00:39. The
  binary's `com.apple.quarantine` is `0181;6b099d32;Homebrew\x20Cask;...`;
  `spctl -a -vv -t exec` prints `rejected (the code is valid but does not
  seem to be an app)` and `origin=Developer ID Application: Anthropic PBC
  (Q6L2SF6YDW)`. Over SSH, `claude --version` as `<agent-user>` ran and printed
  `2.1.326 (Claude Code)`. The record is
  `probes/out/s6-daemon-exit.txt`.
- Item 3, run 2, the kickstart: `sudo launchctl kickstart
  system/<label-prefix>.s6-daemon` at 10:45:56 exited 0, and the job was
  refused the same way: `runs = 2`, the same `Denying` line.
- Item 4, runs 1 and 2: #72221 needs two sessions running at once. Both crashed before
  init, so the daemon never held two leases; the stable pid and the zero
  count show the daemon was not signalled, not that the bug is absent. In
  the rerun both sessions sat blocked at `Not logged in` and ran no tool,
  so the transient daemon never held two working leases either.

- Run 3, the setup (`probes/out/s6-setup-c.txt`):
  `stat -f%Su /dev/console` printed `root`; the probe files S6.10 had
  removed were copied again from `probes/s6/`, with the
  committed files' checksums, and `<agent-user>`'s folder trust for
  `/Volumes/data/work/<agent-user>/s6probe` had stayed. The plist in
  `/Users/Shared/kentra-spikes/probes/` still had S0.1's checksum, and
  S6.1 installed it unchanged.
- Run 3, the quarantine attribute (S6.11,
  `probes/out/s6.11.txt`): before,
  `com.apple.provenance:` and `com.apple.quarantine:
  0181;6b099d32;Homebrew\x20Cask;<uuid>`;
  `sudo xattr -d com.apple.quarantine` exited 0; after,
  `com.apple.provenance:` alone. `/opt/homebrew/bin/claude ->
  /opt/homebrew/Caskroom/claude-code/2.1.326/claude`.
- Run 3, Gatekeeper (`probes/out/s6-tcc-log-c.txt`):
  from 12:17 to 12:23 the log holds no `Denying` line and no `syspolicyd`
  line naming team `Q6L2SF6YDW`. Its one evaluation at the job's start,
  `GK evaluateScanResult: 2, PST: (path: 7862c0ea41e68a45), (team:
  (null)), ..., (bundle_id: NOT_A_BUNDLE)` at 12:17:39.941, came with a
  `tccd` line for `/bin/sh`, pid 8168, the wrapper before its `exec`.
- Item 2, run 3, TCC (the same file): no `Refusing` and no
  `RemovableVolumes` line. At the session's start, 12:17:51 and 12:17:53,
  `tccd` logged `service=kTCCServiceSystemPolicyAllFiles` with `subject=/opt/homebrew/Caskroom/claude-code/2.1.326/claude`,
  responsible pid 8168, and `AUTHREQ_RESULT: ... authValue=2`, three times.
- Item 4, run 3 (`probes/out/s6.4c.txt`): the
  daemon log since the start holds only `bg claimed-spare 5755b1d0
  (shell)`, `bg spare spawned host pid=8314`, `bg claimed-spare cee3abf7
  (shell)` and `bg spare spawned host pid=8350`. During the run, at
  12:18:48, both sessions' `sleep 60` shells ran at once (S6.5.1), so the
  daemon held two working leases; the reported cycle is 52 seconds, and
  the sessions worked for over 180.
- Item 3, run 3: S6.2 is the start every unlock runs, and it started the
  job with nobody logged in; what a reboot changes for Gatekeeper is not
  known (run 2), so this is not item 3.
- Item 3, run 4, Gatekeeper and TCC
  (`probes/out/s6-tcc-log-d.txt`, 12:50:00
  to 12:53:30): the search for `System Policy`, `RemovableVolumes`,
  `Denying`, `Refusing` and `Gatekeeper policy blocked` matched only the
  `log` command's own arguments. At 12:50:59, `tccd` logged the wrapper,
  `/bin/sh`, pid 606, then `identifier=com.anthropic.claude-code, pid=606`
  after the `exec`; `syspolicyd` logged `GK evaluateScanResult: 2` for
  path hash `49ce757c78237f34` and team `Q6L2SF6YDW`, the binary run 2
  denied, then `Found provenance data on target`. At the session's start,
  12:51:56 and 12:51:58, `tccd` answered three
  `kTCCServiceSystemPolicyAllFiles` requests for
  `/opt/homebrew/Caskroom/claude-code/2.1.326/claude`, responsible pid
  606, with `authValue=2`. The search for launchd lines naming the job
  printed nothing; `launchctl print` in S6.7 is the record of the start.
- Item 3, run 4, the start time: `uptime:  56s` at 12:51:56 puts the
  daemon's start at about 12:51:00, the same second as the log's first
  line for pid 606.

### H10 Verify

Run during S6.4 (setup.md step S6.5).
`probes/s5/h10-verify.sh` as `<dev-user>`, from the
MacBook, at 00:43:04
(`probes/out/s6.5.1.txt`):

```text
--- claude processes (user, pid, command head)
<agent-user>             7115 /opt/homebrew/bin/claude daemon run
<agent-user>             7503 claude bg-pty-host --bg-pty-host /tmp/cc-daemon-<uid>/389e34cf/spare/6711b11f.pty.sock 200 50 -- /opt/homebrew/Caskroom/claude-code/2.1.326
<agent-user>             7506 claude bg-spare --bg-spare /tmp/cc-daemon-<uid>/389e34cf/spare/6711b11f.claim.sock
--- users with --dangerously-skip-permissions
--- claude without the flag for <agent-user> and <board-user>
7115 /opt/homebrew/bin/claude daemon run
7503 claude bg-pty-host ...
7506 claude bg-spare --bg-spare /tmp/cc-daemon-<uid>/389e34cf/spare/6711b11f.claim.sock
--- end
```

Only the daemon and one spare were listed, as both sessions had crashed.
In run 2, at 10:48:34
(`probes/out/s6.5.1b.txt`), the list held the
transient daemon, pid 1031, and five `bg-pty-host` and `bg-spare` pairs,
none with `--dangerously-skip-permissions`; the third line again printed
nothing (`probes/out/s6.5.2b.txt`, empty).
`exec` keeps the LaunchDaemon's command line as `claude daemon run`. As in
S5, H10's first two lines cannot judge `--bg` workers (S5, Amendments).

In run 3, at 12:18:48
(`probes/out/s6.5.1c.txt`), the list held the
LaunchDaemon's `claude daemon run`, pid 8168, four `bg-pty-host` and
`bg-spare` pairs and the two sessions' `/bin/zsh -c ... eval 'sleep 60'`
shells, with no user under `users with --dangerously-skip-permissions`;
the third line printed nothing
(`probes/out/s6.5.2c.txt`, empty).

The third line, as `<dev-user>` with `sudo`
(`probes/out/s6.5.2.txt`, empty):

```sh
sudo grep -l bypassPermissions /Users/<admin-user>/.claude/settings.json /var/root/.claude/settings.json 2>/dev/null
```

Output: nothing.

## Owner's decisions

Recorded on 2027-01-02, quoted as the owner's decisions:

- On the Gatekeeper denial of run 2, option (b): "clear the quarantine
  attribute and rerun". S6.11 cleared it, and run 3 is the rerun.
- "we trust claude code with our life on <admin-user>": clearing the
  quarantine attribute on the `claude` binary and granting it Full Disk
  Access are accepted as standard on the hub. The attribute stays cleared
  and the grant stays in place after the teardown.

## Billing

Sessions authenticated with `CLAUDE_CODE_OAUTH_TOKEN` from `claude
setup-token` bill the Claude subscription, according to Claude Code's
documentation; no source explains the "API Usage Billing" banner and the
model line "Sonnet 5.5 · Claude API" that the coordinator saw in such
sessions' welcome screens. The decisive check is the account's usage on
claude.ai, which only the owner can read; it is not done.

Sources, read on 2026-12-22:

- Claude Code docs, [Authentication](https://code.claude.com/docs/en/authentication),
  "Generate a long-lived token": "This token authenticates with your Claude
  subscription and requires a Pro, Max, Ultra, Team, or Enterprise plan. It
  can't establish Remote Control sessions or fetch claude.ai connectors."
- The same page, "Authentication precedence": `CLAUDE_CODE_OAUTH_TOKEN` is
  item 5; `ANTHROPIC_AUTH_TOKEN` (2), `ANTHROPIC_API_KEY` (3) and
  `apiKeyHelper` (4) rank above it, so either of those would take over and
  bill as API usage. "Run `unset ANTHROPIC_API_KEY` to fall back to your
  subscription, and check `/status` to confirm which method is active."
- Claude Code docs, [CLI reference](https://code.claude.com/docs/en/cli-reference),
  `claude auth status`: "The JSON's `authMethod` field is one of `none`,
  `claude.ai`, `oauth_token`, `api_key`, `api_key_helper`, or
  `third_party`."
- Not found in any Anthropic source read: the "API Usage Billing" or "·
  Claude API" labels. A third-party mirror of a Claude Code issue
  (claudeissues.com, issue 54677, "distinguish between API key and OAuth
  subscription billing", seen only as a search snippet, not read) reports
  that the startup banner shows "Claude API" for both an API key and
  `CLAUDE_CODE_OAUTH_TOKEN`. Unverified.

On the host, as `<agent-user>`, 2026-12-22
(`probes/out/s6-auth-status.txt`; the token
went into the environment from its file, and the output holds 0 matches
for the OAuth token prefix):

```text
$ claude auth status
  "loggedIn": false,
  "authMethod": "none",
  "apiProvider": "firstParty",
exit 1
$ CLAUDE_CODE_OAUTH_TOKEN="$(cat ~/secrets/claude-oauth-token)" claude auth status
  "loggedIn": true,
  "authMethod": "oauth_token",
  "apiProvider": "firstParty",
exit 0
$ CLAUDE_CODE_OAUTH_TOKEN="$(cat ~/secrets/claude-oauth-token)" claude auth status --text
Auth token: CLAUDE_CODE_OAUTH_TOKEN
exit 0
```

`authMethod` is `oauth_token`, not `api_key` or `api_key_helper`, so no API
key took over. Neither output names an account or email.

## Method

- The token never appears in a command line, an output or a file here: the
  wrapper reads it into the daemon's environment, and the auth check reads
  it into one command's environment. Every output file was searched with
  `grep -c` for the OAuth token prefix: 0 in each.
- After S6.3 the plist of step S6.1 stayed installed unchanged, since no
  key fixes the refusal. The TCC probe's LaunchDaemon was bootstrapped
  once, then booted out and removed.
- Run 3 used the plist and the probe files unchanged; only the binary's
  attribute differed from run 2. S6.12 ran `brew --version`, `brew install
  --help` and a `grep` of Homebrew's source as `<admin-user>`, and installed
  nothing (`probes/out/s6.12.txt`; its first two
  source greps failed on quoting and option order, the third ran).

## Cleanup

Runs 1 and 2, on 2026-12-22 after run 2.

- S6.8, as `<agent-user>`, `claude daemon stop --any`: `stopped (ended 5
  background sessions)`, then `none` from `pgrep -lu <agent-user> claude`.
- S6.9, as `<dev-user>`: bootout and removal of the LaunchDaemon; `launchctl print
  system` listed `<label-prefix>.colima` alone.
- S6.10, as `<agent-user>`: the probe files, the probe tree, its transcripts and
  the 15 `--bg` job directories in `~/.claude/jobs` whose `state.json`
  names the working directory `/Volumes/data/work/<agent-user>/s6probe`, listed
  before removal: `02bee96a 27f41d3a 3fc7ce66 57173529 6925a9d3 89ccd410
  8efd0018 964f8453 bf87fa53 c0049290 c3a8d767 cb8f8530 ce5c45a6 d9e47282
  ef5245a0`. Left: S5's job `1748244d` (`s5probe`) and `pins.json`;
  `/Volumes/data/work/<agent-user>` holds only `s2`, which S2's teardown removes;
  `none` from `pgrep`.

The three outputs, in order (`probes/out/s6.8.txt`,
`probes/out/s6.9.txt`,
`probes/out/s6.10.txt`):

```text
stopped (ended 5 background sessions)
note: the next `claude agents` or `claude --bg` will start a new one
none
```

```text
		     594      - 	<label-prefix>.colima
```

```text
s6 jobs: 02bee96a 27f41d3a 3fc7ce66 57173529 6925a9d3 89ccd410 8efd0018 964f8453 bf87fa53 c0049290 c3a8d767 cb8f8530 ce5c45a6 d9e47282 ef5245a0
s2
none
```

At the end of every spike, S0.3 on 2027-01-02 at 12:13:35 CET shows no S6
job in the system domain and `work/<agent-user>` empty, S2.15 having removed `s2`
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

Run 3, on 2027-01-02 at 12:23 CET
(`probes/out/s6.8c.txt`,
`probes/out/s6.9c.txt`,
`probes/out/s6.10c.txt`,
`probes/out/s0.3c.txt`):

- S6.8: `stopped (ended 4 background sessions)`, then `none`.
- S6.9: `<label-prefix>.colima` alone.
- S6.10: the first try ran in `<agent-user>`'s login shell, zsh, which does not
  split `$J`: it printed the three jobs on three lines and removed none.
  The same command in `sh` removed `5755b1d0 b1b7e321 cee3abf7`, the probe
  files, the probe tree and its transcripts; `grep -l s6probe` then
  matched nothing, and `pgrep` printed `none`. Left: S5's job `1748244d`
  and `pins.json`. setup.md step S6.10 now says to run it in `sh`.
- S0.3 again, at 12:23:50 CET:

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

Run 4, on 2027-01-02 from 12:52 CET
(`probes/out/s6.8d.txt`,
`probes/out/s6.9d.txt`,
`probes/out/s6.10d.txt`,
`probes/out/s0.3d.txt`); S6.10 ran in `sh` from
the start. The three teardown outputs, in order:

```text
stopped (ended 2 background sessions)
note: the next `claude agents` or `claude --bg` will start a new one
none
```

```text
		     603      - 	<label-prefix>.colima
```

```text
s6 jobs: 80256f56
none
```

S6.10 printed nothing from `work/<agent-user>` or from the `grep`; `<agent-user>`'s
`~/.claude/jobs` then held `1748244d`, S5's job, and `pins.json`. S0.3
again, at 12:53:51 CET:

```text
$ kc launchctl print system | grep <label-prefix>
		     603      - 	<label-prefix>.colima
$ launchctl print system | grep io.kentra
		     603      - 	<label-prefix>.colima
$ kd ps -a
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES
$ tailscale serve status
No serve config
$ ls -d /Users/Shared/kentra-*
/Users/Shared/kentra-spikes
$ sudo ls -A /Volumes/data/work/<agent-user>
end
```

Left on the host by the owner's decision: the `claude` binary's quarantine
attribute stays cleared (`xattr -l` lists `com.apple.provenance:` alone),
and its Full Disk Access grant stays in place.

## Amendments

The first three amendments are the conditions under which P7 holds for
the spec's C3 to C5; none widens the spec.

- H23 (Factory services are LaunchDaemons that start after the unlock): add
  the bullet "A service whose program reads or writes the data volume
  outside its user's home holds a TCC grant for that program, Full Disk
  Access or Removable Volumes, given once at the screen and again after an
  upgrade changes the program's path; no plist key grants it." Why, add:
  "Under launchd the program is its own responsible process, and with
  nobody logged in the system `tccd` refuses `kTCCServiceSystemPolicyRemovableVolumes`
  for the data volume; Claude Code's `--bg` sessions then crash before
  init." Run 3 tested the Full Disk Access grant: `tccd` allowed the
  daemon's requests and the session ran.
- H23, add the bullet "A service whose program is a quarantined download,
  such as a Homebrew Cask binary, has its `com.apple.quarantine`
  attribute cleared before launchd runs it: with nobody logged in,
  `syspolicyd` denies a check that needs a prompt and launchd records
  `OS_REASON_EXEC`." Run 4 tested it after a reboot: with the attribute
  cleared, `syspolicyd` allowed the binary at the unlock and the
  LaunchDaemon ran (item 3).
- H26 (Claude Code is pinned), add the rule "Every Claude Code install or
  upgrade clears the `com.apple.quarantine` attribute of
  `/opt/homebrew/Caskroom/claude-code/<version>/claude` and renews its Full
  Disk Access grant for that path, at the screen." Why: "Both belong to the
  versioned Caskroom path, which changes with every version; a new
  version arrives quarantined and without the grant, and the LaunchDaemon
  fails at boot (S6 run 2) or its sessions crash (S6 run 1)." Homebrew
  7.0.21 on the host has no option to skip the attribute: `brew install
  --help` has no line containing `quarantine`, and no Ruby file under
  `Library/Homebrew` contains `no-quarantine`; an install with such an
  option was not tested.
- H4 (One Claude Code subscription), Verify: the second line's expected
  "the same account" cannot be read at 2.1.326. `claude auth status` with
  `CLAUDE_CODE_OAUTH_TOKEN` prints `"authMethod": "oauth_token"` and no
  account or email. Change: expect `"authMethod": "oauth_token"` on that
  line, which also shows that no API key overrides the token, and check the
  token's account another way, or state that it cannot be checked on the
  host.
