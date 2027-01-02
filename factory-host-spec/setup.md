# Setup runbook

This runbook takes a new Mac to a host that meets [spec.md](spec.md). Run the
steps in order. Placeholders are defined in the spec's Conventions section.
Record every instance value in your private conformance file as you go.

Tags: **[host]** a shell on the host as `<admin-user>` · **[host:sudo]** the
same, with `sudo` · **[laptop]** the owner's laptop · **[manual]** at the
host's screen, in System Settings or in a browser. `H<n>` names the
requirements a step satisfies.

## Prerequisites

- The host on the home network, with a keyboard and screen for the first
  boot.
- If the data volume goes on an external drive: the drive, connected. Every
  step below that erases a disk says so.
- On the laptop: an SSH key (`ls ~/.ssh/id_ed25519.pub`) and Homebrew.
- A password manager the owner can reach away from the host. Generate every
  account password with:

  ```sh
  LC_ALL=C tr -dc 'A-HJ-NP-Za-km-z2-9' </dev/urandom | head -c 32 | fold -w 4 | paste -sd- -
  ```

- A passphrase for the data volume: strong, memorized by the owner, and not
  the password of `<dev-user>`, `<agent-user>`, `<board-user>`,
  `<control-user>` or any later per-task user (H13).

No credential except the Tailscale node state and the SSH host keys may reach
the host before step 6 creates the encrypted volume (H19).

## 1. First boot

1. **[manual]** Run Setup Assistant. Create `<admin-user>` as the only admin
   account. Skip Migration Assistant. Do not sign in with an Apple ID (H3,
   H5).
2. **[manual]** System Settings → General → Sharing: turn on **Remote
   Login**, and set the local hostname to `<host>` (H17). Screen Sharing is
   optional; it helps with step 5.
3. **[manual]** System Settings → Energy: turn on "Prevent automatic sleeping
   when the display is off", "Wake for network access" and "Start up
   automatically after a power failure" (H2).

Rollback: turn the same settings off.

## 2. SSH key login (H17)

1. **[laptop]** Copy the key to the host:

   ```sh
   ssh-copy-id <admin-user>@<host>.local
   ```

2. **[laptop]** Check that key login works:
   `ssh -o PasswordAuthentication=no <admin-user>@<host>.local true`.
3. **[host:sudo]** Turn off password login. Keep this session open and test
   a new login before closing it:

   ```sh
   printf "PasswordAuthentication no\nKbdInteractiveAuthentication no\n" | sudo tee /etc/ssh/sshd_config.d/keys-only.conf
   sudo sshd -t
   ```

   macOS starts one `sshd` per connection, so the next connection reads the
   file.

Rollback: `sudo rm /etc/ssh/sshd_config.d/keys-only.conf`.

## 3. Homebrew and tools (H5, H18)

1. **[laptop]** Install Homebrew over SSH. The installer also installs the
   Command Line Tools without a dialog, and asks for the `<admin-user>`
   password:

   ```sh
   ssh -t <admin-user>@<host>.local '/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'
   ```

2. **[host]** Put Homebrew on the path of every shell. zsh reads `~/.zshenv`
   in non-interactive SSH commands too, which `mosh` needs:

   ```sh
   echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zshenv
   ```

3. **[host]** Install the tools:

   ```sh
   brew install tmux mosh tailscale gh
   ```

Rollback: `brew uninstall tmux mosh tailscale gh`, delete the line from
`~/.zshenv`, then run Homebrew's `uninstall.sh` from the same repository.

## 4. Tailscale (H16, H35)

1. **[manual]** In the Tailscale admin console, edit the policy file: make the
   owner a tag owner of `<host-tag>`, and replace the default allow-all rule
   with grants that let the owner's devices reach `<host-tag>` on TCP 22,
   TCP 443 and mosh's UDP ports (60000-61000), and give `<host-tag>` no
   access to other nodes. Add only what the factory needs, and list it in
   the conformance file (H35).
