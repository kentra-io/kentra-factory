# Factory host specification

The requirements for the host that runs kentra-factory. A host conforms when
every requirement that is not planned or retired is met, and its private
conformance file says how.

## Conventions

- Each requirement has a stable ID, `H<n>`. IDs are never renumbered. A
  retired requirement keeps its heading and says `Status: retired`. A
  requirement not yet in force says `Status: planned`.
- Statements are testable. `Verify` lists the commands that prove them; run
  them on the host unless a line says otherwise.
- Placeholders stand for instance values, which live only in the instance's
  private conformance file:

| Placeholder | Meaning |
|---|---|
| `<host>` | The host's Tailscale and local hostname |
| `<admin-user>` | The admin user |
| `<dev-user>` | The owner's interactive user |
| `<agent-user>` | The user that runs the agents' project work |
| `<board-user>` | The user that runs the board |
| `<control-user>` | The user that runs the control plane |
| `<data-volume>` | The name of the encrypted APFS data volume |
| `<volume-uuid>` | That volume's APFS volume UUID |
| `<label-prefix>` | The launchd label prefix of every factory service, for example `org.example.factory` |
| `<port>` | The control plane's loopback port, if it has one |
| `<db-path>` | The control plane's database file |
| `<host-tag>` | The Tailscale tag of the host node, for example `tag:factory-host` |
| `<laptop>` | The Tailscale name of the owner's laptop |
| `<socket-args>` | The arguments with which the control plane's build binds the console to `<socket-path>` |
| `<owner-login>` | The owner's Tailscale login |
| `<tailnet>` | The tailnet's MagicDNS suffix |
| `<workspace-path>` | The one host path mounted into the container VM, on the data volume |
| `<research-user>`, `<eval-user>` | The planned users of H33 and H34 |

`$DATA` below means `/Volumes/<data-volume>`. `<socket-path>` means
`$DATA/home/<control-user>/run/console.sock`. `<colima-home>` means
`$DATA/home/<control-user>/colima`.

A `Verify` heading says when the volume must be unlocked or locked; checks
that read homes on `$DATA` need it unlocked.

## Machine and power

### H1. Dedicated Apple silicon Mac

- The host is a Mac with Apple silicon running macOS 27 or later.
- It runs the factory and nothing else: no other person's account, no
  unrelated services.

Why: the requirements and checks are written and tested for this platform.

Verify:

```sh
uname -m                # arm64
sw_vers -productVersion # 27 or later
dscl . -list /Users UniqueID | awk '$2 >= 500'  # only the users of H5 to H8 and H36 (and H33, H34 once in force)
ls /Library/LaunchDaemons /Library/LaunchAgents   # only factory, Tailscale and the jobs listed in the conformance file
```

### H2. Always on

- The host never sleeps.
- It starts again by itself after a power failure.
- It wakes for network access.

Why: agents run while the owner is away, and a power cut must not need a
person at the machine.

Verify:

```sh
pmset -g | grep -E '^ (sleep|autorestart|womp) '  # sleep 0, autorestart 1, womp 1
```

### H3. No Apple ID

- No user on the host is signed in to an Apple ID.
- Find My is off, so Activation Lock is disabled.

Why: iCloud Keychain would sync the owner's passwords onto the agent machine.

Verify:

```sh
for u in <admin-user> <dev-user> <agent-user> <board-user> <control-user>; do
  sudo -H -u "$u" defaults read MobileMeAccounts Accounts 2>/dev/null || echo "$u: none"
done   # every user prints "none" or an empty list
system_profiler SPHardwareDataType | grep 'Activation Lock'  # Disabled
```

### H4. One Claude Code subscription

- Every Claude Code login on the host belongs to one subscription account.
- No Claude Code login or token exists for any other account.

Why: the factory's budgets read usage per account; a second account would
split the figures and the limits.

Verify (volume unlocked):

```sh
for u in <dev-user> <agent-user> <board-user>; do sudo -u "$u" -i claude auth status; done  # the same account for all
for u in <agent-user> <board-user>; do
  sudo -u "$u" -i sh -c 'CLAUDE_CODE_OAUTH_TOKEN=$(cat ~/secrets/claude-oauth-token) claude auth status'  # the same account
done
sudo grep -rl 'sk-ant-api' $DATA/home/*/secrets   # prints nothing: no API key of another account
```

## Users and boundaries

### H5. Admin user

