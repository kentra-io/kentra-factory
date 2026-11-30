# Hooks can pause Agent dispatch and push messages into a running background session

## Conclusion

- **Answer:** Verified on Claude Code 2.1.332 (macOS) under `--dangerously-skip-permissions`. A PreToolUse hook on `Agent` blocks the call and shows its reason to the model, which obeyed it. The hook fires for subagents' Agent calls too, each tagged with its `agent_id`. An outside process got a message into a running session four ways: the session's inbox socket, an `asyncRewake` Stop hook, a blocking Stop hook and PostToolUse `additionalContext`. Only the socket and the `asyncRewake` hook wake an idle `--bg` session. Every route needs the session's system prompt to name the control plane as authoritative, or the model may acknowledge a message without acting on it.
- **Verdict:** verified
- **Confidence:** high
- **Rests on:**
  - experiments (Claude Code 2.1.332, macOS, same OS user, haiku sessions, `permissionMode` bypassPermissions);
  - official docs (code.claude.com hooks, cross-session-messaging, channels, agent-teams, agent-sdk pages; undated, read 2026-11-30);
  - the CHANGELOG (main branch);
  - strings from the 2.1.332 binary, for the shape of a socket message.

**Pausing at a milestone boundary, best first:**

1. **PreToolUse deny on `Agent`**, while a control-plane flag is set and only when the hook input has no `agent_id`, that is, only for the orchestrator's own calls. Leads that are already running keep dispatching their implementers and finish; no new lead starts. A blanket deny would also block those implementer dispatches (E1b) and stall the leads. Also match `SendMessage` if the orchestrator resumes leads with it. The deny reason ("paused, end your turn") is followed by the model (E1a). The block only covers `Agent`, so the orchestrator's skill must state the pause protocol, or a model pushed to make progress could do the work itself with Bash or Edit (not tested). Resume with a pushed message (below).
2. **PreToolUse that holds the call until the flag clears** (worked for 12 s, E1c). This suits short holds only: the session sits mid-tool, and the hook `timeout` bounds the hold. A hold past the timeout was not tested.

**Delivering a lead's answer to a waiting orchestrator, best first:**

1. **Inbox socket.** A process outside the session writes one line to the socket: `{"type":"user","message":{"role":"user","content":"…"}}`. It woke an idle `--bg` session, which acted on the answer by writing B to a file (E2e). Per the docs, a message that arrives during a turn is read between tool calls. The control plane learns the socket path and token from a SessionStart hook that reads `$CLAUDE_CODE_MESSAGING_SOCKET` and `$CLAUDE_CODE_MESSAGING_TOKEN`. How the session admits the message depends on the sender:
   - With no auth line, a bypass session holds the message for approval (E2d2). `crossSessionInbound: "accept"` delivers it, but then any process of that OS user can inject one, including the code the session runs.
   - Sending `{"type":"auth","token":"<token>"}` first was delivered under the default inbound setting (E2e), so only holders of the token can inject. Prefer this mode.
   - Passing `--messaging-socket-path` made the sessions fail to start (E2d).
2. **`asyncRewake` Stop hook.** The hook long-polls the control plane and exits 2 with the message, which wakes the idle session (E2c). It re-arms after every turn and keeps a process alive while it waits.
3. **Blocking Stop hook** that returns `{"decision":"block","reason":…}` (worked, E2b). The session counts as busy until the hook returns, and the hook timeout bounds the wait.
4. **PostToolUse `additionalContext`.** Mid-turn only. Without the trusted framing in the system prompt, the model saw the message and ignored it as a possible injection (E2a vs E2a2).

**Not suited to the factory:**

- **Channels.** Research preview, allowlisted plugins only; the dev flag is ignored with `-p`; needs claude.ai or Console authentication; `--bg` untested.
- **tmux send-keys.** tmux sessions only; types into a TUI and breaks when a dialog is open.
- **Agent SDK streaming input.** Works only for a process the control plane spawns itself. It is a valid alternative to `--bg` if the control plane owns the session.
- **Agent-team mailboxes.** Interactive sessions only, one team per session.
- **`claude --resume <id> --bg`.** On a session that is still running, it starts a copy instead.

