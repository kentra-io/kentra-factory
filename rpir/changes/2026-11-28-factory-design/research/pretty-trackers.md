## Conclusion

No candidate meets all four needs: Linear-grade looks, per-project states set through the API, a tiny footprint, and an OSI licence. Two come close, and each falls short in a different place.

1. **Kaneo** is the closest match on looks and features. It needs 2 containers (app + Postgres). Its idle RAM has not been measured.
2. **Scrumboy** is the closest match on footprint: one Go container on SQLite, AGPL. Every feature is there, but it may not look as good as the owner wants. Only a hands-on look can settle that.
3. **4ga Boards** is an MIT fork of Planka from before Planka moved to a fair-code licence. It looks like Planka, which the owner liked, and keeps an OSI licence. In exchange it needs 3 containers (including Redis) and has no blocking relations.

**It's a Plan** is the best functional match: per-project states and issue types, a shadcn UI, REST/OpenAPI and MCP. It runs 6 long-lived services (Postgres, RustFS, api, worker, bot, web), so it would bring back the "too heavy" complaint. Keep it as the fallback if Kaneo's states turn out too thin.

## What I checked myself (28 Nov 2026)

- **Kaneo** (shallow clone, `apps/api/src/database/schema.ts`):
  - Columns live in a `column` table keyed by `project_id`, with `name`, `slug`, `position`, `color`, `icon` and `is_final`.
  - Columns have REST controllers for create, update, delete and reorder.
  - Task relations are `z.enum(["subtask","blocks","related"])`, which covers both parent/child and blocking.
  - It has API keys, an MCP module and OIDC (better-auth `genericOAuth`). It has no trusted-header auth and no SQLite.
  - Images are built for `linux/amd64,linux/arm64`. Latest release v2.50.0 (19 Nov 2026). MIT. About 9.9k stars.
- **Scrumboy** (clone of `API.md`, `CHANGELOG.md` and README):
  - Project workflow columns can be listed, created, updated and deleted through the MCP tools `workflow_create` etc. The REST endpoints for them (`/api/board/{slug}/workflow`) accept only a session cookie, so agents must use MCP JSON-RPC or a cookie.
  - Links can be `blocks`, `parent`, `duplicates` or `relates_to`.
  - SQLite. Multi-arch image. AGPL-3.0. OIDC is supported. `SCRUMBOY_TRUST_PROXY` only covers forwarded IP and host, so it is not trusted-header auth.
  - The Codeberg copy stops at 15 Aug 2026. The **GitHub repo markrai/scrumboy is the active one**: v3.45.0 released 28 Nov 2026, 452 stars.
- **4ga Boards**: MIT. v3.3.16 released 20 Nov 2026. Its compose file runs `postgres:18-alpine`, `redis:8-alpine` and `ghcr.io/rargames/4gaboards`.
- **It's a Plan**: AGPL-3.0 (commercial licence also offered). v1.13.0 released 24 Nov 2026. Images are published for arm64. Services as listed above.
- **Veritas Kanban**: `docs/TROUBLESHOOTING.md` limits statuses to `todo, in-progress, blocked, done` ("planning was removed entirely"). The states are fixed, so it is ruled out.
- **Fizzy**: the licence shows as NOASSERTION on GitHub; the README calls it the O'Saasy licence, which is source-available, not OSI. Commits are recent (25 Nov 2026).
- **Planj**: no licence, 1 star, last push 17 Jun 2026.

## Candidate table