- `<admin-user>` is the only member of the `admin` group.
- It is used for administration and for unlocking the data volume only.
- It never runs an agent, has no Claude Code login and holds no tokens.
- Its home is on the boot volume, mode 700.
- It owns `/opt/homebrew`.

Why: the admin user can become root, so nothing an agent controls may run as
it.

Verify:

```sh
dscl . -read /Groups/admin GroupMembership    # root and <admin-user> only
ls -ld /Users/<admin-user> /opt/homebrew       # drwx------ <admin-user>; /opt/homebrew owned by <admin-user>
ls -a /Users/<admin-user>/.claude /Users/<admin-user>/.config/gh 2>&1  # no such file, or no credential files
sudo -H -u <admin-user> /opt/homebrew/bin/claude auth status              # not logged in
security dump-keychain /Users/<admin-user>/Library/Keychains/login.keychain-db | grep -ciE 'claude|gh:|github'  # 0
sudo security dump-keychain /Library/Keychains/System.keychain | grep -ciE 'claude|gh:|github'                 # 0
```

### H6. Dev user

- `<dev-user>` is a standard user for the owner's interactive sessions.
- Its home is `$DATA/home/<dev-user>`, mode 700.

Why: the owner's credentials and sessions stay apart from the agents'.

Verify (volume unlocked):

```sh
dscl . -read /Users/<dev-user> NFSHomeDirectory  # $DATA/home/<dev-user>
dsmemberutil checkmembership -U <dev-user> -G admin  # user is not a member of the group
```

### H7. Agent user

- `<agent-user>` is a standard user that runs the project work: the project
  leads and the workers. It never runs the board (H36).
- Its home is `$DATA/home/<agent-user>`, mode 700.
- It cannot write to `/opt/homebrew`, `/Library/LaunchDaemons`,
  `/etc/sudoers.d`, `/usr/local/bin`, `/usr/local/libexec`, `unlock` or
  `start-factory-services`, and has no `sudo` rights.

Why: agents skip permission prompts, so the OS must stop them from changing
the tools, services and privileges of the host. An agent that could write
`unlock` would capture the passphrase.

Verify (volume unlocked):

```sh
dscl . -read /Users/<agent-user> NFSHomeDirectory     # $DATA/home/<agent-user>
dsmemberutil checkmembership -U <agent-user> -G admin # user is not a member of the group
for d in /opt/homebrew /Library/LaunchDaemons /etc/sudoers.d /usr/local/bin /usr/local/libexec \
         /usr/local/bin/unlock /usr/local/libexec/start-factory-services; do
  sudo -u <agent-user> test -w "$d" && echo "writable: $d"
done   # prints nothing
sudo -l -U <agent-user>   # not allowed to run sudo
```

### H36. Board user

- `<board-user>` is a standard user that runs the board: the CEO and the
  directors. Only it holds the board's control-plane credentials, which
  manage the system; `<agent-user>` holds only credentials scoped to project
  work.
- Its home is `$DATA/home/<board-user>`, mode 700.
- It has the same limits as `<agent-user>` in H7: no write access to the
  tools, services or privileges listed there, and no `sudo` rights.
- `<agent-user>` cannot read its files or the environment of its processes.
- No key that an agent uses is authorized for it (H17).

Why: the boundary between project work and managing the system is the
control plane's main security boundary, and the OS user is what holds it. On
macOS a process can read the environment of any other process of the same
user (`ps eww`), so a board credential held by `<agent-user>`, in a file or in
a session's environment, would be readable by every project agent.

Verify (volume unlocked, the last line while the board runs):

```sh
dscl . -read /Users/<board-user> NFSHomeDirectory     # $DATA/home/<board-user>
dsmemberutil checkmembership -U <board-user> -G admin # user is not a member of the group
for d in /opt/homebrew /Library/LaunchDaemons /etc/sudoers.d /usr/local/bin /usr/local/libexec \
         /usr/local/bin/unlock /usr/local/libexec/start-factory-services; do
  sudo -u <board-user> test -w "$d" && echo "writable: $d"
done   # prints nothing
sudo -l -U <board-user>   # not allowed to run sudo
sudo -u <agent-user> test -x $DATA/home/<board-user> && echo "agent can enter"  # prints nothing
sudo -u <agent-user> ps eww -U <board-user> | grep -c 'HOME='  # 0: no environment visible
```

### H8. Control-plane user

- `<control-user>` is a standard user that runs the control plane service and
  owns its database.
- Its home is `$DATA/home/<control-user>`, mode 700.
- It has no interactive login: shell `/usr/bin/false`, not allowed by SSH.

