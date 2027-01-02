# S2: Colima, Testcontainers and the workspace mount on <host> (epic premise P2)

> Scrubbed copy of a private spike report. Instance values are placeholders, and the `probes/` files and setup steps it cites stay private.

## Conclusion

P2 is verified on <host>: all six items pass. The lock of `data` took
three forms of the job; only one run from the system launchd domain, which
first ends each user's launchd domain, locked it.

- Colima's LaunchDaemon waits through the reboot (`runs = 0` before the
  unlock) and runs after the unlock, started by `start-factory-services`,
  with the VM's disk and images intact.
- Colima comes back from a lock and unlock of `data` the same way: after
  the second unlock it runs again (`runs = 2`), Docker answers, and the
  VM's marker file, its four images and its `1.9G` are unchanged.

- Testcontainers 2.0.5 works as `<agent-user>` through a socket proxy in front of
  Colima's Docker: a Postgres container answers JDBC, with Ryuk disabled.
- The proxy refuses bind mounts whose source is outside the probe's tree or
  is a socket, and allows one inside it. It does not refuse privileged
  containers or host namespaces, so against a hostile client the bind filter
  is no boundary: a privileged container has root over the VM, and so over
  the whole virtiofs share of `/Volumes/data/work`. That is reasoned from
  what `--privileged` grants, not tried. C5's real proxy must
  refuse privileged containers and host namespaces as well as binds.
- On the virtiofs mount `/Volumes/data/work`, sequential write matches the
  VM's own disk (1.7 GB/s each) and read is slower (5.9 GB/s against
  8.7 GB/s); small-file work is much slower: untarring 5000 files of 1 KiB
  took 1.92 s against about 0.06 s.
- Files a container writes into `work/<agent-user>` land on the host as
  `<control-user>:factory-work-<agent-user>` with the container's mode, whatever uid
  wrote them, so D6's separation holds and `<dev-user>` cannot read them. A file a
  container writes with mode 600 is unreadable to `<agent-user>`.

Run on 2026-12-22, host `<host>`, Colima's VM with Docker 29.5.2 (API
1.54), Ubuntu 24.04.4 LTS: S2.1 to S2.6 from 00:47 CET, S2.7 as
`<admin-user>` after the reboot (10:37) and before the unlock (10:44), S2.8
to S2.12 from 10:46, the lock at 11:20:37; the second unlock, S2.13, S2.14
and the teardown S2.15 on 2027-01-02 from 12:12 CET. Outputs:
`probes/out/`, files `s2.1.txt` to `s2.15.txt`, the failed
lock runs' `s2.11-1.txt`, `s2.11-2.txt` and `s2.12-1.txt`, and
`s2-proxy.log`.

## Items

The proxy is `probes/s2/proxy.py`, run as `<control-user>`
on `/Volumes/data/work/<agent-user>/s2/proxy.sock` (group `factory-work-<agent-user>`,
mode 660), forwarding to Colima's socket; setup.md's S2 introduction
describes what it refuses.

