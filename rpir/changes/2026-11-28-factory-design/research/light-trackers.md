# Lightweight issue trackers with custom workflow states

Date: 2026-11-28. Follows [oss-issue-trackers.md](./oss-issue-trackers.md), which picked Plane CE.

## Conclusion

- **Answer:** Vikunja is the best lightweight pick. Kanboard is the runner-up. Both are well under 200 MB: Vikunja measured 51 MiB and Kanboard 34 MiB, against about 1.9 GiB for Plane. Both run as one container with SQLite, and both let an agent create and rename per-project states through the API.
  - **Vikunja** (AGPL-3, Go single binary) gives up a real status field. A state is a bucket in a project's kanban view. Moving a task means moving it between buckets, and listing tasks needs the view ID. Only one bucket can be the Done bucket, and it is tied to the task's `done` flag, so Cancelled is an open task unless we also close it or label it. Labels, comments and parent/sub-task relations all worked through REST. The MCP servers are community-made. Its UI is the most modern of the light options.
  - **Kanboard** (MIT, PHP) gives up a modern UI, and its sub-tasks are checklist items, not full tasks. Its task links can express parent and child, but that is untested. Columns are per project and are exclusive, so a task is always in exactly one state. Its API is JSON-RPC, not REST. The MCP servers are community-made. Kanboard has a reverse-proxy authentication mode that reads the user from a header, which fits our trusted-header plan, but we have not tested it.
  - **Slimming Plane is not a real option.** The all-in-one image measured 1818 MiB, because it still needs external Postgres, Redis, RabbitMQ and S3. No service in the compose file is marked optional. Dropping the space, admin or live services might save a few hundred MB. That still leaves the Django API, workers, Postgres, RabbitMQ, Valkey and MinIO, so the floor stays near 1 GB.
  - **What is lost without custom states.** Board columns that are the states, as in Vikunja and Kanboard, lose little. A task is in one column at a time, and the API can query and move by column. What they lose against Plane is state groups. Plane maps each state to backlog, unstarted, started, completed or cancelled, and its filters and cycle charts use that grouping. Without groups, "is this task finished?" needs our own mapping in the console. Labels in place of states lose more. Nothing stops a task from having two state labels, a state change is not recorded as a transition, and the board does not group by them. Labels should not replace states.
- **Verdict:** Prefer Vikunja over Plane if 51 MiB against 1.9 GiB matters more than a first-class status field and state groups. Keep Kanboard as the fallback if Vikunja's bucket model gets in the way. Plane stays the choice only if we want its richer UI and state groups at about 40 times the memory.
- **Confidence:** High on memory and on the state API, because both were measured on this machine. Medium on day-to-day fit, because nobody has used either UI for real work yet.
- **Rests on:** the spike on this machine (one idle `docker stats` sample per stack after creating 5 tasks, one move, a label and a comment), the Vikunja installing docs, the Kanboard column API docs, and the Plane compose file and AIO docs.
- **Untested:** RAM under load. Trusted-header auth in either tool. Kanboard parent and child task links. Whether Vikunja buckets in one kanban view are enough when a project has several views. The quality of the community MCP servers. Long-term upkeep: Kanboard's 2026 releases are mostly security fixes, and Vikunja added a paid Pro tier in 2.4.0, though no free feature moved behind it.

## Candidates

Idle RAM is measured on this machine (macOS arm64, Colima) unless marked otherwise.

| Tool | Licence | Runtime | Idle RAM | Custom states per project | Via API | API | MCP / CLI | UI | Fit |
|---|---|---|---|---|---|---|---|---|---|
| Vikunja 2.8.0 | AGPL-3 | Go binary, SQLite, 1 container | 51 MiB | Yes, kanban buckets per project view | Yes, `PUT`/`POST /projects/{id}/views/{v}/buckets` | REST, JWT. Tasks, labels, comments, parent/sub-task relations | Community MCP servers | Modern | Best |
| Kanboard 1.2.46 | MIT | PHP, SQLite, 1 container | 34 MiB | Yes, columns per project | Yes, `addColumn`, `updateColumn`, `changeColumnPosition` | JSON-RPC. Tasks, move, tags, comments, sub-tasks | Community MCP servers | Dated | Runner-up |
| Backlog.md 1.57.4 | MIT | Node, host process, files in the repo | 72 to 118 MB | Yes, the `statuses:` line in `backlog/config.yml` | No, config file only | CLI, REST, built-in MCP. Labels, sub-tasks | Built-in MCP and CLI | Local web board | Partial |
| Planka 2.3.1 | PLANKA Community License (fair-code, not OSI) | Node + Postgres 16, 2 containers | 290 MiB | Yes, lists per board | Yes, `POST /boards/{id}/lists` | REST. Cards, labels, comments | None found | Good | Fails licence |
| Leantime 3.17.0 | AGPL-3 | PHP + MariaDB 11, 2 containers | 289 MiB | Yes | UI only. The JSON-RPC call writes a key with no project | JSON-RPC. Tasks, comments, sub-tasks. Tags are a text field | None found | Good | Fails API |
| Redmine 6.1.6 | GPL-2 | Ruby, SQLite, 1 container | 214 MiB | No. Statuses and workflows are global | No REST endpoint for statuses or workflows | REST. Issues, status changes, parent issues. No labels in core | None found | Dated | Fails per-project states |
| Plane CE v1.5.1 | AGPL-3 | 12 to 13 containers | about 1.9 GiB (AIO: 1818 MiB) | Yes, with state groups | Yes | REST, full | Official MCP | Best | Too heavy |

