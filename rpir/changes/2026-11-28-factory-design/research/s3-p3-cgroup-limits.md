# S3: cgroup limits in the Colima VM on <host> (epic premise P3)

> Scrubbed copy of a private spike report. Instance values are placeholders, and the `probes/` files and setup steps it cites stay private.

## Conclusion

P3 is verified on <host>. A parent cgroup created through `docker run
--cgroup-parent` holds two containers, and `memory.max` and `cpu.max` set on
that parent cap both together. Both limits changed on the running parent
and took effect at once, with no container restart: lowering `memory.max`
to 256M got the new allocation killed while the holder lived, raising it
let the same allocation through, and `cpu.max` moved the pair from 51% to
152% of one CPU.

Three facts shape how the control plane applies these limits:

- Docker in the VM uses the `cgroupfs` driver, so the parent is a path,
  `/s3probe`, at `/sys/fs/cgroup/s3probe`, not a systemd slice.
- Writing the parent's files needs root in the VM with the VM's cgroup
  namespace. The probe used a privileged helper container with
  `--cgroupns host --pid host` and `/sys/fs/cgroup` mounted.
- `memory.max` binds only with `memory.swap.max` at 0 on the same parent;
  the probe set both.

Run on 2026-12-22 (containers started `2026-12-21T23:48:11Z`), host
`<host>`, Colima's VM with Docker 29.5.2, Ubuntu 24.04.4 LTS, kernel
`6.8.0-117-generic`, 2 CPUs, as `<control-user>` through `kc` (setup.md step
S3.1). Output: `probes/out/s3.1.txt`.

## Items

Probe: `probes/s3/cgroup.sh`, run by setup.md step
S3.1:

```bash
kc sh /Users/Shared/kentra-spikes/probes/s3-cgroup.sh 2>&1 | tee -a /Users/Shared/kentra-spikes/s3.1.txt
```

It starts `s3-a` and `s3-b` (`alpine:3.22`, `sleep 3600`) with
`--cgroup-parent /s3probe` and reads and writes the parent through the
helper `s3-ctl`. Every row quotes `s3.1.txt`.

| # | Item | Result | Command | Output |
|---|---|---|---|---|
| 1 | A parent cgroup created through `docker run --cgroup-parent` holds two containers | pass | `docker run -d --rm --name s3-a --cgroup-parent /s3probe alpine:3.22 sleep 3600`, the same for `s3-b`; `cat /proc/<pid>/cgroup` for each | `s3-a cgroup: 0::/s3probe/5ed7d694...`, `s3-b cgroup: 0::/s3probe/34355da1...`; two children under the parent, each child's own `memory.max` `max` |
| 2 | `memory.max` on the parent caps the two containers together | pass | with `s3-a` holding about 150 MB: `echo 256M > memory.max` on the parent, then `s3-b` asks for 200 MB more with `oom_score_adj` 1000 | `memory.max = 268435456`; `s3-b exit 137`; `memory.current` `151220224` (the holder lives); `memory.events` `oom_kill 1`; `memory.swap.current` `0` |
| 3 | `cpu.max` on the parent throttles them | pass | a busy loop in each container; `echo "50000 100000" > cpu.max`; `usage_usec` and `nr_throttled` from the parent's `cpu.stat` over 5 s | `cpu.max = 50000 100000`; `parent used 51% of one CPU over 5 s; nr_throttled +51, now 51` |
| 4 | Both limits change on the running parent and take effect without a restart | pass | `echo 1G > memory.max` and the same 200 MB request; `echo "150000 100000" > cpu.max` and the same measure; `docker inspect -f '{{.Name}} started {{.State.StartedAt}} restarts {{.RestartCount}}'` before and after | `s3-b got its 200 MB`, `s3-b exit 0`, `memory.peak` `552493056`; `parent used 152% of one CPU over 5 s; nr_throttled +50, now 102`; `/s3-a started 2026-12-21T23:48:11.556807224Z restarts 0` and `/s3-b started 2026-12-21T23:48:11.623698406Z restarts 0`, identical at start and end |

Verdict: verified

### Notes on the items

- Item 2: setup.md expected a `Killed` line from `s3-b`'s shell; none
  printed. The kill shows in `s3-b exit 137` (128 + `SIGKILL`) and in
  `oom_kill 1`. `memory.events` also shows `max 54` and `oom 2`: the parent
  hit its limit 54 times and the kernel reclaimed before it killed once.
- Item 2: `memory.peak` `301740032` after the drop is above 256M because
  the peak counts from before the drop, when the parent's limit was 1G.
- Item 4: `memory.peak` `552493056` after the raise is above 268435456, so
  the parent held more than the old limit without a restart. How the peak
  exceeds the 350 MB the two containers asked for was not examined.
- Item 4: the probe also set `memory.max` 1G, `memory.swap.max` 0 and
  `cpu.max max` on the running parent before the first load; each write
  read back (`memory.max = 1073741824`, `memory.swap.max = 0`, `cpu.max = max
  100000`).
- The VM has 2 CPUs, so the 150% target in item 4 was reachable.

## Method

- The helper `s3-ctl` runs `--privileged --cgroupns host --pid host -v
  /sys/fs/cgroup:/sys/fs/cgroup`. It is how a root process in the VM reaches
  the parent's files; the control plane needs an equivalent path, for
  example `colima ssh` with `sudo`, which this spike did not try.
- `put` writes a file through `s3-ctl` and reads it back, so every limit
  line in the output is the kernel's value, not the value written.
- CPU is measured from the parent's own `cpu.stat`, so the figure is the
  two containers together.

## Cleanup

The script cleans up on exit. Its own cleanup output, from `s3.1.txt`:

```text
parent cgroup removed
no s3- container left
```

S3.2, the teardown after S2.14, ran on 2027-01-02 at 12:13:21 CET
(`probes/out/s3.2.txt`):

```bash
{ kd rm -f s3-a s3-b s3-ctl; kd ps -a --filter name=s3- --format '{{.Names}}'; echo end; } 2>&1 | tee -a /Users/Shared/kentra-spikes/s3.2.txt
```

```text
end
```

`docker rm -f` printed nothing for the three containers, already gone, and
no `s3-` container was listed. S0.3 then showed `kd ps -a` with its header
alone (`probes/out/s0.3.txt`). The probe's image,
`alpine:3.22`, went with S2.15.

## Amendments

None. The host spec has no rule on per-task resource limits; the three
facts in the Conclusion bear on the control plane's design, not on a host
rule.