| # | Item | Result | Command | Output |
|---|---|---|---|---|
| 1 | Colima's LaunchDaemon runs after the reboot and the unlock, started by `start-factory-services` and not before the unlock | pass | S2.7, as `<admin-user>` before the unlock: `launchctl print system/<label-prefix>.colima \| grep ...; diskutil apfs list \| grep ...`; S2.8, as `<dev-user>` after it: wait for `kd info`, then `launchctl print ...; kc colima status; kd ps; kd images` | S2.7: `state = not running`, `runs = 0`, `last exit code = (never exited)`, `Mount Point: Not Mounted`, `FileVault: Yes (Locked)`. S2.8: `state = running`, `runs = 1`, `pid = 594`; `colima is running using macOS Virtualization.Framework`, `mountType: virtiofs`; `kd ps` its header; `postgres:17-alpine`, `alpine:3`, `alpine:3.22`, `alpine:3.17` |
| 2 | Colima survives a lock and unlock of `data`: running again, VM and disk intact, `docker ps` works | pass | S2.9 to S2.14; S2.14, after the owner's unlock: wait for `kd info`, then `launchctl print system/<label-prefix>.colima \| grep ...; kc colima ssh -- ls -l /var/tmp/s2-lock-marker; kd ps; kd images ...; sudo du -sh .../.colima; sudo tail -3 .../colima.log` | S2.9: the four images, `1.9G`, `runs = 1`, `pid = 594`. S2.11's lock job, a one-shot LaunchDaemon `io.kentra.spike.s2-lock` running `probes/s2/lock.sh`, locked `data` on its third form (Notes): `bootout user/<uid> exit 0`, `bootout user/<uid> exit 0`, `bootout user/<uid> exit 0`, `held outside Spotlight: 0`, `APFS Volume is now unmounted and locked`, `lockVolume exit 0`, `Locked: Yes`, Colima `state = not running`; S2.12: `Mount Point: Not Mounted`, `FileVault: Yes (Locked)`. S2.13: `Mount Point: /Volumes/data`, `Locked: No`. S2.14: `state = running`, `runs = 2`, `pid = 7451`; `-rw-r--r-- 1 root root 0 Dec 22 10:53 /var/tmp/s2-lock-marker`; `CONTAINER ID   IMAGE ...` (header only); `postgres:17-alpine`, `alpine:3`, `alpine:3.22`, `alpine:3.17`; `1.9G`; `level=info msg="keeping Colima in the foreground, press ctrl+c to exit..."` |
| 3 | Testcontainers for Java works through a socket proxy, run as `<agent-user>` | pass | S2.2: `DOCKER_HOST=unix:///Volumes/data/work/<agent-user>/s2/proxy.sock TESTCONTAINERS_RYUK_DISABLED=true .../java -cp 'lib/*' org.junit.platform.console.ConsoleLauncher execute --select-class io.kentra.s2.S2Test ...` | `postgresAnswersAJdbcQuery() ✔`, `bindOutsideTheProbeTreeIsRefused() ✔`, `bindInsideTheProbeTreeWorks() ✔`; `[         3 tests successful      ]`; `Container is started (JDBC URL: jdbc:postgresql://localhost:32768/test?loggerLevel=OFF)` |
| 4 | The proxy refuses a bind source outside `/Volumes/data/work/<agent-user>/s2` and allows one inside | pass | S2.2 test B; S2.3: three `POST /v1.44/containers/create` with `Binds` `/Volumes/data/work/<dev-user>`, `/var/run/docker.sock`, `.../s2/proxy.sock`, then one with a `Mounts` bind of `.../s2/bench`, then `DELETE` | `{"message": "s2-proxy refused: bind source /Volumes/data/work/<dev-user> is outside /Volumes/data/work/<agent-user>/s2"} http 403`, the same for `/var/run/docker.sock`, `... /Volumes/data/work/<agent-user>/s2/proxy.sock is a socket"} http 403`; then `{"Id":"c0124359...","Warnings":[]} http 201`; `http 204` |
| 5 | How fast a container reads and writes on the virtiofs mount against the VM's own disk | pass (measured) | S2.5: `kc sh /Users/Shared/kentra-spikes/probes/s2-bench.sh` | virtiofs: write `268435456 bytes (256.0MB) copied, 0.144664 seconds, 1.7GB/s`, read `0.042076 seconds, 5.9GB/s`, untar `real 0m 1.92s`, walk `real 0m 0.02s`, delete `real 0m 0.34s`; overlay: write `0.146815 seconds, 1.7GB/s`, read `0.028760 seconds, 8.7GB/s`, then `real 0m 0.06s`, `real 0m 0.00s`, `real 0m 0.02s` |
| 6 | Container writes into `work/<agent-user>` get an owner, group and mode that keep D6's separation, and `<dev-user>` still cannot read `work/<agent-user>` | pass | S2.6: `kc sh .../s2-perm.sh`; `sudo ls -la /Volumes/data/work/<agent-user>/s2/perm`; `sudo -u <agent-user> cat .../by-root`, `.../by-root-600`; `sudo -u <dev-user> ls /Volumes/data/work/<agent-user>`; `sudo -u <dev-user> cat .../by-root` | `-rw-r--r--  1 <control-user>  factory-work-<agent-user>  5 ... by-root`, `-rw-------  1 <control-user>  factory-work-<agent-user>  7 ... by-root-600`, `-rw-r--r--  1 <control-user>  factory-work-<agent-user>  8 ... by-uid-1000`, `drwxr-xr-x  2 <control-user>  factory-work-<agent-user>  64 ... dir-by-root`; `root`; `cat: .../by-root-600: Permission denied`; `ls: /Volumes/data/work/<agent-user>: Permission denied`; `cat: .../by-root: Permission denied` |

Verdict: verified

### Notes on the items

- Item 1: S2.8's fourth image, `alpine:3`, is referenced by no spike step
  or probe (S1, S2, S3, S6, setup.md section 15), and the proxy's log of
  S2.2 pulls only the other three, so it predates the spikes; S2.15 records
  its dates and keeps it. It was in the VM after the reboot, so it shows
  the disk came through as well as the three images of S2.2 do.
