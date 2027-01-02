# S4: session token inheritance on <host> (epic premise P5)

> Scrubbed copy of a private spike report. Instance values are placeholders, and the `probes/` files and setup steps it cites stay private.

## Conclusion

P5 is refuted on <host> with Claude Code 2.1.326. A subagent of a session
started with `CLAUDE_CODE_OAUTH_TOKEN` in its environment works, because it
runs inside the same process. A Bash child does not see the variable: Claude
Code removes it from the child's environment while passing other variables
through, so a nested `claude -p` from Bash fails with "Not logged in". Agent
teams cannot be turned on at this version: with
`CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1`, in both `-p` and interactive mode,
`TeamCreate` and `TeamDelete` are not offered, so no teammate starts.

Consequence for the factory: anything an agent runs from Bash that needs the
subscription (a nested `claude`, a script calling the API) must read the token
from `~/secrets/claude-oauth-token` itself. Delegation inside one session works
through the Agent tool, including named background agents with `SendMessage`.

Run on 2026-12-13 (host clock `Sun Dec 13 22:28:43 CET 2026`), host
`<host>`, macOS 27.2.1, Claude Code `2.1.326 (Claude Code)` at
`/opt/homebrew/Caskroom/claude-code/2.1.326/claude`, model
`claude-sonnet-5-5`, as OS user `<agent-user>`. `<agent-user>` has no saved login, so the
environment token is the session's only credential.

## Items

Every session was started by `probes/s4/run.sh`, which sets
`CLAUDE_CODE_OAUTH_TOKEN="$(cat ~/secrets/claude-oauth-token)"` and runs
`claude -p --dangerously-skip-permissions --output-format stream-json
--verbose` with the prompt on stdin, in `/Volumes/data/work/<agent-user>/s4probe`.
Outputs below are tool results extracted from the stream with
`probes/s4/show.py`.

| # | Item | Result | Command | Output |
|---|---|---|---|---|
| 1 | A subagent (Agent tool) of a session started with the token works | pass | `sh run.sh prompt-subagent-bash.txt sub` (`prompt`) | `tool_use Agent {"subagent_type": "general-purpose", ...}`; the subagent's own Bash call ran and it replied `SUBAGENT_DONE SUB_TOKEN_UNSET`; result `success`, `is_error` false, 6215 ms; `sub.err`: `exit 0` |
| 2 | A Bash child of that session sees the token variable | fail | `PROBE_MARKER=1 sh run.sh prompt-bash-env.txt envA` (`prompt`) | `TOKEN_UNSET` / `MARKER_SET`; variable names in the child: `CLAUDE_CODE_CHILD_SESSION CLAUDE_CODE_ENTRYPOINT CLAUDE_CODE_EXECPATH CLAUDE_CODE_MESSAGING_SOCKET CLAUDE_CODE_MESSAGING_TOKEN CLAUDE_CODE_SESSION_ATTENDED CLAUDE_CODE_SESSION_ID CLAUDE_EFFORT CLAUDE_PID CLAUDECODE PROBE_MARKER`; nested `claude -p 'Reply with exactly NESTED_OK'`: `Not logged in · Please run /login` |
| 3 | Agent-team teammates start and work | fail | `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1 sh run.sh prompt-team2.txt team2 --teammate-mode in-process` (`prompt`); the same prompt typed into an interactive session started by `probes/s4/team-tmux.sh` in tmux | ToolSearch `team` returned `SendMessage`, `TaskStop`; `select:TeamCreate,TeamDelete` returned `No matching deferred tools found`, in `-p` and interactive alike. Adding `--settings` `settings-teams.json` changed nothing (run `team3`); `--agent-teams` gives `error: unknown option '--agent-teams'` |

Verdict: refuted

### Notes on the items

- Item 1: the subagent's own Bash check printed `SUB_TOKEN_UNSET`, the same
  stripping as item 2. The subagent works because it shares the parent
  process and its credential, not because it inherits the variable.
- Item 2: a second run with `CLAUDE_CODE_SUBPROCESS_ENV_SCRUB=0` (run `envB`)
  gave the same `TOKEN_UNSET` and the same nested `Not logged in`. The removal
  is specific to the token: `PROBE_MARKER`, set the same way, reaches the
  child.