Why: agents must not be able to write the ledger or the budget thresholds that
govern them.

Verify:

```sh
dscl . -read /Users/<control-user> NFSHomeDirectory UserShell  # $DATA/home/<control-user>, /usr/bin/false
dsmemberutil checkmembership -U <control-user> -G admin        # user is not a member of the group
dseditgroup -o checkmember -m <control-user> com.apple.access_ssh  # no
```

### H9. Homes are private

- Every home is owned by its user and has mode 700.

Why: every standard user is in group `staff`, and the default home mode lets
`staff` read it.

Verify (volume unlocked):

```sh
stat -f '%Sp %Su %N' /Users/<admin-user> $DATA/home/*  # drwx------ and the matching user on every line
```

### H10. Permission prompts skipped, OS users as the boundary

- Every agent runs with `--dangerously-skip-permissions`, as `<agent-user>`
  or, for the board, `<board-user>`.
- Claude Code with that flag runs only as `<agent-user>`, `<board-user>` or
  `<dev-user>`,
  never as `<admin-user>`, `<control-user>` or root.

Why: with no prompts, the user an agent runs as is the only limit on what it
can touch. A separate user is not a strong sandbox: `/tmp`, the network and
world-readable files stay shared.

Verify, while agents run:

```sh
ps -axo user=,command= | grep -- '--dangerously-skip-permissions' | grep -v grep | awk '{print $1}' | sort -u
# only <agent-user>, <board-user> and <dev-user>
for u in <agent-user> <board-user>; do pgrep -lfu "$u" claude | grep -v -- --dangerously-skip-permissions; done  # prints nothing
sudo grep -l bypassPermissions /Users/<admin-user>/.claude/settings.json /var/root/.claude/settings.json 2>/dev/null  # prints nothing
```

### H11. Narrow sudo

- `/etc/sudoers.d` holds no rule that grants passwordless `sudo` for all
  commands.
- The only passwordless rule lets `<admin-user>` run
  `/usr/local/libexec/start-factory-services` with no arguments. That script
  is `root:wheel`, mode 755, and kickstarts every
  `/Library/LaunchDaemons/<label-prefix>.*.plist`.

Why: a broad passwordless rule turns any process of the admin user into root
without the owner. A rule with a wildcard lets the caller add arguments.

Verify:

```sh
sudo visudo -c
sudo grep -rh NOPASSWD /etc/sudoers.d  # exactly: <admin-user> ALL=(root) NOPASSWD: /usr/local/libexec/start-factory-services ""
stat -f '%Sp %Su:%Sg' /usr/local/libexec/start-factory-services  # -rwxr-xr-x root:wheel
```

## Encrypted data volume and unlock

### H12. Encrypted data volume

- One encrypted APFS volume, `<data-volume>`, holds the homes of
  `<dev-user>`, `<agent-user>`, `<board-user>` and `<control-user>`, every
  secret, and all
  agent configuration and state.
- Ownership is enabled on it.
- `$DATA` and `$DATA/home` are `root:wheel`, mode 755.

Why: the volume is the one place where credentials and state are encrypted
at rest. On an external drive the volume's encryption has no hardware
binding: the passphrase alone protects it.

Verify (volume unlocked):

```sh
diskutil apfs list | grep -A6 -E "Name: *<data-volume> " | grep FileVault  # Yes
diskutil info <volume-uuid> | grep -E 'Owners'                             # Enabled
ls -ld $DATA $DATA/home                                                    # root wheel, drwxr-xr-x
```

### H13. Locked at boot, passphrase never stored

- `<data-volume>` is locked after every boot until the owner unlocks it.
- Its passphrase is not stored on the host: not in a file, a script, an
  exported environment variable, the System keychain or any user's keychain.
- The passphrase is generated (as in setup.md, Prerequisites) and is not the
  password of any account.
- Nobody accepts the macOS "Remember this password in my keychain" option,
  and nobody logs in to the desktop while the volume is locked.
- Automatic login is off and `/etc/kcpassword` does not exist.

Why: a stored passphrase would unlock the volume for whoever holds the
machine. With FileVault off (H15) the account password hashes on the boot
volume can be read off the machine, so a passphrase equal to a password could
be attacked through the weaker of the two. Automatic login opens a desktop
session, which offers to remember the passphrase, and stores the login
password, lightly obfuscated, on the boot volume.

Verify, after `sudo shutdown -r now` and before unlocking:

```sh
diskutil apfs list | grep -A6 -E "Name: *<data-volume> " | grep -E 'Mount Point|FileVault'
# Not Mounted, Yes (Locked)
sudo security dump-keychain /Library/Keychains/System.keychain | grep -ci <volume-uuid>        # 0
security dump-keychain /Users/<admin-user>/Library/Keychains/login.keychain-db | grep -ci <volume-uuid>  # 0
sudo defaults read /Library/Preferences/com.apple.loginwindow autoLoginUser 2>&1  # does not exist
test ! -e /etc/kcpassword && echo ok                                              # ok
```

Then, after the unlock:

```sh
for kc in $DATA/home/*/Library/Keychains/*; do sudo security dump-keychain "$kc" 2>/dev/null | grep -ci <volume-uuid>; done  # 0 on every line
```

[manual] Confirm the passphrase was generated and is no account's password.

### H14. Unlock over SSH

- `<admin-user>` unlocks `<data-volume>` over SSH with `unlock`, with no
  desktop login and without `sudo` for the unlock itself.
- `unlock` is `/usr/local/bin/unlock`, `root:wheel`, mode 755. It reads the
  passphrase from the terminal with echo off and passes it on stdin to
  `diskutil apfs unlockVolume <volume-uuid> -stdinpassphrase`.
- When the volume is already unlocked it says so and does not prompt.
- After the unlock it starts every factory service (H23) through
  `sudo -n /usr/local/libexec/start-factory-services`, its only use of `sudo`.

Why: the host comes back unattended, and the one secret step happens over a
key-authenticated channel.

Verify, from the laptop after a restart:

```sh
ssh -t <admin-user>@<host> unlock   # Unlocked and mounted APFS Volume
ssh -t <admin-user>@<host> unlock   # <data-volume> is already unlocked
ssh <admin-user>@<host> "stat -f '%Sp %Su:%Sg' /usr/local/bin/unlock"  # -rwxr-xr-x root:wheel
ssh <admin-user>@<host> 'grep -n sudo /usr/local/bin/unlock'          # only the start-factory-services line
```

### H15. FileVault off on the boot volume

- FileVault is off on the boot volume, so the host boots without a person at
  the screen.
- The boot volume holds no credential except those H19 allows.

Why: pre-boot SSH unlock of FileVault does not reach the network on every
setup (Wi-Fi may not come up before boot; Ethernet is more reliable), and a host that waits at the pre-boot screen
after a power cut is down until someone arrives. The trade-off: anyone with
the machine and an admin login, or a way past the recoveryOS check, can read
the boot volume. Its data is bound to the hardware but not protected by a
password of the owner's. The owner accepts this and keeps secrets off it.

Verify:

```sh
fdesetup status   # FileVault is Off.
```

## Remote access

### H16. Tailscale

- The open-source `tailscaled` (Homebrew formula `tailscale`, not the GUI app)
  runs as a root LaunchDaemon and starts at boot with nobody logged in.
- The host node is tagged `<host-tag>`, not owned by a user. Tagging
  disables its node key expiry.

Why: the host is reachable from anywhere without opening a port, and it stays
reachable after a restart. Tailscale Serve adds no user identity headers to
requests from a tagged node, so a process on the host cannot reach the
console as the owner (H32). The node state is the one network credential on
the boot volume (H19); the tag and H35 limit what a stolen copy can reach.

Verify:

```sh
sudo launchctl list | grep -i tailscale      # a loaded job with a PID
/opt/homebrew/bin/tailscale status | head -1 # <host> listed as this node
/opt/homebrew/bin/tailscale status --self --json | grep -A2 '"Tags"'  # <host-tag>
```

Key expiry: [manual] the Tailscale admin console shows `<host-tag>` and
"Expiry disabled" for `<host>`.

### H17. SSH with keys only

- Remote Login is on.
- Password and keyboard-interactive login are off.
- Only `<admin-user>`, `<dev-user>`, `<agent-user>` and `<board-user>` may log
  in over SSH.
- Authorized keys are only root-owned files in
  `/etc/ssh/authorized_keys/<user>`, outside the data volume, so login works
  before the unlock. sshd reads no key file in a user's home.
- No key that an agent uses is authorized for `<admin-user>`. Such a key has
  the `restrict` option and appears only in the `<dev-user>` and
  `<agent-user>` files.
- SSH also answers on the local network, by design; the firewall state is
  recorded in the conformance file.

Why: keys cannot be guessed, and the owner must be able to log in to unlock
the volume that holds the users' homes. A key file in a home could be changed
by its user, so an agent could add a key and keep a login. An agent's key on
the admin user would lead from that agent to root, and on the board user
from project work to the board's credentials.