- Item 2, the baseline (S2.9, 10:53:44): the marker's `touch` printed
  nothing, and its listing failed, `Error: unknown shorthand flag: 'l' in
  -l`: `colima ssh` read `-l` as its own flag. setup.md now passes `--`.
  The images were the four of S2.8, the VM's directory `1.9G`, `state =
  running`, `runs = 1`, `pid = 594`.
- Item 2, after the unlock (S2.14, 2027-01-02 12:13:11): the marker's
  time, `Dec 22 10:53`, is the minute of S2.9's `touch`, so the `touch`
  had worked and the file outlived the stop, the lock and the unlock.
  Colima's log shows the restart by `start-factory-services` at 12:11:35
  (`probes/out/s2.13.txt`,
  `probes/out/s2.14.txt`).
- Item 2, the stop (S2.10): `colima stop` ended with `done`, but the
  LaunchDaemon's `colima start --foreground` stayed, `state = running`,
  until `sudo launchctl kill TERM system/<label-prefix>.colima`; then
  `state = not running`, `last exit code = 0`.
- Item 2, the lock (S2.11, S2.12): `data` locked at 11:20:37 on the
  third form of the job, a one-shot LaunchDaemon in the system domain,
  `io.kentra.spike.s2-lock`, bootstrapped from a `<dev-user>` session that ended
  at once. Ten seconds later it booted out the user domains of `<dev-user>`,
  `<agent-user>` and `<control-user>`, each `exit 0`; nothing but Spotlight then held
  a file on `data`, and `diskutil apfs lockVolume`, without `force`,
  unmounted and locked it in the same second. Spotlight's open files did
  not stop the unmount. Afterwards no process of the three users was left
  (`probes/out/s2.11.txt`,
  `probes/out/s2.12.txt`).
- Item 2, the two failed forms: both ran from a `<dev-user>` session as `nohup
  sudo -n /bin/sh -c`. The first waited 10 minutes for `lsof` to list
  nothing on `data` and gave up at 11:04:51 with `Mount Point:
  /Volumes/data`. Holding files were Spotlight, `mds` (`/Volumes/data` and
  its `.Spotlight-V100` store) and `mds_store`, and one `secd` each for
  `<dev-user>`, `<agent-user>` and `<control-user>`, on `Library/Keychains/.../keychain-2.db`
  in the user's home, still running with no session open
  (`probes/out/s2.11-1.txt`). The second booted
  out `<dev-user>`'s domain first, the one the job ran in; after it `id: <agent-user>:
  no such user` and `Boot-out failed: 141: Reentrancy avoided` for `<agent-user>`
  and `<control-user>`, `<agent-user>`'s `secd` stayed, and at 11:17 `diskutil`
  printed `Unable to run because unable to use the DiskManagement
  framework` (`probes/out/s2.11-2.txt`;
  `probes/out/s2.12-1.txt` holds the reads of
  both).
- Item 3: Ryuk is disabled because its container binds the Docker socket,
  which the proxy refuses; each test closes its own containers.
  Testcontainers' own check that it can bind a file bound
  `/private/tmp/.testcontainers-tmp-...`, which the proxy refused; it logged
  `Unable to mount a file from test host into a running container` and
  carried on.
- Item 4: `s2-proxy.log` holds five `REFUSED` lines, as expected: the
  Testcontainers check, test B and the three of S2.3 (S2.4,
  `probes/out/s2.4.txt`: `proxy stopped`, 48 lines).
- Item 4, the gap: the proxy passes privileged containers and host
  namespaces through unchanged, by design of this probe (setup.md, S2
  introduction). Step S2.5 itself ran a `--privileged` container, though
  through `kc` and not the proxy. A client of a proxy like this one can ask
  for `--privileged` or `--pid host` and leave the container's limits,
  which defeats the bind filter against a hostile client. C5's real proxy
  must refuse `HostConfig.Privileged`, host PID, network, IPC and UTS
  namespaces, and added capabilities and devices, as well as the binds this
  probe refuses.
- Item 5: the overlay block's three times printed out of order: `-- untar
  5000 files of 1 KiB` is followed directly by the walk's header, then two
  `real` lines (0.06 s, 0.00 s), then the delete's (0.02 s). Read in order,
  untar 0.06 s, walk 0.00 s, delete 0.02 s, which is how setup.md records
  them. The virtiofs block printed in order.
- Item 5: no number was expected in advance; the item passes on being
  measured. Small-file work on virtiofs is about 30 times slower for the
  untar (1.92 s against 0.06 s) and 17 times for the delete (0.34 s against
  0.02 s); a Gradle build in a container on the mount pays that cost.
- Item 6: inside the container the files are `0 0` (root); on the host
  they are `<control-user>`'s, the user Colima's VM runs as, with group
  `factory-work-<agent-user>` from the directory's setgid bit. The container's
  `chown` printed nothing. `<agent-user>` reads `by-root` and not `by-root-600`: a
  tool in a container that writes private files makes them unreadable to
  `<agent-user>` on the host.

## Method

- Step S2.1 first used `nohup` to keep the proxy running after the SSH
  command returned. Over a non-interactive `ssh` it printed `nohup: can't
  detach from console: No such process` and started nothing. The step now
  ignores `SIGHUP` with `trap "" HUP` in the `sh -c` that `exec`s the proxy;
  the rerun gave `srw-rw----  1 <control-user>  factory-work-<agent-user> ...
  proxy.sock`, one `python3` process (pid 7937) and `listening on
  /Volumes/data/work/<agent-user>/s2/proxy.sock allowed root
  /Volumes/data/work/<agent-user>/s2 pid 7937`
  (`probes/out/s2.1.txt`). The `nohup` line stays at the
  top of `s2-proxy.log`.
- `probes/s2/test_proxy.py` passed its 14 tests on
  the mini as `<agent-user>` and on the MacBook on 2026-12-13, against a fake
  Docker daemon.
- The bench, `probes/s2/bench.sh`, runs one privileged
  container, so it can drop the VM's page cache between write and read.

## Cleanup

Nothing of S2 is left on the host. S2.4 stopped the proxy on 2026-12-22
(`proxy stopped`). S2.15 ran on 2027-01-02 at 12:13:21, after S3.2
(`probes/out/s2.15.txt`):

```text
bootout exit 0
2026-12-04T01:26:11.069992516Z 2026-12-13 15:08:14.539819443 +0000 UTC
Untagged: postgres:17-alpine
Deleted: sha256:84962f84a57fd2e6333de040999ad81cb6497e10bbf428579955fec06c5db325
Untagged: alpine:3.22
Deleted: sha256:49340b346798875b5592e5d420241f2f9cfba5f47e62ebb1446a1b34734e898f
Untagged: alpine:3.17
Deleted: sha256:8fc3dacfb6d69da8d44e42390de777e48577085db99aa4e4af35f483eb08b989
Error: unknown shorthand flag: 'f' in -f
[colima ssh usage, 12 lines]
time="2027-01-02T12:13:21+01:00" level=fatal msg="unknown shorthand flag: 'f' in -f"
IMAGE      ID             DISK USAGE   CONTENT SIZE   EXTRA
alpine:3   694479177966       13.6MB         4.29MB
/Users/Shared/kentra-spikes
```

`alpine:3` was created on 2026-12-04 and last tagged on 2026-12-13, before
the spikes, so it stays. `work/<agent-user>` listed nothing. The marker's removal
failed the way S2.9's listing did: `colima ssh` read `-f` as its own flag.
setup.md's S2.15 now passes `--`; run that way at 12:13:28, it removed the
marker:

```text
rm exit 0
ls: cannot access '/var/tmp/s2-lock-marker': No such file or directory
time="2027-01-02T12:13:28+01:00" level=fatal msg="exit status 2"
```

S0.3 then showed `<label-prefix>.colima` as the only `io.kentra` job in
the system domain, the lock job gone, and `kd ps -a` its header alone
(`probes/out/s0.3.txt`):

```text
$ kc launchctl print system | grep <label-prefix>
		    7451      0 	<label-prefix>.colima