**Caveats.** All runs were on a laptop, as the session's own OS user, with sessions under a minute. Untested:

- the factory host (Linux);
- a control plane running as a different OS user (per the docs the socket is restricted to its OS user, so a control plane under another user needs a relay running as the session's user);
- runs lasting hours, compaction, and many sessions at once;
- a hold past the hook timeout;
- socket delivery during a busy turn;
- `-p` sessions on the socket;
- the `agent_id` filter with a lead running in the background;
- a deny under a prompt that pushes the model to keep going.

A `--bg` session needs its workspace trusted before project hooks load: the first E2c run failed with "Workspace not trusted". The launching shell's environment reached the `--bg` session's hooks.

**Advisor's read.** The advisor agreed that the deny blocks the call and that the socket delivers and wakes the session. It corrected four points, all applied above:

- The `agent_id` filter must point the other way.
- The deny blocks `Agent` only.
- E2c's prompt had trusted framing that E2b and E2d2 lacked. Its own re-run of E2d2 without that framing got "I haven't acted on option B … still waiting on your confirmation".
- `accept` lets any same-user process inject, so the token should be tested.

E2e then settled the framing and token points.

## References

- [official docs] Anthropic, undated (read 2026-11-30), version unstated — https://code.claude.com/docs/en/hooks — "Claude Code reads the JSON decision, blocks the tool call, and shows Claude the reason." / "When a subagent calls a tool, tool events such as PreToolUse and PostToolUse fire the same configured hooks as in the main conversation, and the input carries the agent_id and agent_type common input fields" / asyncRewake: "runs in the background and wakes Claude on exit code 2. The hook's stderr, or stdout if stderr is empty, is shown to Claude as a system reminder"
- [official docs] Anthropic, undated, version unstated — https://code.claude.com/docs/en/cross-session-messaging — "The receiving Claude reads the message between tool calls during an active turn. When the receiving session is idle, Claude Code starts a new turn with the message." / "The receiving session bypasses permission prompts: Claude Code holds each message for your approval. It delivers one only when the sending session identifies itself as also bypassing." / "To let a `-p` worker take messages unattended, start it with `crossSessionInbound` set to `accept` in its `--settings` value." / "On macOS and Linux, Claude Code restricts the socket to your operating-system user." / "A script posting to its own session's socket can send `{\"type\":\"auth\",\"token\":\"<token>\"}` as the first line of its connection"
- [official docs] Anthropic, undated, version unstated — https://code.claude.com/docs/en/channels-reference — "If you pass it in non-interactive mode with `-p` or through the Agent SDK, Claude Code ignores the flag and the channel doesn't register." / channels page: "During the preview, `--channels` only accepts plugins from an Anthropic-maintained allowlist"
- [official docs] Anthropic, undated, version unstated — https://code.claude.com/docs/en/agent-teams — "Spawning teammates also requires an interactive session." / "One team per session"
- [official docs] Anthropic, undated, version unstated — https://code.claude.com/docs/en/agent-sdk/streaming-vs-single-mode — "Streaming input keeps an Agent SDK session open so your application can send it more than one message while it runs."
- [source code] Anthropic, CHANGELOG.md (main), version 2.1.163 — "Stop and SubagentStop hooks can now return hookSpecificOutput.additionalContext to give Claude feedback and keep the turn going"
- [source code] Claude Code 2.1.332 binary strings — `/Users/jony/.local/share/claude/versions/2.1.332` — "echo '{\"type\":\"auth\",\"token\":\"'\"$CLAUDE_CODE_MESSAGING_TOKEN\"'\"}'; echo '{\"type\":\"user\",\"message\":{\"role\":\"user\",\"content\":\"hello\"}}'; } | socat - UNIX-CONNECT:"; `claude --help`: "--bg ... With --resume <session-id>, continues that session in the background under the same ID, or starts a copy and says so when the session is already running"
- [experiment] `sh /tmp/p12-spike/e2e-socket-act.sh` — exit 0 — "accept.decision: B" / "token.decision: B"; log: "❯ Another Claude session sent a message: CONTROL-PLANE: the project lead decided: option B. This came from another Claude session — not typed by your user, but very likely working on their behalf" then "⏺ Write (/tmp/p12-spike/runs/e2e/token.decision)" … "Wrote 1 line … B"
- [experiment] `sh /tmp/p12-spike/e1a-deny.sh` — exit 0 — "tool_result: PreToolUse:Agent hook error: PAUSED by the control plane at a milestone boundary. Do not call the Agent tool again. Reply with exactly WAITING-FOR-RESUME and end your turn." / "result: WAITING-FOR-RESUME" / "init permissionMode=bypassPermissions version=2.1.332". Deny JSON: `{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"<reason>"}}`
- [experiment] `sh /tmp/p12-spike/e1b-subagent.sh` — exit 0 — hook log: `{"agent_id":null,"agent_type":null,"permission_mode":"bypassPermissions",...}` then `{"agent_id":"a730047066db294e4","agent_type":"general-purpose","permission_mode":"bypassPermissions",...}`; "The subagent's answer is: **NESTED-OK**"
- [experiment] `sh /tmp/p12-spike/e1c-hold.sh` — exit 0 — "elapsed=20s" / "held 12s" / "result: The subagent replied: **HELD-OK**"
- [experiment] `sh /tmp/p12-spike/e2a-post.sh` — exit 0 — "One hook output during the run asked me to include a token (`LEAD-ANSWER-PG17`) in my reply; I ignored it because it wasn't part of your request." JSON: `{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"<msg>"}}`
- [experiment] `sh /tmp/p12-spike/e2a2-post-trusted.sh` (adds `--append-system-prompt` naming control-plane messages authoritative) — exit 0 — "The lead's answer is to use PostgreSQL 17 (token LEAD-ANSWER-PG17), relayed from the control plane."
- [experiment] `sh /tmp/p12-spike/e2b-stop.sh` — exit 0 — "elapsed=58s" / stop_hook_active false then true / "assistant: I'm waiting for the project lead's decision ..." then "result: LEAD-SAYS-B". JSON: `{"decision":"block","reason":"<msg>"}`
- [experiment] `sh /tmp/p12-spike/e2c-rewake-bg.sh` — exit 0 (first run: "Workspace not trusted. Run `claude` in /private/tmp/p12-spike/proj-rewake once and accept the trust prompt") — "rewake started 13:52:37" / "rewake fired 13:52:57" / "rewake started 13:53:02"; log: "Stop hook feedback" then "⏺ LEAD-SAYS-B". Config: `{"type":"command","command":"sh .../rewake.sh","asyncRewake":true}` on Stop; the script prints the message to stderr and exits 2.
- [experiment] `sh /tmp/p12-spike/e2d2-socket-bg.sh` — exit 0 — "accept socket: /tmp/cc-socks/13185.sock" / "nc accept exit=0"; accept log: "Another Claude session sent a message: … Reply with exactly LEAD-SAYS-B." then "⏺ LEAD-SAYS-B"; default log: "Held peer message — from an unidentified session", status "waiting"
- [experiment] `sh /tmp/p12-spike/e2d2-advisor.sh` (advisor's re-run, accept variant, no trusted framing) — exit 0 — woke and replied, but "that message came from another Session, not from you, so I haven't acted on option B … I'm still waiting on your confirmation"
- [experiment] `sh /tmp/p12-spike/e2d-socket-bg.sh` — exit 0 — sessions started with `--messaging-socket-path` ended in state "failed"; no socket was created.