Verify:

```sh
sudo systemsetup -getremotelogin   # Remote Login: On
sudo sshd -T | grep -iE '^(passwordauthentication|kbdinteractiveauthentication|allowusers|authorizedkeysfile) '
# passwordauthentication no, kbdinteractiveauthentication no,
# allowusers <admin-user> <dev-user> <agent-user> <board-user>,
# authorizedkeysfile /etc/ssh/authorized_keys/%u
ls -l /etc/ssh/authorized_keys     # root wheel, -rw-r--r--
ssh-keygen -lf /etc/ssh/authorized_keys/<admin-user>  # only the owner fingerprints in the conformance file
grep -c restrict /etc/ssh/authorized_keys/<admin-user> /etc/ssh/authorized_keys/<board-user>  # 0 for both
/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate  # the state in the conformance file
```

### H18. mosh and tmux

- `mosh` and `tmux` are installed and on the path of every SSH user,
  including non-interactive SSH commands.

Why: sessions survive network changes and laptop sleep; `mosh` starts
`mosh-server` through a non-interactive SSH command, which reads only
`~/.zshenv`.

Verify, from the laptop, volume unlocked:

```sh
for u in <admin-user> <dev-user> <agent-user>; do ssh "$u@<host>" 'command -v mosh-server tmux'; done
```

### H35. The host's tailnet access is limited

- The tailnet policy grants the owner's devices access to `<host-tag>` for
  SSH, mosh and the console, and grants `<host-tag>` no access to other
  nodes beyond what the factory needs, listed in the conformance file.

Why: every process on the host, agents included, shares the node's network
access. Without a limit, a prompt-injected agent could reach the owner's
laptop and other devices, and a stolen node key would too.

Verify:

```sh
sudo -u <agent-user> nc -z -G3 <laptop> 22 && echo reachable   # prints nothing
```

[manual] In the Tailscale admin console, the policy's grants for `<host-tag>`
match the conformance file.

## Secrets

### H19. No secret unencrypted at rest

- No credential (Claude login or token, API key, GitHub token, git
  credential, SSH private key, passphrase) is stored outside the data volume.
- Exceptions: the Tailscale node state (`/Library/Tailscale/tailscaled.state`)
  and the SSH host keys, which the unattended boot needs.

Why: the boot volume is readable to anyone who gets past H15's trade-off.

Verify:

```sh
sudo find /Users /private/var/root /private/tmp /private/etc /usr/local /opt/homebrew/etc \
  \( -name .credentials.json -o -name hosts.yml -o -name '.git-credentials' -o -name .netrc -o -name 'id_*' ! -name '*.pub' \) 2>/dev/null
# prints nothing
```

The keychain checks of H5 cover the admin and System keychains.

### H20. Passphrases never pass through an agent

- The owner types every passphrase at a prompt in the owner's own terminal.
- No agent prompts for, receives, reads or relays a passphrase, and no
  passphrase appears in an agent's transcript, environment or files.

Why: anything an agent sees can end up in a transcript, a log or a model
request.

Verify:

```sh
grep -n 'stty -echo' /usr/local/bin/unlock  # the passphrase is read from the terminal, not from a file or argument
sudo -l -U <agent-user>                     # not allowed to run sudo, so no agent can drive the unlock
```

[manual] Confirm that no factory workflow asks for a passphrase.

### H21. One file per secret

- Each secret a user needs is one file in that user's
  `~/secrets/`, a directory of mode 700 on the data volume.