$ launchctl print system | grep io.kentra
		    7451      0 	<label-prefix>.colima
$ kd ps -a
CONTAINER ID   IMAGE     COMMAND   CREATED   STATUS    PORTS     NAMES
```

## Amendments

- H37 (One container VM, owned by the control-plane user): add the bullet
  "A socket the control plane hands out refuses a container create or
  update that binds a host path outside the requesting user's tree or binds
  a socket, mounts a `device` volume, sets `Privileged`, joins a host
  namespace, or adds capabilities or devices." Why: on <host>, a
  proxy that filters binds alone passes a privileged container, which has
  root over the VM and every path the VM mounts.
- H37, Why: add "Testcontainers runs with Ryuk disabled
  (`TESTCONTAINERS_RYUK_DISABLED=true`) behind such a socket, because Ryuk's
  container binds the Docker socket."
- H37, Why: replace "Not yet tested on a host: the LaunchDaemon start after
  the unlock, and the VM across a lock and unlock of the data volume." with
  "Tested on <host>: the LaunchDaemon waits through a reboot and starts
  from the unlock with its VM's disk intact, and after a lock and unlock of
  the data volume it runs again with its VM's disk, images and files
  unchanged."
- H37 or the lock procedure that owns it: stopping Colima is `colima stop`
  and then `launchctl kill TERM` on the LaunchDaemon, since `colima start
  --foreground` stays up after its VM stops. A lock of `data` runs from
  the system launchd domain, never from a user's session, and first boots
  out the launchd domain of every user whose home is on `data`: a user's
  `secd` outlives the last session and keeps the user's keychain on `data`
  open, and a job inside a user's domain breaks when that domain goes.
  Spotlight's open files on `data` do not stop `lockVolume`.
