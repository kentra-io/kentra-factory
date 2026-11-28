# Colima as the factory host's container runtime

Researched 2026-11-28. Evidence: three lookups (Colima and Lima docs, alternatives, Docker resource controls), a spike on an Apple silicon Mac running macOS 26.6.1, and an advisor's re-run of the spike. No further lookups were dispatched.

## Conclusion

- **Answer:** Yes, Colima fits. Use one Colima instance for the factory, with these settings.
  - **VM:** `--vm-type vz` with virtiofs. Add `--vz-rosetta` only if amd64 images are needed. Size the VM once for the whole factory, for example 10 to 12 CPUs and about 75 to 80% of host memory. Do the reallocation inside the VM, not by resizing it. Changing the VM's CPU or memory needs a restart, and Virtualization.framework does not fully return freed guest memory to the host.
  - **Mounts:** start with `--mount none`, then add only an explicit, space-free workspace path on the external volume (for example `/Volumes/factory/work`). With no mounts, containers see no host files. That was verified twice.
  - **Data location:** set both `COLIMA_HOME` and `LIMA_HOME` to directories on the external volume, and create them before the first `colima start`. If the directory does not exist, Colima silently falls back to `~/.colima`. With `LIMA_HOME` set, the VM root disk and the Docker data disk (`/var/lib/docker`, which holds images and volumes) are sparse files under it. The volume path must contain no spaces.
  - **Start after unlock:** run Colima as a LaunchDaemon with `UserName` set to the control-plane user, and set `HOME`, `COLIMA_HOME`, `LIMA_HOME` and `PATH`. Do not load it at boot. The unlock procedure bootstraps it after the volume is mounted, and the control plane waits for the socket. This is inferred from the Homebrew plist and limactl's entitlements, not observed. It is the first thing to test on the mini.
  - **Owner:** the control-plane user owns the VM and the raw Docker socket (mode 0600). No agent or dev session ever sees that socket.
  - **Attribution and control:** the control plane runs an enforcing socket proxy with one unix socket per task. On `containers/create` it forces the `factory.org`, `factory.project` and `factory.task` labels and a `--cgroup-parent` of `/factory/<project>/<task>`. It also denies dangerous create bodies. It measures through `docker stats`, `docker events` and `docker system df`. Hard caps use `docker update` per container. Priority uses `cpu.weight`, and optionally `memory.low`, `memory.high` and `memory.max`, written on the project and task parent cgroups as root inside the VM (`limactl shell`).
  - **Main risks:**
    1. Headless start from launchd is untested.
    2. The proxy is the only enforcement point. The prototype was bypassed by a URL-encoded path and by mounting the Docker socket, so production needs an allowlist and body checks.
    3. Containers can reach host services bound to 127.0.0.1, including the control plane, so those ports need authentication or a firewall.
    4. Lowering a memory cap below current use OOM-kills the container, and `docker update` still reports success.
    5. Ryuk needs the Docker socket mounted, which the proxy must deny. Disable Ryuk and have the control plane reap containers by task label when a task ends.
    6. All agent sessions share one OS user, so one agent can connect to another task's socket. Labels then attribute the work correctly per socket, but nothing stops an agent from using the wrong socket.
    7. The data disk only shrinks after `fstrim`. Run it periodically.
  - **Alternatives:** none is preferred. Apple's `container` has no confirmed Docker API or Testcontainers support, and it runs one VM per container, which defeats a shared cgroup tree. Watch it. Podman machine is the fallback if Colima fails the headless test. OrbStack needs a paid per-user licence. Docker Desktop and Rancher Desktop are GUI apps.