- Each secret file is owned by that user, mode 600.
- Exception: credential files that a tool manages itself, inside the user's
  home on the data volume. They are `~/.claude/.credentials.json` (Claude
  Code `/login`, used because the users' keychains are never unlocked) and
  `~/.config/gh/hosts.yml` (`gh`). Each still has an H22 entry.

Why: one file per secret can be rotated and revoked alone, and file modes
decide who reads it.

Verify (volume unlocked):

```sh
for u in <dev-user> <agent-user> <board-user> <control-user>; do
  d=$DATA/home/$u/secrets
  sudo test -d "$d" || echo "missing: $d"
  sudo find "$d" \( -type d ! -perm 700 \) -o \( -type f ! -perm 600 \) -o ! -user "$u"
done   # prints nothing
```

### H22. Every credential has a revocation entry

- The instance's private records list every credential on the host with where
  to revoke it: Claude sessions and tokens, GitHub tokens and keys, the
  Tailscale node, SSH keys that grant access to the host, and any other
  service an agent logs in to.
- A credential is added to the list when it is added to the host.
- An entry records the credential's expiry date when it has one, for
  example the token from `claude setup-token`.

Why: a stolen host gives the thief unlimited offline attempts, so every
credential must be revoked the same day. A token that expires unnoticed
stops the services without an error the owner sees.

Verify: [manual] compare the list with the files in each `~/secrets/` and with
`claude auth status`, `gh auth status` per user.

## Services and supervision

### H23. Factory services are LaunchDaemons that start after the unlock

- Every factory service is a plist in `/Library/LaunchDaemons` named
  `<label-prefix>.<name>.plist`, `root:wheel`, mode 644, with `UserName` set
  to its service user.
- Its `WorkingDirectory` and program are on the data volume.
- No factory service process runs while the volume is locked. `unlock` starts
  each one with `launchctl kickstart`, through `start-factory-services`
  (H11).

Why: a service started before the unlock would find no home and could write
state to the boot volume. launchd refuses to start a job whose working
directory is missing (exit 78, `EX_CONFIG`). With `KeepAlive` it retries, so
a job may also start by itself once the volume is mounted.

Verify (the last line with the volume locked):

```sh
ls -l /Library/LaunchDaemons/<label-prefix>.*.plist  # root wheel, -rw-r--r--
for f in /Library/LaunchDaemons/<label-prefix>.*.plist; do plutil -extract UserName raw "$f"; plutil -extract WorkingDirectory raw "$f"; done
# every UserName is <agent-user>, <board-user> or <control-user>
# after a restart, before unlock:
pgrep -lu <agent-user>; pgrep -lu <board-user>; pgrep -lu <control-user>   # prints nothing
```

### H24. Services restart when they exit

- Every long-running factory service sets `KeepAlive`.

Why: nothing else restarts a supervisor that crashes.

Verify:

```sh
for f in /Library/LaunchDaemons/<label-prefix>.*.plist; do plutil -extract KeepAlive raw "$f"; done  # true, or a dictionary
```

### H25. Services read credentials from secret files

- A service's credentials reach it at start from files in its user's
  `~/secrets/`, through a wrapper script on the data volume.
- Claude Code under launchd authenticates with `CLAUDE_CODE_OAUTH_TOKEN`.
- No plist contains a secret.

Why: plists sit on the boot volume and are world-readable, and the keychain
lookup fails under launchd.

Verify:

```sh
grep -lE 'sk-ant-|ghp_|gho_|github_pat_|CLAUDE_CODE_OAUTH_TOKEN' /Library/LaunchDaemons/<label-prefix>.*.plist  # prints nothing
sudo grep -lE 'sk-ant-|ghp_|gho_|github_pat_' $DATA/home/*/bin/*   # prints nothing; wrappers read secrets from files (volume unlocked)
```

### H26. Claude Code is pinned

- Claude Code is installed once, through Homebrew, and its version is the one
  recorded in the conformance file.
- It is upgraded only on purpose, after which the conformance file is
  updated.
- No user has another `claude` on its path, and auto-update is off in each
  user's `~/.claude/settings.json` (`env.DISABLE_AUTOUPDATER` is `"1"`).
- `cleanupPeriodDays` in each user's `~/.claude/settings.json` is the value
  recorded in the conformance file, chosen so that retros can read old
  transcripts.

Why: an unattended fleet must not change behaviour under a silent upgrade.

Verify (volume unlocked):

```sh
/opt/homebrew/bin/claude --version   # the pinned version
for u in <dev-user> <agent-user> <board-user>; do
  sudo -H -u "$u" zsh -lc 'which -a claude'                      # only /opt/homebrew/bin/claude
  sudo plutil -extract env.DISABLE_AUTOUPDATER raw $DATA/home/$u/.claude/settings.json  # 1
  sudo plutil -extract cleanupPeriodDays raw $DATA/home/$u/.claude/settings.json        # the recorded value
done
```

## Restart behaviour

### H27. Unattended boot

- After a restart or power cut, the host boots with no one at the screen and
  answers SSH and Tailscale with nobody logged in.

Why: the owner unlocks remotely; a host that waits for a person is down until
one arrives.

Verify, from the laptop after `sudo shutdown -r now` on the host. `<host>`
without `.local` resolves through MagicDNS, so this SSH goes over Tailscale:

```sh
tailscale ping <host>                   # pong
ssh <admin-user>@<host> 'who; uptime'   # no users from who
```

### H28. Unlock brings the factory up

- One run of `unlock` starts every factory service.
- Running it again is harmless: it prompts for nothing and starts nothing
  twice.
- Agents keep their state on the data volume, so a power cut loses at most
  work in progress. Resuming interrupted work after the unlock is the
  factory's job, not a host requirement, and is not checked here.

Why: recovery after a restart is one command.

Verify:

```sh
ssh -t <admin-user>@<host> unlock
sudo launchctl list | grep '<label-prefix>\.'   # every service with a PID
ssh -t <admin-user>@<host> unlock               # already unlocked; the PIDs above do not change
```

## Control plane host requirements

### H29. Control plane service

- The control plane is one Spring Boot service on the JVM.
- It runs as the LaunchDaemon `<label-prefix>.control-plane` under
  `<control-user>`, and follows H23 to H25.

Why: one service with one owner keeps the ledger's writer in one place.

Verify:

```sh
plutil -extract UserName raw /Library/LaunchDaemons/<label-prefix>.control-plane.plist  # <control-user>
pgrep -lu <control-user> java
```

### H30. Localhost only

- The control plane listens only on the host: on the Unix socket
  `<socket-path>`, and optionally on `127.0.0.1:<port>` (and `::1`). It
  never listens on a routable interface.
- The socket's directory is owned by `<control-user>`, mode 700, so only
  `<control-user>` and root can connect.
- The console is served only on the socket.

Why: nothing reaches it from the network except through Tailscale Serve
(H32). Any local user can connect to a loopback port and send any header,
while root's `tailscaled` is the only other process that can reach the
socket.

Verify (volume unlocked):

```sh
sudo lsof -nP -a -iTCP -sTCP:LISTEN -u <control-user>  # nothing, or 127.0.0.1:<port> or [::1]:<port> only
sudo stat -f '%Sp %Su' "$(dirname <socket-path>)"     # drwx------ <control-user>
sudo test -S <socket-path> && echo socket               # socket
```

### H31. The control plane owns its database

- The database is `<db-path>`, under `$DATA/home/<control-user>`, owned by
  `<control-user>`, mode 600.
- `<agent-user>`, `<board-user>` and `<dev-user>` cannot read or write it.
- Ledger entries and budget thresholds change only through the control
  plane. That is the control plane's design, not a host requirement, and is
  not checked here.

Why: agents decide from the ledger and are limited by the thresholds, so they
must not be able to edit either.

Verify:

```sh
for u in <agent-user> <board-user> <dev-user>; do sudo -u "$u" test -x $DATA/home/<control-user> && echo "$u can enter"; done  # prints nothing
sudo stat -f '%Sp %Su' <db-path>   # -rw------- <control-user>
```

### H32. Web console through Tailscale Serve

Status: being verified.

- The owner reaches the web console through Tailscale Serve on `<host>`,
  which proxies to the control plane's Unix socket (`tailscale serve
  unix:<socket-path>`, H30).
- The control plane identifies the owner by the identity headers Tailscale
  Serve adds (`Tailscale-User-Login`), and refuses a request without the
  owner's identity.
- A local user cannot reach the console as the owner, by either path:
  - forging the headers on a loopback port: the console is not served there
    (H30);
  - requesting `https://<host>.<tailnet>/` from the host, which Serve would
    label with the node owner's login: the node is tagged (H16), and Serve
    adds no user identity to requests from a tagged node.
- Until both checks below pass on a real host, the console stays off: no
  `tailscale serve` configuration.

Why: the console is how the owner changes budgets, so only the owner may use
it, and the agents share the host. These premises come from Tailscale's
documented behaviour and are not yet tested on a host.

Verify (volume unlocked):

```sh
sudo /opt/homebrew/bin/tailscale serve status   # https://<host>... proxy to unix:<socket-path>
sudo -u <agent-user> curl -s -o /dev/null -w '%{http_code}\n' -H 'Tailscale-User-Login: <owner-login>' http://127.0.0.1:<port>/
# refused (connection refused, 401 or 403)
sudo -u <agent-user> curl -s -o /dev/null -w '%{http_code}\n' https://<host>.<tailnet>/
# refused (401 or 403, or no connection)
```

[laptop] Open `https://<host>.<tailnet>` in a browser signed in to Tailscale:
the console shows the owner.

### H37. One container VM, owned by the control-plane user

- Containers run in one Colima VM (`vz` virtualisation), shared by project
  work, `<dev-user>` and `<board-user>`.
- It runs as the LaunchDaemon `<label-prefix>.colima` under `<control-user>`
  and follows H23 to H25. `COLIMA_HOME` and `LIMA_HOME` are under
  `<colima-home>`, so the VM disk, images and volumes are on the data volume.
- The VM mounts no host path except `<workspace-path>`.
- Only `<control-user>` can open the raw Docker socket. Other users get only
  the sockets the control plane hands out.

Why: Docker is for development (Testcontainers dependencies, the board's
R&D). One VM keeps resources in one pool. Without mounts, containers see no
host files. The raw socket controls every container, so it stays with the
control plane. Accepted: containers of different projects and of the board
can reach each other; the board keeps nothing sensitive in containers.
Containers can reach the host's loopback ports, so H30's socket-only console
matters here too. Not yet tested on a host: the LaunchDaemon start after the
unlock, and the VM across a lock and unlock of the data volume.

Verify (volume unlocked):

```sh
plutil -extract UserName raw /Library/LaunchDaemons/<label-prefix>.colima.plist  # <control-user>
sudo -u <control-user> env COLIMA_HOME=<colima-home> LIMA_HOME=<colima-home>/lima colima status  # running, vz
sudo -u <control-user> env COLIMA_HOME=<colima-home> LIMA_HOME=<colima-home>/lima colima ssh -- findmnt -t virtiofs  # only <workspace-path>
for u in <dev-user> <agent-user> <board-user>; do sudo -u "$u" test -r <colima-home> && echo "$u can read"; done  # prints nothing
```

## Planned users

### H33. Research user

Status: planned

- A standard user runs the research tool.
- It reads nothing but its own output folder.
- Its home is on the data volume, mode 700.

Why: research reads untrusted web content; it must not reach the fleet's
files or credentials.

Verify (volume unlocked):

```sh
sudo -u <research-user> test -r $DATA/home/<agent-user> && echo readable  # prints nothing
```

### H34. Eval user

Status: planned

- A standard user holds the holdout cases and runs the blind grader.
- It reads the holdout and the transcripts handed to it, nothing else.
- `<agent-user>` cannot read the holdout.

Why: a grader or holdout the agents can read stops being a check on them.

Verify (volume unlocked):

```sh
sudo -u <agent-user> test -r $DATA/home/<eval-user> && echo readable  # prints nothing
```

## Not covered

- A reboot notice to the owner. Whatever sends it must keep its credential
  under H19, and `<admin-user>` cannot hold it (H5).
- Project content steering the board. H36 keeps project agents from reading
  the board's credentials, but the board reads what they write (reports,
  vault notes, tracker comments, transcripts), and an instruction planted
  there could make it misuse its own credentials. No OS boundary stops this:
  the board's design must, for example by treating project output as
  untrusted data and gating high-impact actions.
