# S5: rate limits in background-session statuslines on <host> (epic premise P6)

> Scrubbed copy of a private spike report. Instance values are placeholders, and the `probes/` files and setup steps it cites stay private.

## Conclusion

P6 is refuted on <host> with Claude Code 2.1.326. A statusline command
configured through `--settings` does run in a `--bg` session, every 0.3 to 5.3
seconds while the session works, and from the first API response on its JSON
carries `rate_limits.seven_day`. It never carries `rate_limits.five_hour`:
not in `--bg` as `<agent-user>` (token credential), not in `--bg` as `<dev-user>` (saved
login), and not in a foreground interactive session as `<dev-user>`. The absence is
therefore the account's or the server's, not a property of `--bg`; the
binary's schema declares every window `nullable().optional()`.

Consecutive readings gave no usable delta in this run. Across 133 readings
over about 4 minutes from three sessions, `seven_day.used_percentage` stayed
at `45`. The field is a whole percentage of the weekly budget, so it moves
only after a full point of weekly usage; a single short session does not
move it, and a per-session delta is not readable from it.

Side findings: a `--bg` session runs in daemon-spawned worker processes whose
command lines never show `--dangerously-skip-permissions`, which H10's Verify
relies on (see Amendments), and the statusline stops when the session goes
idle.

Run on 2026-12-13 (host clock `Sun Dec 13 22:38:44 CET 2026` during the
first session), host `<host>`, macOS 27.2.1, Claude Code
`2.1.326 (Claude Code)`, as OS users `<agent-user>` and `<dev-user>`.

## Items

Probe: `probes/s5/statusline.sh` appends one JSON
line per call (epoch, top-level keys, `rate_limits`) to `statusline.log`
beside it. It is configured only through the throwaway settings file
`probes/s5/settings-statusline.json`
(`statusLine` with `refreshInterval: 5`), passed by `--settings`;
`~/.claude/settings.json` was not edited. `probes/s5/run-bg.sh`
starts `claude --bg --dangerously-skip-permissions --settings <dir>/settings.json`
with the prompt `probes/s5/prompt-bg.txt` (ten
rounds of `sleep 20; date`). `probes/s5/analyze.py`
summarises a log.

| # | Item | Result | Command | Output |
|---|---|---|---|---|
| 1 | The statusline JSON in a `--bg` session holds `rate_limits.five_hour` | fail | as `<agent-user>`: `sh run-bg.sh /Volumes/data/work/<agent-user>/s5probe token`; then `/usr/bin/python3 analyze.py statusline.log` | `backgrounded · 1748244d`, `exit 0`; `readings 75 span_s 255.3 first 22:38:25 last 22:42:40`, `with five_hour 0`, `rate_limit keys ['seven_day']` |
| 2 | The statusline JSON in a `--bg` session holds `rate_limits.seven_day` | pass | same run | `with seven_day 74`; a reading: `"rate_limits": {"seven_day": {"used_percentage": 45, "resets_at": 1797426000}}` (`resets_at` is Wed Dec 16 14:00:00 CET 2026) |
| 3 | Consecutive readings give usable deltas | untested | same run, and the `<dev-user>` runs below | `distinct rate_limits ['null', '{"seven_day": {"resets_at": 1797426000, "used_percentage": 45}}']` in every log: no two readings with `rate_limits` differ |

Verdict: refuted

Item 3 is untested rather than failed: no reading differed, but the run was
too short to move a whole-percent weekly figure. The first reading of each
session has no `rate_limits` key at all (the `null` above): it comes before
the first API response.

### Comparison runs as <dev-user>

`<dev-user>` is logged in with `/login`; H4 requires the same subscription account.

| Run | Command | Output of `analyze.py` |
|---|---|---|
| `--bg` as `<dev-user>` | `sh run-bg.sh /Volumes/data/work/<dev-user>/s5probe` (no token, saved login) | `readings 44 span_s 125.3`, `with five_hour 0`, `with seven_day 43`, same two distinct values; gaps between readings 0.3 to 5.0 s |
| Foreground as `<dev-user>` | `probes/s5/run-fg.sh`: interactive `claude --dangerously-skip-permissions --settings settings-fg.json` in tmux, one prompt `Run in Bash: sleep 15; date. Then reply DONE.` | `readings 14 span_s 35.3`, `with five_hour 0`, `with seven_day 13`, same two distinct values |

### Supporting observations

- The `--bg` session as `<agent-user>` authenticated with `CLAUDE_CODE_OAUTH_TOKEN`
  alone; `<agent-user>` has no saved login. The binary holds the message
  "CLAUDE_CODE_OAUTH_TOKEN wouldn't reach a background session, which would
  use another sign-in, such as your saved login", but here the token reached
  the session: the daemon was started on demand by this `claude --bg`
  (`claude daemon status`: `origin:  transient`, "started on-demand by `claude --bg` (pid 2716)") and the
  session ran. A daemon started without the token was not tested.