- **Verdict:** fits, conditional on a headless launchd test on the mini.
- **Confidence:** medium-high. CPU control, cgroup parents, labels through the proxy, mounts and disk placement were each observed, most of them twice. The start path that matters most was not.
- **Rests on:** the spike and the advisor run (Colima 0.10.3, Lima 2.1.4, Docker Engine 29.5.2, Ubuntu 24.04 VM, cgroup v2); Docker's resource-constraint and `docker update` docs; Colima's FAQ and README; Lima's mount docs.
- **Untested:**
  - a LaunchDaemon start outside a GUI session, and whether `COLIMA_HOME` holds across restart and launchd
  - Colima on a real external APFS volume, including after a lock and unlock
  - Testcontainers and Ryuk through the proxy
  - virtiofs bind mounts of a workspace: file ownership, speed, and inotify
  - memory controls (`memory.low`, `memory.high`, `memory.max`) on parent cgroups. Only `cpu.weight` was tested there.
  - VM resize, sleep and clock drift
  - whether macOS enforces permissions on the proxy's unix sockets

## Requirement fit

| Requirement | Fit | Evidence | Caveat |
|---|---|---|---|
| Headless after unlock | Likely | The Homebrew plist allows the Background, LoginWindow and System session types. limactl carries only the virtualization and network entitlements. | Not observed. A user LaunchAgent (`brew services`) starts only at login and has reported failures. Use a LaunchDaemon with `UserName`. |
| External-volume data | Yes | `LIMA_HOME` put the root disk and the Docker data disk under the chosen directory (spike). `COLIMA_HOME` was honoured when the directory existed (advisor). | Create both directories first. The path must have no spaces. Colima also caches images in `~/Library/Caches/colima`, so give the owner a home on the external volume, or accept the cache there. |
| Per-task attribution | Yes, through the proxy | Forced labels survived spoofing, compose, exec, attach and chunked raw creates. OOM and die events carry the labels. | A plain `docker run` on the raw socket has no labels. The prototype had two bypasses. BuildKit work is not a labelled container. |
| Monitoring | Yes | Label filters on `/containers/json`; `docker stats` and one-shot stats; `docker events`; `docker system df -v` per volume; `df` inside the VM; `du` against the sparse disk file on the host. | VM totals come from inside the VM (`limactl shell`) or from host process stats of the `limactl hostagent`. No single API was found. |
| Hard caps | Yes | `--memory` maps to `memory.max` and `--cpus` to `cpu.max`, both live. OOM kills are scoped to the container's memcg. | Lowering below current use kills the container at once, with rc=0. The VM has no swap. |
| Flexible reallocation | Yes | Live `docker update` of shares changed the split with no restart. Live writes of `cpu.weight` on parent cgroups changed the project split from 50/50 to 25/75. | Parent cgroup writes need root in the VM. Per-container shares multiply with container count. |
| Multi-user access and isolation | Partly | The raw socket is mode 0600 for its owner. Per-task proxy sockets give each session its own entry point. | One Colima instance belongs to one OS user. Isolation is by proxy policy only. Containers share one kernel and can reach host loopback. |
| Testcontainers | Likely | Testcontainers documents Colima for Go, Java and Node. A raw chunked create with `org.testcontainers` labels passed the proxy. | Not run. Ryuk must be disabled. IPv6 is unsupported. Testcontainers only actively tests Docker and Docker Desktop. |

## Resource control model

Observed under cgroup v2 with the cgroupfs driver.

- **`--cpu-shares`** sets `cpu.weight`. It is a relative weight and work-conserving: it matters only when CPU is contended. The mapping is not linear: 1024 gives 100, 256 gives 35, 2 gives 1 and 262144 gives 10000. So 1024:256 split about 74/26, not 80/20. The control plane should reason in `cpu.weight`. Live: yes.
- **`--cpus`** sets `cpu.max`, a hard ceiling even when CPU is idle. Live: yes. Keep it for safety caps, not for priority, because it wastes idle CPU.
- **`--memory`** sets `memory.max`, the hard cap. Going over it means an OOM kill. Raising it live works. Lowering it below current use kills the container. Before lowering a cap, read `memory.current` and keep a margin above it.
- **`--memory-reservation`** sets `memory.low`. Under cgroup v2 this is a reclaim protection, not a ceiling. Memory below it is kept when the kernel must reclaim. It does not stop a container from growing. Docker's docs still call it a "soft limit", which is the cgroup v1 meaning. Live: yes.
- **`memory.high`** is the throttle knob: above it, the kernel reclaims hard and slows the cgroup without killing it. Docker exposes no flag for it. Write it on a parent cgroup as root. This is inferred from cgroup v2 semantics and was not tested.