2. **[host:sudo]** Start `tailscaled` as a root LaunchDaemon and log the node
   in as a tagged node. `sudo` does not search Homebrew's path, so use full
   paths:

   ```sh
   sudo /opt/homebrew/bin/brew services start tailscale
   sudo /opt/homebrew/bin/tailscale up --hostname=<host> --advertise-tags=<host-tag>
   ```

   Open the printed URL on the laptop and sign in. The admin console then
   shows `<host>` with `<host-tag>` and "Expiry disabled": a tagged node's key
   does not expire, and Serve adds no owner identity to requests from it
   (H32).
3. **[laptop]** Install the Tailscale client and mosh, connect with the same
   account and turn on Launch at login:

   ```sh
   brew install --cask tailscale-app
   brew install mosh
   ```

4. **[laptop]** Add the Tailscale name to `known_hosts` only after checking
   that it presents the same key as the `.local` name. Without this a
   non-interactive `ssh <admin-user>@<host>` fails with "Host key verification
   failed":

   ```sh
   a=$(ssh-keygen -F <host>.local | grep -v '^#' | grep ed25519 | awk '{print $3}')
   line=$(ssh-keyscan -t ed25519 <host> 2>/dev/null | grep -v '^#')
   [ -n "$a" ] && [ "$a" = "$(echo "$line" | awk '{print $3}')" ] && echo "$line" >> ~/.ssh/known_hosts || echo "host key mismatch, stop"
   ```

From here on, connect with `mosh <admin-user>@<host>`.

Rollback: `sudo /opt/homebrew/bin/brew services stop tailscale`, remove the
node in the admin console and restore the previous policy file; on the laptop `brew uninstall --cask tailscale-app`,
`brew uninstall mosh` and `ssh-keygen -R <host>`.

## 5. Remove an Apple ID (H3)

Skip this step if no user signed in to an Apple ID.

1. **[manual]** System Settings → the account name → **Sign Out…**. Uncheck
   every "keep a copy" box, Keychain included.
2. **[host]** Check that only the networks you need are left
   (`networksetup -listallhardwareports` names the Wi-Fi device):

   ```sh
   networksetup -listpreferredwirelessnetworks <wifi-device>
   ```

Rollback: none. The host has no Apple ID by design.

## 6. Encrypted data volume (H9, H12, H15)

1. **[host:sudo]** Turn FileVault off. This is the trade-off H15 records:

   ```sh
   sudo fdesetup disable && fdesetup status
   ```

2. **[host]** Lock down the admin home. Every standard user is in `staff`,
   which can read a home with the default mode:

   ```sh
   chmod 700 /Users/<admin-user>
   ```

3. **[host:sudo]** Give `<admin-user>` passwordless `sudo` for the rest of
   setup. Step 12 removes it. Run no agent on the host until step 12 is
   done, and if setup stops midway, remove the rule first:

   ```sh
   echo '<admin-user> ALL=(ALL) NOPASSWD: ALL' | sudo tee /etc/sudoers.d/setup-temp >/dev/null && sudo chmod 440 /etc/sudoers.d/setup-temp && sudo visudo -c
   ```