## Ruled out

- **Huly:** about 3.3 GiB, and the platform repo is frozen and no longer maintained.
- **OpenProject:** about 1.9 GiB.
- **Planka:** the licence is fair-code, not open source. Its SSO is paid-only.
- **Leantime:** states can only be set per project in the UI.
- **Redmine:** statuses are global, and the API cannot create them.
- **Taiga:** several services (Django, Angular, events, RabbitMQ, Celery, Postgres). Reports range from 1.5 GB in use to 4 GB recommended.
- **WeKan:** no documented REST API for lists, labels or sub-tasks.
- **Focalboard:** in maintenance mode, with an unfixed 2026 CVE in the standalone build.
- **Forgejo project boards:** no project-board API. A PR that added one was withdrawn in March 2026.
- **git-bug:** only a fixed open or closed status, plus labels.
- **Tasks.md:** no API and no auth.
- **Lific, tix, Plume, Peisear:** single binaries with SQLite, and Lific and tix are MCP-native. Custom per-project states are fixed or unconfirmed, and all are young projects with few users. Lific (Apache-2.0, v3.0.0 on 27 Nov) is worth another look if it adds custom states.
- **Kan, Worklenz:** Postgres stacks with several services. Neither was measured, and custom states via the API are unconfirmed.
- **Trac, MantisBT, Tuleap:** not measured. Trac's last release is from 2023. Tuleap is a large PHP suite.
- **Backlog.md** is a different shape rather than ruled out. It keeps tasks as files in each project's repo, which is as project-local as it gets. But states live in a config file, there are no comments and no auth, and the console would have to read every repo.

## Slimming Plane

- The community compose file has 13 services: web, space, admin, live, api, worker, beat-worker, migrator, Postgres, Valkey, RabbitMQ, MinIO and a proxy. It sets no memory limits.
- `GUNICORN_WORKERS` already defaults to 1. The replica variables already default to one replica each. There is no worker-concurrency setting left to turn down.
- The all-in-one image packs the app services into one container. It measured 1818 MiB with its external Postgres, Redis, RabbitMQ and MinIO, of which 1575 MiB was the AIO container itself. Plane says AIO is for evaluation only and is not supported in production.
- Plane's own minimum is 4 GB of RAM, with 8 GB recommended.
- No source marks space, admin, live, beat-worker or MinIO as optional. Removing them is untested and could break public pages, the admin setup, live collaboration, scheduled jobs or attachments.
- Result: slimming Plane might reach about 1 GB, not 500 MB.

## Sources

- Spike on this machine, 2026-11-28: one stack per tool, exercised through its API, measured with `docker stats --no-stream`, then removed. The results stay in the private workspace.
- Vikunja installing docs: https://vikunja.io/docs/installing/ and the 2.4.0 changelog on vikunja.io (AGPL core, Pro tier).
- Kanboard column API: https://docs.kanboard.org/v1/api/column_procedures/ and API authentication: https://docs.kanboard.org/v1/api/authentication
- Kanboard releases 1.2.49 to 1.2.54: https://kanboard.org/releases/
- Planka licence and editions: https://github.com/plankanban/planka
- Plane community compose file: https://github.com/makeplane/plane/blob/preview/deployments/cli/community/docker-compose.yml
- Plane Docker Compose requirements: https://developers.plane.so/self-hosting/methods/docker-compose
- Plane all-in-one: https://developers.plane.so/self-hosting/methods/docker-aio
- Huly platform repo: https://github.com/hcengineering/platform
- Redmine install guide: https://www.redmine.org/projects/redmine/wiki/RedmineInstall
- Lific: https://github.com/VoidNullable/lific and https://docs.rs/crate/lific/2.6.0
- tix: https://github.com/sascha10000/tix
- Forgejo project API PR: https://codeberg.org/forgejo/forgejo/pulls/11761
- Focalboard maintenance notice: Mattermost support page "Boards Plugin in Maintenance Mode"
- Backlog.md: https://github.com/MrLesk/Backlog.md
- git-bug: https://github.com/git-bug/git-bug