What this means for priority:

- Per-container weights do not give per-project priority. Containers are siblings under `/docker`, so a project with N containers gets N times the share.
- Put every container under `/factory/<project>/<task>` through `--cgroup-parent`, forced by the proxy. Then:
  - priority between projects is `cpu.weight` on the project cgroups, changed live as the CEO reprioritises;
  - fairness inside a project is `cpu.weight` on the task cgroups;
  - a reservation for a high-priority project is `memory.low` on its cgroup;
  - a brake on a low-priority project under pressure is `memory.high` on its cgroup;
  - a hard safety cap is `memory.max` on the project or task cgroup, and the same rule applies: never set it below `memory.current`.
- This fits "hard rules enforced, soft rules decided by an agent". The hard rules are `memory.max`, `cpu.max` on runaway containers, and a reserve kept free for the control plane and the VM. The soft rules are weights, `memory.low` and `memory.high`, which can change at any time without killing anything.
- The VM's total is fixed at start. Size it generously and leave the host enough for macOS, the control plane and agent sessions, which run on the host and outside the VM's limits.

## Attribution

- **Labels.** `factory.org`, `factory.project`, `factory.task`. Labels are fixed for a container's lifetime, can be filtered in the API, and appear on every event, including `oom` and `die`. Volumes can carry labels too, which gives per-task disk use through `docker system df -v`. The CEO's sessions can use a task named after their activity. The dev user's RPIR sessions use the project name and the change slug as the task.
- **Why a proxy.** The Docker daemon has no setting for default container labels. Authorization plugins can only allow or deny. They cannot rewrite a request (the current docs do not mention `ModifiedBody`). Off-the-shelf proxies (Tecnativa, wollomatic) filter by path and method but do not inject labels. So the control plane needs its own rewriting proxy. The spike's prototype is about 100 lines of Python standard library.
- **What the production proxy must do:**
  - decode and normalise the path, then match it against an allowlist and deny everything else. The prototype was bypassed by `POST /%63ontainers/create`.
  - on create, force the labels and `HostConfig.CgroupParent`, and clamp `Memory` and `NanoCpus` to the task's limits
  - on create, deny binds of the Docker socket, `/` and other VM paths, and deny any bind outside the task's workspace. Deny `Privileged`, added capabilities, host PID and host network modes, and devices.
  - deny or relabel build, swarm and plugin endpoints. Builds passed through unlabelled. A build can be attributed by running BuildKit as a labelled container, or by charging the build to the task from the session that requested it.
  - pass streams through raw after attach, exec and upgrade. The prototype already does this.
- **Per-task sockets.** One socket per task under a control-plane-owned directory, handed to the session through `DOCKER_HOST`, and removed when the task closes. The spike left a stale socket behind, so creation must clean up first. Agent sessions share one OS user, so socket permissions cannot keep one task's agent off another task's socket. That is acceptable for attribution, since each socket still labels correctly. It is not a security boundary.
- **Reaping.** With Ryuk disabled, the control plane removes containers, networks and volumes labelled with a task when that task ends or its session dies.

## Alternatives

| Option | Status | Why not now |
|---|---|---|
| Apple `container` (Apache-2.0, macOS 26+) | Watch | One VM per container, so there is no shared cgroup tree for priority. No confirmed Docker API, Compose or Testcontainers support. The API server is a launch agent. Partial memory ballooning. Version 1.0 was reported in June 2026 (secondary sources). |
| Podman machine | Fallback | Has CPU, memory and disk flags and a Docker-compatible API. Testcontainers works with configuration but is not actively tested, and rootless needs Ryuk off. Its headless behaviour was not researched. |
| OrbStack | No | Commercial use needs a paid licence per user. Headless start exists through `orb`. Resource controls were not found. Closed source. |
| Rancher Desktop | No | A GUI app with VM-wide limits only. Built on Lima anyway. Headless use is not documented. |
| Docker Desktop | No | Needs a GUI login. Licence terms limit free use. |

## Spike