| Candidate | Licence | Components | Idle RAM | UI | API | Custom per-project states | MCP | Auth | Activity | Fit |
|---|---|---|---|---|---|---|---|---|---|---|
| Kaneo | MIT | 2 (app + Postgres 16); Redis only for HA | Not measured. Docs say plan for 2 GB on the host. My guess is 200-350 MB; a spike must confirm. | Linear-style; board, list, calendar, Gantt, backlog | REST + OpenAPI, API keys, CLI | Yes: per-project columns with REST create/update/delete/reorder and an `isFinal` flag. A column is the state. | Yes | Email/password, OIDC; no trusted-header | v2.50.0, 19 Nov 2026 | **Best overall** |
| Scrumboy | AGPL-3.0 | 1 (Go binary, SQLite WAL) | Not stated; probably tens of MB for Go and SQLite | Kanban, realtime over SSE; looks not judged (screenshot at `internal/httpapi/web/github_preview.jpg`) | REST + MCP JSON-RPC (`POST /mcp/rpc`), `sb_` bearer tokens, OAuth 2.1 | Yes, per project, through MCP `workflow_*`; REST workflow endpoints accept only a session cookie | Yes, built in (HTTP, no stdio) | Password, OIDC, TOTP; no trusted-header | v3.45.0, 28 Nov 2026 (GitHub) | **Best footprint** |
| 4ga Boards | MIT | 3 (app + Postgres 18 + Redis 8) | Not stated; probably close to Planka's 290 MiB plus Redis | Planka look, which the owner liked | Planka-style REST (Sails), not documented in the README | Lists per board stand in for states, created through the REST API | No | Password, Google/GitHub/Microsoft/OIDC SSO | v3.3.16, 20 Nov 2026 | Good looks with an OSI licence; weak data model (no blocking relations, tasks are checklist items) |
| It's a Plan | AGPL-3.0 + commercial | 6 long-lived (Postgres, RustFS, api, worker, bot, web) plus a migrate job | Not stated; probably high | shadcn/Tailwind, closest to Plane/Linear | REST + OpenAPI, API keys | Yes: states, issue types, fields and labels per project | Yes | Password, passkey, Google, OIDC, SCIM | v1.13.0, 24 Nov 2026; one directory calls it pre-stable | Matches every feature, but too heavy |
| Fizzy (37signals) | O'Saasy (source-available, not OSI) | 1 (SQLite) | About 460 MB just after start, near 1 GB after use (third-party measurement) | Polished, but opinionated | REST with bearer PAT, webhooks | Columns per board, but its "Not now / Maybe / Done" model works against a pipeline of states | No | Email code only | Active, Nov 2026 | Ruled out on licence, RAM and workflow model |
| Tududi | MIT | 1 (SQLite) | Not stated | Personal to-do style | REST, Swagger | No; Today/Upcoming/Someday views, not states | No | Local | Unverified | Ruled out |
| Tasks.md | MIT | 1 (files on disk) | Small | Simple Kanban | None documented | Lanes are directories | No | None | Unverified | Ruled out: no API |
| Veritas Kanban | MIT | 1 (files or SQLite) | Not stated | Agent dashboard | REST v1 + WebSocket | **No**: fixed todo, in-progress, blocked, done | Yes, 42 tools | Admin key or API keys | v6.3.0, 25 Oct 2026 | Ruled out: fixed states |
| Planj | None stated | 1 (SQLite) | Not stated | "Warm, minimal" | REST + Socket.IO | User-defined columns | Yes | Shared password, MCP tokens | 14 commits, 1 star, stale since Jun 2026 | Ruled out: no licence, not maintained |
| jmkelly/task | MIT | 1 (SQLite, .NET) | Not stated | Basic | REST + Scalar | No | No | API key | Hobby project, no releases | Ruled out |
| Kanzo | Unknown | Rust + SQLite | Not stated | Unknown | Not stated | Not stated | Yes | **None built in** | No repo found | Ruled out: cannot be verified |
| Norn | AGPL-3.0 (per AlternativeTo) | Postgres + Valkey + S3 + SMTP | Not stated | Keyboard-first | Unknown | Unknown | Unknown | Unknown | No repo found | Ruled out: 4+ dependencies, cannot be verified |
| Vibe Kanban | Apache-2.0 | Local app | Not stated | Not stated | Not stated | Not stated | Not stated | Not stated | Sunsetting since its owner shut down in Apr 2026 | Ruled out |

## What each top pick gives up

- **Kaneo** needs Postgres (no SQLite) and has no trusted-header auth; use OIDC or the built-in login behind the proxy. Its idle RAM is unproven. If Node plus Postgres idles well above 300 MB, it fails the footprint goal, though it would still be about 5x lighter than Plane. A third-party snippet says Linear is stronger on "custom workflow states". In Kaneo the column is the state: there is no separate state type with a group such as started or completed, only `isFinal`.
- **Scrumboy** may not look good enough, and only the owner can judge that. Its licence is AGPL. Agents can manage workflow columns only through MCP tools, not with bearer tokens on REST. Columns you add are inserted before the single done column, so a Cancelled column would also have to sit before it, unless cancellation is modelled as a tag.
- **4ga Boards** needs 3 containers including Redis and has no typed blocking or parent relations. Its API is Planka's undocumented REST API.

## Sources

- https://github.com/usekaneo/kaneo (`compose.yml`, `apps/api/src/database/schema.ts`, `apps/api/src/task-relation/schema.ts`, `.github/workflows/build-images.yml`, releases API)
- https://kaneo.app/docs/core/installation
- https://github.com/markrai/scrumboy (releases API) and https://codeberg.org/markrai/scrumboy (`API.md`, `CHANGELOG.md`, README)
- https://github.com/RARgames/4gaBoards (`docker-compose.yml`, releases API)
- https://github.com/croffasia/itsaplan (`docker-compose.yml`, `.github/workflows/publish-images.yml`, releases API)
- https://github.com/bradgroux/veritas-kanban (`docs/TROUBLESHOOTING.md`)
- https://github.com/basecamp/fizzy and https://botmonster.com/self-hosting/self-host-fizzy-kanban-docker/
- https://github.com/andrice90/planj (GitHub API)

I did not run any of these, so every RAM figure except Fizzy's third-party one is a guess. I also did not check the UIs (only screenshots exist) or whether 4ga Boards publishes an arm64 image.