- The binary's statusline schema:
  `rate_limits:u({five_hour:Bs().nullable().optional(),seven_day:Bs().nullable().optional(),seven_day_oauth_apps:...,seven_day_opus:...,seven_day_sonnet:...`,
  and `rate_limits_available` is described as "False when plan rate limits do
  not apply (API key, Bedrock, Vertex, or missing profile scope)".
- The statusline stops when the session finishes: the `<agent-user>` log's last
  reading is 22:42:40, when `claude agents --json` turned to
  `"status": "idle", "state": "done"`. A reader that wants readings between
  tasks needs a working session.
- `claude daemon --help` at this version says service install is disabled
  and the daemon "runs on demand and exits once no client is connected and no
  background session is running".

## H10 Verify

Run as `<dev-user>` from a second SSH session by
`probes/s5/h10-verify.sh`, while the `<agent-user>` and
`<dev-user>` `--bg` sessions both worked (command lines cut at 150 characters):

```text
Sun Dec 13 22:42:05 CET 2026
--- claude processes (user, pid, command head)
<agent-user>             2721 /opt/homebrew/Caskroom/claude-code/2.1.326/claude daemon run --origin transient --spawned-by {"label":"claude --bg","cwd":"/Vol
<agent-user>             2726 claude bg-pty-host --bg-pty-host /tmp/cc-daemon-<uid>/389e34cf/spare/dea20016.pty.sock 200 50 -- /opt/homebrew/Caskroom/claude-co
<agent-user>             2734 claude bg-pty-host --bg-pty-host /tmp/cc-daemon-<uid>/389e34cf/spare/2c1c9795.pty.sock 200 50 -- /opt/homebrew/Caskroom/claude-co
<agent-user>             2740 claude bg-spare --bg-spare /tmp/cc-daemon-<uid>/389e34cf/spare/2c1c9795.claim.sock
<agent-user>             2861 zsh -c until claude agents --json 2>/dev/null | grep -q "\"state\":\"idle\"\|\"status\":\"idle\"\|\"status\":\"done\"\|\"state\
<dev-user>               3357 /opt/homebrew/Caskroom/claude-code/2.1.326/claude daemon run --origin transient --spawned-by {"label":"claude --bg","cwd":"/Vol
<dev-user>               3364 claude bg-pty-host --bg-pty-host /tmp/cc-daemon-<uid>/237a0960/spare/84965634.pty.sock 200 50 -- /opt/homebrew/Caskroom/claude-co
<dev-user>               3375 claude bg-pty-host --bg-pty-host /tmp/cc-daemon-<uid>/237a0960/spare/cf8bb922.pty.sock 200 50 -- /opt/homebrew/Caskroom/claude-co
<dev-user>               3382 claude bg-spare --bg-spare /tmp/cc-daemon-<uid>/237a0960/spare/cf8bb922.claim.sock
<dev-user>               3777 /bin/zsh -c source /Volumes/data/home/<dev-user>/.claude/shell-snapshots/snapshot-zsh-1797198046682-msour3.sh 2>/dev/null || true && \
<agent-user>             3821 /bin/zsh -c source /Volumes/data/home/<agent-user>/.claude/shell-snapshots/snapshot-zsh-1797197907169-f6a5ci.sh 2>/dev/null || true &&
<agent-user>             2729 claude bg-spare --bg-spare /tmp/cc-daemon-<uid>/389e34cf/spare/dea20016.claim.sock
<dev-user>               3367 claude bg-spare --bg-spare /tmp/cc-daemon-<uid>/237a0960/spare/84965634.claim.sock
--- users with --dangerously-skip-permissions
--- claude without the flag for <agent-user> and <board-user>
2721 /opt/homebrew/Caskroom/claude-code/2.1.326/claude daemon run --origin transient --spawned-by {"label":"claude --bg","cwd":"/Volumes/data/work/<...>
2726 claude bg-pty-host --bg-pty-host /tmp/cc-daemon-<uid>/389e34cf/spare/dea20016.pty.sock 200 50 -- /opt/homebrew/Caskroom/claude-code/2.1.326/claude 
2729 claude bg-spare --bg-spare /tmp/cc-daemon-<uid>/389e34cf/spare/dea20016.claim.sock
2734 claude bg-pty-host --bg-pty-host /tmp/cc-daemon-<uid>/389e34cf/spare/2c1c9795.pty.sock 200 50 -- /opt/homebrew/Caskroom/claude-code/2.1.326/claude 
2740 claude bg-spare --bg-spare /tmp/cc-daemon-<uid>/389e34cf/spare/2c1c9795.claim.sock
2861 zsh -c until claude agents --json 2>/dev/null | grep -q "\"state\":\"idle\"\|\"status\":\"idle\"\|\"status\":\"done\"\|\"state\":\"done\"" ; do s
3821 /bin/zsh -c source /Volumes/data/home/<agent-user>/.claude/shell-snapshots/snapshot-zsh-1797197907169-f6a5ci.sh 2>/dev/null || true && \builtin setopt N
--- end
```