Run on Colima 0.10.3, limactl 2.1.4, macOS 26.6.1 arm64, with a 2 CPU, 4 GiB, 20 GiB vz profile. An advisor re-ran most of it.

- **Start.** 23 to 34 s with the image cached. `--activate=false` keeps the current docker context.
- **Data location.** `LIMA_HOME` placed the root disk and the data disk under the chosen directory. `COLIMA_HOME` was ignored in the spike because the directory did not exist. The advisor showed that it is honoured once the directory exists. The fallback rewrote `~/.colima/ssh_config` to empty.
- **Mounts.** `--mount none` gives `mounts: null`. Binding host paths gives empty directories created inside the VM. Note that Colima's documented default is a writable `$HOME` mount.
- **Network.** Containers reached a host service bound to 127.0.0.1 through `host.docker.internal`.
- **CPU.**
  - 1024:256 shares split 148%:52%.
  - A live swap to 256:2048 split 33%:167%.
  - A live `--cpus 0.5` capped the container at 50%.
  - Parent cgroups split the projects 50/50 regardless of container count. Live parent weights of 100:300 gave 25/75.
- **Memory.**
  - The reservation maps to `memory.low` and `--memory` to `memory.max`. A live raise worked.
  - A live lower below use killed the container (exit 137) while the command returned 0.
  - Events carried the task labels.
- **Proxy.**
  - Forced labels worked for run, compose, exec, attach and chunked raw creates.
  - The raw socket bypassed it, as expected.
  - The advisor found two more bypasses: a URL-encoded path, and a mounted Docker socket used from inside a container.
  - The spike's evidence that builds work came from a broken script. The advisor's run confirmed that builds do work.
- **Disk.** The sparse data disk grew to 2.2 GB and did not shrink after a delete. `fstrim` brought it back to 112 MB. Colima trims only at boot.
- **Cleanup.** `colima delete` keeps the data disk. `--data` removes it.
- **Not run:** a headless start, Testcontainers, Ryuk, disk growth.

## Sources

- Colima README and FAQ, abiosoft/colima, main branch: https://github.com/abiosoft/colima, https://github.com/abiosoft/colima/blob/main/docs/FAQ.md
- Colima releases: https://github.com/abiosoft/colima/releases
- Colima issues 960, 985 (brew services) and 583 (IPv6): https://github.com/abiosoft/colima/issues/960, https://github.com/abiosoft/colima/issues/985, https://github.com/abiosoft/colima/issues/583
- colima-system, a community root LaunchDaemon setup (unverified): https://github.com/disafronov/colima-system
- Lima configuration and mounts: https://lima-vm.io/docs/config/, https://lima-vm.io/docs/config/mount/
- Docker resource constraints: https://docs.docker.com/engine/containers/resource_constraints/
- docker container update: https://docs.docker.com/reference/cli/docker/container/update/
- Docker Engine API v1.47 spec: https://docs.docker.com/reference/api/engine/version/v1.47.yaml
- Docker authorization plugins: https://docs.docker.com/engine/extend/plugins_authorization/
- Tecnativa docker-socket-proxy: https://github.com/Tecnativa/docker-socket-proxy
- wollomatic socket-proxy 1.14.0: https://github.com/wollomatic/socket-proxy
- Testcontainers: https://golang.testcontainers.org/system_requirements/using_colima, https://java.testcontainers.org/supported_docker_environment, https://java.testcontainers.org/features/advanced_options, https://node.testcontainers.org/supported-container-runtimes
- Apple container README and docs: https://github.com/apple/container, docs/technical-overview.md, docs/resource-usage.md
- OrbStack licensing and headless docs: https://docs.orbstack.dev/licensing, https://docs.orbstack.dev/headless
- Rancher Desktop: https://github.com/rancher-sandbox/rancher-desktop, https://docs.rancherdesktop.io/ui/preferences/virtual-machine/hardware/
- Podman machine init: https://docs.podman.io/en/latest/markdown/podman-machine-init.1.html
- Docker Desktop pricing FAQ: https://www.docker.com/pricing/faq/
- The spike and the advisor run: scripts and logs are kept locally, outside this repository.