- Item 3: the binary gates teams on the variable and on a server-side feature
  flag. The gate, read from the binary with a byte search:
  `function Bs(){if(!s.CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS&&!t())return!1;if(!b("tengu_amber_flint",!0))return!1;return!0}`,
  where `t()` checks `process.argv.includes("--agent-teams")`. With the
  variable set and the tools still absent, the flag is the likely cause; that
  is inferred, not observed. `TeamCreate` and `TeamDelete` also appear in a
  set beside legacy names (`TaskOutput`, `BashOutput`, `AgentOutputTool`).
- Item 3, side result: in run `team`, asked for a team, the model started a
  named background agent instead (`tool_use Agent {"name": "probe", ...}`,
  `task_started ... "is_backgrounded": true`). It ran and returned
  `TEAMMATE_TOKEN_UNSET`. This is the Agent tool of item 1, not a teammate.

## H10 Verify

Run as `<dev-user>` from a second SSH session while the spike's sessions ran,
by `probes/s4/h10-verify.sh`. During the interactive
session of item 3:

```text
Sun Dec 13 22:36:50 CET 2026
--- claude processes (user, pid, command head)
<agent-user>             2379 claude --dangerously-skip-permissions --teammate-mode in-process
--- users with --dangerously-skip-permissions
<agent-user>
--- claude without the flag for <agent-user> and <board-user>
--- end
```

During the `-p` run `team2` (22:34:43) the second block printed `<agent-user>` and
the third block printed nothing. The `-p` runs before that put the prompt in
the command line; a prompt containing the word `grep` then hid the process
from the `grep -v grep` filter, so `run.sh` passes the
prompt on stdin.

Every S4 session ran with the flag, as `<agent-user>`.

The third H10 line needs root. It did not run during S4; it ran on
2026-12-22, during S6 (setup.md step S6.5.2), as `<dev-user>` with `sudo`:

```sh
sudo grep -l bypassPermissions /Users/<admin-user>/.claude/settings.json /var/root/.claude/settings.json 2>/dev/null
```

Output: nothing; `probes/out/s6.5.2.txt` is empty.
Neither settings file names `bypassPermissions`.

## Method

- Probe tree: `/Volumes/data/work/<agent-user>/s4probe`, owned by `<agent-user>`.
- The interactive session of item 3 accepted the theme, folder-trust and
  bypass-permissions dialogs once; Claude Code records those in `<agent-user>`'s
  `~/.claude.json`. `~/.claude/settings.json` was not changed.
- No step printed, copied or stored the token's value. `run.sh` puts the
  token into the session's environment from the file; the prompts test it
  only as set or unset (`[ -n "$CLAUDE_CODE_OAUTH_TOKEN" ]`) and list
  variable names with `env | cut -d= -f1`. Every prompt opens with "Never
  print the value of any environment variable."
- Captured streams were searched with `grep -c` for the OAuth token prefix on each `.jsonl`
  file: every count was 0. Raw streams are not committed; the outputs above
  are quoted from them.

## Cleanup

S4 and S5 were cleaned up together at the end, as `<agent-user>` (S5 also used
`<dev-user>`). The probe trees and the transcripts Claude Code wrote for them were
removed; no `claude` process or tmux server of `<agent-user>` was left:

```text
$ ssh <agent-user>@<host> 'rm -rf /Volumes/data/work/<agent-user>/s4probe /Volumes/data/work/<agent-user>/s5probe ~/.claude/projects/-Volumes-data-work-<agent-user>-s4probe ~/.claude/projects/-Volumes-data-work-<agent-user>-s5probe; ls -A /Volumes/data/work/<agent-user>; ls -d ~/.claude/projects/*probe*; pgrep -lu <agent-user> claude; echo "pgrep exit $?"; tmux ls'
zsh:1: no matches found: /Volumes/data/home/<agent-user>/.claude/projects/*probe*
pgrep exit 1
no server running on /private/tmp/tmux-<uid>/default
```

`ls -A /Volumes/data/work/<agent-user>` printed nothing: the tree is empty again.

## Amendments

- H25 (Services read credentials from secret files): add the bullet "Claude
  Code (2.1.326) removes `CLAUDE_CODE_OAUTH_TOKEN` from the environment of the
  Bash commands it runs, so a command an agent runs that needs the token
  (a nested `claude`, an API call) reads it from `~/secrets/claude-oauth-token`
  itself, never from the parent session's environment."