Reading: both `--bg` sessions ran in bypass mode (started with
`--dangerously-skip-permissions`, and the Bash rounds ran without a prompt),
yet the second block (H10's first line) is empty and the third (H10's
second line) lists them: no worker process
carries the flag on its command line. How the mode reaches the worker was not
examined. The third
block also lists Bash children whose command line contains `.claude/`
(`pgrep -f claude` matches the path) and the spike's own polling loop
(pid 2861). As written, H10's Verify cannot tell a bypass `--bg` session from
one without the flag; see Amendments.

One short session ran as `<agent-user>` without the flag: an interactive `claude`
in tmux in `/Volumes/data/work/<agent-user>/s5probe`, started at about 22:37 only to
accept the folder-trust dialog (`--bg` refused with "Workspace not trusted.
Run `claude` in /Volumes/data/work/<agent-user>/s5probe once and accept the trust
prompt, then retry."). No prompt was sent and it was killed after about 10
seconds. The same step as `<dev-user>` used the flag.

The third H10 line needs root. It did not run during S5; it ran on
2026-12-22, during S6 (setup.md step S6.5.2), as `<dev-user>` with `sudo`:

```sh
sudo grep -l bypassPermissions /Users/<admin-user>/.claude/settings.json /var/root/.claude/settings.json 2>/dev/null
```

Output: nothing; `probes/out/s6.5.2.txt` is empty.
Neither settings file names `bypassPermissions`.

## Method

- Probe trees: `/Volumes/data/work/<agent-user>/s5probe` and
  `/Volumes/data/work/<dev-user>/s5probe`.
- `<dev-user>`'s interactive trust step accepted the folder-trust and
  bypass-permissions dialogs; Claude Code records those in `<dev-user>`'s
  `~/.claude.json`.
- The logs were searched with `grep -c` for the OAuth token prefix: 0 in each of the three. They
  hold session ids and paths, so they are not committed; the figures above
  come from `analyze.py`.

## Cleanup

Sessions and daemons stopped, as each user:

```text
$ ssh <dev-user>@<host> 'claude stop 63effe22; ...; claude daemon stop --any; sleep 3; pgrep -lfu <dev-user> claude'
stopped 63effe22
no daemon running
$ ssh <agent-user>@<host> 'claude stop 1748244d; ...; claude daemon stop --any; sleep 3; pgrep -lfu <agent-user> claude'
stopped 1748244d
no daemon running
```

`claude daemon stop` alone answered "no background service is installed, but
a daemon is running (pid=2721, origin=transient). Run `claude daemon stop
--any` to stop it."; `--any` stopped it. Probe trees and their transcripts
removed, nothing left running:

```text
$ ssh <agent-user>@<host> 'rm -rf /Volumes/data/work/<agent-user>/s4probe /Volumes/data/work/<agent-user>/s5probe ~/.claude/projects/-Volumes-data-work-<agent-user>-s4probe ~/.claude/projects/-Volumes-data-work-<agent-user>-s5probe; ls -A /Volumes/data/work/<agent-user>; ls -d ~/.claude/projects/*probe*; pgrep -lu <agent-user> claude; echo "pgrep exit $?"; tmux ls'
zsh:1: no matches found: /Volumes/data/home/<agent-user>/.claude/projects/*probe*
pgrep exit 1
no server running on /private/tmp/tmux-<uid>/default
$ ssh <dev-user>@<host> 'rm -rf /Volumes/data/work/<dev-user>/s5probe ~/.claude/projects/-Volumes-data-work-<dev-user>-s5probe /tmp/h10-verify.sh; ls -A /Volumes/data/work/<dev-user>; ls -d ~/.claude/projects/*probe*; pgrep -lu <dev-user> claude; echo "pgrep exit $?"; tmux ls'
zsh:1: no matches found: /Volumes/data/home/<dev-user>/.claude/projects/*probe*
pgrep exit 1
no server running on /private/tmp/tmux-<uid>/default
```

## Amendments

- H10 (Permission prompts skipped, OS users as the boundary), Verify: the
  first Verify line (`ps -axo user=,command= | grep --
  '--dangerously-skip-permissions' ...`) and the second (`pgrep -lfu "$u"
  claude | grep -v -- --dangerously-skip-permissions`) read the permission
  mode from process command lines, which a `--bg` session does not show. The
  third line, the `sudo grep -l bypassPermissions` over settings files, reads
  no process and is unaffected. Its workers (`claude daemon
  run`, `claude bg-pty-host`, `claude bg-spare`) carry no
  `--dangerously-skip-permissions`, and `pgrep -f claude` also matches Bash
  children through `.claude/` in their paths. Change: state under Verify that
  the first two lines cover only sessions started in the foreground, have
  the second line skip processes whose command is `claude daemon run`, `claude
  bg-pty-host` or `claude bg-spare` or that are not the `claude` executable,
  and add a check of background sessions' permission mode once a source for it
  is found (`claude agents --json` showed none of the fields `id`, `cwd`,
  `kind`, `name`, `status`, `state`, `pid`, `sessionId`, `startedAt` naming
  it). No replacement command was run in this spike.