- Resuming interrupted work after the unlock, and how the ledger changes
  (H28, H31): the factory's job.

## Dependencies

| Tool | Version pin | What the pin means | Why it is needed |
|---|---|---|---|
| macOS | 27 | Minimum | The platform the requirements are verified on (H1) |
| Command Line Tools | Matching the macOS release | Newest compatible | git and the compilers Homebrew needs; the Homebrew installer installs them |
| Homebrew | Current release | Newest compatible | Installs every tool below into `/opt/homebrew` (H5); on the laptop, installs its tools |
| OpenSSH | The one macOS ships | Newest compatible | Remote Login, key-only login (H17); on the laptop, `ssh`, `ssh-copy-id`, `ssh-keygen` |
| tailscale (formula) | Current release | Newest compatible | Open-source `tailscaled` as a root LaunchDaemon (H16); Serve for the console (H32) |
| Tailscale client (laptop, cask `tailscale-app`) | Current release | Newest compatible | Reaches the host over the tailnet (H27) |
| mosh (host and laptop) | Current release | Newest compatible | Sessions that survive network changes (H18) |
| tmux | Current release | Newest compatible | Persistent sessions (H18) |
| gh | Current release | Newest compatible | GitHub access for the dev, agent and board users (H21, H22) |
| Claude Code (cask `claude-code`) | The version in the conformance file | Exact | The agents and the owner's sessions (H4, H26); needs `claude auth status` and `claude setup-token` |
| JDK (formula `openjdk@25`) | 25 (LTS) | Newest compatible 25.x; the control plane's build sets the exact release | Runs the Spring Boot control plane (H29) |
| Spring Boot | Set by the control plane's build | Exact | The control plane service (H29) |
| colima (formula, with lima and the docker CLI) | Current release | Newest compatible | The container VM (H37) |