4. **[host:sudo]** Create `<data-volume>` and type its passphrase at the
   prompt. Keep it in your memory, and on your laptop at most in a store
   that asks for your fingerprint or password on every decryption (H20,
   [After every restart](#after-every-restart)). Choose one:

   - In the internal APFS container (`diskutil apfs list` names it):

     ```sh
     sudo diskutil apfs addVolume <container> APFS <data-volume> -passprompt
     ```

   - On an external drive. **This erases the whole drive.** Check the device
     with `diskutil list external physical` and `diskutil info <disk>` first:

     ```sh
     sudo diskutil eraseDisk APFS <data-volume> GPT <disk>
     sudo diskutil apfs encryptVolume <volume-device> -user disk
     ```

     `encryptVolume` has no `-passprompt` flag; `-user disk` prompts.

5. **[host:sudo]** Turn on ownership, and record the volume UUID:

   ```sh
   sudo diskutil enableOwnership /Volumes/<data-volume>
   diskutil info /Volumes/<data-volume> | grep 'Volume UUID'
   ```

Rollback: 6.1 `sudo fdesetup enable` (the host then needs a person at the
screen after every restart). 6.2 none; the default mode exposes the admin
home. 6.3 `sudo rm /etc/sudoers.d/setup-temp`. 6.4 `sudo diskutil apfs
deleteVolume <volume-device>`; an erased external drive cannot be restored.
6.5 `sudo diskutil disableOwnership /Volumes/<data-volume>`.

## 7. Users (H5 to H9, H17)

`$DATA` is `/Volumes/<data-volume>`.

1. **[host:sudo]** Create the home root:

   ```sh
   sudo mkdir -p $DATA/home && sudo chown root:wheel $DATA $DATA/home && sudo chmod 755 $DATA $DATA/home
   ```

2. **[host:sudo]** Create `<dev-user>`, `<agent-user>` and `<board-user>`.
   Each password is random and not stored; all log in by SSH key only:

   ```sh
   for u in <dev-user> <agent-user> <board-user>; do
     sudo sysadminctl -addUser "$u" -fullName "$u" -password "$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 32)" -home "$DATA/home/$u" -shell /bin/zsh
     sudo mkdir -p "$DATA/home/$u" && sudo chown "$u":staff "$DATA/home/$u" && sudo chmod 700 "$DATA/home/$u"
     echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' | sudo tee "$DATA/home/$u/.zshenv" >/dev/null
     sudo chown "$u":staff "$DATA/home/$u/.zshenv" && sudo chmod 600 "$DATA/home/$u/.zshenv"
     sudo dseditgroup -o edit -a "$u" -t user com.apple.access_ssh
   done
   ```

   Without `com.apple.access_ssh`, SSH closes their logins.
3. **[host:sudo]** Create `<control-user>`, with no login shell:

   ```sh
   u=<control-user>
   sudo sysadminctl -addUser "$u" -fullName "$u" -password "$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 32)" -home "$DATA/home/$u" -shell /usr/bin/false
   sudo mkdir -p "$DATA/home/$u" && sudo chown "$u":staff "$DATA/home/$u" && sudo chmod 700 "$DATA/home/$u"
   ```

4. **[host:sudo]** Move authorized keys to root-owned files outside the data
   volume, so login works before the unlock, and stop sshd reading key files
   in homes, which their users could change. The `sshd_config.d` drop-ins are
   read before the main file's `AuthorizedKeysFile`, and the first value wins.
   `~/.ssh/authorized_keys` holds only the laptop key from step 2 at this
   point; check that before copying it:

   ```sh
   ssh-keygen -lf ~/.ssh/authorized_keys   # only the owner's laptop key
   printf 'AuthorizedKeysFile /etc/ssh/authorized_keys/%%u\nAllowUsers <admin-user> <dev-user> <agent-user> <board-user>\n' | sudo tee /etc/ssh/sshd_config.d/keys-location.conf
   sudo mkdir -p /etc/ssh/authorized_keys
   for u in <admin-user> <dev-user> <agent-user> <board-user>; do sudo cp ~/.ssh/authorized_keys /etc/ssh/authorized_keys/$u; done
   sudo chown -R root:wheel /etc/ssh/authorized_keys && sudo chmod 755 /etc/ssh/authorized_keys && sudo chmod 644 /etc/ssh/authorized_keys/*
   sudo sshd -t
   ```

   Record the fingerprints of the `<admin-user>` file in the conformance file.
   A key provisioned for an agent gets the prefix `restrict,pty` and goes in the
   `<dev-user>` and `<agent-user>` files only, never the `<admin-user>` or
   `<board-user>` file (H17, H36).
5. **[laptop]** Test every login: `ssh <admin-user>@<host>`,
   `ssh <dev-user>@<host>`, `ssh <agent-user>@<host>`,
   `ssh <board-user>@<host>`.

Rollback: 7.2 and 7.3 `sudo sysadminctl -deleteUser <user>`, then
`sudo rm -r $DATA/home/<user>`. 7.4 `sudo rm
/etc/ssh/sshd_config.d/keys-location.conf` and `sudo rm -r
/etc/ssh/authorized_keys`; `<admin-user>` falls back to its own
`~/.ssh/authorized_keys`, the others lose SSH login.

## 8. Secrets directories (H21)

1. **[host:sudo]**

   ```sh
   for u in <dev-user> <agent-user> <board-user> <control-user>; do
     sudo install -d -o "$u" -g staff -m 700 "$DATA/home/$u/secrets"
   done
   ```

Each secret is one file in its user's `~/secrets/`, mode 600. Add its
revocation entry to the private records when you add it (H22).

Rollback: `sudo rm -r $DATA/home/<user>/secrets` after revoking what it held.

## 9. Unlock command (H11, H13, H14, H23)

1. **[host:sudo]** Install `/usr/local/libexec/start-factory-services`, which
   takes no arguments and kickstarts every factory service:

   ```sh
   sudo mkdir -p /usr/local/libexec
   sudo tee /usr/local/libexec/start-factory-services >/dev/null <<'EOF'
   #!/bin/sh
   set -eu
   PREFIX=<label-prefix>
   for f in /Library/LaunchDaemons/"$PREFIX".*.plist; do
     [ -e "$f" ] || continue
     /bin/launchctl kickstart "system/$(basename "$f" .plist)"
   done
   EOF
   sudo chown root:wheel /usr/local/libexec/start-factory-services && sudo chmod 755 /usr/local/libexec/start-factory-services
   ```

2. **[host:sudo]** Install `/usr/local/bin/unlock`, filling in the two
   values:

   ```sh
   sudo mkdir -p /usr/local/bin
   sudo tee /usr/local/bin/unlock >/dev/null <<'EOF'
   #!/bin/sh
   set -eu
   VOLUME_UUID=<volume-uuid>
   NAME=<data-volume>
   if diskutil info "$VOLUME_UUID" | grep -q 'Mounted: *Yes'; then
     echo "$NAME is already unlocked"
   else
     if [ -t 0 ]; then
       trap 'stty echo' EXIT INT TERM
       printf 'Passphrase for %s: ' "$NAME" >&2
       stty -echo; IFS= read -r P; stty echo; echo >&2
     else
       # read fails on a last line with no newline, which still holds the passphrase
       IFS= read -r P || [ -n "$P" ]
     fi
     printf %s "$P" | diskutil apfs unlockVolume "$VOLUME_UUID" -stdinpassphrase
     unset P
   fi
   sudo -n /usr/local/libexec/start-factory-services
   EOF
   sudo chown root:wheel /usr/local/bin/unlock && sudo chmod 755 /usr/local/bin/unlock
   ```

   With a terminal on stdin, `unlock` prompts with echo off; with a pipe, it
   reads one line and prints nothing (H14). `P` is a shell variable, never
   exported, and is unset after use. `kickstart` without `-k` leaves a
   running service alone, so a second `unlock` starts nothing twice (H28).
3. **[host:sudo]** Allow `<admin-user>` exactly that script, with no
   arguments (`""` in sudoers forbids them):

   ```sh
   echo '<admin-user> ALL=(root) NOPASSWD: /usr/local/libexec/start-factory-services ""' | sudo tee /etc/sudoers.d/unlock-services >/dev/null && sudo chmod 440 /etc/sudoers.d/unlock-services && sudo visudo -c
   echo 'path+=(/usr/local/bin)' >> ~/.zshenv
   ```

Rollback: `sudo rm /usr/local/bin/unlock /usr/local/libexec/start-factory-services
/etc/sudoers.d/unlock-services` and delete the `path+=` line.

## 10. Claude Code and GitHub (H4, H21, H22, H25, H26)

1. **[host]** Install Claude Code as `<admin-user>`, which owns Homebrew. It
   runs as the other users. Record the version in the conformance file:

   ```sh
   brew install --cask claude-code
   /opt/homebrew/bin/claude --version
   ```

   Then, for the installed `<version>`, clear the quarantine attribute, so
   launchd can run it with nobody logged in (H23, H26):

   ```sh
   xattr -d com.apple.quarantine /opt/homebrew/Caskroom/claude-code/<version>/claude
   ```

   **[manual]** At the host's screen, add that path under System Settings,
   Privacy & Security, Full Disk Access, switched on. Repeat this step after
   every upgrade: the path changes with the version.

2. **[manual]** Log in as `<dev-user>`, `<agent-user>` and `<board-user>` with the same
   subscription account: `ssh -t <user>@<host> claude`, then `/login`. Over
   SSH the user's login keychain is locked, so Claude Code keeps the login in
   `~/.claude/.credentials.json`, on the data volume (H21). Add an H22 entry
   for each.
3. **[host]** As `<agent-user>`, and again as `<board-user>`, create the token
   that services use under launchd, and save it as a secret file. Sign in to
   the same subscription account as `<dev-user>` in the browser step, and
   record in the conformance file that you did: `claude auth status` does not
   show a token's account (H4). The token is printed once:

   ```sh
   claude setup-token
   (umask 077; cat > ~/secrets/claude-oauth-token)   # paste the token, then Ctrl-D
   ```

   The token expires. Record its expiry date in its H22 entry, and before
   that date create a new one, replace the file and revoke the old token.

4. **[host]** As `<dev-user>`, `<agent-user>` and `<board-user>`, set `cleanupPeriodDays` in
   `~/.claude/settings.json` to the transcript retention you want, and turn
   off auto-update. Record the value in the conformance file (H26):

   ```json
   { "cleanupPeriodDays": <days>, "env": { "DISABLE_AUTOUPDATER": "1" } }
   ```

   Check that no other `claude` is on the path: `which -a claude` shows only
   `/opt/homebrew/bin/claude`.
5. **[host]** As `<dev-user>`, `<agent-user>` and `<board-user>`, if the user needs GitHub,
   log `gh` in with a fine-grained token limited to the repositories it
   needs. `--insecure-storage` writes the token to `~/.config/gh/hosts.yml`
   on the data volume instead of the locked keychain (H21). Add an H22 entry
   with the token's expiry:

   ```sh
   gh auth login --with-token --insecure-storage   # paste the token, then Ctrl-D
   ```

Rollback: `brew uninstall --cask claude-code`; revoke the token and sign out
the sessions in the Claude account settings; `gh auth logout` and revoke the
GitHub token.

## 11. Factory services and control plane (H23 to H25, H29 to H32)

1. **[host]** Install the JDK:

   ```sh
   brew install openjdk@25
   ```

2. **[host:sudo]** For each service, put a wrapper script in its user's home
   that reads secrets from `~/secrets/` and `exec`s the service. For the
   control plane, create its directories, put the jar in `app/`, and write
   `$DATA/home/<control-user>/bin/run`, owned by `<control-user>`, mode 700.
   `run/` holds the console socket `<socket-path>` (H30):

   ```sh
   for d in app bin log run; do sudo install -d -o <control-user> -g staff -m 700 $DATA/home/<control-user>/$d; done
   ```

   ```sh
   #!/bin/sh
   exec /opt/homebrew/opt/openjdk@25/bin/java -jar "$HOME/app/control-plane.jar" --server.address=127.0.0.1 --server.port=<port> <socket-args>
   ```

   `<socket-args>` are the arguments with which the control plane's build
   binds the console to `<socket-path>`. `--server.address` keeps any TCP
   port on loopback; the console must not be served there (H30), and every
   request on it needs a token (H38).

   An agent supervisor's wrapper sets the token from the file:
   `CLAUDE_CODE_OAUTH_TOKEN=$(cat "$HOME/secrets/claude-oauth-token") exec <supervisor command>`.
3. **[host:sudo]** Write one LaunchDaemon per service,
   `/Library/LaunchDaemons/<label-prefix>.<name>.plist`, `root:wheel`, mode
   644:

   ```xml
   <?xml version="1.0" encoding="UTF-8"?>
   <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
   <plist version="1.0">
   <dict>
     <key>Label</key><string><label-prefix>.control-plane</string>
     <key>UserName</key><string><control-user></string>
     <key>WorkingDirectory</key><string>/Volumes/<data-volume>/home/<control-user></string>
     <key>EnvironmentVariables</key><dict><key>HOME</key><string>/Volumes/<data-volume>/home/<control-user></string></dict>
     <key>ProgramArguments</key><array><string>/Volumes/<data-volume>/home/<control-user>/bin/run</string></array>
     <key>KeepAlive</key><true/>
     <key>StandardOutPath</key><string>/Volumes/<data-volume>/home/<control-user>/log/control-plane.log</string>
     <key>StandardErrorPath</key><string>/Volumes/<data-volume>/home/<control-user>/log/control-plane.log</string>
   </dict>
   </plist>
   ```

   ```sh
   sudo plutil -lint /Library/LaunchDaemons/<label-prefix>.control-plane.plist
   sudo launchctl bootstrap system /Library/LaunchDaemons/<label-prefix>.control-plane.plist
   ```

4. **[host:sudo]** Publish the console on the tailnet, only once the control
   plane serves it on `<socket-path>` and not on its loopback port. Until
   then, skip this step and leave the console off (H32):

   ```sh
   sudo /opt/homebrew/bin/tailscale serve --bg unix:/Volumes/<data-volume>/home/<control-user>/run/console.sock
   sudo /opt/homebrew/bin/tailscale serve status
   ```

   Run both `<agent-user>` checks in H32's Verify. If either reaches the
   console, run `sudo /opt/homebrew/bin/tailscale serve reset`.

Rollback: `sudo /opt/homebrew/bin/tailscale serve reset`; per service
`sudo launchctl bootout system/<label>` and `sudo rm
/Library/LaunchDaemons/<label>.plist`; `brew uninstall openjdk@25`.

## 12. End of setup (H11)

1. **[host:sudo]** Remove the temporary sudo rule:

   ```sh
   sudo rm /etc/sudoers.d/setup-temp && sudo visudo -c
   ```

Rollback: recreate it as in step 6.3.

## 13. Verify across a restart (H13, H27, H28)

1. **[host:sudo]** `sudo shutdown -r now`.
2. **[laptop]** Without logging in to the desktop:

   ```sh
   ssh <admin-user>@<host> 'who; fdesetup status; diskutil apfs list | grep -A6 -E "Name: *<data-volume> " | grep FileVault'
   ```

   Expected: no users, `FileVault is Off.`, `FileVault: Yes (Locked)`.
   Check that the temporary sudo rule is gone (H11):

   ```sh
   ssh -t <admin-user>@<host> 'sudo grep -rh NOPASSWD /etc/sudoers.d'   # only the start-factory-services rule
   ```

3. **[laptop]** Unlock, then run every `Verify` block in
   [spec.md](spec.md) and fill in the conformance file:

   ```sh
   ssh -t <admin-user>@<host> unlock
   ```

## After every restart

```sh
mosh <admin-user>@<host> -- tmux new -A -s main   # [laptop]
diskutil apfs list | grep -A6 -E "Name: *<data-volume> " | grep -E 'Mount Point|FileVault'
# [host] before: Not Mounted, Yes (Locked). If it is already unlocked, someone unlocked it; find out who before going on.
unlock                                             # [host], type the passphrase
```

Or supply the passphrase from a store on the laptop, with no prompt on the
host and no `-t`. The store is a file on the laptop encrypted to a key that
asks for your fingerprint or login password in a system dialog on every
decryption, for example `age` with an `age-plugin-se` identity bound to the
laptop's Secure Enclave (H20):

```sh
age --decrypt -i <identity> <store> | ssh <admin-user>@<host> unlock   # [laptop], approve the dialog
```

The passphrase passes through no shell variable, file or argument on the
laptop. Approve only a dialog you started: an agent running as you can raise
the same dialog, or change the command, `age` or your shell startup files to
capture the passphrase at your next approval (H20).

Then check, on the host:

```sh
diskutil apfs list | grep -A6 -E "Name: *<data-volume> " | grep -E 'Mount Point|FileVault'  # /Volumes/<data-volume>, Yes (Unlocked)
ls -ld /Volumes/<data-volume>/home/*            # drwx------, each owned by its user
sudo launchctl list | grep '<label-prefix>\.'   # every service with a PID
```

`ssh -t <admin-user>@<host> unlock` does the same as typing it on the host, in
one line; `-t` gives the hidden prompt a terminal.

Never do this:

- Do not log in to the host's desktop while `<data-volume>` is locked. macOS
  shows an unlock dialog with "Remember this password in my keychain";
  accepting it stores the passphrase on the host (H13).
- Do not put a passphrase in a file, a script, an exported variable or an
  agent session (H20). The laptop store above is the one exception: it is
  encrypted, and only your approval decrypts it.

## If the host is stolen

A stolen host gives the thief unlimited offline attempts at the passphrases,
so revoke every credential the same day, from the private revocation list (H22). At least:

1. **[manual]** Claude: sign out of all sessions in the account settings and
   revoke the tokens created for the host.
2. **[manual]** GitHub: revoke the host's tokens, keys and app installations.
3. **[manual]** Tailscale: remove `<host>` in the admin console.
4. **[laptop]** Delete any SSH key pair that exists only for reaching the
   host.
5. **[manual]** Every other service an agent logged in to: revoke its token.

## Troubleshooting

### `sudo: tailscale: command not found`

**Symptom**: `sudo tailscale ...` prints `command not found`.
**Cause**: `sudo` searches only its `secure_path`, which lacks
`/opt/homebrew/bin`.
**Fix**: use full paths, for example `sudo /opt/homebrew/bin/tailscale`.

### `mosh` fails with `mosh-server: command not found`

**Symptom**: `mosh <user>@<host>` exits before the session starts.
**Cause**: the user's `~/.zshenv` lacks Homebrew's `shellenv`; non-interactive
SSH commands read no other startup file.
**Fix**: add the line as in step 3.2 or 7.2.

### `Host key verification failed` for the Tailscale name

**Symptom**: non-interactive `ssh <user>@<host>` fails, while `<host>.local`
works.
**Cause**: `known_hosts` knows only the `.local` name.
**Fix**: step 4.4.

### SSH closes the login of a new user

**Symptom**: `ssh <dev-user>@<host>` authenticates and closes at once.
**Cause**: the user is not in `com.apple.access_ssh`.
**Fix**: `sudo dseditgroup -o edit -a <user> -t user com.apple.access_ssh`.

### `unlockVolume` cannot find the volume

**Symptom**: `unlock` reports that the volume or disk does not exist.
**Cause**: the volume UUID does not change across boots, so the drive is
missing, not seen, or was erased and recreated.
**Fix**: check the drive is connected and compare the UUID:
`diskutil apfs list | grep -B4 "Name: *<data-volume> " | grep "Volume UUID"`.
Update `unlock` and the conformance file if the volume was recreated.

### `unlock` fails at the prompt

**Symptom**: `unlock` waits with no prompt, or the passphrase echoes.
**Cause**: `ssh` without `-t` and nothing piped in, so `unlock` reads stdin
instead of a terminal.
**Fix**: use `ssh -t`, pipe the passphrase from the laptop store, or unlock by
hand and start the services:

```sh
read -rs P; printf %s "$P" | diskutil apfs unlockVolume <volume-uuid> -stdinpassphrase; unset P
sudo launchctl kickstart system/<label>
```

### A factory service exits 78 after a restart

**Symptom**: `sudo launchctl print system/<label>` shows last exit code 78.
**Cause**: expected before the unlock: the working directory is on the locked
volume.
**Fix**: run `unlock`.

### The host does not come back after a restart

**Symptom**: `ssh` and `mosh` time out on `<host>` and `<host>.local`, after
the network is back.
**Cause**: in order of likelihood: the laptop's Tailscale client is
disconnected; the host did not rejoin the network or did not start; with
FileVault on, it waits at the pre-boot screen.
**Fix**: on the laptop, run `tailscale status` and connect the client if it is
off. Otherwise attach a keyboard and screen to the host and check
`fdesetup status` is `Off`.

### SSH times out at pre-boot with FileVault on

**Symptom**: with FileVault on, SSH to the host after a restart times out.
**Cause**: the pre-boot environment does not reach the network on every
setup; Wi-Fi may not come up there, and Ethernet is the more reliable path.
**Fix**: keep FileVault off (H15).
